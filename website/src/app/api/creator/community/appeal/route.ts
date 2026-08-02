import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const { community_id, appeal_reason } = body;

    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    if (!community_id || !appeal_reason?.trim()) {
      return NextResponse.json({ error: "Vui lòng nhập đầy đủ lý do khiếu nại" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    // 1. Kiểm tra xem user có đúng là Chủ kênh của Cộng đồng này không
    const { data: community } = await adminClient
      .from("communities")
      .select("id, name, is_frozen, freeze_reason")
      .eq("id", community_id)
      .eq("creator_id", user.id)
      .maybeSingle();

    if (!community) {
      return NextResponse.json({ error: "Bạn không có quyền khiếu nại cho Cộng đồng này" }, { status: 403 });
    }

    if (!community.is_frozen) {
      return NextResponse.json({ error: "Cộng đồng của bạn đang hoạt động bình thường, không cần khiếu nại" }, { status: 400 });
    }

    // 2. Tạo bản ghi khiếu nại trong bảng complaints / reports
    const { error: complaintErr } = await adminClient.from("reports").insert({
      reporter_id: user.id,
      target_type: "community",
      target_id: community_id,
      reason: `[Khiếu Nại Khóa Cộng Đồng "${community.name}"] ${appeal_reason.trim()}`,
      status: "pending",
    });

    if (complaintErr) {
      console.warn("[Community Appeal] Warning creating report item:", complaintErr);
    }

    // 3. Gửi thông báo cho Admin
    const { data: adminProfiles } = await adminClient
      .from("profiles")
      .select("id")
      .in("role", ["admin", "superadmin"]);

    for (const admin of adminProfiles || []) {
      await adminClient.from("notifications").insert({
        user_id: admin.id,
        type: "system",
        title: `Khiếu Nại Mở Khóa Cộng Đồng "${community.name}"`,
        body: `Chủ kênh đã gửi đơn khiếu nại xem xét lại việc vô hiệu hóa Cộng đồng: "${appeal_reason.trim()}"`,
        data: { community_id, reporter_id: user.id },
      });
    }

    return NextResponse.json({
      success: true,
      message: "📩 Đã gửi yêu cầu khiếu nại thành công! Quản trị viên sẽ xem xét và phản hồi sớm nhất.",
    });
  } catch (err: any) {
    console.error("[POST Creator Community Appeal Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
