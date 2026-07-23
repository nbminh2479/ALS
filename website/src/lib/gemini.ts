import { GoogleGenAI } from '@google/genai';

// Initialize the Gemini client
const ai = new GoogleGenAI({ apiKey: process.env.GEMINI_API_KEY });

// Model priority: primary → fallback
const MODELS = ['gemini-2.5-flash', 'gemini-3.5-flash', 'gemini-3.1-pro', 'gemini-2.0-flash-lite'] as const;

export interface CVAnalysisResult {
  cv_info: string;
  score: number;
  evaluation: string;
}

export interface CommentModerationResult {
  Comment: string;
  Assess: string;
  Reason: string;
  Score: number;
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

/**
 * Phân tích bình luận vi phạm bằng Gemini AI theo 7 Quy tắc ứng xử trong YC.md
 */
export async function analyzeCommentViolation(
  commentContent: string,
  reportReason?: string
): Promise<CommentModerationResult | null> {
  const prompt = `Bạn là hệ thống kiểm duyệt nội dung AI của nền tảng audio học tập ALS (hệ thống phục vụ người khiếm thị).
Hãy phân tích bình luận sau đây xem có vi phạm Quy tắc ứng xử của hệ thống hay không.
*Lưu ý: Phân tích ngữ cảnh của câu bình luận, không cần quá khắc khe, nên xem xét ngữ cảnh câu bình luận đó có đang đùa giỡn không. Người dùng có thể bình luận các từ dân giả như "thằng", "con kia",... để thể hiện sự thân thiết, không nên quy chụp đó là hành vi xúc phạm nếu cả câu đó không nhằm đả kích hay đá xéo ai đó.

Nội dung bình luận: "${commentContent.replace(/"/g, '\\"')}"
Lý do người dùng báo cáo vi phạm (nếu có): "${(reportReason || 'Không ghi rõ').replace(/"/g, '\\"')}"

QUY TẮC ỨNG XỬ HỆ THỐNG:
1. Không xúc phạm danh dự nhân phẩm người khác. Vì đây là trang audio cho người khiếm thị, tất cả các từ ngữ xúc phạm thị giác, mỉa mai khuyết tật thị giác đều bị cấm nghiêm ngặt.
2. Không xúc phạm tự do tôn giáo.
3. Không xúc phạm nhà nước, chính quyền.
4. Không đăng nội dung phản động gây chia rẽ dân tộc.
5. Không đăng nội dung tình dục, quấy rối tình dục.
6. Không xúc phạm trẻ em, ấu dâm.
7. Không xúc phạm phụ nữ.

YÊU CẦU TRẢ VỀ:
Trả về kết quả ĐÚNG định dạng JSON sau (không chứa bất kỳ chữ hay dấu markdown nào khác bên ngoài JSON):
{
  "Comment": "${commentContent.replace(/"/g, '\\"')}",
  "Assess": "<Mức độ nghiêm trọng: 'Không vi phạm' | 'Nhẹ' | 'Vừa' | 'Nghiêm trọng'>",
  "Reason": "<Chỉ ra rõ lý do vi phạm theo các quy tắc trên, hoặc 'Không phát hiện vi phạm' nếu bình luận sạch>",
  "Score": <Số nguyên từ 0 đến 10 thể hiện điểm số nghiêm trọng. 0 là Không vi phạm. 1-6 là vi phạm mức độ nhẹ/vừa. 7-10 là vi phạm nghiêm trọng>, nếu câu đó quá nhẹ không đáng để báo cáo thì chỉ trả về 'Không vi phạm' và điểm 0. 
}`;

  for (const model of MODELS) {
    try {
      console.log(`[Gemini Moderation] Trying model: ${model}`);
      const response = await ai.models.generateContent({
        model,
        contents: [
          {
            role: 'user',
            parts: [{ text: prompt }],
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
          const score = typeof jsonResult.Score === 'number'
            ? jsonResult.Score
            : parseInt(jsonResult.Score || '0', 10) || 0;

          return {
            Comment: jsonResult.Comment || commentContent,
            Assess: jsonResult.Assess || (score >= 7 ? 'Nghiêm trọng' : score > 0 ? 'Nhẹ' : 'Không vi phạm'),
            Reason: jsonResult.Reason || jsonResult.Resson || 'Không có lý do',
            Score: score,
          };
        } catch (e) {
          console.error(`[Gemini Moderation] Failed to parse JSON from ${model}:`, e, text);
          continue;
        }
      }
    } catch (error) {
      console.error(`[Gemini Moderation] Error with model ${model}:`, error);
      continue;
    }
  }

  console.error('[Gemini Moderation] All models failed');
  return null;
}

