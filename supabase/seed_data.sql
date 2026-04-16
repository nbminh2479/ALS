-- ============================================================
-- ALS LEARNING SYSTEM — SEED DATA
-- Chạy TOÀN BỘ script này trong Supabase SQL Editor (1 lần)
-- Thời gian ước tính: 2-5 phút (800 users + ~20K interaction logs)
-- ============================================================

-- ======================== SETUP: TEMP TABLES ========================
DROP TABLE IF EXISTS _ulc, _q, _l, _t, _u;

CREATE TEMP TABLE _u (
  idx SERIAL PRIMARY KEY,
  id UUID NOT NULL,
  role TEXT NOT NULL
);

CREATE TEMP TABLE _t (
  idx SERIAL PRIMARY KEY,
  id UUID NOT NULL,
  name TEXT NOT NULL,
  parent_idx INT,
  is_parent BOOLEAN DEFAULT false
);

CREATE TEMP TABLE _l (
  idx SERIAL PRIMARY KEY,
  id UUID NOT NULL,
  topic_idx INT NOT NULL,
  creator_idx INT NOT NULL,
  dur INT NOT NULL
);

CREATE TEMP TABLE _q (
  idx SERIAL PRIMARY KEY,
  id UUID NOT NULL,
  lesson_idx INT NOT NULL,
  correct_idx INT NOT NULL
);

-- ============================================================
-- BLOCK 1: TẠO 800 USERS (auth.users → trigger → profiles + playlists)
-- ============================================================
DO $$
DECLARE
  v_id UUID;
  v_pw TEXT;
  v_i INT;
  v_role TEXT;
  v_name TEXT;
  v_email TEXT;
  v_special_names TEXT[] := ARRAY[
    'Quản trị viên ALS',
    'Nguyễn Văn An', 'Trần Thị Bình', 'Lê Văn Cường',
    'Phạm Thị Dung', 'Hoàng Văn Em',
    'Vũ Thị Phương', 'Đỗ Văn Quân'
  ];
  v_special_roles TEXT[] := ARRAY[
    'admin',
    'content_creator','content_creator','content_creator',
    'content_creator','content_creator',
    'content_reviewer','content_reviewer'
  ];
  v_special_emails TEXT[] := ARRAY[
    'admin@als.test',
    'gv.an@als.test','gv.binh@als.test','gv.cuong@als.test',
    'gv.dung@als.test','gv.em@als.test',
    'ndd.phuong@als.test','ndd.quan@als.test'
  ];
BEGIN
  -- Hash password 1 lần, dùng cho tất cả users
  v_pw := crypt('ALS_Test@2024', gen_salt('bf'));

  -- 8 special users: 1 admin, 5 creators, 2 reviewers
  FOR v_i IN 1..8 LOOP
    INSERT INTO auth.users (
      instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
      created_at, updated_at
    ) VALUES (
      '00000000-0000-0000-0000-000000000000'::uuid,
      gen_random_uuid(), 'authenticated', 'authenticated',
      v_special_emails[v_i], v_pw, now(),
      '{"provider":"email","providers":["email"]}'::jsonb,
      jsonb_build_object('full_name', v_special_names[v_i], 'role', v_special_roles[v_i]),
      now() - interval '120 days', now()
    ) RETURNING id INTO v_id;
    INSERT INTO _u (id, role) VALUES (v_id, v_special_roles[v_i]);
  END LOOP;

  -- 792 regular users (người khiếm thị)
  FOR v_i IN 1..792 LOOP
    INSERT INTO auth.users (
      instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
      created_at, updated_at
    ) VALUES (
      '00000000-0000-0000-0000-000000000000'::uuid,
      gen_random_uuid(), 'authenticated', 'authenticated',
      'user' || v_i || '@als.test', v_pw, now(),
      '{"provider":"email","providers":["email"]}'::jsonb,
      jsonb_build_object('full_name', 'Người dùng ' || v_i, 'role', 'user'),
      now() - (random() * interval '90 days'), now()
    ) RETURNING id INTO v_id;
    INSERT INTO _u (id, role) VALUES (v_id, 'user');
  END LOOP;

  RAISE NOTICE '✅ Inserted 800 users (profiles + playlists auto-created by triggers)';
END $$;

-- ============================================================
-- BLOCK 2: TẠO 32 TOPICS (8 parent + 24 child)
-- Chủ đề tiếng Việt cho người khiếm thị bẩm sinh
-- ============================================================
DO $$
DECLARE
  v_p1 UUID; v_p2 UUID; v_p3 UUID; v_p4 UUID;
  v_p5 UUID; v_p6 UUID; v_p7 UUID; v_p8 UUID;
  v_cid UUID;
BEGIN
  -- ===== 8 PARENT TOPICS =====
  INSERT INTO public.topics (name, description, icon_url)
  VALUES ('Kỹ năng sinh hoạt hàng ngày', 'Học các kỹ năng tự lập trong cuộc sống hàng ngày', '🏠')
  RETURNING id INTO v_p1;
  INSERT INTO _t (id, name, is_parent) VALUES (v_p1, 'Kỹ năng sinh hoạt hàng ngày', true);

  INSERT INTO public.topics (name, description, icon_url)
  VALUES ('Di chuyển và định hướng', 'Kỹ năng di chuyển an toàn và độc lập ngoài xã hội', '🚶')
  RETURNING id INTO v_p2;
  INSERT INTO _t (id, name, is_parent) VALUES (v_p2, 'Di chuyển và định hướng', true);

  INSERT INTO public.topics (name, description, icon_url)
  VALUES ('Công nghệ hỗ trợ', 'Sử dụng thiết bị và phần mềm hỗ trợ người khiếm thị', '📱')
  RETURNING id INTO v_p3;
  INSERT INTO _t (id, name, is_parent) VALUES (v_p3, 'Công nghệ hỗ trợ', true);

  INSERT INTO public.topics (name, description, icon_url)
  VALUES ('Sức khỏe và chăm sóc bản thân', 'Chăm sóc sức khỏe thể chất và tinh thần', '💪')
  RETURNING id INTO v_p4;
  INSERT INTO _t (id, name, is_parent) VALUES (v_p4, 'Sức khỏe và chăm sóc bản thân', true);

  INSERT INTO public.topics (name, description, icon_url)
  VALUES ('Giao tiếp xã hội', 'Phát triển kỹ năng giao tiếp và quan hệ xã hội', '🗣')
  RETURNING id INTO v_p5;
  INSERT INTO _t (id, name, is_parent) VALUES (v_p5, 'Giao tiếp xã hội', true);

  INSERT INTO public.topics (name, description, icon_url)
  VALUES ('Thiên nhiên và môi trường', 'Khám phá thế giới tự nhiên qua các giác quan còn lại', '🌿')
  RETURNING id INTO v_p6;
  INSERT INTO _t (id, name, is_parent) VALUES (v_p6, 'Thiên nhiên và môi trường', true);

  INSERT INTO public.topics (name, description, icon_url)
  VALUES ('Nghệ thuật và giải trí', 'Tận hưởng và sáng tạo nghệ thuật qua âm thanh và xúc giác', '🎵')
  RETURNING id INTO v_p7;
  INSERT INTO _t (id, name, is_parent) VALUES (v_p7, 'Nghệ thuật và giải trí', true);

  INSERT INTO public.topics (name, description, icon_url)
  VALUES ('Nghề nghiệp và việc làm', 'Phát triển sự nghiệp và tìm kiếm cơ hội việc làm', '💼')
  RETURNING id INTO v_p8;
  INSERT INTO _t (id, name, is_parent) VALUES (v_p8, 'Nghề nghiệp và việc làm', true);

  -- ===== 24 CHILD TOPICS (3 per parent) =====

  -- Parent 1: Kỹ năng sinh hoạt hàng ngày
  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Nấu ăn an toàn', 'Kỹ năng nấu ăn an toàn cho người khiếm thị', '🍳', v_p1)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Nấu ăn an toàn', 1);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Giặt và phân loại quần áo', 'Phân biệt trang phục bằng xúc giác và hệ thống đánh dấu', '👔', v_p1)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Giặt và phân loại quần áo', 1);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Dọn dẹp nhà cửa', 'Sắp xếp và vệ sinh không gian sống hiệu quả', '🧹', v_p1)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Dọn dẹp nhà cửa', 1);

  -- Parent 2: Di chuyển và định hướng
  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Sử dụng gậy trắng', 'Kỹ thuật sử dụng gậy trắng an toàn và hiệu quả', '🦯', v_p2)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Sử dụng gậy trắng', 2);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Đi phương tiện công cộng', 'Sử dụng xe buýt, taxi và tàu hỏa một cách tự tin', '🚌', v_p2)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Đi phương tiện công cộng', 2);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Nhận biết môi trường bằng âm thanh', 'Kỹ năng echolocation và định hướng qua âm thanh', '👂', v_p2)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Nhận biết môi trường bằng âm thanh', 2);

  -- Parent 3: Công nghệ hỗ trợ
  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Sử dụng điện thoại thông minh', 'VoiceOver, TalkBack và ứng dụng hữu ích', '📲', v_p3)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Sử dụng điện thoại thông minh', 3);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Trình đọc màn hình', 'NVDA, JAWS và điều hướng máy tính bằng bàn phím', '🖥', v_p3)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Trình đọc màn hình', 3);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Ứng dụng nhận diện vật thể', 'Be My Eyes, Seeing AI và các app nhận diện', '🔍', v_p3)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Ứng dụng nhận diện vật thể', 3);

  -- Parent 4: Sức khỏe và chăm sóc bản thân
  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Chăm sóc sức khỏe mắt', 'Hiểu về bệnh lý mắt và chăm sóc đúng cách', '👁', v_p4)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Chăm sóc sức khỏe mắt', 4);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Tập thể dục cho người khiếm thị', 'Yoga, đi bộ, bơi lội an toàn và hiệu quả', '🏃', v_p4)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Tập thể dục cho người khiếm thị', 4);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Dinh dưỡng và nhận biết thực phẩm', 'Nhận biết thực phẩm và xây dựng chế độ ăn', '🥗', v_p4)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Dinh dưỡng và nhận biết thực phẩm', 4);

  -- Parent 5: Giao tiếp xã hội
  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Kỹ năng giao tiếp', 'Giao tiếp tự tin qua giọng nói và cảm xúc', '💬', v_p5)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Kỹ năng giao tiếp', 5);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Xây dựng mối quan hệ', 'Kết bạn, duy trì tình bạn và tình cảm gia đình', '🤝', v_p5)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Xây dựng mối quan hệ', 5);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Tham gia cộng đồng', 'Hội nhóm, tình nguyện và quyền lợi người khuyết tật', '🏘', v_p5)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Tham gia cộng đồng', 5);

  -- Parent 6: Thiên nhiên và môi trường
  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Nhận biết thời tiết', 'Cảm nhận thời tiết qua các giác quan còn lại', '🌤', v_p6)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Nhận biết thời tiết', 6);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Thế giới động vật qua âm thanh', 'Nhận biết động vật qua tiếng kêu và hành vi', '🐦', v_p6)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Thế giới động vật qua âm thanh', 6);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Cây cối qua xúc giác và mùi hương', 'Khám phá thực vật bằng chạm và ngửi', '🌳', v_p6)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Cây cối qua xúc giác và mùi hương', 6);

  -- Parent 7: Nghệ thuật và giải trí
  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Âm nhạc và nhạc cụ', 'Khám phá nhạc cụ và học chơi nhạc cho người khiếm thị', '🎸', v_p7)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Âm nhạc và nhạc cụ', 7);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Sách nói và podcast', 'Tìm kiếm và tận hưởng nội dung audio chất lượng', '📚', v_p7)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Sách nói và podcast', 7);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Trải nghiệm nghệ thuật xúc giác', 'Điêu khắc, origami và sáng tạo bằng tay', '🎨', v_p7)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Trải nghiệm nghệ thuật xúc giác', 7);

  -- Parent 8: Nghề nghiệp và việc làm
  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Cơ hội việc làm cho người khiếm thị', 'Ngành nghề phù hợp và câu chuyện thành công', '🎯', v_p8)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Cơ hội việc làm cho người khiếm thị', 8);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Kỹ năng phỏng vấn', 'Chuẩn bị hồ sơ và trả lời phỏng vấn tự tin', '📝', v_p8)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Kỹ năng phỏng vấn', 8);

  INSERT INTO public.topics (name, description, icon_url, parent_topic_id)
  VALUES ('Làm việc từ xa', 'Thiết lập workspace và công cụ làm việc online', '🏠', v_p8)
  RETURNING id INTO v_cid;
  INSERT INTO _t (id, name, parent_idx) VALUES (v_cid, 'Làm việc từ xa', 8);

  RAISE NOTICE '✅ Inserted 32 topics (8 parents + 24 children)';
END $$;

-- ============================================================
-- BLOCK 3: TẠO 72 LESSONS (3 per child topic)
-- Format: topic_idx|creator_idx|title|description|duration_seconds
-- topic_idx 9-32 = child topics, creator_idx 2-6 = content_creators
-- ============================================================
DO $$
DECLARE
  v_data TEXT[] := ARRAY[
    -- T9: Nấu ăn an toàn (Creator 2)
    '9|2|Nhận biết gia vị bằng mùi hương và xúc giác|Hướng dẫn phân biệt muối đường bột ngọt nghệ ớt qua mùi và kết cấu|300',
    '9|2|An toàn khi sử dụng bếp gas và bếp điện|Quy tắc an toàn nấu ăn: kiểm tra gas ngọn lửa và xử lý dầu mỡ nóng|420',
    '9|2|Đo lường nguyên liệu không cần nhìn|Dùng ngón tay muỗng đo và cốc chia vạch nổi để đo chính xác|360',
    -- T10: Giặt và phân loại quần áo (Creator 2)
    '10|2|Phân biệt chất liệu vải bằng xúc giác|Nhận biết cotton lụa len polyester qua độ mịn dày và nhiệt độ chạm|280',
    '10|2|Sử dụng máy giặt qua nút bấm và âm thanh|Đánh dấu nút bấm bằng sticker nổi và nhận biết giai đoạn giặt|350',
    '10|2|Phơi và gấp quần áo hiệu quả|Kỹ thuật gấp đối xứng và hệ thống treo phân loại màu sắc|300',
    -- T11: Dọn dẹp nhà cửa (Creator 2)
    '11|2|Sắp xếp đồ đạc theo hệ thống cố định|Nguyên tắc mỗi thứ một chỗ và ghi nhớ vị trí bằng xúc giác|320',
    '11|2|Làm sạch nhà bếp và nhà tắm an toàn|Sử dụng hóa chất tẩy rửa an toàn và tránh trơn trượt|400',
    '11|2|Quản lý rác thải và phân loại tái chế|Phân biệt rác hữu cơ vô cơ và tái chế qua hình dạng vật liệu|280',
    -- T12: Sử dụng gậy trắng (Creator 2)
    '12|2|Kỹ thuật cầm và quét gậy cơ bản|Tư thế cầm gậy đúng cách và kỹ thuật quét hai nhịp|450',
    '12|2|Phát hiện chướng ngại vật và bậc thang|Nhận biết vật cản ở mặt đất và sự thay đổi độ cao|380',
    '12|2|Di chuyển an toàn trong không gian quen thuộc|Tạo bản đồ tinh thần và sử dụng các mốc xúc giác|420',
    -- T13: Đi phương tiện công cộng (Creator 2)
    '13|2|Nhận biết xe buýt qua số tuyến và âm thanh|Sử dụng app thông báo tuyến và hỏi tài xế để xác nhận|360',
    '13|2|Sử dụng dịch vụ taxi và xe công nghệ|Đặt xe qua ứng dụng có VoiceOver và xác nhận thông tin lái xe|300',
    '13|2|An toàn tại bến xe và ga tàu|Nhận biết cổng ra vào đường dẫn xúc giác và lối đi ưu tiên|340',
    -- T14: Nhận biết môi trường bằng âm thanh (Creator 2)
    '14|2|Xác định hướng qua âm thanh phản xạ|Kỹ thuật echolocation cơ bản và nhận biết tường cột|480',
    '14|2|Nhận biết tín hiệu giao thông bằng tai|Phân biệt tiếng còi xe máy ô tô và đèn tín hiệu âm thanh|380',
    '14|2|Đoán nhận không gian qua tiếng vọng|Xác định phòng rộng hẹp và hành lang qua phản xạ âm|420',
    -- T15: Sử dụng điện thoại thông minh (Creator 3)
    '15|3|Cài đặt và làm quen VoiceOver và TalkBack|Bật tắt cấu hình tốc độ đọc và cử chỉ điều hướng cơ bản|540',
    '15|3|Nhắn tin và gọi điện bằng giọng nói|Sử dụng Siri Google Assistant để soạn tin nhắn và danh bạ|360',
    '15|3|Thanh toán di động và ví điện tử an toàn|Thiết lập MoMo ZaloPay và thanh toán NFC an toàn|420',
    -- T16: Trình đọc màn hình (Creator 3)
    '16|3|Giới thiệu NVDA và JAWS trên máy tính|Cài đặt cấu hình và phím tắt cơ bản cho trình đọc|480',
    '16|3|Điều hướng website bằng trình đọc màn hình|Heading navigation form filling và đọc bảng biểu|540',
    '16|3|Soạn thảo văn bản và phím tắt quan trọng|Word Google Docs và các phím tắt tăng năng suất|420',
    -- T17: Ứng dụng nhận diện vật thể (Creator 3)
    '17|3|Sử dụng Be My Eyes và Seeing AI|Kết nối tình nguyện viên và nhận diện vật thể real-time|360',
    '17|3|Nhận diện tiền tệ Việt Nam và sản phẩm|Phân biệt các mệnh giá tiền và đọc nhãn sản phẩm|300',
    '17|3|Ứng dụng OCR đọc văn bản in ấn|Chụp ảnh tài liệu và chuyển đổi thành giọng đọc|380',
    -- T18: Chăm sóc sức khỏe mắt (Creator 3)
    '18|3|Hiểu về các bệnh lý mắt phổ biến|Đục thủy tinh thể glaucoma thoái hóa võng mạc và nguyên nhân|420',
    '18|3|Khi nào cần đi khám bác sĩ mắt|Dấu hiệu cảnh báo và lịch khám định kỳ quan trọng|300',
    '18|3|Chế độ dinh dưỡng bảo vệ mắt|Thực phẩm giàu vitamin A lutein và omega-3 cho mắt|360',
    -- T19: Tập thể dục cho người khiếm thị (Creator 3)
    '19|3|Bài tập yoga cơ bản tại nhà|Các tư thế yoga an toàn với hướng dẫn bằng lời chi tiết|600',
    '19|3|Đi bộ và chạy bộ an toàn ngoài trời|Chọn đường chạy an toàn và sử dụng buddy runner|420',
    '19|3|Bơi lội: kỹ năng và an toàn dưới nước|Kỹ thuật bơi cơ bản và quy tắc an toàn tại bể bơi|480',
    -- T20: Dinh dưỡng và nhận biết thực phẩm (Creator 3)
    '20|3|Nhận biết thực phẩm tươi qua mùi và xúc giác|Kiểm tra rau quả thịt cá tươi bằng tay và mũi|380',
    '20|3|Kiểm tra hạn sử dụng bằng ứng dụng|Dùng camera AI đọc ngày sản xuất và hạn dùng trên bao bì|300',
    '20|3|Xây dựng thực đơn dinh dưỡng cân bằng|Nguyên tắc đĩa thức ăn cân bằng và bữa ăn hàng ngày|420',
    -- T21: Kỹ năng giao tiếp (Creator 4)
    '21|4|Hiểu cảm xúc qua giọng nói và ngữ điệu|Nhận biết vui buồn giận lo qua tone giọng và nhịp nói|360',
    '21|4|Lắng nghe tích cực và phản hồi hiệu quả|Kỹ thuật paraphrase hỏi lại và thể hiện sự đồng cảm|340',
    '21|4|Tự tin trong cuộc trò chuyện nhóm|Khi nào nên nói xen vào và cách giữ nhịp đối thoại|380',
    -- T22: Xây dựng mối quan hệ (Creator 4)
    '22|4|Kết bạn và duy trì tình bạn lâu dài|Cách tiếp cận mở đầu cuộc trò chuyện và duy trì liên lạc|320',
    '22|4|Mối quan hệ gia đình và giao tiếp yêu thương|Chia sẻ cảm xúc với gia đình và giải quyết xung đột|360',
    '22|4|Hẹn hò và tình cảm: hiểu và được hiểu|Kỹ năng giao tiếp trong mối quan hệ lãng mạn|400',
    -- T23: Tham gia cộng đồng (Creator 4)
    '23|4|Câu lạc bộ và hội nhóm dành cho người khiếm thị|Danh sách tổ chức hỗ trợ và cách tham gia hoạt động|300',
    '23|4|Hoạt động tình nguyện và đóng góp xã hội|Các hình thức tình nguyện phù hợp với người khiếm thị|340',
    '23|4|Quyền lợi pháp lý của người khuyết tật Việt Nam|Luật người khuyết tật chính sách hỗ trợ và thủ tục|480',
    -- T24: Nhận biết thời tiết (Creator 4)
    '24|4|Cảm nhận thời tiết qua nhiệt độ gió và độ ẩm|Nhận biết nắng mưa lạnh nóng qua da và không khí|300',
    '24|4|Sử dụng ứng dụng dự báo thời tiết bằng giọng nói|Cài đặt widget thời tiết có VoiceOver và thông báo|280',
    '24|4|Ăn mặc phù hợp theo mùa và thời tiết|Hệ thống phân loại tủ quần áo theo mùa và nhiệt độ|320',
    -- T25: Thế giới động vật qua âm thanh (Creator 4)
    '25|4|Nhận biết tiếng chim phổ biến ở Việt Nam|Chim sẻ chào mào cu gáy và các loài chim đô thị|540',
    '25|4|Âm thanh côn trùng theo mùa và ý nghĩa|Tiếng dế ve sầu ong và nhận biết môi trường tự nhiên|420',
    '25|4|Tương tác an toàn với thú cưng trong nhà|Chăm sóc chó mèo và nhận biết hành vi qua âm thanh|360',
    -- T26: Cây cối qua xúc giác và mùi hương (Creator 4)
    '26|4|Nhận biết cây cối qua vỏ lá và hình dáng|Phân biệt cây bóng mát cây ăn quả qua thân và lá|400',
    '26|4|Các loài hoa Việt Nam và mùi hương đặc trưng|Hoa nhài hoa hồng hoa sen và ý nghĩa văn hóa|360',
    '26|4|Trồng cây và làm vườn cảm quan tại nhà|Kỹ thuật trồng rau thơm và cây cảnh trong chậu|480',
    -- T27: Âm nhạc và nhạc cụ (Creator 5)
    '27|5|Khám phá nhạc cụ truyền thống Việt Nam|Đàn bầu đàn tranh sáo trúc và âm sắc đặc trưng|540',
    '27|5|Học đàn guitar cơ bản cho người khiếm thị|Cách cầm đàn bấm hợp âm và gảy đúng dây bằng xúc giác|600',
    '27|5|Cảm thụ âm nhạc và phân tích giai điệu|Nhận biết nhịp điệu hòa âm và cảm xúc trong âm nhạc|480',
    -- T28: Sách nói và podcast (Creator 5)
    '28|5|Tìm và sử dụng thư viện sách nói Việt Nam|Thư viện sách nói miễn phí và ứng dụng đọc sách|360',
    '28|5|Podcast hay dành cho người khiếm thị|Kênh podcast về kỹ năng sống giáo dục và giải trí|300',
    '28|5|Tạo nội dung âm thanh podcast của riêng bạn|Thiết bị thu âm phần mềm biên tập và đăng podcast|540',
    -- T29: Trải nghiệm nghệ thuật xúc giác (Creator 5)
    '29|5|Điêu khắc và tạo hình bằng đất sét|Kỹ thuật nặn cơ bản và mô hình 3D bằng tay|420',
    '29|5|Thưởng thức nghệ thuật tại bảo tàng xúc giác|Bảo tàng và triển lãm cho phép chạm tay vào tác phẩm|360',
    '29|5|Nghệ thuật origami qua hướng dẫn âm thanh|Gấp giấy cơ bản từ hạc giấy đến hộp quà bằng hướng dẫn giọng nói|480',
    -- T30: Cơ hội việc làm cho người khiếm thị (Creator 6)
    '30|6|Ngành nghề phù hợp với người khiếm thị ngày nay|IT trị liệu âm nhạc massage và nghề truyền thống|420',
    '30|6|Câu chuyện thành công truyền cảm hứng|Người khiếm thị thành công trong lập trình kinh doanh và giáo dục|540',
    '30|6|Khởi nghiệp và kinh doanh nhỏ tại nhà|Ý tưởng kinh doanh online và thủ tục đăng ký|480',
    -- T31: Kỹ năng phỏng vấn (Creator 6)
    '31|6|Chuẩn bị hồ sơ xin việc chuyên nghiệp|Viết CV bằng trình đọc màn hình và thư xin việc|360',
    '31|6|Trả lời câu hỏi phỏng vấn một cách tự tin|Câu hỏi thường gặp và cách trình bày điểm mạnh của bản thân|420',
    '31|6|Đàm phán lương và quyền lợi lao động|Hiểu quyền lợi theo luật và kỹ năng thương lượng|380',
    -- T32: Làm việc từ xa (Creator 6)
    '32|6|Thiết lập không gian làm việc tại nhà hiệu quả|Bàn ghế ánh sáng và sắp xếp thiết bị ergonomic|340',
    '32|6|Sử dụng công cụ họp trực tuyến với screen reader|Zoom Google Meet Teams và phím tắt accessibility|380',
    '32|6|Quản lý thời gian và năng suất khi remote|Pomodoro timer app và kỹ thuật tập trung bằng âm thanh|360'
  ];
  v_parts TEXT[];
  v_id UUID;
  v_i INT;
  v_rev1 UUID;
  v_rev2 UUID;
BEGIN
  v_rev1 := (SELECT id FROM _u WHERE idx = 7);
  v_rev2 := (SELECT id FROM _u WHERE idx = 8);

  FOR v_i IN 1..array_length(v_data, 1) LOOP
    v_parts := string_to_array(v_data[v_i], '|');

    INSERT INTO public.lessons (
      title, description, audio_url, duration_seconds,
      topic_id, creator_id, is_approved, approved_by, approved_at
    ) VALUES (
      v_parts[3], v_parts[4],
      'audio-lessons/seed/' || gen_random_uuid() || '.mp3',
      v_parts[5]::int,
      (SELECT id FROM _t WHERE idx = v_parts[1]::int),
      (SELECT id FROM _u WHERE idx = v_parts[2]::int),
      true,
      CASE WHEN v_i <= 36 THEN v_rev1 ELSE v_rev2 END,
      now() - ((30 + random() * 60) * interval '1 day')
    ) RETURNING id INTO v_id;

    INSERT INTO _l (id, topic_idx, creator_idx, dur)
    VALUES (v_id, v_parts[1]::int, v_parts[2]::int, v_parts[5]::int);
  END LOOP;

  RAISE NOTICE '✅ Inserted 72 lessons';
END $$;

-- ============================================================
-- BLOCK 4: TẠO 72 QUIZ QUESTIONS (1 per lesson, auto-generated)
-- ============================================================
DO $$
DECLARE
  v_i INT;
  v_id UUID;
  v_lesson_id UUID;
  v_lesson_title TEXT;
  v_correct INT;
  v_wrong_options TEXT[] := ARRAY[
    'Hỏi người xung quanh để nhờ giúp',
    'Không cần học vì quá khó',
    'Chỉ áp dụng khi có người hướng dẫn',
    'Tất cả các phương pháp đều giống nhau',
    'Đợi đến khi có công nghệ tốt hơn',
    'Bỏ qua và chuyển sang chủ đề khác',
    'Không có cách nào phù hợp',
    'Chỉ người sáng mắt mới làm được'
  ];
BEGIN
  FOR v_i IN 1..72 LOOP
    v_lesson_id := (SELECT id FROM _l WHERE idx = v_i);
    v_lesson_title := (SELECT title FROM public.lessons WHERE id = v_lesson_id);
    v_correct := 0; -- Đáp án đúng luôn ở vị trí 0

    INSERT INTO public.quiz_questions (
      lesson_id, question_text, options, correct_option_index, order_index
    ) VALUES (
      v_lesson_id,
      'Theo bài học "' || v_lesson_title || '", kiến thức quan trọng nhất là gì?',
      jsonb_build_array(
        'Áp dụng đúng kỹ thuật được hướng dẫn trong bài',
        v_wrong_options[1 + ((v_i - 1) % 8)],
        v_wrong_options[1 + ((v_i + 2) % 8)],
        v_wrong_options[1 + ((v_i + 5) % 8)]
      ),
      v_correct,
      0
    ) RETURNING id INTO v_id;

    INSERT INTO _q (id, lesson_idx, correct_idx) VALUES (v_id, v_i, v_correct);
  END LOOP;

  RAISE NOTICE '✅ Inserted 72 quiz questions';
END $$;

-- ============================================================
-- BLOCK 5: TẠO USER-LESSON COMBOS (temp table _ulc)
-- Mỗi user có 2 topic groups ưa thích + archetype hành vi
-- ============================================================
CREATE TEMP TABLE _ulc AS
WITH user_prefs AS (
  SELECT
    id, idx,
    ((idx - 9) % 10) AS archetype,
    (1 + ((idx * 7 + 3) % 8)) AS pg1,
    CASE
      WHEN idx % 5 < 3 THEN
        CASE (1 + ((idx * 7 + 3) % 8))
          WHEN 1 THEN 4 WHEN 2 THEN 3 WHEN 3 THEN 2 WHEN 4 THEN 1
          WHEN 5 THEN 8 WHEN 6 THEN 7 WHEN 7 THEN 6 WHEN 8 THEN 5
        END
      ELSE (1 + ((idx * 13 + 5) % 8))
    END AS pg2
  FROM _u WHERE role = 'user'
)
SELECT
  up.id AS user_id,
  up.idx AS user_idx,
  up.archetype,
  l.id AS lesson_id,
  l.topic_idx,
  l.dur AS duration,
  t.id AS topic_id,
  t.parent_idx,
  (t.parent_idx = up.pg1 OR t.parent_idx = up.pg2) AS is_preferred
FROM user_prefs up
CROSS JOIN _l l
JOIN _t t ON t.idx = l.topic_idx
WHERE random() < CASE
  WHEN (t.parent_idx = up.pg1 OR t.parent_idx = up.pg2) THEN
    CASE up.archetype
      WHEN 0 THEN 0.70 WHEN 1 THEN 0.40 WHEN 2 THEN 0.55
      WHEN 3 THEN 0.50 WHEN 4 THEN 0.60 WHEN 5 THEN 0.75
      WHEN 6 THEN 0.45 WHEN 7 THEN 0.50 WHEN 8 THEN 0.50
      WHEN 9 THEN 0.25 ELSE 0.50
    END
  ELSE
    CASE up.archetype
      WHEN 0 THEN 0.18 WHEN 1 THEN 0.05 WHEN 2 THEN 0.12
      WHEN 3 THEN 0.07 WHEN 4 THEN 0.20 WHEN 5 THEN 0.04
      WHEN 6 THEN 0.06 WHEN 7 THEN 0.08 WHEN 8 THEN 0.08
      WHEN 9 THEN 0.02 ELSE 0.08
    END
END;

-- ============================================================
-- BLOCK 6: CÁC BẢNG PHỤ TRỢ
-- ============================================================

-- 6a. QUIZ_ATTEMPTS (từ users đã nghe bài)
INSERT INTO public.quiz_attempts (user_id, question_id, lesson_id, selected_option_index, is_correct, created_at)
SELECT
  c.user_id,
  q.id,
  c.lesson_id,
  CASE WHEN random() < (CASE c.archetype
    WHEN 0 THEN 0.75 WHEN 2 THEN 0.80 WHEN 5 THEN 0.85
    WHEN 9 THEN 0.30 ELSE 0.55 END)
  THEN _q.correct_idx
  ELSE ((_q.correct_idx + 1 + floor(random() * 3)::int) % 4)
  END,
  random() < (CASE c.archetype
    WHEN 0 THEN 0.75 WHEN 2 THEN 0.80 WHEN 5 THEN 0.85
    WHEN 9 THEN 0.30 ELSE 0.55 END),
  now() - (random() * interval '80 days')
FROM _ulc c
JOIN _l ON _l.id = c.lesson_id
JOIN _q ON _q.lesson_idx = _l.idx
JOIN public.quiz_questions q ON q.id = _q.id
WHERE random() < CASE c.archetype
  WHEN 2 THEN 0.65 WHEN 0 THEN 0.35 WHEN 5 THEN 0.45
  WHEN 9 THEN 0.05 ELSE 0.20 END;

-- 6b. LISTENING_HISTORY
INSERT INTO public.listening_history (user_id, lesson_id, listened_duration_seconds, completed, last_position_seconds, listened_at)
SELECT
  c.user_id, c.lesson_id,
  CASE WHEN c.is_preferred THEN (c.duration * (0.5 + random() * 0.5))::int
  ELSE (c.duration * (0.1 + random() * 0.5))::int END,
  c.is_preferred AND random() < 0.5,
  (c.duration * random())::int,
  now() - (random() * interval '85 days')
FROM _ulc c;

-- 6c. COMMENTS (5% of interactions)
INSERT INTO public.comments (lesson_id, user_id, content, created_at)
SELECT
  c.lesson_id, c.user_id,
  (ARRAY[
    'Bài học rất hay và dễ hiểu, cảm ơn giảng viên!',
    'Mình đã áp dụng được vào thực tế rồi.',
    'Nội dung chi tiết, rất hữu ích cho người mới.',
    'Có thể cho thêm ví dụ thực tế được không ạ?',
    'Giọng đọc rõ ràng, tốc độ vừa phải.',
    'Mong có thêm bài nâng cao về chủ đề này!',
    'Bài học giúp mình tự tin hơn nhiều.',
    'Cảm ơn, kiến thức rất thực tiễn.'
  ])[1 + floor(random() * 8)::int],
  now() - (random() * interval '70 days')
FROM _ulc c
WHERE random() < 0.05;

-- 6d. RATINGS (30% rate, UNIQUE per user-lesson)
INSERT INTO public.ratings (lesson_id, user_id, score, created_at)
SELECT DISTINCT ON (c.lesson_id, c.user_id)
  c.lesson_id, c.user_id,
  CASE
    WHEN c.is_preferred THEN 3 + floor(random() * 3)::int  -- 3-5
    ELSE 1 + floor(random() * 4)::int                       -- 1-4
  END,
  now() - (random() * interval '70 days')
FROM _ulc c
WHERE random() < 0.30
ON CONFLICT (lesson_id, user_id) DO NOTHING;

-- 6e. FOLLOWS (users follow creators)
INSERT INTO public.follows (follower_id, following_id)
SELECT DISTINCT u.id, c.id
FROM _u u
CROSS JOIN _u c
WHERE u.role = 'user' AND c.role = 'content_creator'
  AND random() < 0.25
  AND u.id != c.id
ON CONFLICT DO NOTHING;

-- 6f. NOTIFICATIONS (welcome + some system)
INSERT INTO public.notifications (user_id, type, title, body, created_at)
SELECT id, 'system', 'Chào mừng đến với ALS Learning!',
  'Khám phá các bài học audio được thiết kế dành riêng cho bạn.',
  now() - interval '80 days'
FROM _u WHERE role = 'user';

-- 6g. REPORTS (very few)
INSERT INTO public.reports (reporter_id, lesson_id, reason, created_at)
SELECT
  u.id,
  (SELECT id FROM _l ORDER BY random() LIMIT 1),
  (ARRAY['Chất lượng âm thanh kém','Nội dung chưa chính xác','Nội dung trùng lặp','Giọng đọc khó nghe'])[1 + floor(random() * 4)::int],
  now() - (random() * interval '30 days')
FROM _u u
WHERE u.role = 'user' AND random() < 0.008
LIMIT 15;

-- 6h. PLAYLIST_ITEMS (add lessons to "Yêu thích" playlists)
INSERT INTO public.playlist_items (playlist_id, lesson_id, order_index, added_at)
SELECT DISTINCT ON (p.id, c.lesson_id)
  p.id,
  c.lesson_id,
  ROW_NUMBER() OVER (PARTITION BY p.id ORDER BY random()),
  now() - (random() * interval '60 days')
FROM _ulc c
JOIN public.playlists p ON p.owner_id = c.user_id AND p.is_default_favorite = true
WHERE c.is_preferred AND random() < 0.20
ON CONFLICT (playlist_id, lesson_id) DO NOTHING;

-- Block 6 complete: quiz_attempts, listening_history, comments, ratings, follows, notifications, reports, playlist_items

-- ============================================================
-- BLOCK 7: USER_INTERACTION_LOGS (~18,000-22,000 entries)
-- ⭐ DỮ LIỆU CHÍNH CHO ML TRAINING
-- ============================================================

-- 7a. LISTEN events (tất cả combos)
INSERT INTO public.user_interaction_logs (user_id, lesson_id, interaction_type, interaction_data, created_at)
SELECT
  c.user_id, c.lesson_id, 'listen',
  jsonb_build_object(
    'listened_duration_seconds',
      CASE
        WHEN c.is_preferred THEN
          CASE c.archetype
            WHEN 0 THEN (c.duration * (0.70 + random() * 0.30))::int
            WHEN 5 THEN (c.duration * (0.85 + random() * 0.15))::int
            WHEN 4 THEN (c.duration * (0.30 + random() * 0.50))::int
            ELSE (c.duration * (0.50 + random() * 0.45))::int
          END
        ELSE
          CASE c.archetype
            WHEN 0 THEN (c.duration * (0.30 + random() * 0.40))::int
            WHEN 9 THEN (c.duration * (0.05 + random() * 0.20))::int
            WHEN 4 THEN (c.duration * (0.10 + random() * 0.30))::int
            ELSE (c.duration * (0.15 + random() * 0.40))::int
          END
      END,
    'total_duration_seconds', c.duration,
    'completion_ratio', round(
      CASE
        WHEN c.is_preferred THEN
          CASE c.archetype
            WHEN 0 THEN 0.70 + random() * 0.30
            WHEN 5 THEN 0.85 + random() * 0.15
            WHEN 4 THEN 0.30 + random() * 0.50
            WHEN 1 THEN 0.40 + random() * 0.40
            ELSE 0.50 + random() * 0.45
          END
        ELSE
          CASE c.archetype
            WHEN 0 THEN 0.30 + random() * 0.40
            WHEN 9 THEN 0.05 + random() * 0.20
            WHEN 4 THEN 0.10 + random() * 0.30
            ELSE 0.15 + random() * 0.40
          END
      END::numeric, 2),
    'pause_count',
      CASE c.archetype
        WHEN 0 THEN floor(random() * 3)::int
        WHEN 1 THEN (2 + floor(random() * 5))::int
        WHEN 4 THEN floor(random() * 2)::int
        WHEN 5 THEN floor(random() * 2)::int
        WHEN 9 THEN (3 + floor(random() * 6))::int
        ELSE floor(random() * 5)::int
      END,
    'replay_count',
      CASE c.archetype
        WHEN 5 THEN CASE WHEN c.is_preferred THEN floor(random() * 5)::int ELSE 0 END
        WHEN 0 THEN floor(random() * 3)::int
        ELSE floor(random() * 2)::int
      END,
    'session_time_of_day',
      CASE c.archetype
        WHEN 7 THEN (ARRAY['evening','night'])[1 + floor(random() * 2)::int]
        WHEN 8 THEN (ARRAY['morning','morning','morning','afternoon'])[1 + floor(random() * 4)::int]
        WHEN 6 THEN (ARRAY['morning','afternoon','afternoon','evening'])[1 + floor(random() * 4)::int]
        ELSE (ARRAY['morning','afternoon','evening','night'])[1 + floor(random() * 4)::int]
      END,
    'day_of_week',
      CASE c.archetype
        WHEN 6 THEN (ARRAY['saturday','sunday','saturday','sunday','friday'])[1 + floor(random() * 5)::int]
        ELSE (ARRAY['monday','tuesday','wednesday','thursday','friday','saturday','sunday'])[1 + floor(random() * 7)::int]
      END,
    'topic_id', c.topic_id::text,
    'time_since_last_session_hours', round((1.0 + random() * 71.0)::numeric, 1)
  ),
  now() - ((1 + random() * 89) * interval '1 day')
FROM _ulc c;

-- 7b. REPLAY events (power learners + focused + quiz fans)
INSERT INTO public.user_interaction_logs (user_id, lesson_id, interaction_type, interaction_data, created_at)
SELECT
  c.user_id, c.lesson_id, 'replay',
  jsonb_build_object(
    'replay_count_for_lesson', 1 + floor(random() * 4)::int,
    'days_since_first_listen', 1 + floor(random() * 25)::int
  ),
  now() - ((1 + random() * 60) * interval '1 day')
FROM _ulc c
WHERE c.is_preferred
  AND random() < CASE c.archetype
    WHEN 0 THEN 0.40 WHEN 5 THEN 0.55 WHEN 2 THEN 0.30
    WHEN 9 THEN 0.02 ELSE 0.15 END;

-- 7c. QUIZ_ATTEMPT events
INSERT INTO public.user_interaction_logs (user_id, lesson_id, interaction_type, interaction_data, created_at)
SELECT
  c.user_id, c.lesson_id, 'quiz_attempt',
  jsonb_build_object(
    'total_questions', 1,
    'correct_answers', CASE WHEN random() <
      CASE c.archetype
        WHEN 2 THEN 0.80 WHEN 5 THEN 0.85 WHEN 0 THEN 0.70
        WHEN 9 THEN 0.25 ELSE 0.50 END
      THEN 1 ELSE 0 END,
    'accuracy_rate', round(
      CASE c.archetype
        WHEN 2 THEN 0.60 + random() * 0.40
        WHEN 5 THEN 0.70 + random() * 0.30
        WHEN 0 THEN 0.50 + random() * 0.50
        WHEN 9 THEN random() * 0.40
        WHEN 4 THEN 0.20 + random() * 0.40
        ELSE 0.30 + random() * 0.50
      END::numeric, 2),
    'time_spent_seconds', 15 + floor(random() * 90)::int,
    'avg_time_per_question', 15 + floor(random() * 90)::int
  ),
  now() - ((1 + random() * 70) * interval '1 day')
FROM _ulc c
WHERE random() < CASE c.archetype
  WHEN 2 THEN 0.60 WHEN 0 THEN 0.30 WHEN 5 THEN 0.40
  WHEN 9 THEN 0.04 WHEN 1 THEN 0.10 ELSE 0.18 END;

-- 7d. ADD_PLAYLIST events
INSERT INTO public.user_interaction_logs (user_id, lesson_id, interaction_type, interaction_data, created_at)
SELECT
  c.user_id, c.lesson_id, 'add_playlist',
  jsonb_build_object(
    'playlist_type', CASE WHEN random() < 0.7 THEN 'favorite' ELSE 'custom' END,
    'total_playlists_count', 1 + floor(random() * 8)::int
  ),
  now() - ((1 + random() * 60) * interval '1 day')
FROM _ulc c
WHERE c.is_preferred
  AND random() < CASE c.archetype
    WHEN 3 THEN 0.50 WHEN 0 THEN 0.25 WHEN 5 THEN 0.30
    WHEN 9 THEN 0.03 ELSE 0.12 END;

-- 7e. COMPLETE events (high completion users)
INSERT INTO public.user_interaction_logs (user_id, lesson_id, interaction_type, interaction_data, created_at)
SELECT
  c.user_id, c.lesson_id, 'complete',
  jsonb_build_object(
    'is_first_completion', random() < 0.7,
    'total_lessons_completed', 1 + floor(random() * 40)::int,
    'lessons_completed_in_topic', 1 + floor(random() * 3)::int
  ),
  now() - ((1 + random() * 55) * interval '1 day')
FROM _ulc c
WHERE c.is_preferred
  AND random() < CASE c.archetype
    WHEN 0 THEN 0.55 WHEN 5 THEN 0.65 WHEN 2 THEN 0.35
    WHEN 9 THEN 0.03 WHEN 4 THEN 0.10 ELSE 0.25 END;

-- 7f. SEARCH_CLICK events
INSERT INTO public.user_interaction_logs (user_id, lesson_id, interaction_type, interaction_data, created_at)
SELECT
  c.user_id, c.lesson_id, 'search_click',
  '{}'::jsonb,
  now() - ((1 + random() * 80) * interval '1 day')
FROM _ulc c
WHERE random() < 0.04;

-- 7g. RECOMMENDATION_CLICK events (from AI suggestions)
INSERT INTO public.user_interaction_logs (user_id, lesson_id, interaction_type, interaction_data, created_at)
SELECT
  c.user_id, c.lesson_id, 'recommendation_click',
  '{}'::jsonb,
  now() - ((1 + random() * 80) * interval '1 day')
FROM _ulc c
WHERE random() < 0.04;

-- ============================================================
-- VERIFICATION & CLEANUP
-- ============================================================
DO $$
DECLARE
  v_users INT; v_topics INT; v_lessons INT; v_quizzes INT;
  v_logs INT; v_history INT; v_comments INT; v_ratings INT;
BEGIN
  SELECT count(*) INTO v_users FROM public.profiles;
  SELECT count(*) INTO v_topics FROM public.topics;
  SELECT count(*) INTO v_lessons FROM public.lessons;
  SELECT count(*) INTO v_quizzes FROM public.quiz_questions;
  SELECT count(*) INTO v_logs FROM public.user_interaction_logs;
  SELECT count(*) INTO v_history FROM public.listening_history;
  SELECT count(*) INTO v_comments FROM public.comments;
  SELECT count(*) INTO v_ratings FROM public.ratings;

  RAISE NOTICE '========== SEED RESULTS ==========';
  RAISE NOTICE 'Profiles:             %', v_users;
  RAISE NOTICE 'Topics:               %', v_topics;
  RAISE NOTICE 'Lessons:              %', v_lessons;
  RAISE NOTICE 'Quiz Questions:       %', v_quizzes;
  RAISE NOTICE 'Interaction Logs:     %', v_logs;
  RAISE NOTICE 'Listening History:    %', v_history;
  RAISE NOTICE 'Comments:             %', v_comments;
  RAISE NOTICE 'Ratings:              %', v_ratings;
  RAISE NOTICE '==================================';
END $$;

-- Cleanup temp tables
DROP TABLE IF EXISTS _ulc, _q, _l, _t, _u;
