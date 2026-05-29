import { GoogleGenAI, Modality, type LiveConnectConfig } from "@google/genai";

// ─── Singleton GenAI Client ────────────────────────────────────────────────────
const apiKey = process.env.GEMINI_API_KEY;
if (!apiKey) {
  throw new Error(
    "GEMINI_API_KEY is not set. Add it to .env.local in the project root."
  );
}

export const genai = new GoogleGenAI({ apiKey });

// ─── Constants ─────────────────────────────────────────────────────────────────
/**
 * Model chỉ định: gemini-3.1-flash-live
 * Dòng mô hình Native Audio thế hệ mới nhất, tối ưu cho xử lý âm thanh
 * thời gian thực với độ trễ dưới 1 giây.
 */
export const LIVE_MODEL = "gemini-3.1-flash-live";

/** Audio encoding: PCM 16-bit, 16 kHz, Mono. */
export const AUDIO_CONFIG = {
  sampleRate: 16_000,
  channels: 1,
  bitDepth: 16,
} as const;

/** Default voice cho speech responses. */
export const DEFAULT_VOICE = "Puck";

// ─── Valid Screen Targets ──────────────────────────────────────────────────────
/**
 * Danh sách màn hình hợp lệ, trích xuất từ thư mục:
 * D:\ALS\mobile\lib\presentation\screens
 */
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

/**
 * Mapping từ đồng nghĩa tiếng Việt → tên screen chuẩn.
 */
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

// ─── Live API Helper ───────────────────────────────────────────────────────────

/**
 * Gửi yêu cầu đến Gemini Live API qua server trung gian.
 *
 * Luồng: Server mở WebSocket → gửi audio/text → nhận phản hồi → đóng → trả JSON.
 *
 * @param systemInstruction - Prompt hệ thống cho agent
 * @param input - Audio (base64 PCM16) hoặc text từ client
 * @returns Text phản hồi từ Gemini (JSON string)
 */
export async function sendToLiveApi(
  systemInstruction: string,
  input: { audio?: string; text?: string },
): Promise<string> {
  return new Promise<string>((resolve, reject) => {
    let responseText = "";
    let sessionRef: { close: () => void } | null = null;
    let settled = false;

    // Timeout 15 giây để tránh treo
    const timeout = setTimeout(() => {
      if (!settled) {
        settled = true;
        sessionRef?.close();
        reject(new Error("Live API timeout after 15 seconds"));
      }
    }, 15_000);

    const cleanup = () => {
      clearTimeout(timeout);
      if (!settled) {
        settled = true;
      }
    };

    genai.live
      .connect({
        model: LIVE_MODEL,
        config: {
          // Server nhận TEXT để parse JSON, không cần AUDIO response
          responseModalities: [Modality.TEXT],
          systemInstruction: {
            parts: [{ text: systemInstruction }],
          },
          // Tắt Live Video để tiết kiệm băng thông
        },
        callbacks: {
          onopen: () => {
            console.log("[LiveAPI] Session opened, sending input...");

            // Gửi dữ liệu sau khi kết nối thành công
            if (input.audio && sessionRef) {
              // Gửi audio thô (PCM16 16kHz mono)
              (sessionRef as any).sendRealtimeInput({
                media: {
                  data: input.audio,
                  mimeType: "audio/pcm;rate=16000",
                },
              });
            }

            if (input.text && sessionRef) {
              // Gửi text prompt
              (sessionRef as any).send({
                clientContent: {
                  turns: [
                    {
                      role: "user",
                      parts: [{ text: input.text }],
                    },
                  ],
                  turnComplete: true,
                },
              });
            }
          },

          onmessage: (message: any) => {
            // Thu thập text response từ model
            if (message?.serverContent?.modelTurn?.parts) {
              for (const part of message.serverContent.modelTurn.parts) {
                if (part.text) {
                  responseText += part.text;
                }
              }
            }

            // Kiểm tra turn complete → trả kết quả
            if (message?.serverContent?.turnComplete) {
              cleanup();
              sessionRef?.close();
              resolve(responseText.trim());
            }
          },

          onerror: (error: any) => {
            console.error("[LiveAPI] Error:", error);
            cleanup();
            reject(error instanceof Error ? error : new Error(String(error)));
          },

          onclose: () => {
            console.log("[LiveAPI] Session closed");
            // Nếu chưa settled (VD: close sớm), trả dữ liệu đã có
            if (!settled) {
              cleanup();
              if (responseText.trim()) {
                resolve(responseText.trim());
              } else {
                reject(new Error("Live API session closed without response"));
              }
            }
          },
        },
      })
      .then((session) => {
        sessionRef = session;
      })
      .catch((err) => {
        cleanup();
        reject(err);
      });
  });
}
