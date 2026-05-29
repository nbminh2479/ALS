/**
 * POST /api/voice/comment
 *
 * Chức năng 2: Trợ lý viết bình luận bằng giọng nói (Voice-to-Comment).
 *
 * Luồng:
 *   Client gửi audio/text → Server Next.js → Gemini Live API (gemini-3.1-flash-live)
 *   → Gemini trả JSON → Server → Client
 *
 * Request body:
 *   { "audio": "<base64‑encoded PCM16 16kHz mono>" }
 *   OR
 *   { "text": "<ý chính bình luận>" }
 *
 * Response (200):
 *   { "intent": "comment", "content": "..." }
 *   OR
 *   { "intent": "comment", "content": "toxic_content" }
 */

import { NextRequest, NextResponse } from "next/server";
import { sendToLiveApi } from "../../../lib/gemini-live";
import {
  commentRateLimiter,
  TOXIC_COOLDOWN_MS,
} from "../../../lib/rate-limiter";

// ─── System instruction cho comment agent ──────────────────────────────────────
const SYSTEM_INSTRUCTION = `
Bạn là trợ lý AI viết bình luận cho ứng dụng ALS Learning — ứng dụng học kỹ năng sống qua audio dành cho người khiếm thị bẩm sinh.
NHIỆM VỤ:
Người dùng sẽ nói ý chính của bình luận bằng giọng nói (hoặc qua văn bản). Bạn cần:
1. Triển khai ý chính thành một bình luận hoàn chỉnh, lịch sự, mạch lạc.
2. Giới hạn tối đa 200 chữ tiếng Việt.
3. Giữ nguyên ý chính của người dùng, chỉ hoàn thiện câu cú và giọng văn.

CHÍNH SÁCH KIỂM DUYỆT NỘI DUNG (BẮT BUỘC):
Bạn phải từ chối tạo bình luận nếu phát hiện BẤT KỲ nội dung nào sau:
- Nói tục, chửi thề, lăng mạ hoặc xúc phạm danh dự cá nhân.
- Xúc phạm, bôi nhọ tổ chức, cơ quan.
- Kích động bạo lực, phân biệt đối xử.
- Nội dung khiêu dâm hoặc không phù hợp.
- Thông tin sai lệch cố ý (fake news).

QUY TẮC PHẢN HỒI:
- Nếu nội dung hợp lệ (an toàn):
  { "intent": "comment", "content": "<bình luận hoàn chỉnh>" }
- Nếu nội dung vi phạm chính sách (toxic):
  { "intent": "comment", "content": "toxic_content" }

CHỈ trả về JSON thuần, không giải thích, không markdown, không bao bọc trong code block.
`.trim();

// ─── Helpers ───────────────────────────────────────────────────────────────────

function clientIp(req: NextRequest): string {
  return (
    req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ??
    req.headers.get("x-real-ip") ??
    "unknown"
  );
}

// ─── POST handler ──────────────────────────────────────────────────────────────

export async function POST(req: NextRequest) {
  // Rate-limit
  const ip = clientIp(req);
  const rl = commentRateLimiter.check(ip);
  if (!rl.allowed) {
    return NextResponse.json(
      { error: "rate_limited", retryAfterMs: rl.retryAfterMs },
      { status: 429 }
    );
  }

  let body: { audio?: string; text?: string };
  try {
    body = await req.json();
  } catch {
    return NextResponse.json({ error: "invalid_json" }, { status: 400 });
  }

  const { audio, text } = body;
  if (!audio && !text) {
    return NextResponse.json(
      { error: "missing_input", message: "Provide 'audio' (base64 PCM16) or 'text'." },
      { status: 400 }
    );
  }

  try {
    // ── Gửi đến Gemini Live API qua server trung gian ──
    const inputForLive: { audio?: string; text?: string } = {};

    if (audio) {
      inputForLive.audio = audio;
    } else if (text) {
      inputForLive.text = `Người dùng nói ý chính: "${text}"\n\nHãy triển khai thành bình luận hoàn chỉnh theo quy tắc.`;
    }

    const rawResponse = await sendToLiveApi(SYSTEM_INSTRUCTION, inputForLive);

    // Parse JSON từ phản hồi Gemini
    let parsed: { intent?: string; content?: string };
    try {
      parsed = JSON.parse(rawResponse);
    } catch {
      const fenced = rawResponse.match(/```(?:json)?\s*([\s\S]*?)```/);
      if (fenced) {
        parsed = JSON.parse(fenced[1].trim());
      } else {
        throw new Error(`Gemini returned non-JSON: ${rawResponse.slice(0, 200)}`);
      }
    }

    const content = parsed.content ?? "";

    // Nếu toxic → áp dụng cooldown penalty
    if (content === "toxic_content") {
      commentRateLimiter.penalise(ip, TOXIC_COOLDOWN_MS);
    }

    return NextResponse.json({ intent: "comment", content });
  } catch (error: unknown) {
    console.error("[voice/comment] Error:", error);
    const message = error instanceof Error ? error.message : String(error);
    return NextResponse.json(
      { error: "server_error", message },
      { status: 500 }
    );
  }
}
