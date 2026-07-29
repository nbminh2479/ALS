-- ==============================================================================
-- SUPABASE POSTGRES MIGRATION & TRIGGER: AUTO-REPLY VỚI HÀNG CHỜ HẸN GIỜ (DELAY)
-- Hỗ trợ chuẩn: Delay 0 phút (Lập tức) và Delay 1-5 phút (Lịch chờ tự động)
-- Không làm treo CSDL, không gây lỗi Statement Timeout 57014.
-- ==============================================================================

-- 1. Thêm cột auto_reply_config vào bảng lessons nếu chưa có
ALTER TABLE public.lessons 
ADD COLUMN IF NOT EXISTS auto_reply_config JSONB DEFAULT '{
  "isAutoReplyEnabled": false,
  "autoReplyMode": "preset",
  "presetReplies": [
    "Cảm ơn bạn rất nhiều vì đã lắng nghe bài đọc! Chúc bạn học tập thật tốt và tràn đầy cảm hứng nhé! ❤️",
    "Cảm ơn ý kiến đóng góp tuyệt vời của bạn! Đừng quên theo dõi kênh để không bỏ lỡ các bài audio mới nhất nhé!",
    "Chào bạn, nếu có bất kỳ thắc mắc nào ở các mốc thời gian, hãy để lại bình luận để kênh hỗ trợ bạn ngay nhé!"
  ],
  "delayMinutes": 0
}'::jsonb;

-- 2. Tạo bảng lưu trữ các câu trả lời tự động đang chờ tới giờ hẹn (khi delayMinutes > 0)
CREATE TABLE IF NOT EXISTS public.pending_auto_replies (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  lesson_id UUID NOT NULL REFERENCES public.lessons(id) ON DELETE CASCADE,
  creator_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  commenter_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  comment_id UUID NOT NULL REFERENCES public.comments(id) ON DELETE CASCADE,
  reply_text TEXT NOT NULL,
  scheduled_at TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Bật RLS cho pending_auto_replies
ALTER TABLE public.pending_auto_replies ENABLE ROW LEVEL SECURITY;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'pending_auto_replies_admin') THEN
    CREATE POLICY "pending_auto_replies_admin" ON public.pending_auto_replies FOR ALL TO authenticated USING (true);
  END IF;
END $$;

-- 3. Hàm xử lý tự động đẩy các câu rep đã hết thời gian chờ vào bảng comments
CREATE OR REPLACE FUNCTION public.process_due_auto_replies()
RETURNS INT AS $$
DECLARE
  v_count INT := 0;
  r RECORD;
BEGIN
  FOR r IN 
    SELECT * FROM public.pending_auto_replies
    WHERE scheduled_at <= NOW()
  LOOP
    -- Kiểm tra xem Chủ Kênh đã từng rep thủ công trong lúc chờ chưa
    IF NOT EXISTS (
      SELECT 1 FROM public.comments
      WHERE parent_comment_id = r.comment_id AND user_id = r.creator_id
    ) THEN
      -- Chèn bình luận phản hồi của Chủ Kênh
      INSERT INTO public.comments (
        lesson_id,
        user_id,
        content,
        parent_comment_id
      ) VALUES (
        r.lesson_id,
        r.creator_id,
        r.reply_text,
        r.comment_id
      );

      -- Chèn thông báo cho Độc giả
      INSERT INTO public.notifications (
        user_id,
        type,
        title,
        body,
        data
      ) VALUES (
        r.commenter_id,
        'comment_reply',
        'Kênh đã trả lời bình luận của bạn',
        'Chủ kênh vừa phản hồi: "' || substring(r.reply_text from 1 for 80) || '..."',
        jsonb_build_object('lesson_id', r.lesson_id)
      );

      v_count := v_count + 1;
    END IF;

    -- Xóa câu rep đã xử lý khỏi hàng chờ
    DELETE FROM public.pending_auto_replies WHERE id = r.id;
  END LOOP;

  RETURN v_count;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 4. Hàm Trigger xử lý khi có bình luận mới
CREATE OR REPLACE FUNCTION public.handle_comment_auto_reply()
RETURNS TRIGGER AS $$
DECLARE
  v_creator_id UUID;
  v_lesson_config JSONB;
  v_is_enabled BOOLEAN;
  v_preset_replies JSONB;
  v_delay_minutes INT;
  v_reply_text TEXT;
  v_existing_reply_count INT;
  v_random_index INT;
  v_replies_count INT;
  v_scheduled_time TIMESTAMPTZ;
BEGIN
  -- NGUYÊN TẮC 1: CHỈ TRẢ LỜI BÌNH LUẬN GỐC (parent_comment_id IS NULL)
  IF NEW.parent_comment_id IS NOT NULL THEN
    RETURN NEW;
  END IF;

  -- NGUYÊN TẮC 2: LẤY CREATOR_ID VÀ CẤU HÌNH AUTO-REPLY TỪ CHÍNH BÀI AUDIO NÀY
  SELECT creator_id, auto_reply_config INTO v_creator_id, v_lesson_config
  FROM public.lessons
  WHERE id = NEW.lesson_id;

  IF v_creator_id IS NULL OR v_lesson_config IS NULL THEN
    RETURN NEW;
  END IF;

  -- NGUYÊN TẮC 3: KHÔNG TRẢ LỜI BÌNH LUẬN CỦA CHÍNH CHỦ KÊNH
  IF NEW.user_id = v_creator_id THEN
    RETURN NEW;
  END IF;

  -- NGUYÊN TẮC 4: KIỂM TRA BÀI AUDIO NÀY CÓ BẬT AUTO-REPLY KHÔNG
  v_is_enabled := COALESCE((v_lesson_config->>'isAutoReplyEnabled')::boolean, false);
  IF NOT v_is_enabled THEN
    RETURN NEW;
  END IF;

  -- NGUYÊN TẮC 5: MỖI BÌNH LUẬN GỐC CHỈ REP 1 LẦN DUY NHẤT
  SELECT COUNT(*) INTO v_existing_reply_count
  FROM public.comments
  WHERE parent_comment_id = NEW.id AND user_id = v_creator_id;

  IF v_existing_reply_count > 0 THEN
    RETURN NEW;
  END IF;

  -- NGUYÊN TẮC 6: LẤY NGUYÊN MẪU CÂU TRẢ LỜI SẴN CỦA CHÍNH BÀI AUDIO NÀY
  v_preset_replies := v_lesson_config->'presetReplies';

  IF v_preset_replies IS NOT NULL AND jsonb_array_length(v_preset_replies) > 0 THEN
    v_replies_count := jsonb_array_length(v_preset_replies);
    v_random_index := floor(random() * v_replies_count);
    v_reply_text := v_preset_replies->>v_random_index;
  ELSE
    v_reply_text := 'Cảm ơn bạn rất nhiều vì đã lắng nghe bài đọc! Chúc bạn học tập thật tốt và tràn đầy cảm hứng nhé! ❤️';
  END IF;

  IF v_reply_text IS NULL OR length(trim(v_reply_text)) = 0 THEN
    RETURN NEW;
  END IF;

  -- NGUYÊN TẮC 7: XỬ LÝ THEO THỜI GIAN TRỄ (DELAY MINUTES)
  v_delay_minutes := COALESCE((v_lesson_config->>'delayMinutes')::int, 0);

  IF v_delay_minutes <= 0 THEN
    -- Nếu 0 phút (Lập tức): Đăng phản hồi trực tiếp ngay trong 5ms
    INSERT INTO public.comments (
      lesson_id,
      user_id,
      content,
      parent_comment_id
    ) VALUES (
      NEW.lesson_id,
      v_creator_id,
      v_reply_text,
      NEW.id
    );

    INSERT INTO public.notifications (
      user_id,
      type,
      title,
      body,
      data
    ) VALUES (
      NEW.user_id,
      'comment_reply',
      'Kênh đã trả lời bình luận của bạn',
      'Chủ kênh vừa phản hồi: "' || substring(v_reply_text from 1 for 80) || '..."',
      jsonb_build_object('lesson_id', NEW.lesson_id)
    );
  ELSE
    -- Nếu delay > 0 phút (ví dụ 1m, 2m, 5m): Đưa vào hàng chờ pending_auto_replies hẹn giờ
    v_scheduled_time := NOW() + (v_delay_minutes || ' minutes')::interval;

    INSERT INTO public.pending_auto_replies (
      lesson_id,
      creator_id,
      commenter_id,
      comment_id,
      reply_text,
      scheduled_at
    ) VALUES (
      NEW.lesson_id,
      v_creator_id,
      NEW.user_id,
      NEW.id,
      v_reply_text,
      v_scheduled_time
    );
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 5. Gắn Trigger tự động cho bảng comments
DROP TRIGGER IF EXISTS trigger_comment_auto_reply ON public.comments;

CREATE TRIGGER trigger_comment_auto_reply
AFTER INSERT ON public.comments
FOR EACH ROW
EXECUTE FUNCTION public.handle_comment_auto_reply();

-- 6. Đăng ký pg_cron tự động quét hàng chờ mỗi phút 1 lần (nếu pg_cron sẵn có)
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM cron.schedule('process_due_auto_replies_job', '* * * * *', 'SELECT public.process_due_auto_replies();');
  END IF;
EXCEPTION WHEN OTHERS THEN
  NULL;
END $$;
