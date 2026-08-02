import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";

export async function GET(request: NextRequest) {
  try {
    const adminClient = createAdminClient();

    // 1. Lấy thông tin user hiện tại nếu có
    let currentUserId: string | null = null;
    let joinedCommunityId: string | null = null;
    try {
      const supabaseServer = await createClient();
      const { data: { user } } = await supabaseServer.auth.getUser();
      if (user) {
        currentUserId = user.id;
        const { data: memberData } = await adminClient
          .from("community_members")
          .select("community_id")
          .eq("user_id", user.id)
          .maybeSingle();
        joinedCommunityId = memberData?.community_id || null;
      }
    } catch (e) {}

    // 2. Lấy danh sách tất cả Cộng đồng được xếp hạng theo Tổng Điểm Thi Đua
    const { data: leaderboardData, error: lbErr } = await adminClient
      .from("communities")
      .select(`
        *,
        creator:profiles!communities_creator_id_fkey(full_name, username, avatar_url),
        members:community_members(count)
      `)
      .order("total_points", { ascending: false });

    if (lbErr) {
      console.error("[Leaderboard API Error]:", lbErr);
      return NextResponse.json({ leaderboard: [], myCommunityId: joinedCommunityId });
    }

    // 3. Lấy Top 5 Độc giả có điểm đóng góp cao nhất toàn mạng lưới (MVP Hall of Fame)
    const { data: topMVPs } = await adminClient
      .from("community_members")
      .select(`
        points_contributed,
        streak_count,
        user:profiles!community_members_user_id_fkey(full_name, username, avatar_url),
        community:communities(name, tier)
      `)
      .order("points_contributed", { ascending: false })
      .limit(5);

    const calculateTier = (points: number = 0) => {
      if (points >= 10000000) return "Diamond";
      if (points >= 2500000) return "Platinum";
      if (points >= 700000) return "Gold";
      if (points >= 100000) return "Silver";
      return "Bronze";
    };

    const formattedLeaderboard = (leaderboardData || []).map((item: any, index: number) => ({
      rank: index + 1,
      id: item.id,
      name: item.name,
      slug: item.slug,
      description: item.description,
      logo_url: item.logo_url,
      banner_url: item.banner_url,
      total_points: item.total_points,
      bonus_points: item.bonus_points || 0,
      is_frozen: item.is_frozen ?? false,
      freeze_reason: item.freeze_reason || null,
      tier: calculateTier(item.total_points || 0),
      level: item.level || 1,
      creator: item.creator,
      member_count: item.members?.[0]?.count || 0,
      is_joined: joinedCommunityId === item.id,
    }));

    return NextResponse.json({
      leaderboard: formattedLeaderboard,
      topMVPs: topMVPs || [],
      joinedCommunityId,
      currentUserId,
    });
  } catch (err: any) {
    console.error("[GET Communities Leaderboard Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi tải bảng xếp hạng" }, { status: 500 });
  }
}
