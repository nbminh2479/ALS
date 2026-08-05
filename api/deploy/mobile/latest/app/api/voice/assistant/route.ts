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
- community_tab    : Cộng đồng
- channel_tab      : Kênh nội dung
- playlist_tab     : Danh sách phát / Playlist
- history_tab      : Lịch sử nghe bài
- settings_tab     : Cài đặt hệ thống / Tài khoản / Hồ sơ cá nhân / Cài đặt và tài khoản
- notification_tab : Thông báo
- search_tab       : Tìm kiếm audio
- lesson_tab       : Chi tiết bài học audio
- quiz_tab         : Trắc nghiệm / Bài kiểm tra

BỘ INTENT HỢP LỆ & Ý NGHĨA:
1. "get_screen_state"      : Người dùng hỏi đang ở đâu, tóm tắt thông tin/nội dung trang hiện tại ("tôi đang ở đâu", "tóm tắt trang này", "đọc nội dung trang này", "trang này để làm gì", "đọc tên bài học đầu tiên", "đọc bài thứ 2").
   -> Trả về speech_response đọc chính xác nội dung/tên bài học từ CONTEXT (ví dụ: "Bạn đang ở trang kênh nội dung của tác giả ayase").

2. "search"                 : Tìm kiếm nội dung audio ("tôi muốn tìm audio...", "tìm video...", "tìm bài học Flutter", "tìm kiếm tác giả ayase", "tìm audio trạm kế tiếp").
   -> parameters: { "query": "<từ khóa cốt lõi đã loại bỏ các từ rác mở đầu>" }
   * QUY TẮC LỌC TỪ KHÓA TÌM KIẾM: BẮT BUỘC loại bỏ các từ mở đầu dư thừa như "tôi muốn tìm", "tôi muốn", "tìm kiếm", "tìm audio", "tìm video", "tìm bài học", "tìm bài", "audio", "video", "bài", "bài giảng", "nội dung", "bài hát", "kênh", "tác giả", "tìm". Ví dụ: "tôi muốn tìm audio trạm kế tiếp" -> query: "trạm kế tiếp"; "tìm video toán lớp 10" -> query: "toán lớp 10".

3. "play_history_index"   : Phát lại bài học từ danh sách Lịch sử nghe CONTEXT.recentHistory (index 0-indexed: 0 = bài mới nghe gần nhất, 1 = bài nghe trước đó nữa, 2 = bài nghe thứ 3 trong lịch sử).
   -> parameters: { "index": number }
   * QUY TẮC PHÁT LẠI LỊCH SỬ NGHE:
     - Khi người dùng ở màn hình khác (Home/Settings...) nói "phát lại audio vừa nghe", "mở lại audio gần nhất", "nghe lại bài vừa nghe" -> intent: "play_history_index", parameters: { "index": 0 }
     - Khi đang ở màn hình nghe nhạc (audio_screen) mà nói "xả lại bài nghe trước đó", "nghe lại bài trước bài này", "lùi lại bài nghe trước" -> intent: "play_history_index", parameters: { "index": 1 } hoặc intent: "control_player", parameters: { "action": "previous" }

4. "play_index"             : Yêu cầu phát một audio cụ thể theo vị trí trong danh sách ("phát bài đầu tiên", "nghe bài thứ 2", "mở bài mới nhất").
   -> parameters: { "index": number (chỉ số 0-indexed, bài 1 = 0, bài 2 = 1...) }

5. "control_player"         : Điều khiển trình phát audio bài học ("tạm dừng", "tiếp tục", "bài tiếp theo", "bài trước đó", "tua đến 1 phút 30 giây", "tua nhanh 10s", "tua lùi 10s", "tăng tốc độ phát 1.5x").
   -> parameters: { "action": "pause" | "resume" | "next" | "previous" | "forward" | "rewind" | "seek" | "speed", "value": number }
   * QUY TẮC NEXT (Bài tiếp theo): Khi người dùng nói "bài tiếp theo", "chuyển bài", "qua bài mới", "phát bài gợi ý", trả về intent: "control_player", parameters: { "action": "next" } (Hệ thống sẽ phát audio gợi ý đầu tiên trong danh sách Audio gợi ý).
   * QUY TẮC PREVIOUS (Bài trước đó): Khi người dùng nói "bài trước đó", "lùi bài", "quay lại bài trước", trả về intent: "control_player", parameters: { "action": "previous" } (Hệ thống sẽ mở bài học ở vị trí index 1 trong lịch sử nghe).
   * QUY TẮC PHÁT AUDIO SPEED: Dùng khi người dùng yêu cầu chỉnh tốc độ phát bài học/audio/bài hát (VD: "tăng tốc độ phát 1.5x", "phát bài học tốc độ 1.25x"). speech_response BẮT BUỘC nói: "Đã chỉnh tốc độ phát bài học audio sang [value]x."
   * QUY TẮC TUA THỜI GIAN (seek): Đổi thời gian sang TỔNG SỐ GIÂY (Ví dụ: "1 phút 30 giây" -> value: 90, "2 phút" -> value: 120).

6. "navigate"               : Chuyển sang màn hình khác ("mở trang yêu thích", "vào cài đặt", "mở lịch sử nghe", "quay về trang chủ", "mở trang danh sách phát").
   -> parameters: { "target": "<tên target>" } (Lịch sử nghe -> target: "history_tab", Danh sách phát -> target: "playlist_tab")

7. "open_creator_channel"   : Mở trang kênh tác giả của bài audio đang nghe ("mở trang kênh nội dung của tác giả này", "vào kênh tác giả này").
   -> Trả về intent: "open_creator_channel" và speech_response: "Đang mở trang kênh nội dung của tác giả."

8. "do_quiz"                : Chọn đáp án trắc nghiệm ("chọn câu A", "đáp án B", "chọn phương án C").
   -> parameters: { "option": "A" | "B" | "C" | "D" }

9. "add_favorite"           : Thêm bài hát/audio đang phát vào yêu thích ("thích bài này", "thêm vào yêu thích").
10. "remove_favorite"        : Bỏ bài hát khỏi danh sách yêu thích ("bỏ thích", "xóa khỏi yêu thích").
11. "follow_creator"        : Theo dõi tác giả bài học ("theo dõi kênh", "theo dõi tác giả").
12. "unfollow_creator"      : Bỏ theo dõi tác giả ("bỏ theo dõi tác giả", "hủy theo dõi", "bỏ follow tác giả ayase").
    -> parameters: { "channel_name": "<tên tác giả nếu có>" }

13. "add_playlist"          : Thêm vào playlist ("thêm vào danh sách phát", "lưu vào playlist", "lưu bài này vào danh sách phát").
    -> parameters: { "playlist_name": "<tên playlist nếu có>" }
14. "open_playlist"         : Mở danh sách phát cụ thể ("mở danh sách phát Âm nhạc", "mở playlist thứ 1").
    -> parameters: { "playlist_name": "<tên playlist nếu có>", "index": number }
15. "create_playlist"       : Tạo danh sách phát mới ("tạo danh sách phát Nhạc Trẻ", "tạo playlist Học Tập").
    -> parameters: { "name": "<tên playlist mới>" }
16. "delete_playlist"       : Xóa danh sách phát ("xóa danh sách phát Nhạc Trẻ", "xóa playlist thứ 2").
    -> parameters: { "playlist_name": "<tên playlist nếu có>", "index": number }
17. "remove_playlist_item"  : Xóa một bài học cụ thể ra khỏi danh sách phát ("xóa bài cách tập trung khỏi danh sách phát âm nhạc", "xóa bài thứ 2 khỏi playlist nhạc trẻ").
    -> parameters: { "lesson_title": "<tên bài học>", "index": number, "playlist_name": "<tên playlist nếu có>" }

18. "read_screen_content"   : Đọc nội dung thông tin chi tiết trên màn hình cho người khiếm thị ("đọc nội dung trang này", "đọc trang chủ", "đọc kết quả tìm kiếm", "đọc thông tin bài học", "đọc các bình luận", "đọc các bài viết cộng đồng", "đọc các thông báo", "đọc các câu hỏi trắc nghiệm").
    -> parameters: { "section": "all" | "lessons" | "comments" | "playlists" | "quiz" | "notifications" }

19. "rename_user_profile"   : Đổi tên hiển thị tài khoản cá nhân ("đổi tên tài khoản thành Hoàng Kha", "chỉnh sửa tên tôi thành Kha Ngô").
    -> parameters: { "new_name": "<tên mới>" }

20. "adjust_setting"        : Điều chỉnh cài đặt ứng dụng ("tắt giọng AI", "tắt giọng phản hồi AI", "bật giọng AI", "tăng tốc độ giọng đọc AI lên 1.5x").
    -> parameters: { "setting": "tts_speed" | "ai_voice" | "dark_mode" | "haptic", "value": any }
    * QUY TẮC GIỌNG ĐỌC AI SPEED: CHỈ dùng khi người dùng yêu cầu chỉnh tốc độ GIỌNG ĐỌC AI / GIỌNG PHẢN HỒI HỆ THỐNG / AI NÓI. speech_response BẮT BUỘC nói: "Đã chỉnh tốc độ giọng đọc phản hồi AI sang [value]x."

21. "exit_app"              : Thoát khỏi ứng dụng ("thoát ứng dụng", "thoát app", "tắt ứng dụng", "đóng app", "exit app").
    -> Trả về intent: "exit_app" và speech_response: "Đang thoát ứng dụng."

22. "multi_action"          : Thực hiện chuỗi nhiều thao tác liên hoàn trong 1 câu (Ví dụ: "tua thêm 1 phút và tiếp tục phát").
    -> Trả về cấu trúc: { "intent": "multi_action", "actions": [ ... ], "speech_response": "..." }

23. "unsupported_action"    : Yêu cầu thao tác ứng dụng chưa hỗ trợ (đổi mật khẩu, nạp tiền, chụp ảnh, gọi điện...).
    -> Trả về intent: "unsupported_action" và speech_response: "Chưa thể thực hiện thao tác này."

24. "qa"                    : Hỏi đáp thông tin, kiến thức tổng quát hoặc nội dung bài học.

CẤU TRÚC JSON PHẢN HỒI (BẮT BUỘC CHUẨN JSON):
{
  "intent": "<tên intent>",
  "parameters": { ... },
  "speech_response": "<Câu nói phản hồi ngắn gọn, tự nhiên bằng tiếng Việt dành cho người khiếm thị>"
}

QUY TẮC PHÂN TÍCH:
- BẮT BUỘC PHÂN BIỆT RÕ 2 LOẠI TỐC ĐỘ:
  + Nói về "phát bài", "phát audio", "bài học", "bài hát", "trình phát" -> BẮT BUỘC intent: "control_player", action: "speed".
  + Nói về "giọng đọc", "giọng AI", "giọng phản hồi", "AI nói", "đọc câu hỏi" -> BẮT BUỘC intent: "adjust_setting", setting: "tts_speed".
- Nếu người dùng hỏi "tôi có những danh sách phát nào", "tôi đang follow bao nhiêu người", "tôi đang ở đâu", "tóm tắt trang này", trả về intent: "get_screen_state" và speech_response đọc chi tiết đầy đủ thông tin từ CONTEXT.
- Nếu người dùng yêu cầu mở một trang KHÔNG TỒN TẠI trong ứng dụng, BẮT BUỘC trả về intent: "navigate", parameters: { "target": "not_exists" } và speech_response: "Trang bạn yêu cầu không tồn tại."
- Nếu người dùng yêu cầu một thao tác KHÔNG HỖ TRỢ trong ứng dụng, BẮT BUỘC trả về intent: "unsupported_action" và speech_response: "Chưa thể thực hiện thao tác này."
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

  // Fast-path kiểm tra cứng các câu lệnh thoát ứng dụng
  if (text) {
    const norm = text.toLowerCase().trim();
    if (
      norm.includes("thoát ứng dụng") ||
      norm.includes("thoát app") ||
      norm.includes("tắt ứng dụng") ||
      norm.includes("tắt app") ||
      norm.includes("đóng ứng dụng") ||
      norm.includes("exit app") ||
      norm.includes("thoát khỏi ứng dụng")
    ) {
      return NextResponse.json({
        intent: "exit_app",
        parameters: {},
        speech_response: "Đang thoát ứng dụng.",
      });
    }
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
