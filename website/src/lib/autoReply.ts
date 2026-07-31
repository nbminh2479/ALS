import { createAdminClient } from "@/lib/supabase/admin";

export interface AutoReplyConfig {
  isAutoReplyEnabled: boolean;
  autoReplyMode: "preset" | "ai_generated";
  presetReplies: string[];
  delayMinutes: number;
}

/**
 * Xử lý Tự Động Trả Lời Bình Luận Của Kênh (Chuẩn Cơ Chế Facebook / TikTok Auto-Reply):
 * 1. TUYỆT ĐỐI KHÔNG tự động trả lời bình luận con (nested replies). CHỈ trả lời Bình luận Gốc (top-level comment).
 * 2. TUYỆT ĐỐI KHÔNG tự động trả lời bình luận của chính Chủ Kênh.
 * 3. Mỗi bình luận gốc CHỈ nhận tối đa 01 phản hồi tự động duy nhất từ Chủ Kênh.
 * 4. Hỗ trợ thời gian trễ tự nhiên (Delay Minutes) 1-3 phút như người thật đăng bài.
 */
export async function triggerAutoReplyIfNeeded({
  lessonId,
  lessonTitle,
  lessonDescription,
  creatorId,
  commenterId,
  commentId,
  parentCommentId,
  commentContent,
}: {
  lessonId: string;
  lessonTitle: string;
  lessonDescription: string;
  creatorId: string;
  commenterId: string;
  commentId: string;
  parentCommentId?: string | null;
  commentContent: string;
}) {
  // NGUYÊN TẮC 1: CHỈ TRẢ LỜI BÌNH LUẬN GỐC (parent_comment_id === null/undefined)
  if (parentCommentId) {
    console.log("ℹ️ [AUTO-REPLY ENGINE] Bỏ qua vì đây là bình luận con (Nested reply).");
    return { status: "skipped", reason: "Bỏ qua vì đây là bình luận con (Nested reply)" };
  }

  // NGUYÊN TẮC 2: KIỂM TRA ĐẦY ĐỦ THÔNG TIN BÌNH LUẬN VÀ BỎ QUA NẾU LÀ CHÍNH CHỦ KÊNH
  if (!commenterId || !creatorId) {
    console.log("ℹ️ [AUTO-REPLY ENGINE] Bỏ qua vì thiếu commenterId hoặc creatorId.");
    return { status: "skipped", reason: "Thiếu commenterId hoặc creatorId" };
  }

  if (commenterId === creatorId) {
    console.log("ℹ️ [AUTO-REPLY ENGINE] Bỏ qua vì đây là bình luận của chính Chủ Kênh.");
    return { status: "skipped", reason: "Bỏ qua vì đây là bình luận của chính Chủ Kênh" };
  }

  const adminClient = createAdminClient();

  // NGUYÊN TẮC 3: MỖI BÌNH LUẬN GỐC CHỈ TRẢ LỜI TỐI ĐA 1 LẦN
  try {
    const { data: existingReplies } = await adminClient
      .from("comments")
      .select("id")
      .eq("parent_comment_id", commentId)
      .eq("user_id", creatorId)
      .limit(1);

    if (existingReplies && existingReplies.length > 0) {
      console.log("ℹ️ [AUTO-REPLY ENGINE] Bỏ qua vì Chủ Kênh đã trả lời bình luận gốc này trước đó.");
      return { status: "skipped", reason: "Chủ Kênh đã trả lời bình luận gốc này trước đó" };
    }
  } catch (e) {
    console.warn("[AUTO-REPLY ENGINE] Lỗi kiểm tra lịch sử trả lời:", e);
  }

  // NGUYÊN TẮC 4: TẢI CẤU HÌNH CỦA KÊNH TỪ DATABASE SUPABASE (User Metadata)
  let config: AutoReplyConfig | null = null;
  try {
    const { data: userData } = await adminClient.auth.admin.getUserById(creatorId);
    if (userData?.user?.user_metadata?.auto_reply_config) {
      config = userData.user.user_metadata.auto_reply_config;
    }
  } catch (e) {
    console.warn("[AUTO-REPLY ENGINE] Lỗi đọc cấu hình từ Supabase DB:", e);
  }

  if (!config || !config.isAutoReplyEnabled) {
    console.log("ℹ️ [AUTO-REPLY ENGINE] Trả lời tự động của Kênh hiện đang TẮT.");
    return { status: "disabled", reason: "Tính năng Trả lời tự động của Kênh hiện đang TẮT trong Cài đặt Kênh" };
  }

  const defaultReplies = [
    "Cảm ơn bạn rất nhiều vì đã lắng nghe bài đọc! Chúc bạn học tập thật tốt và tràn đầy cảm hứng nhé! ❤️",
    "Cảm ơn ý kiến đóng góp tuyệt vời của bạn! Đừng quên theo dõi kênh để không bỏ lỡ các bài audio mới nhất nhé!",
    "Chào bạn, nếu có bất kỳ thắc mắc nào ở các mốc thời gian, hãy để lại bình luận để kênh hỗ trợ bạn ngay nhé!",
  ];
  const availableReplies = (config.presetReplies && config.presetReplies.length > 0) ? config.presetReplies : defaultReplies;
  const randomIndex = Math.floor(Math.random() * availableReplies.length);
  const replyText = availableReplies[randomIndex];

  if (!replyText) return { status: "skipped", reason: "Không tìm thấy nội dung mẫu trả lời" };

  const executeReply = async () => {
    try {
      const { data: manualReplyCheck } = await adminClient
        .from("comments")
        .select("id")
        .eq("parent_comment_id", commentId)
        .eq("user_id", creatorId)
        .limit(1);

      if (manualReplyCheck && manualReplyCheck.length > 0) {
        console.log("ℹ️ [AUTO-REPLY ENGINE] Chủ Kênh đã trả lời thủ công trong lúc chờ, hủy tự động rep.");
        return null;
      }

      const { data: insertedComment } = await adminClient
        .from("comments")
        .insert({
          lesson_id: lessonId,
          user_id: creatorId,
          content: replyText,
          parent_comment_id: commentId,
        })
        .select("id")
        .single();

      if (insertedComment) {
        console.log("🎉 [AUTO-REPLY ENGINE] Đã tự động đăng phản hồi cho bình luận gốc!");

        await adminClient.from("notifications").insert({
          user_id: commenterId,
          type: "comment_reply",
          title: "Kênh đã trả lời bình luận của bạn",
          body: `Chủ kênh vừa phản hồi: "${replyText.slice(0, 80)}..."`,
          data: { lesson_id: lessonId, comment_id: insertedComment.id },
        });
      }
      return insertedComment;
    } catch (err) {
      console.error("[AUTO-REPLY ENGINE Execution Error]:", err);
      return null;
    }
  };

  const delayMs = (config.delayMinutes || 0) * 60 * 1000;
  if (delayMs <= 0) {
    console.log("⚡ [AUTO-REPLY ENGINE] Phản hồi ngay lập tức (Delay = 0m).");
    const inserted = await executeReply();
    return { status: "executed", delay: 0, comment: inserted };
  } else {
    console.log(`⏳ [AUTO-REPLY ENGINE] Đã lên lịch phản hồi tự động sau ${config.delayMinutes} phút.`);
    setTimeout(executeReply, delayMs);
    return { status: "scheduled", delayMinutes: config.delayMinutes };
  }
}
