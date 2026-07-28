import { createClient } from "@/lib/supabase/client";

export interface AutoReplyConfig {
  isAutoReplyEnabled: boolean;
  autoReplyMode: "preset" | "ai_generated";
  presetReplies: string[];
}

/**
 * Xử lý Tự Động Trả Lời Bình Luận:
 * TUYỆT ĐỐI KHÔNG TỰ ĐỘNG TRẢ LỜI BÌNH LUẬN CỦA CHỦ KÊNH (TÁC GIẢ BÀI ĐỌC).
 * Chỉ tự động trả lời khi bình luận là của Học viên/Độc giả khác.
 */
export async function triggerAutoReplyIfNeeded({
  lessonId,
  lessonTitle,
  lessonDescription,
  creatorId,
  commenterId,
  commentId,
  commentContent,
}: {
  lessonId: string;
  lessonTitle: string;
  lessonDescription: string;
  creatorId: string;
  commenterId: string;
  commentId: string;
  commentContent: string;
}) {
  // NGUYÊN TẮC 1: TUYỆT ĐỐI KHÔNG TỰ ĐỘNG TRẢ LỜI BÌNH LUẬN CỦA CHỦ KÊNH
  if (!commenterId || !creatorId || commenterId === creatorId) {
    console.log("ℹ️ [AUTO-REPLY ENGINE] Bỏ qua vì bình luận là của chính Chủ Kênh.");
    return;
  }

  // NGUYÊN TẮC 2: KIỂM TRA BẢNG CẤU HÌNH XEM CÓ BẬT TRẢ LỜI TỰ ĐỘNG KHÔNG
  let config: AutoReplyConfig | null = null;
  try {
    const saved = localStorage.getItem(`als_auto_reply_config_${lessonId}`);
    if (saved) config = JSON.parse(saved);
  } catch (e) {
    console.error("Lỗi đọc cấu hình auto reply:", e);
  }

  if (!config || !config.isAutoReplyEnabled) {
    console.log("ℹ️ [AUTO-REPLY ENGINE] Trả lời tự động hiện đang TẮT.");
    return;
  }

  const supabase = createClient();
  let replyText = "";

  if (config.autoReplyMode === "preset" && config.presetReplies && config.presetReplies.length > 0) {
    // 1. Chế độ dùng Mẫu câu trả lời sẵn của Chủ kênh
    const randomIndex = Math.floor(Math.random() * config.presetReplies.length);
    replyText = config.presetReplies[randomIndex];
  } else {
    // 2. Chế độ AI Tự động sinh phản hồi bám sát bình luận học viên
    try {
      const res = await fetch("/api/lessons/ai-tutor", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          action: "comment_reply_assistant",
          lesson_title: lessonTitle,
          lesson_description: lessonDescription,
          user_comment_to_reply: commentContent,
        }),
      });
      const data = await res.json();
      if (data.agentResult?.reply_options && data.agentResult.reply_options.length > 0) {
        replyText = data.agentResult.reply_options[0].message;
      } else {
        replyText = "Cảm ơn bạn đã lắng nghe và đóng góp ý kiến cho bài đọc!";
      }
    } catch (err) {
      replyText = "Cảm ơn bạn rất nhiều vì đã lắng nghe và đồng hành cùng kênh!";
    }
  }

  if (!replyText) return;

  // NGUYÊN TẮC 3: ĐĂNG PHẢN HỒI TỰ ĐỘNG VÀO SUPABASE CSDL VỚI TƯ CÁCH CHỦ KÊNH
  try {
    await supabase.from("comments").insert({
      lesson_id: lessonId,
      user_id: creatorId,
      content: `[Phản hồi tự động] ${replyText}`,
      parent_comment_id: commentId,
    });
    console.log("🎉 [AUTO-REPLY ENGINE] Đã đăng câu trả lời tự động cho học viên!");
  } catch (e) {
    console.error("Lỗi đăng câu trả lời tự động:", e);
  }
}
