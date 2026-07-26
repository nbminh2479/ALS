import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { analyzeCommentViolation, CommentModerationResult } from "@/lib/gemini";
import { enforceCommentPenalty } from "@/lib/moderation";
import { NextResponse } from "next/server";

export async function POST(request: Request) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });

  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (profile?.role !== "admin") return NextResponse.json({ error: "Không có quyền" }, { status: 403 });

  const body = await request.json();
  const { reportId, customResult } = body;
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

  const commentUserId = report.comments?.user_id;
  if (!commentUserId) {
    return NextResponse.json({ error: "Không tìm thấy thông tin tác giả bình luận" }, { status: 400 });
  }

  let moderationResult: CommentModerationResult | null = customResult || report.ai_result;

  if (!moderationResult) {
    // Nếu chưa có kết quả AI, tiến hành gọi Gemini AI ngay
    const commentContent = report.comments?.content || "";
    moderationResult = await analyzeCommentViolation(commentContent, report.reason);
  }

  if (!moderationResult) {
    return NextResponse.json({ error: "Không thể phân tích vi phạm bình luận" }, { status: 500 });
  }

  const res = await enforceCommentPenalty(
    reportId,
    report.comment_id,
    commentUserId,
    moderationResult
  );

  if (!res.success) {
    return NextResponse.json({ error: res.error || "Lỗi thực thi" }, { status: 500 });
  }

  return NextResponse.json({
    success: true,
    actionTaken: res.actionTaken,
    severity: res.severity,
  });
}
