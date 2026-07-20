-- ============================================================
-- CẬP NHẬT LẠI TRIGGER handle_new_user ĐỂ LẤY ĐÚNG USERNAME TỪ METADATA
-- Chạy đoạn mã này trong mục SQL Editor của Supabase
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
  )
  ON CONFLICT (id) DO UPDATE SET
    username = EXCLUDED.username,
    full_name = EXCLUDED.full_name,
    role = EXCLUDED.role;
    
  RETURN NEW;
END;
$$;
