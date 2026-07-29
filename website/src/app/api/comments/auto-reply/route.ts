import { NextRequest, NextResponse } from "next/server";
import { triggerAutoReplyIfNeeded } from "@/lib/autoReply";

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const {
      lessonId,
      lessonTitle,
      lessonDescription,
      creatorId,
      commenterId,
      commentId,
      parentCommentId,
      commentContent,
    } = body;

    console.log("📡 [SERVER AUTO-REPLY API] Nhận yêu cầu:", {
      lessonId,
      creatorId,
      commenterId,
      commentId,
      parentCommentId,
    });

    if (!lessonId || !creatorId || !commenterId || !commentId) {
      return NextResponse.json(
        { error: "Thiếu tham số dữ liệu cần thiết cho Auto-Reply" },
        { status: 400 }
      );
    }

    const result = await triggerAutoReplyIfNeeded({
      lessonId,
      lessonTitle: lessonTitle || "",
      lessonDescription: lessonDescription || "",
      creatorId,
      commenterId,
      commentId,
      parentCommentId,
      commentContent: commentContent || "",
    });

    console.log("🤖 [SERVER AUTO-REPLY ENGINE KẾT QUẢ]:", result);

    return NextResponse.json({ success: true, result });
  } catch (err: any) {
    console.error("[API Auto-Reply Error]:", err);
    return NextResponse.json(
      { error: err.message || "Lỗi hệ thống khi tự động phản hồi bình luận" },
      { status: 500 }
    );
  }
}
