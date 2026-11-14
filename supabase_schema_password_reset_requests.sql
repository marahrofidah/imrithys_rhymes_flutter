CREATE TABLE IF NOT EXISTS public.password_reset_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  student_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  class_id UUID NOT NULL REFERENCES public.classes(id) ON DELETE CASCADE,
  teacher_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'approved')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  resolved_at TIMESTAMPTZ
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_password_reset_one_pending_per_class
  ON public.password_reset_requests (student_id, class_id)
  WHERE status = 'pending';

CREATE INDEX IF NOT EXISTS idx_password_reset_teacher_pending
  ON public.password_reset_requests (teacher_id, created_at DESC)
  WHERE status = 'pending';

ALTER TABLE public.password_reset_requests ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.password_reset_requests
  FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.password_reset_requests TO service_role;

CREATE OR REPLACE FUNCTION public.approve_student_password_reset(
  p_request_id UUID,
  p_teacher_id UUID,
  p_teacher_password_hash TEXT,
  p_new_password_hash TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  reset_request public.password_reset_requests%ROWTYPE;
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM public.users
    WHERE id = p_teacher_id
      AND role = 'teacher'
      AND password_hash = p_teacher_password_hash
  ) THEN
    RAISE EXCEPTION 'Teacher credentials are invalid';
  END IF;

  SELECT *
  INTO reset_request
  FROM public.password_reset_requests
  WHERE id = p_request_id
    AND teacher_id = p_teacher_id
    AND status = 'pending'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Password reset request is no longer pending';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.classes c
    JOIN public.student_enrollments e ON e.class_id = c.id
    WHERE c.id = reset_request.class_id
      AND c.teacher_id = p_teacher_id
      AND e.student_id = reset_request.student_id
  ) THEN
    RAISE EXCEPTION 'Student is not enrolled in this teacher class';
  END IF;

  UPDATE public.users
  SET password_hash = p_new_password_hash
  WHERE id = reset_request.student_id
    AND role = 'student';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Student account was not found';
  END IF;

  UPDATE public.password_reset_requests
  SET status = 'approved',
      resolved_at = now()
  WHERE id = p_request_id;
END;
$$;

REVOKE ALL ON FUNCTION public.approve_student_password_reset(
  UUID, UUID, TEXT, TEXT
) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.approve_student_password_reset(
  UUID, UUID, TEXT, TEXT
) TO service_role;
