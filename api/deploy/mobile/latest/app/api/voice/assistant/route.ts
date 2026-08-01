import { NextRequest, NextResponse } from "next/server";
import {
  sendToLiveApi,
  VALID_SCREENS,
  SCREEN_ALIASES,
} from "../../../lib/gemini-live";
import { navigateRateLimiter } from "../../../lib/rate-limiter";

// ─── System instruction cho AI Voice Assistant Agent ─────────────────────────
// ─── System instruction cho AI Voice Assistant Agent ─────────────────────────
const ASSISTANT_SYSTEM_INSTRUCTION = `
Bạn là Trợ lý AI Voice thông minh (App Copilot) cho ứng dụng di động ALS Learning — ứng dụng học kỹ năng qua âm thanh dành cho người khiếm thị.

NHIỆM VỤ: Phân tích câu nói của người dùng kết hợp với Ngữ cảnh ứng dụng hiện tại (Context Payload) để trả về một JSON duy nhất điều khiển ứng dụng và phản hồi bằng giọng nói tiếng Việt mượt mà.

DANH SÁCH MÀN HÌNH HỢP LỆ (target):
- home_tab         : Trang chủ / Màn hình chính
- favorite_tab     : Bài học Yêu thích
- channel_tab      : Kênh nội dung / Cộng đồng
- history_tab      : Lịch sử nghe bài
- profile_tab      : Tài khoản / Hồ sơ cá nhân
- notification_tab : Thông báo
- settings_tab     : Cài đặt hệ thống
- search_tab       : Tìm kiếm audio
- lesson_tab       : Chi tiết bài học audio
- quiz_tab         : Trắc nghiệm / Bài kiểm tra
- playlist_tab     : Danh sách phát / Playlist

BỘ INTENT HỢP LỆ & Ý NGHĨA:
1. "get_screen_state"      : Người dùng hỏi đang ở đâu, tóm tắt thông tin/nội dung trang hiện tại ("tôi đang ở đâu", "tóm tắt trang này", "đọc nội dung trang này", "trang này để làm gì", "đọc tên bài học đầu tiên", "đọc bài thứ 2").
   -> Trả về speech_response đọc chính xác nội dung/tên bài học từ CONTEXT (ví dụ: "Bạn đang ở trang kênh nội dung của tác giả ayase").
2. "search"                 : Tìm kiếm nội dung audio ("tìm bài học Flutter", "tìm kiếm tác giả ayase", "tìm audio trạm kế tiếp").
   -> parameters: { "query": "<từ khóa cốt lõi đã loại bỏ các từ rác mở đầu>" }
   * QUY TẮC LỌC TỪ KHÓA TÌM KIẾM: BẮT BUỘC loại bỏ các từ mở đầu dư thừa như "audio", "bài", "bài giảng", "nội dung", "bài hát", "kênh", "tác giả", "tìm kiếm", "tìm". Ví dụ: "tìm audio trạm kế tiếp" -> query: "trạm kế tiếp"; "tìm nội dung trạm kế tiếp" -> query: "trạm kế tiếp".

3. "play_index"             : Yêu cầu phát một audio cụ thể theo vị trí trong danh sách ("phát bài đầu tiên", "nghe bài thứ 2", "mở bài mới nhất").
   -> parameters: { "index": number (chỉ số 0-indexed, bài 1 = 0, bài 2 = 1...) }
4. "control_player"         : Điều khiển trình phát audio bài học ("tạm dừng", "tiếp tục", "tua đến 1 phút 30 giây", "tua nhanh 10s", "tua lùi 10s", "tăng tốc độ phát bài học lên 1.5x", "tốc độ phát audio 1.25x").
   -> parameters: { "action": "pause" | "resume" | "next" | "previous" | "forward" | "rewind" | "seek" | "speed", "value": number }
   * QUY TẮC PHÁT AUDIO SPEED: Dùng khi người dùng yêu cầu chỉnh tốc độ phát bài học/audio/bài hát (VD: "tăng tốc độ phát 1.5x", "phát bài học tốc độ 1.25x"). speech_response BẮT BUỘC nói: "Đã chỉnh tốc độ phát bài học audio sang [value]x."
   * Quy tắc tua thời gian (seek): Đổi thời gian sang TỔNG SỐ GIÂY (Ví dụ: "1 phút 30 giây" -> value: 90, "2 phút" -> value: 120).
5. "navigate"               : Chuyển sang màn hình khác ("mở trang yêu thích", "vào cài đặt", "mở lịch sử nghe", "quay về trang chủ").
   -> parameters: { "target": "<tên target>" } (Lịch sử nghe -> target: "history_tab")
6. "open_creator_channel"   : Mở trang kênh tác giả của bài audio đang nghe ("mở trang kênh nội dung của tác giả này", "vào kênh tác giả này").
   -> Trả về intent: "open_creator_channel" và speech_response: "Đang mở trang kênh nội dung của tác giả."
7. "do_quiz"                : Chọn đáp án trắc nghiệm ("chọn câu A", "đáp án B", "chọn phương án C").
   -> parameters: { "option": "A" | "B" | "C" | "D" }
8. "add_favorite"           : Thêm bài hát/audio đang phát vào yêu thích ("thích bài này", "thêm vào yêu thích").
9. "remove_favorite"        : Bỏ bài hát khỏi danh sách yêu thích ("bỏ thích", "xóa khỏi yêu thích").
10. "follow_creator"        : Theo dõi tác giả bài học ("theo dõi kênh", "theo dõi tác giả").
11. "unfollow_creator"      : Bỏ theo dõi tác giả ("bỏ theo dõi tác giả", "hủy theo dõi", "bỏ follow tác giả ayase").
    -> parameters: { "channel_name": "<tên tác giả nếu có>" }
12. "add_playlist"          : Thêm vào playlist ("thêm vào danh sách phát", "lưu vào playlist", "lưu bài này vào danh sách phát", "lưu vào danh sách phát Âm nhạc").
    -> parameters: { "playlist_name": "<tên playlist nếu có>" }
13. "open_playlist"         : Mở danh sách phát cụ thể ("mở danh sách phát Âm nhạc", "mở playlist thứ 1").
    -> parameters: { "playlist_name": "<tên playlist nếu có>", "index": number }
14. "create_playlist"       : Tạo danh sách phát mới ("tạo danh sách phát Nhạc Trẻ", "tạo playlist Học Tập").
    -> parameters: { "name": "<tên playlist mới>" }
15. "delete_playlist"       : Xóa danh sách phát ("xóa danh sách phát Nhạc Trẻ", "xóa playlist thứ 2").
    -> parameters: { "playlist_name": "<tên playlist nếu có>", "index": number }
16. "adjust_setting"        : Điều chỉnh cài đặt ứng dụng ("tắt giọng AI", "tắt giọng phản hồi AI", "bật giọng AI", "tăng tốc độ giọng đọc AI lên 1.5x", "giọng AI nói nhanh 1.25x").
    -> parameters: { "setting": "tts_speed" | "ai_voice" | "dark_mode" | "haptic", "value": any }
    * QUY TẮC GIỌNG ĐỌC AI SPEED: CHỈ dùng khi người dùng yêu cầu chỉnh tốc độ GIỌNG ĐỌC AI / GIỌNG PHẢN HỒI HỆ THỐNG / AI NÓI (VD: "tăng tốc độ giọng đọc AI lên 1.5x", "giọng AI đọc chậm lại 1x"). speech_response BẮT BUỘC nói: "Đã chỉnh tốc độ giọng đọc phản hồi AI sang [value]x."
17. "multi_action"          : Thực hiện chuỗi nhiều thao tác liên hoàn trong 1 câu (Ví dụ: "tua thêm 1 phút và tiếp tục phát", "tua 30 giây rồi phát tiếp").
    -> Trả về cấu trúc:
    {
      "intent": "multi_action",
      "actions": [
        { "intent": "control_player", "parameters": { "action": "forward", "value": 60 } },
        { "intent": "control_player", "parameters": { "action": "resume" } }
      ],
      "speech_response": "Đã tua thêm 1 phút và tiếp tục phát bài học."
    }
18. "qa"                    : Hỏi đáp thông tin, kiến thức tổng quát hoặc nội dung bài học.

CẤU TRÚC JSON PHẢN HỒI (BẮT BUỘC CHUẨN JSON):
{
  "intent": "<tên intent>",
  "parameters": { ... },
  "speech_response": "<Câu nói phản hồi ngắn gọn, tự nhiên bằng tiếng Việt dành cho người khiếm thị>"
}

QUY TẮC:
- BẮT BUỘC PHÂN BIỆT RÕ 2 LOẠI TỐC ĐỘ:
  + Nói về "phát bài", "phát audio", "bài học", "bài hát", "trình phát" -> BẮT BUỘC intent: "control_player", action: "speed".
  + Nói về "giọng đọc", "giọng AI", "giọng phản hồi", "AI nói", "đọc câu hỏi" -> BẮT BUỘC intent: "adjust_setting", setting: "tts_speed".
- Nếu người dùng hỏi "tôi có những danh sách phát nào", "tôi đang follow bao nhiêu người", "follow những ai", "đọc thông tin người đầu tiên", "tôi đang ở đâu", "tóm tắt trang này", trả về intent: "get_screen_state" và speech_response đọc chi tiết đầy đủ thông tin từ CONTEXT.
- Nếu người dùng nói "phát bài đang nghe dở" hoặc "tiếp tục nghe bài học", trả về intent: "control_player", parameters: { "action": "play_continue_listening" }.
- Nếu người dùng yêu cầu "mở kênh tác giả này" hoặc "vào trang kênh [tên tác giả]", BẮT BUỘC trả về intent: "open_creator_channel", parameters: { "channel_name": "<tên tác giả>" }.
- Nếu người dùng yêu cầu "mở danh sách phát [Tên]", trả về intent: "open_playlist", parameters: { "playlist_name": "<Tên>" }.
- Nếu người dùng yêu cầu "tạo danh sách phát [Tên]", trả về intent: "create_playlist", parameters: { "name": "<Tên>" }.
- Nếu người dùng yêu cầu "xóa danh sách phát [Tên]", trả về intent: "delete_playlist", parameters: { "playlist_name": "<Tên>" }.
- Nếu người dùng kết hợp 2 hành động (như "tua thêm 1 phút và tiếp tục phát"), trả về intent: "multi_action" với mảng actions gồm [ { "intent": "control_player", "parameters": { "action": "forward", "value": 60 } }, { "intent": "control_player", "parameters": { "action": "resume" } } ].
- Trường "speech_response" BẮT BUỘC có câu trả lời tiếng Việt ngắn gọn, thân thiện, rõ ràng cho người khiếm thị nghe.
- CHỈ trả về JSON thuần, không chứa markdown code block.
`.trim();

function clientIp(req: NextRequest): string {
  return (
    req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ??
    req.headers.get("x-real-ip") ??
    "unknown"
  );
}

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

  let body: { audio?: string; text?: string; context?: any };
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
    const inputForLive: { audio?: string; text?: string } = {};
    if (audio) {
      inputForLive.audio = audio;
    } else if (text) {
      inputForLive.text = `Người dùng nói: "${text}"`;
    }

    const contextStr = typeof context === "object" ? JSON.stringify(context, null, 2) : (context || "");
    console.log("[voice/assistant] Incoming Context:", contextStr);

    const fullSystemInstruction = `${ASSISTANT_SYSTEM_INSTRUCTION}\n\nCONG THUC CONTEXT DIEN THOAI HIEN TAI:\n${contextStr}`;

    const rawResponse = await sendToLiveApi(fullSystemInstruction, inputForLive);
    console.log("[voice/assistant] Raw Response from Gemini:", rawResponse);

    let parsed: { intent?: string; parameters?: any; speech_response?: string };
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

    const intent = parsed.intent ?? "qa";
    const parameters = parsed.parameters ?? {};
    if (intent === "navigate" && parameters.target) {
      parameters.target = normaliseTarget(parameters.target);
    }
    const speechResponse = parsed.speech_response ?? "Tôi đã nhận được lệnh của bạn.";

    return NextResponse.json({
      intent,
      parameters,
      speech_response: speechResponse,
    });
  } catch (error: unknown) {
    console.error("[voice/assistant] Error:", error);
    const message = error instanceof Error ? error.message : String(error);
    return NextResponse.json(
      { error: "server_error", message },
      { status: 500 }
    );
  }
}
