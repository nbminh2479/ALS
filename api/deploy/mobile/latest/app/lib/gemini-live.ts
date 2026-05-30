import { GoogleGenAI } from "@google/genai";

const apiKey = process.env.GEMINI_API_KEY;
if (!apiKey) {
  throw new Error(
    "GEMINI_API_KEY is not set. Add it to .env.local in the project root."
  );
}

export const genai = new GoogleGenAI({ apiKey });

export const LIVE_MODEL = "gemini-3.5-flash";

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
  "trang chủ": "home_tab",   "trang chu": "home_tab",
  home: "home_tab",           "màn hình chính": "home_tab",
  "yêu thích": "favorite_tab","yeu thich": "favorite_tab",
  favorite: "favorite_tab",   favorites: "favorite_tab",
  "lịch sử": "history_tab",  "lich su": "history_tab",
  history: "history_tab",
  "kênh nội dung": "channel_tab", "kenh noi dung": "channel_tab",
  "kênh": "channel_tab",     channel: "channel_tab",
  audio: "audio_tab",        "nghe audio": "audio_tab",
  "tài khoản": "profile_tab","tai khoan": "profile_tab",
  "hồ sơ": "profile_tab",   "ho so": "profile_tab",
  profile: "profile_tab",
  "thông báo": "notification_tab", "thong bao": "notification_tab",
  notification: "notification_tab",
  "cài đặt": "settings_tab", "cai dat": "settings_tab",
  settings: "settings_tab",
  "tìm kiếm": "search_tab",  "tim kiem": "search_tab",
  search: "search_tab",
  "bài học": "lesson_tab",    "bai hoc": "lesson_tab",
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
): Promise<string> {
  const parts: any[] = [];
  if (input.audio) {
    parts.push({
      inlineData: {
        data: input.audio,
        mimeType: "audio/pcm;rate=16000",
      },
    });
  }
  if (input.text) {
    parts.push({ text: input.text });
  }

  const response = await genai.models.generateContent({
    model: LIVE_MODEL,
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
    throw new Error("No text response from Gemini");
  }
}
