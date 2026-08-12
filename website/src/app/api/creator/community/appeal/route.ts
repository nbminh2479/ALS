import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";

export async function GET(request: NextRequest) {
  try {
    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    const { searchParams } = new URL(request.url);
    const communityId = searchParams.get("community_id");

    const adminClient = createAdminClient();

    let query = adminClient
      .from("complaints")
      .select("*")
      .eq("complainant_id", user.id)
      .ilike("subject", "Khiếu nại mở khóa cộng đồng%")
      .order("created_at", { ascending: false })
      .limit(1);

    const { data: appeals, error } = await query;
    if (error) {
      console.warn("[GET Creator Appeal Error]:", error);
    }

    const latestAppeal = appeals && appeals.length > 0 ? appeals[0] : null;

    return NextResponse.json({
      appeal: latestAppeal,
    });
  } catch (err: any) {
    console.error("[GET Creator Community Appeal Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const { community_id, appeal_reason, reason_category } = body;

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

    // 2. Tìm bài học đại diện của tác giả để tương thích ràng buộc FK / NOT NULL của bảng complaints
    const { data: sampleLesson } = await adminClient
      .from("lessons")
      .select("id")
      .eq("creator_id", user.id)
      .limit(1)
      .maybeSingle();

    const subjectStr = `Khiếu nại mở khóa cộng đồng: ${community.name}`;
    const fullDescription = `[ĐƠN KHIẾU NẠI MỞ KHÓA CỘNG ĐỒNG - STUDIO WEBSITE]
- Cộng đồng: ${community.name} (ID: ${community_id})
- Lý do bị khóa hiện tại: ${community.freeze_reason || "Cộng đồng nhận nhiều báo cáo vi phạm"}
- Danh mục khiếu nại: ${reason_category || "Giải trình mở khóa"}
- Nội dung giải trình & Cam kết từ Chủ kênh: ${appeal_reason.trim()}`;

    // 3. Ghi nhận đơn khiếu nại vào bảng complaints
    const complaintPayload: any = {
      complainant_id: user.id,
      subject: subjectStr,
      description: fullDescription,
      status: "pending",
    };
    if (sampleLesson?.id) {
      complaintPayload.lesson_id = sampleLesson.id;
    }

    const { error: complaintErr } = await adminClient.from("complaints").insert(complaintPayload);
    if (complaintErr) {
      console.warn("[Community Appeal] Warning creating complaint item:", complaintErr);
    }

    // 4. Đồng bộ thêm vào bảng reports
    await adminClient.from("reports").insert({
      reporter_id: user.id,
      target_type: "community",
      target_id: community_id,
      reason: `[Khiếu Nại Khóa Cộng Đồng "${community.name}"] ${appeal_reason.trim()}`,
      status: "pending",
    });

    // 5. Gửi thông báo cho Admin & Reviewers
    const { data: adminProfiles } = await adminClient
      .from("profiles")
      .select("id")
      .in("role", ["admin", "superadmin", "content_reviewer"]);

    for (const admin of adminProfiles || []) {
      await adminClient.from("notifications").insert({
        user_id: admin.id,
        type: "community_appeal",
        title: `📩 Khiếu Nại Mở Khóa Cộng Đồng "${community.name}"`,
        body: `Chủ kênh đã gửi đơn khiếu nại giải trình: "${appeal_reason.trim()}"`,
        data: { community_id, reporter_id: user.id },
      });
    }

    return NextResponse.json({
      success: true,
      message: "📩 Đã gửi yêu cầu khiếu nại thành công! Ban Quản Trị sẽ xem xét và phản hồi trong thời gian sớm nhất.",
    });
  } catch (err: any) {
    console.error("[POST Creator Community Appeal Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
