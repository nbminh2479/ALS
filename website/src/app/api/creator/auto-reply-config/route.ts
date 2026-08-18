import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";

export interface AutoReplyConfigData {
  isAutoReplyEnabled: boolean;
  autoReplyMode: "preset" | "ai_generated";
  presetReplies: string[];
  delayMinutes: number;
  allow_skip_quiz?: boolean;
}

const DEFAULT_CONFIG: AutoReplyConfigData = {
  isAutoReplyEnabled: false,
  autoReplyMode: "preset",
  presetReplies: [
    "Cảm ơn bạn rất nhiều vì đã lắng nghe bài đọc! Chúc bạn học tập thật tốt và tràn đầy cảm hứng nhé! ❤️",
    "Cảm ơn ý kiến đóng góp tuyệt vời của bạn! Đừng quên theo dõi kênh để không bỏ lỡ các bài audio mới nhất nhé!",
    "Chào bạn, nếu có bất kỳ thắc mắc nào ở các mốc thời gian, hãy để lại bình luận để kênh hỗ trợ bạn ngay nhé!",
  ],
  delayMinutes: 0,
  allow_skip_quiz: true,
};

export async function GET(request: NextRequest) {
  try {
    const { searchParams } = new URL(request.url);
    const lessonId = searchParams.get("lesson_id");
    const creatorId = searchParams.get("creator_id");

    const adminClient = createAdminClient();

    // 1. Thử lấy cấu hình riêng của bài học cụ thể từ bảng lessons
    if (lessonId) {
      const { data: lessonData } = await adminClient
        .from("lessons")
        .select("auto_reply_config")
        .eq("id", lessonId)
        .single();

      if (lessonData?.auto_reply_config) {
        return NextResponse.json({ config: lessonData.auto_reply_config });
      }
    }

    // 2. Fallback nếu chỉ truyền creator_id
    if (creatorId) {
      const { data: userData } = await adminClient.auth.admin.getUserById(creatorId);
      if (userData?.user?.user_metadata?.auto_reply_config) {
        return NextResponse.json({ config: userData.user.user_metadata.auto_reply_config });
      }
    }

    return NextResponse.json({ config: DEFAULT_CONFIG });
  } catch (err: any) {
    console.error("[AutoReply Config API GET Error]:", err);
    return NextResponse.json({ config: DEFAULT_CONFIG });
  }
}

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const {
      lesson_id,
      creator_id,
      isAutoReplyEnabled,
      autoReplyMode,
      presetReplies,
      delayMinutes,
      allow_skip_quiz,
    } = body;

    const adminClient = createAdminClient();

    let currentConfig: any = {};
    if (lesson_id) {
      const { data: currentLesson } = await adminClient
        .from("lessons")
        .select("auto_reply_config")
        .eq("id", lesson_id)
        .single();
      if (currentLesson?.auto_reply_config) {
        currentConfig = currentLesson.auto_reply_config;
      }
    }

    const updatedConfig: AutoReplyConfigData = {
      ...DEFAULT_CONFIG,
      ...currentConfig,
      ...(isAutoReplyEnabled !== undefined ? { isAutoReplyEnabled: Boolean(isAutoReplyEnabled) } : {}),
      ...(autoReplyMode !== undefined ? { autoReplyMode: autoReplyMode === "preset" ? "preset" : "ai_generated" } : {}),
      ...(presetReplies !== undefined ? { presetReplies: Array.isArray(presetReplies) ? presetReplies : DEFAULT_CONFIG.presetReplies } : {}),
      ...(delayMinutes !== undefined ? { delayMinutes: typeof delayMinutes === "number" ? Math.max(0, Math.min(60, delayMinutes)) : 0 } : {}),
      ...(allow_skip_quiz !== undefined ? { allow_skip_quiz: Boolean(allow_skip_quiz) } : {}),
    };

    console.log(`[CONFIG API] 💾 Updating config for Lesson ${lesson_id}:`, JSON.stringify(updatedConfig));

    // 1. Lưu cấu hình riêng cho Bài Audio cụ thể (bảng lessons.auto_reply_config)
    if (lesson_id) {
      const { error: lessonUpdateErr } = await adminClient
        .from("lessons")
        .update({ auto_reply_config: updatedConfig })
        .eq("id", lesson_id);

      if (lessonUpdateErr) {
        console.error("❌ Lỗi lưu auto_reply_config vào bảng lessons:", lessonUpdateErr);
      } else {
        console.log(`✅ [CONFIG API] Successfully saved auto_reply_config for lesson ${lesson_id}`);
      }
    }

    // 2. Lưu đồng bộ làm fallback cho Creator
    if (creator_id) {
      const { data: userData } = await adminClient.auth.admin.getUserById(creator_id);
      const existingMetadata = userData?.user?.user_metadata || {};
      await adminClient.auth.admin.updateUserById(creator_id, {
        user_metadata: {
          ...existingMetadata,
          auto_reply_config: updatedConfig,
        },
      });
    }

    return NextResponse.json({ success: true, config: updatedConfig });
  } catch (err: any) {
    console.error("[AutoReply Config API POST Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
