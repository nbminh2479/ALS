/**
 * POST /api/voice/navigate
 *
 * Chức năng 1: Điều hướng Tab bằng giọng nói (Voice Navigation).
 *
 * Luồng:
 *   Client gửi audio/text → Server Next.js → Gemini Live API (gemini-3.1-flash-live)
 *   → Gemini trả JSON → Server → Client
 *
 * Request body:
 *   { "audio": "<base64‑encoded PCM16 16kHz mono>" }
 *   OR
 *   { "text": "<transcript của lệnh giọng nói>" }
 *
 * Response (200):
 *   { "intent": "navigate"|"next"|"previous"|"pause", "target": "..." }
 */

import { NextRequest, NextResponse } from "next/server";
import {
  sendToLiveApi,
  VALID_SCREENS,
  SCREEN_ALIASES,
} from "../../../lib/gemini-live";
import { navigateRateLimiter } from "../../../lib/rate-limiter";

// ─── System instruction cho navigation agent ──────────────────────────────────
const SYSTEM_INSTRUCTION = `
Bạn là một AI Agent điều hướng cho ứng dụng di động ALS Learning — ứng dụng học kỹ năng sống qua âm thanh (audio/video) dành cho người khiếm thị.

NHIỆM VỤ: Phân tích câu nói của người dùng và trả về một JSON duy nhất để điều hướng ứng dụng hoặc xử lý chọn đáp án bài trắc nghiệm (quiz).

DANH SÁCH MÀN HÌNH HỢP LỆ (target):
- home_tab         : Trang chủ
- favorite_tab     : Yêu thích
- channel_tab      : Kênh nội dung
- history_tab      : Lịch sử nghe
- profile_tab      : Tài khoản / Hồ sơ cá nhân
- notification_tab : Thông báo
- settings_tab     : Cài đặt
- search_tab       : Tìm kiếm
- lesson_tab       : Bài học
- quiz_tab         : Bài kiểm tra
- playlist_tab     : Danh sách phát

CÁC HÀNH ĐỘNG ĐIỀU KHIỂN ÂM THANH (AUDIO/VIDEO/BÀI GIẢNG):
Chú ý: Người dùng có thể gọi audio bằng nhiều từ khác nhau như: "âm thanh", "đoạn âm thanh", "video", "bài giảng", "bài", "clip", "truyện", v.v. Tất cả đều ám chỉ nội dung đang phát.
- intent "next"     : Chuyển sang bài tiếp theo, đoạn kế tiếp, bài kế tiếp, next video...
- intent "previous" : Quay lại bài trước đó, đoạn vừa nãy, bài cũ, video trước...
- intent "forward"  : Tua tới, tua nhanh, tiến tới một chút (ví dụ tua 10 giây).
- intent "rewind"   : Tua lui, tua lại, lùi lại một chút (ví dụ lùi 10 giây).
- intent "pause"    : Tạm dừng phát, dừng lại, tắt nhạc, ngưng.

CÁC HÀNH ĐỘNG LÀM BÀI TRẮC NGHIỆM (QUIZ):
Áp dụng khi người dùng đang ở giao diện làm bài kiểm tra trắc nghiệm:
- intent "select_option" : Người dùng muốn chọn một đáp án trắc nghiệm. 
                           Trường "target" sẽ lưu chỉ số đáp án từ "0" đến "3" tương ứng:
                           * Bất kỳ câu nào chứa "đáp án A", "chọn A", "câu A", "chọn đáp án A", "đáp án ây", "chọn ây", "câu ây", "đáp án một", "đáp án 1", "chọn 1", "chọn một", "đáp án là 1" -> target: "0"
                           * Bất kỳ câu nào chứa "đáp án B", "chọn B", "câu B", "chọn đáp án B", "đáp án bê", "chọn bê", "câu bê", "đáp án hai", "đáp án 2", "chọn 2", "chọn hai", "đáp án là 2" -> target: "1"
                           * Bất kỳ câu nào chứa "đáp án C", "chọn C", "câu C", "chọn đáp án C", "đáp án xê", "đáp án sê", "chọn xê", "chọn sê", "câu xê", "đáp án ba", "đáp án 3", "chọn 3", "chọn ba", "đáp án là 3" -> target: "2"
                           * Bất kỳ câu nào chứa "đáp án D", "chọn D", "câu D", "chọn đáp án D", "đáp án dê", "chọn dê", "câu dê", "đáp án bốn", "đáp án 4", "chọn 4", "chọn bốn", "đáp án là 4" -> target: "3"
- intent "skip_question" : Người dùng muốn bỏ qua câu hiện tại (ví dụ: "bỏ qua câu này", "bỏ qua", "bỏ", v.v.). Trường "target" là "".
- intent "repeat_question": Người dùng muốn nghe lại câu hỏi (ví dụ: "đọc lại câu hỏi", "nghe lại", "đọc lại", v.v.). Trường "target" là "".

QUY TẮC:
1. Nếu người dùng yêu cầu chuyển đến một màn hình trong danh sách trên, trả về:
   { "intent": "navigate", "target": "<tên target>" }
2. Nếu người dùng yêu cầu điều khiển trình phát (next, previous, forward, rewind, pause), trả về:
   { "intent": "<tên intent điều khiển>", "target": "" }
3. Nếu người dùng ra lệnh tương tác Quiz (chọn đáp án, bỏ qua, đọc lại), trả về intent tương ứng như đã mô tả và target tương ứng.
4. Nếu màn hình yêu cầu KHÔNG tồn tại, trả về:
   { "intent": "navigate", "target": "not_exists" }
5. CHỈ trả về JSON thuần, không giải thích, không markdown.
`.trim();

// ─── Helpers ───────────────────────────────────────────────────────────────────

function normaliseTarget(raw: string): string {
  if (!raw || raw === "not_exists") return "not_exists";
  const lower = raw.toLowerCase().trim();
  if (SCREEN_ALIASES[lower]) return SCREEN_ALIASES[lower];
  if (lower.endsWith("_tab")) {
    const base = lower.replace(/_tab$/, "");
    if (VALID_SCREENS.has(base)) return lower;
  }
  if (VALID_SCREENS.has(lower)) return `${lower}_tab`;
  return "not_exists";
}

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
  const rl = navigateRateLimiter.check(ip);
  if (!rl.allowed) {
    return NextResponse.json(
      { error: "rate_limited", retryAfterMs: rl.retryAfterMs },
      { status: 429 }
    );
  }

  let body: { audio?: string; text?: string; context?: string };
  try {
    body = await req.json();
  } catch {
    return NextResponse.json({ error: "invalid_json" }, { status: 400 });
  }

  const { audio, text, context } = body;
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
      inputForLive.text = `Người dùng nói: "${text}"\n\nPhân tích và trả JSON điều hướng.`;
    }

    console.log("[voice/navigate] Input context:", context);
    const rawResponse = await sendToLiveApi(SYSTEM_INSTRUCTION, inputForLive, context);
    console.log("[voice/navigate] Raw Response from Gemini:", rawResponse);

    // Parse JSON từ phản hồi Gemini
    let parsed: { intent?: string; target?: string };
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

    const intent = parsed.intent ?? "navigate";
    const target = intent === "navigate" ? normaliseTarget(parsed.target ?? "") : (parsed.target ?? "").toString();
    console.log("[voice/navigate] Final Parsed -> Intent:", intent, "Target:", target);

    return NextResponse.json({ intent, target });
  } catch (error: unknown) {
    console.error("[voice/navigate] Error:", error);
    const message = error instanceof Error ? error.message : String(error);
    return NextResponse.json(
      { error: "server_error", message },
      { status: 500 }
    );
  }
}
