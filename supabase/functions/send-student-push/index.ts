import { createClient } from 'npm:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

const jsonResponse = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });

const base64Url = (value: Uint8Array | string) => {
  const bytes = typeof value === 'string' ? new TextEncoder().encode(value) : value;
  let binary = '';
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
};

async function getGoogleAccessToken(account: Record<string, string>) {
  const now = Math.floor(Date.now() / 1000);
  const header = base64Url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = base64Url(JSON.stringify({
    iss: account.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  }));
  const unsignedJwt = `${header}.${claims}`;
  const keyBytes = Uint8Array.from(
    atob(account.private_key.replace(/-----[^-]+-----|\s/g, '')),
    (char) => char.charCodeAt(0),
  );
  const key = await crypto.subtle.importKey(
    'pkcs8', keyBytes, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(unsignedJwt),
  );
  const assertion = `${unsignedJwt}.${base64Url(new Uint8Array(signature))}`;

  const response = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });
  if (!response.ok) throw new Error(`Google OAuth failed (${response.status})`);
  return (await response.json()).access_token as string;
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (request.method !== 'POST') return jsonResponse(405, { error: 'Method not allowed' });

  try {
    const { class_id, teacher_id, student_id, notification_date, title, message } = await request.json();
    if (![class_id, teacher_id, student_id, notification_date, title, message]
      .every((value) => typeof value === 'string' && value.trim())) {
      return jsonResponse(400, { error: 'Missing notification fields' });
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const secretKeys = Deno.env.get('SUPABASE_SECRET_KEYS');
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ??
      (secretKeys ? JSON.parse(secretKeys).default : undefined);
    const accountJson = Deno.env.get('FIREBASE_SERVICE_ACCOUNT');
    if (!supabaseUrl || !serviceRoleKey || !accountJson) {
      return jsonResponse(500, { error: 'Push sender is not configured' });
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const [notification, classRow, enrollment, tokenRows] = await Promise.all([
      admin.from('daily_notifications').select('id')
        .eq('class_id', class_id).eq('teacher_id', teacher_id)
        .eq('student_id', student_id).eq('notification_date', notification_date)
        .eq('sender_type', 'teacher').eq('title', title).eq('message', message)
        .maybeSingle(),
      admin.from('classes').select('id')
        .eq('id', class_id).eq('teacher_id', teacher_id).maybeSingle(),
      admin.from('student_enrollments').select('id')
        .eq('class_id', class_id).eq('student_id', student_id).maybeSingle(),
      admin.from('student_push_tokens').select('token').eq('student_id', student_id),
    ]);

    if (notification.error || !notification.data || classRow.error || !classRow.data ||
        enrollment.error || !enrollment.data) {
      return jsonResponse(403, { error: 'Message does not match a valid class notification' });
    }
    if (tokenRows.error) throw tokenRows.error;
    const tokens = (tokenRows.data ?? []).map((row) => row.token as string);
    if (!tokens.length) return jsonResponse(200, { sent: 0 });

    const account = JSON.parse(accountJson) as Record<string, string>;
    const accessToken = await getGoogleAccessToken(account);
    const results = await Promise.all(tokens.map(async (token) => {
      const response = await fetch(
        `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,
        {
          method: 'POST',
          headers: { Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
          body: JSON.stringify({
            message: {
              fid: token,
              notification: { title, body: message },
              data: { type: 'teacher_message' },
              android: {
                priority: 'HIGH',
                notification: { channel_id: 'imrithy_daily_channel' },
              },
              apns: { payload: { aps: { sound: 'default' } } },
            },
          }),
        },
      );
      if (!response.ok) {
        if ((await response.text()).includes('UNREGISTERED')) {
          await admin.from('student_push_tokens').delete().eq('token', token);
        }
        return false;
      }
      return true;
    }));

    return jsonResponse(200, { sent: results.filter(Boolean).length });
  } catch (error) {
    console.error('send-student-push error', error);
    return jsonResponse(500, { error: 'Push delivery failed' });
  }
});
