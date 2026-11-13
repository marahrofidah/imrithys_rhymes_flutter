-- FCM device tokens are written through a SECURITY DEFINER RPC and remain
-- unreadable to regular clients.
CREATE TABLE IF NOT EXISTS public.student_push_tokens (
  token TEXT PRIMARY KEY,
  student_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_student_push_tokens_student
  ON public.student_push_tokens (student_id);

ALTER TABLE public.student_push_tokens ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.register_student_push_token(
  p_student_id UUID,
  p_token TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_token IS NULL OR length(p_token) < 20 THEN
    RAISE EXCEPTION 'Invalid device token';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.users
    WHERE id = p_student_id AND role = 'student'
  ) THEN
    RAISE EXCEPTION 'Student account not found';
  END IF;

  INSERT INTO public.student_push_tokens (token, student_id, updated_at)
  VALUES (p_token, p_student_id, now())
  ON CONFLICT (token) DO UPDATE
    SET student_id = EXCLUDED.student_id,
        updated_at = now();
END;
$$;

REVOKE ALL ON FUNCTION public.register_student_push_token(UUID, TEXT)
  FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.register_student_push_token(UUID, TEXT)
  TO anon, authenticated;
