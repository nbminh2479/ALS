import { createAdminClient } from "@/lib/supabase/admin";
import { analyzeCommentViolation } from "@/lib/gemini";
import { enforceCommentPenalty } from "@/lib/moderation";
import { NextResponse } from "next/server";

/**
 * Tự động phân tích và xử phạt khi bình luận đạt đủ số lượt báo cáo quy định (report_threshold)
 */
export async function POST(request: Request) {
  try {
    const body = await request.json();
    const { reportId } = body;
    if (!reportId) return NextResponse.json({ error: "Thiếu reportId" }, { status: 400 });

    const adminClient = createAdminClient();

    // 1. Kiểm tra Cấu hình System Settings
    const { data: settingData } = await adminClient
      .from("system_settings")
      .select("value")
      .eq("key", "ai_moderation")
      .single();

    const defaultSettings = { enabled: true, auto_enforce: false, report_threshold: 3 };
    const settings = { ...defaultSettings, ...(settingData?.value || {}) };
    if (!settings.enabled) {
      return NextResponse.json({ message: "AI Moderation đang tắt" });
    }

    // 2. Lấy thông tin report & comment
    const { data: report } = await adminClient
      .from("comment_reports")
      .select("*, comments!comment_reports_comment_id_fkey(id, content, user_id)")
      .eq("id", reportId)
      .single();

    if (!report || !report.comments) {
      return NextResponse.json({ error: "Không tìm thấy báo cáo bình luận" }, { status: 404 });
    }

    const commentId = report.comment_id;
    const commentContent = report.comments.content || "";
    const commentUserId = report.comments.user_id;

    // 3. Đếm số lượt báo cáo thực tế cho bình luận này
    const { count } = await adminClient
      .from("comment_reports")
      .select("id", { count: "exact", head: true })
      .eq("comment_id", commentId);

    const reportCount = count || 1;
    const reportThreshold = settings.report_threshold || 3;

    // 4. Nếu số lượt báo cáo CHƯA ĐẠT ngưỡng threshold -> Tạm ngưng không gọi AI token
    if (reportCount < reportThreshold) {
      return NextResponse.json({
        success: true,
        thresholdMet: false,
        reportCount,
        reportThreshold,
        message: `Đã ghi nhận báo cáo (${reportCount}/${reportThreshold} lượt). Chưa đạt ngưỡng để gửi AI xử lý.`
      });
    }

    // 5. Khi ĐÃ ĐẠT ĐỦ ngưỡng threshold -> Tiến hành gọi Gemini AI phân tích
    const aiResult = await analyzeCommentViolation(commentContent, report.reason);
    if (!aiResult) {
      return NextResponse.json({ error: "Không thể phân tích vi phạm bằng AI" }, { status: 500 });
    }

    // Cập nhật kết quả AI cho tất cả báo cáo liên quan đến comment_id này
    await adminClient
      .from("comment_reports")
      .update({
        ai_result: aiResult,
        ai_processed_at: new Date().toISOString(),
      })
      .eq("comment_id", commentId);

    // 6. Nếu bật Auto-Enforce, tự động thực thi xử phạt
    let enforced = false;
    let actionTaken = "";

    if (settings.auto_enforce && commentUserId) {
      const res = await enforceCommentPenalty(
        reportId,
        commentId,
        commentUserId,
        aiResult
      );
      enforced = res.success;
      actionTaken = res.actionTaken;
    }

    return NextResponse.json({
      success: true,
      thresholdMet: true,
      reportCount,
      reportThreshold,
      ai_result: aiResult,
      enforced,
      action_taken: actionTaken,
    });
  } catch (error: any) {
    console.error("[Process Comment Report API Error]:", error);
    return NextResponse.json({ error: error.message || "Server Error" }, { status: 500 });
  }
}
