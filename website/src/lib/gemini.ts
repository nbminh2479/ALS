import { GoogleGenAI } from '@google/genai';

// Initialize the Gemini client
const ai = new GoogleGenAI({ apiKey: process.env.GEMINI_API_KEY });

// Model priority: primary → fallback
const MODELS = ['gemini-2.5-flash', 'gemini-2.0-flash-lite'] as const;

export interface CVAnalysisResult {
  cv_info: string;
  score: number;
  evaluation: string;
}

/**
 * Phân tích CV ứng viên bằng Gemini AI.
 * Tự động fallback sang model dự phòng nếu model chính gặp lỗi.
 */
export async function analyzeCV(
  buffer: Buffer,
  mimeType: string,
  requestedRole: string,
  reason: string
): Promise<CVAnalysisResult | null> {
  const roleName = requestedRole === 'content_creator'
    ? 'Cộng tác viên đăng bài (Content Creator)'
    : 'Cộng tác viên duyệt bài (Content Reviewer)';

  const prompt = `Bạn là một chuyên gia tuyển dụng nhân sự (HR) giàu kinh nghiệm. Hãy phân tích CV/hồ sơ ứng viên được đính kèm.

**Vai trò ứng tuyển:** ${roleName}
**Lý do ứng viên ứng tuyển:** ${reason}

**YÊU CẦU:**
Hãy thực hiện theo 2 bước sau:

**Bước 1 — Tóm tắt thông tin CV:**
Trích xuất và tóm tắt các thông tin chính từ CV bao gồm:
- Họ và tên
- Email, Số điện thoại (nếu có)
- Trình độ học vấn
- Kinh nghiệm làm việc / hoạt động
- Kỹ năng nổi bật
- Các thành tích, chứng chỉ đặc biệt (nếu có)

**Bước 2 — Đánh giá mức độ phù hợp:**
Dựa trên thông tin đã trích xuất, đánh giá ứng viên có phù hợp với vai trò "${roleName}" hay không. 
Đặc biệt LƯU Ý QUAN TRỌNG: Đối tượng học viên của hệ thống là **người khiếm thị bẩm sinh**, họ học hoàn toàn thông qua **âm thanh (audio)**. Do đó, hãy đặc biệt chú ý và ĐÁNH GIÁ CAO các ứng viên có:
- Kinh nghiệm giảng dạy, hỗ trợ hoặc làm việc với người khiếm thị, người khuyết tật.
- Kinh nghiệm thu âm, làm podcast, phát thanh viên, hoặc kỹ năng tạo nội dung âm thanh (giọng đọc rõ ràng, truyền cảm, phát âm chuẩn).
- Khả năng diễn đạt ngôn từ và miêu tả chi tiết bằng lời nói (vì học viên không thể nhìn thấy hình ảnh/đồ thị).
- Sự thấu cảm, kiên nhẫn và kỹ năng sư phạm tốt.

**Trả về kết quả ĐÚNG định dạng JSON sau (không chứa markdown hay text nào khác bên ngoài JSON):**
{
  "cv_info": "<Đoạn văn tóm tắt thông tin cá nhân, học vấn, kinh nghiệm, kỹ năng trích xuất từ CV>",
  "score": <số nguyên từ 0 đến 100 thể hiện mức độ phù hợp>,
  "evaluation": "<Đoạn văn đánh giá chi tiết lý do tại sao ứng viên phù hợp hoặc không phù hợp với vai trò này, kèm gợi ý cho admin>"
}`;

  // Check supported mime types
  const supportedMimes = ['application/pdf', 'image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif'];
  if (!supportedMimes.includes(mimeType)) {
    console.warn(`[Gemini] Mime type ${mimeType} might not be supported for inline data.`);
  }

  // Try each model in priority order
  for (const model of MODELS) {
    try {
      console.log(`[Gemini] Trying model: ${model}`);

      const response = await ai.models.generateContent({
        model,
        contents: [
          {
            role: 'user',
            parts: [
              {
                inlineData: {
                  data: buffer.toString('base64'),
                  mimeType,
                },
              },
              { text: prompt },
            ],
          },
        ],
        config: {
          responseMimeType: 'application/json',
        },
      });

      const text = response.text;
      if (text) {
        try {
          const jsonResult = JSON.parse(text);
          console.log(`[Gemini] Success with model: ${model}`);
          return {
            cv_info: jsonResult.cv_info || 'Không thể trích xuất thông tin.',
            score: jsonResult.score ?? 0,
            evaluation: jsonResult.evaluation || jsonResult.summary || 'Không có đánh giá.',
          };
        } catch (e) {
          console.error(`[Gemini] Failed to parse JSON from ${model}:`, e, text);
          // Try next model
          continue;
        }
      }
    } catch (error) {
      console.error(`[Gemini] Error with model ${model}:`, error);
      // Try next model
      continue;
    }
  }

  console.error('[Gemini] All models failed');
  return null;
}
