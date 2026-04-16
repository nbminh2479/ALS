-- ============================================================
-- ALS - INSERT 32 TOPICS (INTEGER ID auto-increment)
-- Chạy SAU migrate_topics_id.sql
-- ID tự tăng: 1-8 = parent, 9-32 = child
-- ============================================================

-- ===== 8 PARENT TOPICS (id = 1 → 8) =====
INSERT INTO public.topics (name, description) VALUES
  ('Kỹ năng sinh hoạt hàng ngày', 'Học các kỹ năng tự lập trong cuộc sống hàng ngày'),          -- id=1
  ('Di chuyển và định hướng', 'Kỹ năng di chuyển an toàn và độc lập ngoài xã hội'),              -- id=2
  ('Công nghệ hỗ trợ', 'Sử dụng thiết bị và phần mềm hỗ trợ người khiếm thị'),                 -- id=3
  ('Sức khỏe và chăm sóc bản thân', 'Chăm sóc sức khỏe thể chất và tinh thần'),                 -- id=4
  ('Giao tiếp xã hội', 'Phát triển kỹ năng giao tiếp và quan hệ xã hội'),                       -- id=5
  ('Thiên nhiên và môi trường', 'Khám phá thế giới tự nhiên qua các giác quan còn lại'),         -- id=6
  ('Nghệ thuật và giải trí', 'Tận hưởng và sáng tạo nghệ thuật qua âm thanh và xúc giác'),      -- id=7
  ('Nghề nghiệp và việc làm', 'Phát triển sự nghiệp và tìm kiếm cơ hội việc làm');              -- id=8

-- ===== 24 CHILD TOPICS (id = 9 → 32, mỗi parent 3 child) =====

-- Parent 1 (id=1): Kỹ năng sinh hoạt hàng ngày
INSERT INTO public.topics (name, description, parent_topic_id) VALUES
  ('Nấu ăn an toàn', 'Kỹ năng nấu ăn an toàn cho người khiếm thị', 1),                          -- id=9
  ('Giặt và phân loại quần áo', 'Phân biệt trang phục bằng xúc giác và hệ thống đánh dấu', 1),  -- id=10
  ('Dọn dẹp nhà cửa', 'Sắp xếp và vệ sinh không gian sống hiệu quả', 1);                       -- id=11

-- Parent 2 (id=2): Di chuyển và định hướng
INSERT INTO public.topics (name, description, parent_topic_id) VALUES
  ('Sử dụng gậy trắng', 'Kỹ thuật sử dụng gậy trắng an toàn và hiệu quả', 2),                  -- id=12
  ('Đi phương tiện công cộng', 'Sử dụng xe buýt, taxi và tàu hỏa một cách tự tin', 2),          -- id=13
  ('Nhận biết môi trường bằng âm thanh', 'Kỹ năng echolocation và định hướng qua âm thanh', 2);  -- id=14

-- Parent 3 (id=3): Công nghệ hỗ trợ
INSERT INTO public.topics (name, description, parent_topic_id) VALUES
  ('Sử dụng điện thoại thông minh', 'VoiceOver, TalkBack và ứng dụng hữu ích', 3),              -- id=15
  ('Trình đọc màn hình', 'NVDA, JAWS và điều hướng máy tính bằng bàn phím', 3),                  -- id=16
  ('Ứng dụng nhận diện vật thể', 'Be My Eyes, Seeing AI và các app nhận diện', 3);               -- id=17

-- Parent 4 (id=4): Sức khỏe và chăm sóc bản thân
INSERT INTO public.topics (name, description, parent_topic_id) VALUES
  ('Chăm sóc sức khỏe mắt', 'Hiểu về bệnh lý mắt và chăm sóc đúng cách', 4),                   -- id=18
  ('Tập thể dục cho người khiếm thị', 'Yoga, đi bộ, bơi lội an toàn và hiệu quả', 4),           -- id=19
  ('Dinh dưỡng và nhận biết thực phẩm', 'Nhận biết thực phẩm và xây dựng chế độ ăn', 4);        -- id=20

-- Parent 5 (id=5): Giao tiếp xã hội
INSERT INTO public.topics (name, description, parent_topic_id) VALUES
  ('Kỹ năng giao tiếp', 'Giao tiếp tự tin qua giọng nói và cảm xúc', 5),                        -- id=21
  ('Xây dựng mối quan hệ', 'Kết bạn, duy trì tình bạn và tình cảm gia đình', 5),               -- id=22
  ('Tham gia cộng đồng', 'Hội nhóm, tình nguyện và quyền lợi người khuyết tật', 5);             -- id=23

-- Parent 6 (id=6): Thiên nhiên và môi trường
INSERT INTO public.topics (name, description, parent_topic_id) VALUES
  ('Nhận biết thời tiết', 'Cảm nhận thời tiết qua các giác quan còn lại', 6),                    -- id=24
  ('Thế giới động vật qua âm thanh', 'Nhận biết động vật qua tiếng kêu và hành vi', 6),         -- id=25
  ('Cây cối qua xúc giác và mùi hương', 'Khám phá thực vật bằng chạm và ngửi', 6);             -- id=26

-- Parent 7 (id=7): Nghệ thuật và giải trí
INSERT INTO public.topics (name, description, parent_topic_id) VALUES
  ('Âm nhạc và nhạc cụ', 'Khám phá nhạc cụ và học chơi nhạc cho người khiếm thị', 7),           -- id=27
  ('Sách nói và podcast', 'Tìm kiếm và tận hưởng nội dung audio chất lượng', 7),                -- id=28
  ('Trải nghiệm nghệ thuật xúc giác', 'Điêu khắc, origami và sáng tạo bằng tay', 7);           -- id=29

-- Parent 8 (id=8): Nghề nghiệp và việc làm
INSERT INTO public.topics (name, description, parent_topic_id) VALUES
  ('Cơ hội việc làm cho người khiếm thị', 'Ngành nghề phù hợp và câu chuyện thành công', 8),    -- id=30
  ('Kỹ năng phỏng vấn', 'Chuẩn bị hồ sơ và trả lời phỏng vấn tự tin', 8),                      -- id=31
  ('Làm việc từ xa', 'Thiết lập workspace và công cụ làm việc online', 8);                       -- id=32

-- ============================================================
-- VERIFY: Kiểm tra kết quả
-- ============================================================
DO $$
DECLARE
  v_total INT;
  v_parents INT;
  v_children INT;
  v_min_id INT;
  v_max_id INT;
BEGIN
  SELECT count(*) INTO v_total FROM public.topics;
  SELECT count(*) INTO v_parents FROM public.topics WHERE parent_topic_id IS NULL;
  SELECT count(*) INTO v_children FROM public.topics WHERE parent_topic_id IS NOT NULL;
  SELECT min(id), max(id) INTO v_min_id, v_max_id FROM public.topics;

  RAISE NOTICE '========== TOPICS INSERT RESULT ==========';
  RAISE NOTICE 'Total topics:   %', v_total;
  RAISE NOTICE 'Parent topics:  % (id 1-8)', v_parents;
  RAISE NOTICE 'Child topics:   % (id 9-32)', v_children;
  RAISE NOTICE 'ID range:       % - %', v_min_id, v_max_id;
  RAISE NOTICE '==========================================';
END $$;

-- Reset sequence để id tiếp theo = 33
SELECT setval('topics_id_seq', 32, true);
