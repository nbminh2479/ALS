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
  // Không trả lời các bình luận con / reply-thread để tránh làm rác luồng trò chuyện
  if (parentCommentId) {
    console.log("ℹ️ [AUTO-REPLY ENGINE] Bỏ qua vì đây là bình luận con (Nested reply).");
    return;
  }

  // NGUYÊN TẮC 2: TUYỆT ĐỐI KHÔNG TỰ ĐỘNG TRẢ LỜI BÌNH LUẬN CỦA CHỦ KÊNH
  if (!commenterId || !creatorId || commenterId === creatorId) {
    console.log("ℹ️ [AUTO-REPLY ENGINE] Bỏ qua vì bình luận là của chính Chủ Kênh.");
    return;
  }

  const adminClient = createAdminClient();

  // NGUYÊN TẮC 3: MỖI BÌNH LUẬN GỐC CHỈ TRẢ LỜI TỐI ĐA 1 LẦN
  // Kiểm tra xem Chủ Kênh đã từng trả lời bình luận gốc này chưa
  try {
    const { data: existingReplies } = await adminClient
      .from("comments")
      .select("id")
      .eq("parent_comment_id", commentId)
      .eq("user_id", creatorId)
      .limit(1);

    if (existingReplies && existingReplies.length > 0) {
      console.log("ℹ️ [AUTO-REPLY ENGINE] Bỏ qua vì Chủ Kênh đã trả lời bình luận gốc này trước đó.");
      return;
    }
  } catch (e) {
    console.warn("[AUTO-REPLY ENGINE] Lỗi kiểm tra lịch sử trả lời:", e);
  }

  // NGUYÊN TẮC 4: TẢI CẤU HÌNH CỦA KÊNH TỪ DATABASE SUPABASE (User Metadata / API)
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
    return;
  }

  // NGUYÊN TẮC 5: TÍNH THỜI GIAN TRỄ TỰ NHIÊN (Delay Minutes) GIỐNG FACEBOOK / TIKTOK
  const delayMs = (config.delayMinutes || 0) * 60 * 1000;

  const executeReply = async () => {
    try {
      // Kiểm tra lại lần nữa trước khi đăng (trường hợp Chủ Kênh đã tự tay trả lời thủ công trong lúc chờ)
      const { data: manualReplyCheck } = await adminClient
        .from("comments")
        .select("id")
        .eq("parent_comment_id", commentId)
        .eq("user_id", creatorId)
        .limit(1);

      if (manualReplyCheck && manualReplyCheck.length > 0) {
        console.log("ℹ️ [AUTO-REPLY ENGINE] Chủ Kênh đã trả lời thủ công trong lúc chờ, hủy tự động rep.");
        return;
      }

      let replyText = "";
      const defaultReplies = [
        "Cảm ơn bạn rất nhiều vì đã lắng nghe bài đọc! Chúc bạn học tập thật tốt và tràn đầy cảm hứng nhé! ❤️",
        "Cảm ơn ý kiến đóng góp tuyệt vời của bạn! Đừng quên theo dõi kênh để không bỏ lỡ các bài audio mới nhất nhé!",
        "Chào bạn, nếu có bất kỳ thắc mắc nào ở các mốc thời gian, hãy để lại bình luận để kênh hỗ trợ bạn ngay nhé!",
      ];
      const availableReplies = (config.presetReplies && config.presetReplies.length > 0) ? config.presetReplies : defaultReplies;
      const randomIndex = Math.floor(Math.random() * availableReplies.length);
      replyText = availableReplies[randomIndex];

      if (!replyText) return;

      // NGUYÊN TẮC 6: ĐĂNG PHẢN HỒI VÀO BẢNG COMMENTS VỚI TƯ CÁCH CHỦ KÊNH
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

        // Gửi thông báo cho Độc giả
        await adminClient.from("notifications").insert({
          user_id: commenterId,
          type: "comment_reply",
          title: "Kênh đã trả lời bình luận của bạn",
          body: `Chủ kênh vừa phản hồi: "${replyText.slice(0, 80)}..."`,
          data: { lesson_id: lessonId, comment_id: insertedComment.id },
        });
      }
    } catch (err) {
      console.error("[AUTO-REPLY ENGINE Execution Error]:", err);
    }
  };

  if (delayMs <= 0) {
    console.log("⚡ [AUTO-REPLY ENGINE] Phản hồi ngay lập tức (Delay = 0m).");
    await executeReply();
  } else {
    console.log(`⏳ [AUTO-REPLY ENGINE] Đã lên lịch phản hồi tự động sau ${config.delayMinutes} phút.`);
    setTimeout(executeReply, delayMs);
  }
}
