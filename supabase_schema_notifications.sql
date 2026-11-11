-- ==============================================================
-- SCHEMA UNTUK FITUR NOTIFIKASI HARIAN GURU & SISTEM (IMRITHY'S RHYMES)
-- Jalankan script ini di Supabase SQL Editor:
-- ==============================================================

CREATE TABLE IF NOT EXISTS public.daily_notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  class_id UUID NOT NULL REFERENCES public.classes(id) ON DELETE CASCADE,
  teacher_id UUID REFERENCES public.users(id) ON DELETE SET NULL,
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  notification_date DATE NOT NULL DEFAULT CURRENT_DATE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT unique_class_notification_date UNIQUE (class_id, notification_date)
);

-- Index untuk mempercepat query berdasarkan class_id dan tanggal
CREATE INDEX IF NOT EXISTS idx_daily_notif_class_date 
ON public.daily_notifications (class_id, notification_date);

-- Enable RLS
ALTER TABLE public.daily_notifications ENABLE ROW LEVEL SECURITY;

-- Policy agar user dapat membaca notifikasi
CREATE POLICY "Allow read daily_notifications" 
ON public.daily_notifications FOR SELECT 
USING (true);

-- Policy agar guru bisa insert notifikasi
CREATE POLICY "Allow insert daily_notifications" 
ON public.daily_notifications FOR INSERT 
WITH CHECK (true);

-- Policy agar guru bisa update notifikasi hari ini
CREATE POLICY "Allow update daily_notifications" 
ON public.daily_notifications FOR UPDATE 
USING (true);
