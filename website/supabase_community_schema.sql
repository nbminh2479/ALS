-- ==============================================================================
-- ALS COMMUNITY & INTER-COMMUNITY LEADERBOARD SCHEMA
-- Thêm tính năng Hội Viên Cộng Đồng & Bảng Xếp Hạng Đua Top giữa các Kênh
-- ==============================================================================

-- 0. Bổ sung tùy chọn Quyền Hội Viên, Cấm Tua, Cho Phép Bỏ Qua Quiz & Thể Loại Cộng Đồng
ALTER TABLE public.lessons ADD COLUMN IF NOT EXISTS is_community_only BOOLEAN DEFAULT false;
ALTER TABLE public.lessons ADD COLUMN IF NOT EXISTS is_seek_disabled BOOLEAN DEFAULT false;
ALTER TABLE public.lessons ADD COLUMN IF NOT EXISTS allow_skip_quiz BOOLEAN DEFAULT false;

-- 1. Bảng lưu thông tin Cộng đồng Kênh (Communities / Guilds)
CREATE TABLE IF NOT EXISTS public.communities (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  creator_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  slug TEXT UNIQUE,
  description TEXT,
  logo_url TEXT,
  banner_url TEXT,
  category TEXT NOT NULL DEFAULT 'General',
  total_points INT NOT NULL DEFAULT 0,
  season_points INT NOT NULL DEFAULT 0,
  level INT NOT NULL DEFAULT 1,
  tier TEXT NOT NULL DEFAULT 'Bronze' CHECK (tier IN ('Bronze', 'Silver', 'Gold', 'Platinum', 'Diamond')),
  is_recruiting BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT unique_creator_community UNIQUE (creator_id)
);

ALTER TABLE public.communities ADD COLUMN IF NOT EXISTS category TEXT DEFAULT 'General';
ALTER TABLE public.communities ADD COLUMN IF NOT EXISTS season_points INT DEFAULT 0;

-- Bật RLS cho communities
ALTER TABLE public.communities ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "communities_select_all" ON public.communities;
CREATE POLICY "communities_select_all" ON public.communities FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS "communities_creator_all" ON public.communities;
CREATE POLICY "communities_creator_all" ON public.communities FOR ALL TO authenticated USING (true);

-- 2. Bảng Quản Lý Mùa Giải Đua Top (Community Competition Seasons)
CREATE TABLE IF NOT EXISTS public.community_seasons (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  season_number INT NOT NULL DEFAULT 1,
  name TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('upcoming', 'active', 'ended')),
  start_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  end_date TIMESTAMPTZ,
  winner_community_id UUID REFERENCES public.communities(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Bật RLS cho community_seasons
ALTER TABLE public.community_seasons ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "community_seasons_select_all" ON public.community_seasons;
CREATE POLICY "community_seasons_select_all" ON public.community_seasons FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS "community_seasons_admin_all" ON public.community_seasons;
CREATE POLICY "community_seasons_admin_all" ON public.community_seasons FOR ALL TO authenticated USING (true);

-- 3. Bảng lưu thành viên tham gia Cộng đồng (Community Members)
CREATE TABLE IF NOT EXISTS public.community_members (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  community_id UUID NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  role TEXT NOT NULL DEFAULT 'member' CHECK (role IN ('owner', 'admin', 'member')),
  points_contributed INT NOT NULL DEFAULT 0,
  streak_count INT NOT NULL DEFAULT 0,
  last_check_in_at TIMESTAMPTZ,
  joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT unique_user_community UNIQUE (community_id, user_id)
);

ALTER TABLE public.community_members ADD COLUMN IF NOT EXISTS last_check_in_at TIMESTAMPTZ;
ALTER TABLE public.community_members ADD COLUMN IF NOT EXISTS today_xp_contributed INT NOT NULL DEFAULT 0;
ALTER TABLE public.community_members ADD COLUMN IF NOT EXISTS last_xp_reset_at TIMESTAMPTZ DEFAULT NOW();

-- Xóa constraint cũ nếu có để hỗ trợ gia nhập nhiều cộng đồng
ALTER TABLE public.community_members DROP CONSTRAINT IF EXISTS unique_user_community;
ALTER TABLE public.community_members ADD CONSTRAINT unique_user_community UNIQUE (community_id, user_id);

-- Bật RLS cho community_members
ALTER TABLE public.community_members ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "community_members_select_all" ON public.community_members;
CREATE POLICY "community_members_select_all" ON public.community_members FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS "community_members_user_all" ON public.community_members;
CREATE POLICY "community_members_user_all" ON public.community_members FOR ALL TO authenticated USING (true);

-- 4. Bảng Đa Lộ Trình Học Tập Cộng Đồng (Community Learning Roadmaps)
CREATE TABLE IF NOT EXISTS public.community_roadmaps (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  community_id UUID NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT,
  unlock_type TEXT NOT NULL DEFAULT 'parallel' CHECK (unlock_type IN ('parallel', 'sequential')),
  prerequisite_roadmap_id UUID REFERENCES public.community_roadmaps(id) ON DELETE SET NULL,
  order_index INT NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Bật RLS cho community_roadmaps
ALTER TABLE public.community_roadmaps ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "community_roadmaps_select_all" ON public.community_roadmaps;
CREATE POLICY "community_roadmaps_select_all" ON public.community_roadmaps FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS "community_roadmaps_creator_all" ON public.community_roadmaps;
CREATE POLICY "community_roadmaps_creator_all" ON public.community_roadmaps FOR ALL TO authenticated USING (true);

-- 5. Bảng Nhiệm vụ / Chặng Học do Chủ Kênh giao (Community Mandatory Missions)
CREATE TABLE IF NOT EXISTS public.community_missions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  community_id UUID NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
  roadmap_id UUID REFERENCES public.community_roadmaps(id) ON DELETE CASCADE,
  lesson_id UUID REFERENCES public.lessons(id) ON DELETE CASCADE,
  quiz_id UUID,
  title TEXT NOT NULL,
  description TEXT,
  points_reward INT NOT NULL DEFAULT 50,
  is_mandatory BOOLEAN NOT NULL DEFAULT true,
  step_order INT NOT NULL DEFAULT 1,
  deadline TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.community_missions ADD COLUMN IF NOT EXISTS roadmap_id UUID REFERENCES public.community_roadmaps(id) ON DELETE CASCADE;
ALTER TABLE public.community_missions ADD COLUMN IF NOT EXISTS step_order INT DEFAULT 1;

-- Bật RLS cho community_missions
ALTER TABLE public.community_missions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "community_missions_select_all" ON public.community_missions;
CREATE POLICY "community_missions_select_all" ON public.community_missions FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS "community_missions_creator_all" ON public.community_missions;
CREATE POLICY "community_missions_creator_all" ON public.community_missions FOR ALL TO authenticated USING (true);

-- 6. Bảng Nhật ký Hoàn thành Nhiệm vụ của Hội viên (Mission Completions)
CREATE TABLE IF NOT EXISTS public.community_mission_completions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  mission_id UUID NOT NULL REFERENCES public.community_missions(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  community_id UUID NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
  points_earned INT NOT NULL DEFAULT 50,
  completed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT unique_user_mission UNIQUE (mission_id, user_id)
);

-- Bật RLS cho community_mission_completions
ALTER TABLE public.community_mission_completions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "community_mission_completions_select_all" ON public.community_mission_completions;
CREATE POLICY "community_mission_completions_select_all" ON public.community_mission_completions FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS "community_mission_completions_user_all" ON public.community_mission_completions;
CREATE POLICY "community_mission_completions_user_all" ON public.community_mission_completions FOR ALL TO authenticated USING (true);

-- 7. Trigger & Function Ngăn Chủ Kênh Gia Nhập Cộng Đồng Kênh Khác
CREATE OR REPLACE FUNCTION public.check_creator_cannot_join_other_community()
RETURNS TRIGGER AS $$
DECLARE
  v_own_community_id UUID;
BEGIN
  -- Lấy ID cộng đồng do user làm chủ (nếu có)
  SELECT id INTO v_own_community_id
  FROM public.communities
  WHERE creator_id = NEW.user_id
  LIMIT 1;

  -- Nếu user sở hữu cộng đồng và cố tình gia nhập cộng đồng khác -> Báo lỗi chặn
  IF v_own_community_id IS NOT NULL AND v_own_community_id != NEW.community_id THEN
    RAISE EXCEPTION 'Chủ Kênh không được phép gia nhập Cộng đồng của Kênh khác nhằm đảm bảo thi đua công bằng!';
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS trg_check_creator_join ON public.community_members;
CREATE TRIGGER trg_check_creator_join
BEFORE INSERT OR UPDATE ON public.community_members
FOR EACH ROW
EXECUTE FUNCTION public.check_creator_cannot_join_other_community();

-- 8. Hàm tự động cộng điểm cho Cộng đồng và Hội viên khi hoàn thành bài đọc thuộc Chặng Lộ Trình
CREATE OR REPLACE FUNCTION public.complete_community_mission(
  p_mission_id UUID,
  p_user_id UUID
)
RETURNS JSONB AS $$
DECLARE
  v_mission RECORD;
  v_community_id UUID;
  v_points INT;
  v_already_completed INT;
BEGIN
  -- 1. Kiểm tra xem bài học/nhiệm vụ này có thuộc Chặng Lộ Trình Cộng đồng nào không
  SELECT * INTO v_mission FROM public.community_missions WHERE id = p_mission_id;
  IF v_mission IS NULL THEN
    RETURN jsonb_build_object('success', false, 'error', 'Bài audio bình thường này không thuộc Chặng Lộ trình Cộng đồng nào, không tính điểm thi đua');
  END IF;

  v_community_id := v_mission.community_id;
  v_points := COALESCE(v_mission.points_reward, 50);

  -- 2. Kiểm tra xem Độc giả đã hoàn thành bài này chưa
  SELECT COUNT(*) INTO v_already_completed
  FROM public.community_mission_completions
  WHERE mission_id = p_mission_id AND user_id = p_user_id;

  IF v_already_completed > 0 THEN
    RETURN jsonb_build_object('success', false, 'error', 'Bạn đã hoàn thành bài đọc này trong Cộng đồng này rồi');
  END IF;

  -- 3. Tự động thêm Độc giả vào Cộng đồng này nếu chưa gia nhập
  INSERT INTO public.community_members (community_id, user_id, role)
  VALUES (v_community_id, p_user_id, 'member')
  ON CONFLICT (community_id, user_id) DO NOTHING;

  -- 4. Ghi nhận lượt hoàn thành
  INSERT INTO public.community_mission_completions (mission_id, user_id, community_id, points_earned)
  VALUES (p_mission_id, p_user_id, v_community_id, v_points);

  -- 5. Cộng điểm đóng góp cho Độc giả tại ĐÚNG Cộng đồng sở hữu bài đọc này
  UPDATE public.community_members
  SET points_contributed = points_contributed + v_points,
      today_xp_contributed = today_xp_contributed + v_points
  WHERE community_id = v_community_id AND user_id = p_user_id;

  -- 6. Cộng điểm thi đua cho Cộng đồng sở hữu bài đọc này
  UPDATE public.communities
  SET total_points = total_points + v_points,
      season_points = season_points + v_points
  WHERE id = v_community_id;

  RETURN jsonb_build_object('success', true, 'points_earned', v_points, 'community_id', v_community_id);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 9. Hàm Điểm Danh Streak Hàng Ngày (+10 XP)
CREATE OR REPLACE FUNCTION public.community_daily_check_in(
  p_user_id UUID
)
RETURNS JSONB AS $$
DECLARE
  v_member RECORD;
  v_community_id UUID;
  v_last_check_in DATE;
  v_today DATE := CURRENT_DATE;
  v_new_streak INT := 1;
  v_points_reward INT := 10;
BEGIN
  SELECT * INTO v_member FROM public.community_members WHERE user_id = p_user_id;
  
  IF v_member IS NULL THEN
    RETURN jsonb_build_object('success', false, 'error', 'Bạn chưa tham gia Cộng đồng nào');
  END IF;

  v_community_id := v_member.community_id;
  v_last_check_in := v_member.last_check_in_at::DATE;

  IF v_last_check_in = v_today THEN
    RETURN jsonb_build_object('success', false, 'error', 'Hôm nay bạn đã điểm danh rồi!');
  END IF;

  IF v_last_check_in = v_today - 1 THEN
    v_new_streak := COALESCE(v_member.streak_count, 0) + 1;
  ELSE
    v_new_streak := 1;
  END IF;

  UPDATE public.community_members
  SET last_check_in_at = NOW(),
      streak_count = v_new_streak,
      points_contributed = points_contributed + v_points_reward
  WHERE user_id = p_user_id;

  UPDATE public.communities
  SET total_points = total_points + v_points_reward,
      season_points = season_points + v_points_reward
  WHERE id = v_community_id;

  RETURN jsonb_build_object('success', true, 'points', v_points_reward, 'streak', v_new_streak);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 10. Hàm Admin Chốt Mùa Giải & Khởi Động Mùa Mới
CREATE OR REPLACE FUNCTION public.start_new_season_admin(
  p_new_season_name TEXT
)
RETURNS JSONB AS $$
DECLARE
  v_current_season RECORD;
  v_top_community_id UUID;
  v_new_season_num INT := 1;
BEGIN
  SELECT * INTO v_current_season FROM public.community_seasons WHERE status = 'active' ORDER BY created_at DESC LIMIT 1;

  IF v_current_season IS NOT NULL THEN
    SELECT id INTO v_top_community_id FROM public.communities ORDER BY total_points DESC LIMIT 1;
    
    UPDATE public.community_seasons
    SET status = 'ended',
        end_date = NOW(),
        winner_community_id = v_top_community_id
    WHERE id = v_current_season.id;

    v_new_season_num := v_current_season.season_number + 1;
  END IF;

  INSERT INTO public.community_seasons (
    season_number,
    name,
    status,
    start_date
  ) VALUES (
    v_new_season_num,
    p_new_season_name,
    'active',
    NOW()
  );

  UPDATE public.communities SET total_points = 0 WHERE id IS NOT NULL;

  RETURN jsonb_build_object('success', true, 'season_number', v_new_season_num);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
