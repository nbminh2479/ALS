import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";
import { triggerAutoReplyIfNeeded } from "@/lib/autoReply";

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const { lessonId, content, parentCommentId, userId } = body;

    if (!lessonId || !content || !content.trim()) {
      return NextResponse.json({ error: "Thiếu nội dung bình luận hoặc lessonId" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    // 1. Kiểm tra bài học và lấy thông tin Chủ Kênh (creator_id)
    const { data: lesson, error: lessonErr } = await adminClient
      .from("lessons")
      .select("id, title, description, creator_id")
      .eq("id", lessonId)
      .single();

    if (lessonErr || !lesson) {
      return NextResponse.json({ error: "Không tìm thấy bài học trong CSDL" }, { status: 404 });
    }

    // 2. Xác định ID người đăng bình luận
    let commenterId = userId;
    if (!commenterId) {
      try {
        const supabaseServer = await createClient();
        const { data: { user } } = await supabaseServer.auth.getUser();
        commenterId = user?.id;
      } catch (e) {}
    }

    if (!commenterId) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    // 3. Kiểm tra khóa bình luận (banned)
    const { data: userProfile } = await adminClient
      .from("profiles")
      .select("is_comment_disabled, comment_banned_until")
      .eq("id", commenterId)
      .single();

    const isCommentBanned =
      userProfile?.is_comment_disabled ||
      (userProfile?.comment_banned_until && new Date(userProfile.comment_banned_until) > new Date());

    if (isCommentBanned) {
      return NextResponse.json(
        { error: "Tài khoản của bạn đã bị khóa chức năng bình luận do vi phạm." },
        { status: 403 }
      );
    }

    // 4. Đăng bình luận mới
    const { data: newComment, error: insertErr } = await adminClient
      .from("comments")
      .insert({
        lesson_id: lessonId,
        user_id: commenterId,
        content: content.trim(),
        parent_comment_id: parentCommentId || null,
      })
      .select()
      .single();

    if (insertErr || !newComment) {
      console.error("[API Create Comment Error]:", insertErr);
      return NextResponse.json({ error: insertErr?.message || "Lỗi lưu bình luận" }, { status: 500 });
    }

    console.log("📝 [SERVER API] Đã tạo bình luận mới thành công:", newComment.id);

    // 5. Tự động kích hoạt Auto-Reply trực tiếp trên Server!
    let autoReplyResult = null;
    try {
      autoReplyResult = await triggerAutoReplyIfNeeded({
        lessonId: lesson.id,
        lessonTitle: lesson.title || "",
        lessonDescription: lesson.description || "",
        creatorId: lesson.creator_id,
        commenterId: commenterId,
        commentId: newComment.id,
        parentCommentId: parentCommentId || null,
        commentContent: content.trim(),
      });
      console.log("🤖 [SERVER API - AUTO-REPLY RESULT]:", autoReplyResult);
    } catch (replyErr) {
      console.error("[API Create Comment AutoReply Error]:", replyErr);
    }

    return NextResponse.json({
      success: true,
      comment: newComment,
      autoReply: autoReplyResult,
    });
  } catch (err: any) {
    console.error("[API Create Comment Exception]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
