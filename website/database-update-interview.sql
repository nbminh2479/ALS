-- Bổ sung các cột phục vụ xếp lịch phỏng vấn
ALTER TABLE public.role_applications
ADD COLUMN interview_time TIMESTAMPTZ,
ADD COLUMN interview_link TEXT;

-- (Tuỳ chọn) Nếu bạn muốn reset Schema Cache trên Supabase để API PostgREST nhận diện các cột mới
NOTIFY pgrst, 'reload schema';
