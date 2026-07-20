-- Add AI Analysis columns to role_applications
ALTER TABLE public.role_applications ADD COLUMN IF NOT EXISTS ai_summary text;
ALTER TABLE public.role_applications ADD COLUMN IF NOT EXISTS ai_score integer; -- from 0 to 100
