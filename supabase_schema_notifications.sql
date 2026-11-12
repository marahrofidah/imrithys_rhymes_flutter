-- Personal notifications for teachers and students.
-- Safe to re-run: existing broadcast rows without a student are archived first.

CREATE TABLE IF NOT EXISTS public.daily_notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  class_id UUID NOT NULL REFERENCES public.classes(id) ON DELETE CASCADE,
  teacher_id UUID REFERENCES public.users(id) ON DELETE SET NULL,
  student_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  sender_type TEXT NOT NULL DEFAULT 'teacher',
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  notification_date DATE NOT NULL DEFAULT CURRENT_DATE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Preserve legacy broadcast data because it cannot be assigned to one student.
CREATE TABLE IF NOT EXISTS public.daily_notifications_legacy_archive (
  id UUID PRIMARY KEY,
  notification_data JSONB NOT NULL,
  archived_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.daily_notifications
  ADD COLUMN IF NOT EXISTS student_id UUID
    REFERENCES public.users(id) ON DELETE CASCADE;
ALTER TABLE public.daily_notifications
  ADD COLUMN IF NOT EXISTS sender_type TEXT NOT NULL DEFAULT 'teacher';
ALTER TABLE public.daily_notifications
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now();

INSERT INTO public.daily_notifications_legacy_archive (id, notification_data)
SELECT id, to_jsonb(notification)
FROM public.daily_notifications AS notification
WHERE student_id IS NULL
ON CONFLICT (id) DO NOTHING;

DELETE FROM public.daily_notifications
WHERE student_id IS NULL;

-- Old broadcast uniqueness (one row per class/day) prevents personal messages.
DO $$
DECLARE
  old_constraint RECORD;
BEGIN
  FOR old_constraint IN
    SELECT conname, pg_get_constraintdef(oid) AS definition
    FROM pg_constraint
    WHERE conrelid = 'public.daily_notifications'::regclass
      AND contype = 'u'
  LOOP
    IF old_constraint.definition IN (
      'UNIQUE (notification_date)',
      'UNIQUE (class_id, notification_date)'
    ) THEN
      EXECUTE format(
        'ALTER TABLE public.daily_notifications DROP CONSTRAINT %I',
        old_constraint.conname
      );
    END IF;
  END LOOP;
END $$;

-- Keep the most recent row if an earlier schema allowed duplicate student/day rows.
WITH duplicate_rows AS (
  SELECT
    id,
    row_number() OVER (
      PARTITION BY student_id, notification_date
      ORDER BY created_at DESC, id
    ) AS row_number
  FROM public.daily_notifications
)
INSERT INTO public.daily_notifications_legacy_archive (id, notification_data)
SELECT notification.id, to_jsonb(notification)
FROM public.daily_notifications AS notification
JOIN duplicate_rows USING (id)
WHERE duplicate_rows.row_number > 1
ON CONFLICT (id) DO NOTHING;

WITH duplicate_rows AS (
  SELECT
    id,
    row_number() OVER (
      PARTITION BY student_id, notification_date
      ORDER BY created_at DESC, id
    ) AS row_number
  FROM public.daily_notifications
)
DELETE FROM public.daily_notifications AS notification
USING duplicate_rows
WHERE notification.id = duplicate_rows.id
  AND duplicate_rows.row_number > 1;

ALTER TABLE public.daily_notifications
  ALTER COLUMN student_id SET NOT NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conrelid = 'public.daily_notifications'::regclass
      AND contype = 'u'
      AND pg_get_constraintdef(oid) =
        'UNIQUE (student_id, notification_date)'
  ) THEN
    ALTER TABLE public.daily_notifications
      ADD CONSTRAINT unique_student_notification_date
      UNIQUE (student_id, notification_date);
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_daily_notif_student_date
  ON public.daily_notifications (student_id, notification_date);

CREATE INDEX IF NOT EXISTS idx_daily_notif_class_date
  ON public.daily_notifications (class_id, notification_date);

ALTER TABLE public.daily_notifications ENABLE ROW LEVEL SECURITY;

-- The app currently authenticates against public.users rather than Supabase Auth.
-- Preserve the existing client-access behavior until that identity model is migrated.
DROP POLICY IF EXISTS "Allow read daily_notifications"
  ON public.daily_notifications;
CREATE POLICY "Allow read daily_notifications"
  ON public.daily_notifications FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Allow insert daily_notifications"
  ON public.daily_notifications;
CREATE POLICY "Allow insert daily_notifications"
  ON public.daily_notifications FOR INSERT
  WITH CHECK (true);

DROP POLICY IF EXISTS "Allow update daily_notifications"
  ON public.daily_notifications;
CREATE POLICY "Allow update daily_notifications"
  ON public.daily_notifications FOR UPDATE
  USING (true);
