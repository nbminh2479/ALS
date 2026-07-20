-- ============================================================
-- BẢNG BỔ SUNG: ROLE_APPLICATIONS (Đơn xin vai trò cộng tác viên)
-- Chạy SAU KHI đã tạo xong toàn bộ schema từ required.md
-- ============================================================

-- Bảng lưu đơn xin vai trò cộng tác viên
CREATE TABLE public.role_applications (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  requested_role  TEXT NOT NULL
                  CHECK (requested_role IN ('content_creator', 'content_reviewer')),
  reason          TEXT NOT NULL,                    -- Lý do xin vai trò
  evidence_urls   TEXT[] DEFAULT '{}',              -- Mảng URL file minh chứng (ảnh, PDF)
  status          TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'approved', 'rejected')),
  reviewed_by     UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  review_note     TEXT,                             -- Ghi chú của admin khi duyệt/từ chối
  reviewed_at     TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),

  -- Mỗi user chỉ được nộp 1 đơn duy nhất
  UNIQUE (user_id)
);

ALTER TABLE public.role_applications ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.role_applications IS 'Đơn xin vai trò cộng tác viên, mỗi user chỉ nộp 1 lần';
COMMENT ON COLUMN public.role_applications.evidence_urls IS 'Mảng URL file minh chứng trong Supabase Storage';

-- Index
CREATE INDEX idx_role_applications_status ON public.role_applications(status, created_at DESC);
CREATE INDEX idx_role_applications_user ON public.role_applications(user_id);

-- RLS Policies
-- User xem đơn của mình
CREATE POLICY "role_applications_select_own"
  ON public.role_applications FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

-- Admin xem tất cả đơn
CREATE POLICY "role_applications_select_admin"
  ON public.role_applications FOR SELECT
  TO authenticated
  USING (public.get_current_user_role() = 'admin');

-- User tạo đơn
CREATE POLICY "role_applications_insert_own"
  ON public.role_applications FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

-- Admin cập nhật đơn (duyệt/từ chối)
CREATE POLICY "role_applications_update_admin"
  ON public.role_applications FOR UPDATE
  TO authenticated
  USING (public.get_current_user_role() = 'admin');


-- ============================================================
-- BẢNG BỔ SUNG: COMPLAINTS (Khiếu nại từ creator)
-- ============================================================

CREATE TABLE public.complaints (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  complainant_id  UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  lesson_id       UUID NOT NULL REFERENCES public.lessons(id) ON DELETE CASCADE,
  subject         TEXT NOT NULL,                    -- Tiêu đề khiếu nại
  description     TEXT NOT NULL,                    -- Nội dung chi tiết
  status          TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'reviewing', 'resolved', 'dismissed')),
  admin_response  TEXT,                             -- Phản hồi của admin
  resolved_by     UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  resolved_at     TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.complaints ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.complaints IS 'Khiếu nại từ content_creator khi audio bị từ chối';

-- Index
CREATE INDEX idx_complaints_status ON public.complaints(status, created_at DESC);
CREATE INDEX idx_complaints_complainant ON public.complaints(complainant_id);
CREATE INDEX idx_complaints_lesson ON public.complaints(lesson_id);

-- RLS Policies
-- Creator xem khiếu nại của mình
CREATE POLICY "complaints_select_own"
  ON public.complaints FOR SELECT
  TO authenticated
  USING (complainant_id = auth.uid());

-- Admin xem tất cả khiếu nại
CREATE POLICY "complaints_select_admin"
  ON public.complaints FOR SELECT
  TO authenticated
  USING (public.get_current_user_role() = 'admin');

-- Creator tạo khiếu nại
CREATE POLICY "complaints_insert_own"
  ON public.complaints FOR INSERT
  TO authenticated
  WITH CHECK (complainant_id = auth.uid());

-- Admin cập nhật khiếu nại (giải quyết)
CREATE POLICY "complaints_update_admin"
  ON public.complaints FOR UPDATE
  TO authenticated
  USING (public.get_current_user_role() = 'admin');


-- ============================================================
-- STORAGE BUCKET: Hồ sơ minh chứng cho role applications
-- ============================================================

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'role-applications',
  'role-applications',
  false,                                    -- Private bucket
  10485760,                                 -- 10MB max file size
  ARRAY['image/jpeg', 'image/png', 'image/webp', 'application/pdf']
)
ON CONFLICT (id) DO NOTHING;

-- Storage policies cho role-applications bucket
-- User upload file minh chứng vào folder của mình
CREATE POLICY "role_apps_insert_own"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'role-applications'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

-- User xem file của mình
CREATE POLICY "role_apps_select_own"
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'role-applications'
    AND (
      (storage.foldername(name))[1] = auth.uid()::text
      OR public.get_current_user_role() = 'admin'
    )
  );

-- Admin xem tất cả files
CREATE POLICY "role_apps_select_admin"
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'role-applications'
    AND public.get_current_user_role() = 'admin'
  );


-- ============================================================
-- THÊM TRƯỜNG username VÀO BẢNG PROFILES
-- (Yêu cầu đăng ký cần username)
-- ============================================================

ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS username TEXT UNIQUE;
CREATE INDEX IF NOT EXISTS idx_profiles_username ON public.profiles(username);


-- ============================================================
-- TẠO TÀI KHOẢN ADMIN
-- Chạy lệnh này trên Supabase Dashboard > Authentication > Users > Create User
-- Email: ngbaminh09724@gmail.com
-- Password: alsadmin29426@
--
-- SAU KHI tạo user trên Auth, lấy UUID của user đó rồi chạy lệnh dưới:
-- ============================================================

-- Thay 'YOUR_ADMIN_USER_UUID' bằng UUID thực tế từ Auth
-- UPDATE public.profiles
-- SET role = 'admin', username = 'alsAdmin', full_name = 'Administrator'
-- WHERE id = 'YOUR_ADMIN_USER_UUID';


-- ============================================================
-- CẬP NHẬT TRIGGER handle_new_user ĐỂ LƯU USERNAME
-- ============================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  auto_username TEXT;
BEGIN
  -- Lấy username từ metadata (nếu có)
  auto_username := NEW.raw_user_meta_data ->> 'username';
  
  -- Nếu không có username trong metadata, tạo username fallback từ ID
  IF auto_username IS NULL OR auto_username = '' THEN
    auto_username := 'user_' || split_part(NEW.id::text, '-', 1);
  END IF;

  INSERT INTO public.profiles (id, full_name, avatar_url, role, username)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data ->> 'full_name', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'avatar_url', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'role', 'user'),
    auto_username
  );
  RETURN NEW;
END;
$$;


-- ============================================================
-- THÊM TRƯỜNG rejection_reason VÀO BẢNG LESSONS
-- (Để lưu lý do từ chối khi reviewer reject)
-- ============================================================

ALTER TABLE public.lessons ADD COLUMN IF NOT EXISTS rejection_reason TEXT;
COMMENT ON COLUMN public.lessons.rejection_reason IS 'Lý do từ chối bài học (reviewer điền khi reject)';

-- ============================================================
-- CẬP NHẬT CỘT CHO TÍNH NĂNG ĐỔI USERNAME/EMAIL
-- ============================================================
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS username_changed BOOLEAN DEFAULT false;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS contact_email TEXT;
