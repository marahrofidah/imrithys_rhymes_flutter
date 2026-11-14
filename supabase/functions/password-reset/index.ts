import {
  createClient,
  type SupabaseClient,
} from 'npm:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
};

const jsonResponse = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });

function hashPassword(password: string) {
  const bytes = new Uint8Array(password.length);
  for (let index = 0; index < password.length; index++) {
    bytes[index] = password.charCodeAt(index) & 0xff;
  }
  return crypto.subtle.digest('SHA-256', bytes).then((digest) =>
    Array.from(new Uint8Array(digest), (byte) =>
      byte.toString(16).padStart(2, '0')
    ).join('')
  );
}

async function createAdminClient() {
  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const secretKeys = Deno.env.get('SUPABASE_SECRET_KEYS');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ??
    (secretKeys ? JSON.parse(secretKeys).default : undefined);

  if (!supabaseUrl || !serviceRoleKey) {
    throw new Error('Password reset service is not configured');
  }

  return createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

async function verifyTeacher(
  admin: SupabaseClient,
  teacherId: string,
  password: string,
) {
  const { data, error } = await admin.from('users')
    .select('id, role, password_hash')
    .eq('id', teacherId)
    .maybeSingle();

  if (error) throw error;
  if (
    !data ||
    data.role !== 'teacher' ||
    data.password_hash !== await hashPassword(password)
  ) {
    return false;
  }
  return true;
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (request.method !== 'POST') {
    return jsonResponse(405, { error: 'Method not allowed' });
  }

  try {
    const body = await request.json();
    const admin = await createAdminClient();

    if (body.action === 'request') {
      const username = typeof body.username === 'string'
        ? body.username.trim()
        : '';
      if (!username || username.length > 120) {
        return jsonResponse(400, { error: 'Enter your username or email' });
      }

      let studentQuery = await admin.from('users')
        .select('id, role')
        .eq('username', username)
        .maybeSingle();
      if (!studentQuery.data && !studentQuery.error) {
        studentQuery = await admin.from('users')
          .select('id, role')
          .eq('email', username)
          .maybeSingle();
      }
      if (studentQuery.error) throw studentQuery.error;

      if (studentQuery.data?.role === 'student') {
        const cooldownStart = new Date(
          Date.now() - 10 * 60 * 1000,
        ).toISOString();
        const { data: recentRequests, error: recentError } = await admin
          .from('password_reset_requests')
          .select('id')
          .eq('student_id', studentQuery.data.id)
          .eq('status', 'pending')
          .gte('created_at', cooldownStart)
          .limit(1);
        if (recentError) throw recentError;
        if (recentRequests?.length) {
          return jsonResponse(200, {
            accepted: true,
            message:
              'If the student account is enrolled in a class, its teacher can review the request.',
          });
        }

        const { data: enrollments, error: enrollmentError } = await admin
          .from('student_enrollments')
          .select('class_id, classes!inner(teacher_id)')
          .eq('student_id', studentQuery.data.id);
        if (enrollmentError) throw enrollmentError;

        for (const enrollment of enrollments ?? []) {
          const relatedClass = enrollment.classes;
          const teacherId = Array.isArray(relatedClass)
            ? relatedClass[0]?.teacher_id
            : relatedClass?.teacher_id;
          if (typeof teacherId !== 'string') continue;

          const { data: pending, error: pendingError } = await admin
            .from('password_reset_requests')
            .select('id')
            .eq('student_id', studentQuery.data.id)
            .eq('class_id', enrollment.class_id)
            .eq('status', 'pending')
            .maybeSingle();
          if (pendingError) throw pendingError;
          if (pending) continue;

          const { error: insertError } = await admin
            .from('password_reset_requests')
            .insert({
              student_id: studentQuery.data.id,
              class_id: enrollment.class_id,
              teacher_id: teacherId,
            });
          if (insertError && insertError.code !== '23505') throw insertError;
        }
      }

      return jsonResponse(200, {
        accepted: true,
        message:
          'If the student account is enrolled in a class, its teacher can review the request.',
      });
    }

    const teacherId = typeof body.teacher_id === 'string'
      ? body.teacher_id
      : '';
    const teacherPassword = typeof body.teacher_password === 'string'
      ? body.teacher_password.trim()
      : '';
    if (!teacherId || !teacherPassword) {
      return jsonResponse(400, { error: 'Teacher verification is required' });
    }
    if (!await verifyTeacher(admin, teacherId, teacherPassword)) {
      return jsonResponse(403, { error: 'Password guru tidak sesuai.' });
    }

    if (body.action === 'list') {
      const { data: ownedClasses, error: classError } = await admin.from(
        'classes',
      ).select('id').eq('teacher_id', teacherId);
      if (classError) throw classError;
      const classIds = (ownedClasses ?? []).map((row) => row.id as string);
      if (!classIds.length) return jsonResponse(200, { requests: [] });

      const { data: requests, error: requestError } = await admin
        .from('password_reset_requests')
        .select('id, student_id, class_id, created_at')
        .eq('teacher_id', teacherId)
        .eq('status', 'pending')
        .in('class_id', classIds)
        .order('created_at', { ascending: true });
      if (requestError) throw requestError;

      const { data: enrollments, error: enrollmentError } = await admin
        .from('student_enrollments')
        .select('student_id, class_id')
        .in('class_id', classIds);
      if (enrollmentError) throw enrollmentError;
      const activeEnrollmentKeys = new Set(
        (enrollments ?? []).map((row) => `${row.student_id}:${row.class_id}`),
      );
      const activeRequests = (requests ?? []).filter((row) =>
        activeEnrollmentKeys.has(`${row.student_id}:${row.class_id}`)
      );
      const studentIds = [...new Set(
        activeRequests.map((row) => row.student_id as string),
      )];
      const { data: students, error: studentError } = studentIds.length
        ? await admin.from('users')
          .select('id, username, full_name')
          .in('id', studentIds)
        : { data: [], error: null };
      if (studentError) throw studentError;

      const studentsById = new Map(
        (students ?? []).map((student) => [student.id, student]),
      );
      return jsonResponse(200, {
        requests: activeRequests.map((row) => ({
          ...row,
          student: studentsById.get(row.student_id) ?? null,
        })),
      });
    }

    if (body.action === 'approve') {
      const requestId = typeof body.request_id === 'string'
        ? body.request_id
        : '';
      const newPassword = typeof body.new_password === 'string'
        ? body.new_password.trim()
        : '';
      if (!requestId || newPassword.length < 6 || newPassword.length > 128) {
        return jsonResponse(400, {
          error: 'Password baru harus terdiri dari 6 sampai 128 karakter.',
        });
      }

      const { error: approveError } = await admin.rpc(
        'approve_student_password_reset',
        {
          p_request_id: requestId,
          p_teacher_id: teacherId,
          p_teacher_password_hash: await hashPassword(teacherPassword),
          p_new_password_hash: await hashPassword(newPassword),
        },
      );
      if (approveError) {
        console.error('Password reset approval failed', approveError);
        return jsonResponse(400, {
          error: 'Permintaan tidak dapat disetujui. Periksa kembali status permintaan.',
        });
      }
      return jsonResponse(200, { approved: true });
    }

    return jsonResponse(400, { error: 'Unknown action' });
  } catch (error) {
    console.error('password-reset error', error);
    return jsonResponse(500, { error: 'Password reset request failed' });
  }
});
