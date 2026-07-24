import { generateAITutorReply } from "@/lib/gemini";
import { NextResponse } from "next/server";

export async function POST(request: Request) {
  try {
    const { lesson_title, lesson_description, current_timestamp, user_question, chat_history } = await request.json();

    if (!user_question) {
      return NextResponse.json({ error: "Thiếu câu hỏi của người học" }, { status: 400 });
    }

    const replyText = await generateAITutorReply(
      lesson_title,
      lesson_description,
      current_timestamp,
      user_question,
      chat_history
    );

    return NextResponse.json({ success: true, reply: replyText });
  } catch (error: any) {
    console.error("[AI Tutor API Error]:", error);
    return NextResponse.json(
      { error: error.message || "Không thể kết nối với Trợ lý AI lúc này." },
      { status: 500 }
    );
  }
}
