-- 1. Tạo bảng lưu số thứ tự (sequence) theo từng ngày
CREATE TABLE IF NOT EXISTS public.application_code_seq (
  date_str VARCHAR(6) PRIMARY KEY,
  last_val INT NOT NULL DEFAULT 1000
);

-- 2. Thêm cột application_code vào bảng role_applications (nếu chưa có)
ALTER TABLE public.role_applications 
ADD COLUMN IF NOT EXISTS application_code VARCHAR(10) UNIQUE;

-- 3. Tạo hàm sinh mã tự động
CREATE OR REPLACE FUNCTION generate_application_code()
RETURNS TRIGGER AS $$
DECLARE
  today_str VARCHAR(6);
  seq_val INT;
BEGIN
  -- Lấy ngày hiện tại format DDMMYY từ cột created_at (theo timezone local hoặc UTC, ở đây dùng UTC mặc định của CSDL)
  today_str := to_char(NEW.created_at, 'DDMMYY');
  
  -- Cập nhật hoặc chèn vào bảng sequence (Khóa dòng chống Race Condition)
  INSERT INTO public.application_code_seq (date_str, last_val)
  VALUES (today_str, 1000)
  ON CONFLICT (date_str) 
  DO UPDATE SET last_val = public.application_code_seq.last_val + 1
  RETURNING last_val INTO seq_val;

  -- Gán mã hồ sơ: ví dụ '090726' || '1000' = '0907261000'
  NEW.application_code := today_str || seq_val::TEXT;
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Xóa trigger cũ nếu có để tránh trùng lặp khi chạy lại script
DROP TRIGGER IF EXISTS set_application_code ON public.role_applications;

-- 4. Gắn Trigger vào bảng role_applications
CREATE TRIGGER set_application_code
BEFORE INSERT ON public.role_applications
FOR EACH ROW
EXECUTE FUNCTION generate_application_code();

-- 5. Backfill (Cập nhật mã cho các hồ sơ đã có trong quá khứ chưa có mã)
DO $$
DECLARE
  app_row RECORD;
  today_str VARCHAR(6);
  seq_val INT;
BEGIN
  FOR app_row IN (SELECT id, created_at FROM public.role_applications WHERE application_code IS NULL ORDER BY created_at ASC) LOOP
    today_str := to_char(app_row.created_at, 'DDMMYY');
    
    INSERT INTO public.application_code_seq (date_str, last_val)
    VALUES (today_str, 1000)
    ON CONFLICT (date_str) 
    DO UPDATE SET last_val = public.application_code_seq.last_val + 1
    RETURNING last_val INTO seq_val;

    UPDATE public.role_applications 
    SET application_code = today_str || seq_val::TEXT 
    WHERE id = app_row.id;
  END LOOP;
END;
$$;

-- Cập nhật lại Schema Cache cho PostgREST
NOTIFY pgrst, 'reload schema';
