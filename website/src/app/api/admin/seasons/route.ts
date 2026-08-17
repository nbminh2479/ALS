import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";
import { getSeasonSnapshot, saveSeasonSnapshot } from "@/lib/season-snapshots";

export async function GET(request: NextRequest) {
  try {
    const { searchParams } = new URL(request.url);
    const seasonId = searchParams.get("season_id");

    const adminClient = createAdminClient();

    // TH 1: Lấy thông tin chi tiết của 1 Mùa giải cụ thể
    if (seasonId) {
      const { data: season, error: seasonErr } = await adminClient
        .from("community_seasons")
        .select("*, winner:communities!community_seasons_winner_community_id_fkey(id, name, logo_url, season_points, total_points, tier)")
        .eq("id", seasonId)
        .single();

      if (seasonErr || !season) {
        return NextResponse.json({ error: "Không tìm thấy Mùa giải" }, { status: 404 });
      }

      // Nếu là Mùa đã kết thúc (ended), ưu tiên lấy từ Snapshot đã lưu để bảo lưu lịch sử nguyên vẹn
      if (season.status === "ended") {
        const snapshot = getSeasonSnapshot(seasonId);
        if (snapshot) {
          return NextResponse.json({
            season: {
              ...season,
              winner: snapshot.winner || season.winner,
            },
            rankings: snapshot.rankings || [],
            topMember: snapshot.topMember || null,
            stats: snapshot.stats || { total_communities: 0, total_points_season: 0, total_missions: 0 },
          });
        }
      }

      // Nếu là Mùa đang diễn ra (active) hoặc chưa có snapshot: Lấy trực tiếp từ Database
      const { data: communities } = await adminClient
        .from("communities")
        .select("id, name, description, logo_url, banner_url, season_points, total_points, tier, creator_id, is_frozen, freeze_reason, created_at")
        .order("season_points", { ascending: false });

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
            display_points: comm.season_points ?? 0,
          };
        })
      );

      communitiesWithDetails.sort((a, b) => b.display_points - a.display_points);

      const { data: topMember } = await adminClient
        .from("community_members")
        .select("*, profile:profiles!community_members_user_id_fkey(full_name, username, avatar_url)")
        .order("points_contributed", { ascending: false })
        .limit(1)
        .maybeSingle();

      const { count: totalMissions } = await adminClient
        .from("community_missions")
        .select("*", { count: "exact", head: true });

      const totalPointsSum = communitiesWithDetails.reduce((sum, c) => sum + (c.display_points || 0), 0);

      let resolvedWinner = season.winner;
      if (!resolvedWinner && season.winner_community_id) {
        resolvedWinner = communitiesWithDetails.find(c => c.id === season.winner_community_id);
      }
      if (!resolvedWinner && season.status === "active" && communitiesWithDetails.length > 0) {
        resolvedWinner = communitiesWithDetails[0];
      }

      return NextResponse.json({
        season: {
          ...season,
          winner: resolvedWinner || null,
        },
        rankings: communitiesWithDetails,
        topMember: (topMember && topMember.points_contributed > 0) ? topMember : null,
        stats: {
          total_communities: communitiesWithDetails.length,
          total_points_season: totalPointsSum,
          total_missions: totalMissions || 0,
        },
      });
    }

    // TH 2: Lấy danh sách Mùa giải tổng quan
    const { data: allSeasons } = await adminClient
      .from("community_seasons")
      .select("*, winner:communities!community_seasons_winner_community_id_fkey(id, name, logo_url, season_points, total_points, tier)")
      .order("created_at", { ascending: false });

    const sortedSeasons = (allSeasons || []).map((s, idx, arr) => {
      const total = arr.length;
      const chronologicalNumber = total - idx;
      return {
        ...s,
        calculated_season_number: s.season_number || chronologicalNumber,
      };
    });

    const activeSeason = sortedSeasons.find(s => s.status === "active") || null;

    let activeTopCommunity = null;
    if (activeSeason) {
      const { data: topComm } = await adminClient
        .from("communities")
        .select("id, name, logo_url, season_points, total_points, tier")
        .order("season_points", { ascending: false })
        .limit(1)
        .maybeSingle();
      activeTopCommunity = topComm;
    }

    return NextResponse.json({
      activeSeason: activeSeason ? {
        ...activeSeason,
        current_top_community: activeTopCommunity,
      } : null,
      seasons: sortedSeasons,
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
      return NextResponse.json({ error: "Chỉ Quản trị viên (Admin) mới có quyền thao tác Mùa Giải" }, { status: 403 });
    }

    const { action, season_name, end_date, target_season_id } = body;

    // 1. Cập nhật ngày kết thúc của Mùa giải hiện tại
    if (action === "update_active_config") {
      let targetId = target_season_id;

      if (!targetId) {
        const { data: activeList } = await adminClient
          .from("community_seasons")
          .select("id")
          .eq("status", "active")
          .order("created_at", { ascending: false });
        targetId = activeList?.[0]?.id;
      }

      if (!targetId) {
        return NextResponse.json({ error: "Chưa có Mùa giải nào để cập nhật" }, { status: 400 });
      }

      const { error: updateErr } = await adminClient
        .from("community_seasons")
        .update({
          end_date: end_date || null,
        })
        .eq("id", targetId);

      if (updateErr) {
        return NextResponse.json({ error: updateErr.message }, { status: 500 });
      }

      return NextResponse.json({
        success: true,
        message: "⏱️ Đã cập nhật Thời gian kết thúc đếm ngược Mùa giải thành công!",
      });
    }

    // 2. Chốt mùa giải hiện tại (Finalize Season) -> Snapshot lại mùa cũ + Reset Rank & EXP về 0 để leo lại mùa mới
    if (action === "finalize_active_season") {
      const { data: activeList } = await adminClient
        .from("community_seasons")
        .select("*")
        .eq("status", "active")
        .order("created_at", { ascending: false });

      if (!activeList || activeList.length === 0) {
        return NextResponse.json({ error: "Không có mùa giải nào đang diễn ra để chốt" }, { status: 400 });
      }

      const currentActiveSeason = activeList[0];

      // Lấy bảng xếp hạng thực tế hiện tại để Snapshot
      const { data: currentCommunities } = await adminClient
        .from("communities")
        .select("id, name, description, logo_url, banner_url, season_points, total_points, tier, creator_id, is_frozen, freeze_reason, created_at")
        .order("season_points", { ascending: false });

      const rankingsSnapshot = await Promise.all(
        (currentCommunities || []).map(async (comm) => {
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
            display_points: comm.season_points ?? 0,
          };
        })
      );

      const topComm = rankingsSnapshot.length > 0 ? rankingsSnapshot[0] : null;

      const { data: topMember } = await adminClient
        .from("community_members")
        .select("*, profile:profiles!community_members_user_id_fkey(full_name, username, avatar_url)")
        .order("points_contributed", { ascending: false })
        .limit(1)
        .maybeSingle();

      const { count: totalMissions } = await adminClient
        .from("community_missions")
        .select("*", { count: "exact", head: true });

      const totalPointsSum = rankingsSnapshot.reduce((sum, c) => sum + (c.display_points || 0), 0);

      // Lưu Snapshot lịch sử mùa này
      saveSeasonSnapshot({
        season_id: currentActiveSeason.id,
        season_number: currentActiveSeason.season_number || 1,
        season_name: currentActiveSeason.name,
        end_date: new Date().toISOString(),
        winner: topComm,
        rankings: rankingsSnapshot,
        topMember: topMember || null,
        stats: {
          total_communities: rankingsSnapshot.length,
          total_points_season: totalPointsSum,
          total_missions: totalMissions || 0,
        },
      });

      // Cập nhật mùa giải thành 'ended'
      const { error: finalizeErr } = await adminClient
        .from("community_seasons")
        .update({
          status: "ended",
          end_date: new Date().toISOString(),
          winner_community_id: topComm?.id || null,
        })
        .in("id", activeList.map(s => s.id));

      if (finalizeErr) {
        return NextResponse.json({ error: finalizeErr.message }, { status: 500 });
      }

      // Reset EXP và Rank cho mùa mới (Chuẩn MOBA)
      await adminClient
        .from("communities")
        .update({
          season_points: 0,
          tier: "Bronze",
        })
        .neq("id", "00000000-0000-0000-0000-000000000000");

      await adminClient
        .from("community_members")
        .update({
          points_contributed: 0,
          today_xp_contributed: 0,
        })
        .neq("id", "00000000-0000-0000-0000-000000000000");

      return NextResponse.json({
        success: true,
        message: `🏆 Đã chốt Mùa Giải "${currentActiveSeason.name}" thành công! Lịch sử & Điểm số đã được lưu vĩnh viễn. Quán Quân: ${topComm?.name || "Chưa có"}. Rank và EXP đã được reset về 0 để sẵn sàng leo mùa mới!`,
      });
    }

    // 3. Khởi động Mùa Giải Mới (Start New Season)
    if (action === "create_new_season" || !action) {
      if (!season_name || !season_name.trim()) {
        return NextResponse.json({ error: "Vui lòng nhập tên Mùa Giải mới" }, { status: 400 });
      }

      // Đóng và snapshot tất cả các mùa cũ đang active thành 'ended' (nếu có)
      const { data: currentActive } = await adminClient
        .from("community_seasons")
        .select("*")
        .eq("status", "active");

      if (currentActive && currentActive.length > 0) {
        for (const actSeason of currentActive) {
          const { data: currentComms } = await adminClient
            .from("communities")
            .select("id, name, description, logo_url, banner_url, season_points, total_points, tier, creator_id, is_frozen, freeze_reason, created_at")
            .order("season_points", { ascending: false });

          const rankingsSnapshot = (currentComms || []).map(comm => ({
            ...comm,
            display_points: comm.season_points ?? 0,
          }));

          saveSeasonSnapshot({
            season_id: actSeason.id,
            season_number: actSeason.season_number || 1,
            season_name: actSeason.name,
            end_date: new Date().toISOString(),
            winner: rankingsSnapshot[0] || null,
            rankings: rankingsSnapshot,
            topMember: null,
            stats: {
              total_communities: rankingsSnapshot.length,
              total_points_season: rankingsSnapshot.reduce((sum, c) => sum + (c.display_points || 0), 0),
              total_missions: 0,
            },
          });
        }

        await adminClient
          .from("community_seasons")
          .update({
            status: "ended",
            end_date: new Date().toISOString(),
          })
          .in("id", currentActive.map(c => c.id));
      }

      const { data: allSeasons } = await adminClient
        .from("community_seasons")
        .select("season_number");

      const nextSeasonNumber = (allSeasons?.length || 0) + 1;

      // Tạo mùa giải mới
      const { data: newSeason, error: createErr } = await adminClient
        .from("community_seasons")
        .insert({
          name: season_name.trim(),
          season_number: nextSeasonNumber,
          status: "active",
          start_date: new Date().toISOString(),
          end_date: end_date || null,
        })
        .select()
        .single();

      if (createErr) {
        return NextResponse.json({ error: createErr.message }, { status: 500 });
      }

      // Reset điểm và rank về 0 và Bronze cho mùa giải mới
      await adminClient
        .from("communities")
        .update({
          season_points: 0,
          tier: "Bronze",
        })
        .neq("id", "00000000-0000-0000-0000-000000000000");

      await adminClient
        .from("community_members")
        .update({
          points_contributed: 0,
          today_xp_contributed: 0,
        })
        .neq("id", "00000000-0000-0000-0000-000000000000");

      return NextResponse.json({
        success: true,
        message: `🎉 Đã khởi động thành công Mùa ${nextSeasonNumber}: "${season_name.trim()}"! Toàn bộ Rank và EXP đã được reset về Hạng Đồng (0 XP) để đua top mới.`,
        season: newSeason,
      });
    }

    return NextResponse.json({ error: "Thao tác không hợp lệ" }, { status: 400 });
  } catch (err: any) {
    console.error("[POST Admin Season Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
