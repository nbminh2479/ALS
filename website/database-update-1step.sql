-- Tối ưu quy trình tuyển dụng 1 bước
-- Drop unique constraint on user_id so users can apply multiple times or we can have multiple guests
ALTER TABLE public.role_applications DROP CONSTRAINT IF EXISTS role_applications_user_id_key;

-- Allow user_id to be NULL for guest applications
ALTER TABLE public.role_applications ALTER COLUMN user_id DROP NOT NULL;

-- Add new columns for guest info and CV deduplication
ALTER TABLE public.role_applications ADD COLUMN IF NOT EXISTS email TEXT;
ALTER TABLE public.role_applications ADD COLUMN IF NOT EXISTS full_name TEXT;
ALTER TABLE public.role_applications ADD COLUMN IF NOT EXISTS cv_hash TEXT;

-- Create table for email OTPs
CREATE TABLE IF NOT EXISTS public.email_otps (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email TEXT NOT NULL,
  otp_code TEXT NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Index for fast lookup
CREATE INDEX IF NOT EXISTS idx_email_otps_email ON public.email_otps(email);
CREATE INDEX IF NOT EXISTS idx_role_apps_cv_hash ON public.role_applications(cv_hash);

-- Update RLS for email_otps (Service Role only needs to access it, so default deny all is fine, or allow service_role)
ALTER TABLE public.email_otps ENABLE ROW LEVEL SECURITY;

-- Allow anonymous inserts to role_applications so guests can apply
CREATE POLICY "role_applications_insert_anon"
  ON public.role_applications FOR INSERT
  TO anon
  WITH CHECK (true);
  
-- Allow anonymous uploads to role-applications bucket
CREATE POLICY "role_apps_insert_anon"
  ON storage.objects FOR INSERT
  TO anon
  WITH CHECK (
    bucket_id = 'role-applications'
    -- You may want to restrict the folder name or allow them to upload anywhere in the bucket
  );
