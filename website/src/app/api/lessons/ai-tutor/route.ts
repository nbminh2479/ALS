import { generateAITutorReply, runCreatorAgent } from "@/lib/gemini";
import { NextResponse } from "next/server";

export async function POST(request: Request) {
  try {
    const body = await request.json();
    const {
      action,
      lesson_title,
      lesson_description,
      duration,
      quiz_questions,
      full_transcript,
      existing_questions,
      audio_content,
      user_comment_to_reply,
      preferred_tone,
      metadata_payload,
      current_timestamp,
      user_question,
      chat_history,
    } = body;

    // Xử lý các tác vụ thực thi tự động của AI Creator Agent (Trả về định dạng JSON cấu trúc)
    if (
      action === "auto_segments_quiz" ||
      action === "analyze_audience_quiz" ||
      action === "seo_enhancer" ||
      action === "comment_reply_assistant" ||
      action === "audio_stats_summary"
    ) {
      console.log("=================================================");
      console.log("🎙️ [SERVER API ROUTE] KHỞI CHẠY AI CREATOR AGENT:");
      console.log("📌 Action:", action);
      console.log("=================================================");

      const agentResult = await runCreatorAgent(
        action,
        lesson_title || "",
        lesson_description || "",
        Number(duration) || 180,
        quiz_questions || [],
        full_transcript || "",
        existing_questions || [],
        audio_content || undefined,
        user_comment_to_reply || "",
        preferred_tone || "",
        metadata_payload || undefined
      );

      if (!agentResult) {
        return NextResponse.json({ error: "AI Agent chưa thể xử lý yêu cầu này lúc này." }, { status: 500 });
      }

      return NextResponse.json({ success: true, agentResult });
    }

    // Xử lý câu hỏi chat hỏi đáp thông thường nếu không truyền action creator
    if (!user_question) {
      return NextResponse.json({ error: "Thiếu thông tin yêu cầu xử lý" }, { status: 400 });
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
    console.error("[AI Creator Agent API Error]:", error);
    return NextResponse.json(
      { error: error.message || "Không thể kết nối với AI Agent lúc này." },
      { status: 500 }
    );
  }
}
