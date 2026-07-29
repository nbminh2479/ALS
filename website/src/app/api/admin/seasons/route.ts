import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";

export async function GET(request: NextRequest) {
  try {
    const { searchParams } = new URL(request.url);
    const seasonId = searchParams.get("season_id");

    const adminClient = createAdminClient();

    // TH 1: Lấy thông tin chi tiết của 1 Mùa giải cụ thể
    if (seasonId) {
      const { data: season, error: seasonErr } = await adminClient
        .from("community_seasons")
        .select("*, winner:communities!community_seasons_winner_community_id_fkey(*)")
        .eq("id", seasonId)
        .single();

      if (seasonErr || !season) {
        return NextResponse.json({ error: "Không tìm thấy Mùa giải" }, { status: 404 });
      }

      // Lấy Bảng xếp hạng tất cả Cộng đồng trong Mùa giải
      const { data: communities } = await adminClient
        .from("communities")
        .select("id, name, description, logo_url, banner_url, total_points, tier, creator_id, is_frozen, freeze_reason, bonus_points")
        .order("total_points", { ascending: false });

      // Lấy thông tin chủ kênh & số hội viên cho từng cộng đồng
      const communitiesWithDetails = await Promise.all(
        (communities || []).map(async (comm) => {
          const { data: creator } = await adminClient
            .from("profiles")
            .select("full_name, username, avatar_url")
            .eq("id", comm.creator_id)
            .maybeSingle();

          const { count } = await adminClient
            .from("community_members")
            .select("*", { count: "exact", head: true })
            .eq("community_id", comm.id);

          return {
            ...comm,
            creator,
            member_count: count || 0,
          };
        })
      );

      // Lấy Hội viên xuất sắc nhất mùa (MVP Contributor)
      const { data: topMember } = await adminClient
        .from("community_members")
        .select("*, profile:profiles!community_members_user_id_fkey(full_name, username, avatar_url)")
        .order("points_contributed", { ascending: false })
        .limit(1)
        .maybeSingle();

      // Thống kê tổng số nhiệm vụ
      const { count: totalMissions } = await adminClient
        .from("community_missions")
        .select("*", { count: "exact", head: true });

      const totalPointsSum = communitiesWithDetails.reduce((sum, c) => sum + (c.total_points || 0), 0);

      return NextResponse.json({
        season,
        rankings: communitiesWithDetails,
        topMember,
        stats: {
          total_communities: communitiesWithDetails.length,
          total_points_season: totalPointsSum,
          total_missions: totalMissions || 0,
        },
      });
    }

    // TH 2: Lấy danh sách Mùa giải tổng quan
    const { data: activeSeason } = await adminClient
      .from("community_seasons")
      .select("*, winner:communities!community_seasons_winner_community_id_fkey(name, logo_url)")
      .eq("status", "active")
      .order("created_at", { ascending: false })
      .maybeSingle();

    const { data: allSeasons } = await adminClient
      .from("community_seasons")
      .select("*, winner:communities!community_seasons_winner_community_id_fkey(name, logo_url)")
      .order("season_number", { ascending: false });

    return NextResponse.json({
      activeSeason: activeSeason || null,
      seasons: allSeasons || [],
    });
  } catch (err: any) {
    console.error("[GET Admin Seasons Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi tải mùa giải" }, { status: 500 });
  }
}

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();

    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    const adminClient = createAdminClient();

    // Kiểm tra quyền Admin
    const { data: profile } = await adminClient
      .from("profiles")
      .select("role")
      .eq("id", user.id)
      .single();

    if (!profile || (profile.role !== "admin" && profile.role !== "superadmin")) {
      return NextResponse.json({ error: "Chỉ Admin hệ thống mới có quyền chốt Mùa Giải" }, { status: 403 });
    }

    const { action, season_name, end_date, rewards_description } = body;

    // Cập nhật cấu hình Mùa giải hiện tại (Ngày kết thúc đếm ngược & Mô tả phần thưởng)
    if (action === "update_active_config") {
      const { data: activeSeason } = await adminClient
        .from("community_seasons")
        .select("id")
        .eq("status", "active")
        .order("created_at", { ascending: false })
        .maybeSingle();

      if (!activeSeason) {
        return NextResponse.json({ error: "Chưa có Mùa giải nào đang hoạt động" }, { status: 400 });
      }

      const { error: updateErr } = await adminClient
        .from("community_seasons")
        .update({
          end_date: end_date || null,
          rewards_description: rewards_description || null,
        })
        .eq("id", activeSeason.id);

      if (updateErr) {
        return NextResponse.json({ error: updateErr.message }, { status: 500 });
      }

      return NextResponse.json({
        success: true,
        message: "⏱️ Đã cập nhật Cấu hình Thời gian đếm ngược & Phần thưởng Mùa giải thành công!",
      });
    }

    if (!season_name || !season_name.trim()) {
      return NextResponse.json({ error: "Vui lòng nhập tên Mùa Giải mới" }, { status: 400 });
    }

    // Gọi hàm RPC PostgreSQL chốt mùa cũ & khởi động mùa mới
    const { data: rpcRes, error: rpcErr } = await adminClient.rpc("start_new_season_admin", {
      p_new_season_name: season_name.trim(),
    });

    if (rpcErr) {
      console.error("[RPC Start Season Error]:", rpcErr);
      return NextResponse.json({ error: rpcErr.message }, { status: 500 });
    }

    return NextResponse.json({
      success: true,
      message: `🎉 Đã chốt Mùa Giải cũ và Khởi Động Mùa Giải mới thành công!`,
      result: rpcRes,
    });
  } catch (err: any) {
    console.error("[POST Admin Season Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
