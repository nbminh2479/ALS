-- Migration script: System Settings & Violation Management for ALS AI Moderation
-- Run this script in the Supabase SQL Editor

-- 1. Create table user_violations to track user violation history
CREATE TABLE IF NOT EXISTS public.user_violations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  comment_id uuid REFERENCES public.comments(id) ON DELETE SET NULL,
  report_id uuid REFERENCES public.comment_reports(id) ON DELETE SET NULL,
  score integer NOT NULL DEFAULT 0,
  assess text NOT NULL,
  reason text NOT NULL,
  severity text NOT NULL CHECK (severity IN ('severe', 'mild')),
  action_taken text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Enable RLS for user_violations
ALTER TABLE public.user_violations ENABLE ROW LEVEL SECURITY;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'user_violations_select_admin') THEN
    CREATE POLICY "user_violations_select_admin" ON public.user_violations
      FOR SELECT TO authenticated
      USING (get_current_user_role() = 'admin');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'user_violations_insert_admin') THEN
    CREATE POLICY "user_violations_insert_admin" ON public.user_violations
      FOR ALL TO authenticated
      USING (true);
  END IF;
END $$;

-- 2. Create table system_settings for admin feature toggles
CREATE TABLE IF NOT EXISTS public.system_settings (
  key text PRIMARY KEY,
  value jsonb NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid REFERENCES public.profiles(id)
);

-- Enable RLS for system_settings
ALTER TABLE public.system_settings ENABLE ROW LEVEL SECURITY;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'system_settings_select_all') THEN
    CREATE POLICY "system_settings_select_all" ON public.system_settings
      FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'system_settings_admin') THEN
    CREATE POLICY "system_settings_admin" ON public.system_settings
      FOR ALL TO authenticated USING (true);
  END IF;
END $$;

-- Default settings row (includes report_threshold, default = 3)
INSERT INTO public.system_settings (key, value)
VALUES ('ai_moderation', '{"enabled": true, "auto_enforce": false, "report_threshold": 3}'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- 3. Add ban and comment columns to profiles
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS banned_until timestamptz DEFAULT NULL;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS comment_banned_until timestamptz DEFAULT NULL;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS is_comment_disabled boolean DEFAULT false;

-- 4. Add AI result columns to comment_reports
ALTER TABLE public.comment_reports ADD COLUMN IF NOT EXISTS ai_result jsonb DEFAULT NULL;
ALTER TABLE public.comment_reports ADD COLUMN IF NOT EXISTS ai_processed_at timestamptz DEFAULT NULL;
ALTER TABLE public.comment_reports ADD COLUMN IF NOT EXISTS action_taken text DEFAULT NULL;

-- 5. Add UNIQUE constraint to comment_reports so 1 user can only report 1 comment ONCE
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'comment_reports_comment_reporter_unique'
  ) THEN
    ALTER TABLE public.comment_reports
      ADD CONSTRAINT comment_reports_comment_reporter_unique UNIQUE (comment_id, reporter_id);
  END IF;
END $$;
