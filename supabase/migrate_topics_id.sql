-- ============================================================
-- ALS - MIGRATION: ĐỔI topics.id TỪ UUID → INTEGER (SERIAL)
-- ============================================================
-- CẢNH BÁO: Script này XÓA TOÀN BỘ dữ liệu liên quan đến topics
-- và tạo lại với id kiểu INTEGER tự tăng.
-- Chạy TRƯỚC khi chạy seed_data.sql (phiên bản mới)
-- ============================================================

-- Bước 1: Xóa dữ liệu phụ thuộc (theo thứ tự FK)
DELETE FROM public.user_interaction_logs;
DELETE FROM public.playlist_items;
DELETE FROM public.reports;
DELETE FROM public.notifications;
DELETE FROM public.follows;
DELETE FROM public.comments;
DELETE FROM public.ratings;
DELETE FROM public.listening_history;
DELETE FROM public.quiz_attempts;
DELETE FROM public.quiz_questions;
DELETE FROM public.lessons;
DELETE FROM public.topics;

-- Bước 2: Drop constraints & indexes liên quan
ALTER TABLE public.lessons DROP CONSTRAINT IF EXISTS lessons_topic_id_fkey;
ALTER TABLE public.topics DROP CONSTRAINT IF EXISTS topics_parent_topic_id_fkey;
ALTER TABLE public.topics DROP CONSTRAINT IF EXISTS topics_pkey;
DROP INDEX IF EXISTS idx_topics_parent;
DROP INDEX IF EXISTS idx_lessons_topic_id;

-- Bước 3: Đổi cột topics.id từ UUID → INTEGER (SERIAL)
ALTER TABLE public.topics
  ALTER COLUMN id DROP DEFAULT,
  ALTER COLUMN id SET DATA TYPE INTEGER USING 0;

-- Tạo sequence auto-increment
CREATE SEQUENCE IF NOT EXISTS topics_id_seq;
ALTER TABLE public.topics
  ALTER COLUMN id SET DEFAULT nextval('topics_id_seq');
ALTER SEQUENCE topics_id_seq OWNED BY public.topics.id;
SELECT setval('topics_id_seq', 1, false);

-- Đổi parent_topic_id từ UUID → INTEGER
ALTER TABLE public.topics
  ALTER COLUMN parent_topic_id SET DATA TYPE INTEGER USING NULL;

-- Bước 4: Tạo lại PRIMARY KEY và SELF-REFERENCE
ALTER TABLE public.topics
  ADD CONSTRAINT topics_pkey PRIMARY KEY (id);

ALTER TABLE public.topics
  ADD CONSTRAINT topics_parent_topic_id_fkey
  FOREIGN KEY (parent_topic_id) REFERENCES public.topics(id)
  ON DELETE SET NULL;

-- Bước 5: Đổi lessons.topic_id từ UUID → INTEGER
ALTER TABLE public.lessons
  ALTER COLUMN topic_id SET DATA TYPE INTEGER USING 0;

ALTER TABLE public.lessons
  ADD CONSTRAINT lessons_topic_id_fkey
  FOREIGN KEY (topic_id) REFERENCES public.topics(id)
  ON DELETE RESTRICT;

-- Bước 6: Tạo lại indexes
CREATE INDEX idx_topics_parent ON public.topics(parent_topic_id);
CREATE INDEX idx_lessons_topic_id ON public.lessons(topic_id);

-- Bước 7: Verify
DO $$
DECLARE
  v_type TEXT;
BEGIN
  SELECT data_type INTO v_type
  FROM information_schema.columns
  WHERE table_schema = 'public'
    AND table_name = 'topics'
    AND column_name = 'id';

  RAISE NOTICE 'topics.id type: %', v_type;

  IF v_type = 'integer' THEN
    RAISE NOTICE 'MIGRATION THANH CONG! topics.id da doi sang INTEGER';
  ELSE
    RAISE NOTICE 'LOI! topics.id van la: %', v_type;
  END IF;
END $$;
