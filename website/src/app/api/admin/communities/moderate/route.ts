import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const { community_id, action, reason, points_delta } = body;

    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    const adminClient = createAdminClient();

    // 1. Kiểm tra quyền Admin
    const { data: profile } = await adminClient
      .from("profiles")
      .select("role")
      .eq("id", user.id)
      .maybeSingle();

    if (!profile || (profile.role !== "admin" && profile.role !== "superadmin")) {
      return NextResponse.json({ error: "🚫 Chỉ Admin hệ thống mới có quyền quản trị thi đua Cộng đồng" }, { status: 403 });
    }

    if (!community_id) {
      return NextResponse.json({ error: "Thiếu community_id" }, { status: 400 });
    }

    // 2. Xử lý Đình chỉ / Mở lại Thi đua
    if (action === "freeze") {
      const { error } = await adminClient
        .from("communities")
        .update({
          is_frozen: true,
          freeze_reason: reason || "Đình chỉ do vi phạm quy chế thi đua",
        })
        .eq("id", community_id);

      if (error) return NextResponse.json({ error: error.message }, { status: 500 });
      return NextResponse.json({ success: true, message: "🛑 Đã đình chỉ thi đua Cộng đồng này thành công" });
    }

    if (action === "unfreeze") {
      const { error } = await adminClient
        .from("communities")
        .update({
          is_frozen: false,
          freeze_reason: null,
        })
        .eq("id", community_id);

      if (error) return NextResponse.json({ error: error.message }, { status: 500 });
      return NextResponse.json({ success: true, message: "✅ Đã gỡ đình chỉ, khôi phục thi đua thành công" });
    }

    // 3. Xử lý Trọng tài Cộng / Trừ Điểm Thưởng - Phạt
    if (action === "adjust_points") {
      const delta = Number(points_delta) || 0;
      if (delta === 0) {
        return NextResponse.json({ error: "Vui lòng nhập số điểm thưởng / phạt khác 0" }, { status: 400 });
      }

      // Lấy điểm hiện tại
      const { data: comm } = await adminClient
        .from("communities")
        .select("total_points, bonus_points")
        .eq("id", community_id)
        .single();

      if (!comm) return NextResponse.json({ error: "Không tìm thấy Cộng đồng" }, { status: 404 });

      const newTotal = Math.max(0, (comm.total_points || 0) + delta);
      const newBonus = (comm.bonus_points || 0) + delta;

      const { error } = await adminClient
        .from("communities")
        .update({
          total_points: newTotal,
          bonus_points: newBonus,
        })
        .eq("id", community_id);

      if (error) return NextResponse.json({ error: error.message }, { status: 500 });
      return NextResponse.json({
        success: true,
        message: `⚖️ Trọng tài đã ${delta > 0 ? "cộng" : "trừ"} ${Math.abs(delta).toLocaleString()} XP cho Cộng đồng!`,
      });
    }

    return NextResponse.json({ error: "Hành động không hợp lệ" }, { status: 400 });
  } catch (err: any) {
    console.error("[POST Admin Moderate Community Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
