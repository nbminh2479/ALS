import { GoogleGenAI } from "@google/genai";

let _genai: GoogleGenAI | null = null;

function getGenAI(): GoogleGenAI {
  if (!_genai) {
    const apiKey = process.env.GEMINI_API_KEY;
    if (!apiKey) {
      throw new Error(
        "GEMINI_API_KEY is not set. Add it to .env.local in the project root."
      );
    }
    _genai = new GoogleGenAI({ apiKey });
  }
  return _genai;
}

export const LIVE_MODELS = [
  "gemini-2.5-flash", // Primary (Fastest)
  "gemini-3.5-flash", // Backup 1
  "gemini-2.5-pro",   // Backup 2
  "gemini-1.5-pro",   // Backup 3
];

export const VALID_SCREENS: ReadonlySet<string> = new Set([
  "audio",
  "auth",
  "channel",
  "favorite",
  "history",
  "home",
  "lesson",
  "notification",
  "playlist",
  "profile",
  "quiz",
  "search",
  "settings",
]);

export const SCREEN_ALIASES: Record<string, string> = {
  "trang chủ": "home_tab", "trang chu": "home_tab",
  home: "home_tab", "màn hình chính": "home_tab",
  "yêu thích": "favorite_tab", "yeu thich": "favorite_tab",
  favorite: "favorite_tab", favorites: "favorite_tab",
  "lịch sử": "history_tab", "lich su": "history_tab",
  history: "history_tab",
  "kênh nội dung": "channel_tab", "kenh noi dung": "channel_tab",
  "kênh": "channel_tab", channel: "channel_tab",
  audio: "audio_tab", "nghe audio": "audio_tab",
  "tài khoản": "profile_tab", "tai khoan": "profile_tab",
  "hồ sơ": "profile_tab", "ho so": "profile_tab",
  profile: "profile_tab",
  "thông báo": "notification_tab", "thong bao": "notification_tab",
  notification: "notification_tab",
  "cài đặt": "settings_tab", "cai dat": "settings_tab",
  settings: "settings_tab",
  "tìm kiếm": "search_tab", "tim kiem": "search_tab",
  search: "search_tab",
  "bài học": "lesson_tab", "bai hoc": "lesson_tab",
  lesson: "lesson_tab",
  "bài kiểm tra": "quiz_tab", "bai kiem tra": "quiz_tab",
  quiz: "quiz_tab",
  "danh sách phát": "playlist_tab", "danh sach phat": "playlist_tab",
  playlist: "playlist_tab",
};

/**
 * Gửi yêu cầu đến Gemini qua REST API thông thường.
 * Phương pháp này ổn định 100% với mọi API Key và hỗ trợ phân tích giọng nói (audio base64).
 */
export async function sendToLiveApi(
  systemInstruction: string,
  input: { audio?: string; text?: string },
  context?: string,
): Promise<string> {
  const parts: any[] = [];
  if (context === "quiz") {
    parts.push({ text: "Ngữ cảnh hiện tại: Người dùng đang ở màn hình làm bài kiểm tra trắc nghiệm (Quiz). Vui lòng ưu tiên nhận diện câu nói dưới dạng các intent: 'select_option' (chọn đáp án 0-3), 'skip_question' (bỏ qua câu hỏi) hoặc 'repeat_question' (nghe lại câu hỏi)." });
  }
  if (input.audio) {
    parts.push({
      inlineData: {
        data: input.audio,
        mimeType: "audio/wav",
      },
    });
  }
  if (input.text) {
    parts.push({ text: input.text });
  }

  let lastError: unknown = null;

  for (const modelName of LIVE_MODELS) {
    try {
      const response = await getGenAI().models.generateContent({
        model: modelName,
        contents: [
          {
            role: "user",
            parts,
          },
        ],
        config: {
          systemInstruction: {
            parts: [{ text: systemInstruction }],
          },
          temperature: 0,
          responseMimeType: "application/json",
        },
      });

      if (response.text) {
        return response.text.trim();
      } else {
        throw new Error(`No text response from Gemini model: ${modelName}`);
      }
    } catch (error) {
      console.warn(`[Gemini Fallback] Model ${modelName} failed:`, error instanceof Error ? error.message : String(error));
      lastError = error;
      // Continue to the next backup model
    }
  }

  throw new Error(`All models failed. Last error: ${lastError instanceof Error ? lastError.message : String(lastError)}`);
}
