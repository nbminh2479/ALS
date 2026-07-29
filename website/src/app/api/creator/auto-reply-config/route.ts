import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";

export interface AutoReplyConfigData {
  isAutoReplyEnabled: boolean;
  autoReplyMode: "preset" | "ai_generated";
  presetReplies: string[];
  delayMinutes: number;
}

const DEFAULT_CONFIG: AutoReplyConfigData = {
  isAutoReplyEnabled: false,
  autoReplyMode: "preset",
  presetReplies: [
    "Cảm ơn bạn rất nhiều vì đã lắng nghe bài đọc! Chúc bạn học tập thật tốt và tràn đầy cảm hứng nhé! ❤️",
    "Cảm ơn ý kiến đóng góp tuyệt vời của bạn! Đừng quên theo dõi kênh để không bỏ lỡ các bài audio mới nhất nhé!",
    "Chào bạn, nếu có bất kỳ thắc mắc nào ở các mốc thời gian, hãy để lại bình luận để kênh hỗ trợ bạn ngay nhé!",
  ],
  delayMinutes: 2,
};

export async function GET(request: NextRequest) {
  try {
    const { searchParams } = new URL(request.url);
    const creatorId = searchParams.get("creator_id");

    if (!creatorId) {
      return NextResponse.json({ error: "Thiếu creator_id" }, { status: 400 });
    }

    const adminClient = createAdminClient();
    const { data: userData, error } = await adminClient.auth.admin.getUserById(creatorId);

    if (error || !userData?.user) {
      return NextResponse.json({ config: DEFAULT_CONFIG });
    }

    const savedConfig = userData.user.user_metadata?.auto_reply_config || DEFAULT_CONFIG;
    return NextResponse.json({ config: savedConfig });
  } catch (err: any) {
    console.error("[AutoReply Config API GET Error]:", err);
    return NextResponse.json({ config: DEFAULT_CONFIG });
  }
}

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const { creator_id, isAutoReplyEnabled, autoReplyMode, presetReplies, delayMinutes } = body;

    if (!creator_id) {
      return NextResponse.json({ error: "Thiếu creator_id" }, { status: 400 });
    }

    const adminClient = createAdminClient();
    const { data: userData } = await adminClient.auth.admin.getUserById(creator_id);

    const existingMetadata = userData?.user?.user_metadata || {};
    const updatedConfig: AutoReplyConfigData = {
      isAutoReplyEnabled: Boolean(isAutoReplyEnabled),
      autoReplyMode: autoReplyMode === "preset" ? "preset" : "ai_generated",
      presetReplies: Array.isArray(presetReplies) ? presetReplies : DEFAULT_CONFIG.presetReplies,
      delayMinutes: typeof delayMinutes === "number" ? Math.max(0, Math.min(60, delayMinutes)) : 2,
    };

    const { error: updateErr } = await adminClient.auth.admin.updateUserById(creator_id, {
      user_metadata: {
        ...existingMetadata,
        auto_reply_config: updatedConfig,
      },
    });

    if (updateErr) {
      return NextResponse.json({ error: updateErr.message }, { status: 500 });
    }

    return NextResponse.json({ success: true, config: updatedConfig });
  } catch (err: any) {
    console.error("[AutoReply Config API POST Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
