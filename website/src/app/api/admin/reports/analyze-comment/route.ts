import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { analyzeCommentViolation } from "@/lib/gemini";
import { enforceCommentPenalty } from "@/lib/moderation";
import { NextResponse } from "next/server";

export async function POST(request: Request) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });

  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (profile?.role !== "admin") return NextResponse.json({ error: "Không có quyền" }, { status: 403 });

  const { reportId } = await request.json();
  if (!reportId) return NextResponse.json({ error: "Thiếu reportId" }, { status: 400 });

  const adminClient = createAdminClient();

  // Lấy thông tin report & comment
  const { data: report, error: fetchErr } = await adminClient
    .from("comment_reports")
    .select("*, comments!comment_reports_comment_id_fkey(id, content, user_id)")
    .eq("id", reportId)
    .single();

  if (fetchErr || !report) {
    return NextResponse.json({ error: "Không tìm thấy báo cáo bình luận" }, { status: 404 });
  }

  const commentContent = report.comments?.content || "Bình luận đã bị ẩn hoặc xóa";
  const commentUserId = report.comments?.user_id;

  // Gọi Gemini phân tích vi phạm
  const aiResult = await analyzeCommentViolation(commentContent, report.reason);
  if (!aiResult) {
    return NextResponse.json({ error: "Không thể kết nối với dịch vụ Gemini AI" }, { status: 500 });
  }

  // Lưu ai_result vào comment_reports
  await adminClient
    .from("comment_reports")
    .update({
      ai_result: aiResult,
      ai_processed_at: new Date().toISOString(),
    })
    .eq("id", reportId);

  // Check xem có bật Auto-Enforce hay không
  const { data: settingData } = await adminClient
    .from("system_settings")
    .select("value")
    .eq("key", "ai_moderation")
    .single();

  const settings = settingData?.value || { enabled: true, auto_enforce: false };
  let enforced = false;
  let actionTaken = "";

  if (settings.auto_enforce && commentUserId) {
    const enforceRes = await enforceCommentPenalty(
      reportId,
      report.comment_id,
      commentUserId,
      aiResult
    );
    enforced = enforceRes.success;
    actionTaken = enforceRes.actionTaken;
  }

  return NextResponse.json({
    success: true,
    ai_result: aiResult,
    enforced,
    action_taken: actionTaken,
  });
}
