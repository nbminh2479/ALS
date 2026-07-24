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

export interface LessonModerationResult {
  score: number;
  status: 'APPROVED' | 'FLAGGED' | 'REJECTED';
  assess: string;
  reason: string;
  accessibility_notes: string;
}

/**
 * Đánh giá bài học bằng Gemini AI cho hệ thống duyệt bài tự động/bán tự động (Hybrid Lesson Moderation).
 * Kiểm duyệt dựa trên Quy tắc ứng xử ALS & Độ phù hợp tiếp cận với học viên khiếm thị.
 */
export async function moderateLessonWithAI(
  title: string,
  description?: string,
  topicName?: string
): Promise<LessonModerationResult | null> {
  const prompt = `Bạn là hệ thống kiểm duyệt nội dung AI của nền tảng audio học tập ALS (hệ thống phục vụ người khiếm thị).
Hãy phân tích bài học mới đăng sau đây xem có vi phạm Quy tắc ứng xử hay không.

THÔNG TIN BÀI HỌC:
- Tiêu đề: "${title.replace(/"/g, '\\"')}"
- Chủ đề: "${(topicName || 'Chưa phân loại').replace(/"/g, '\\"')}"
- Nội dung / Mô tả: "${(description || 'Không có mô tả').replace(/"/g, '\\"')}"

QUY TẮC KIỂM DUYỆT (CỰC KỲ N THIỆN, CỞI MỞ VÀ TẠO ĐIỀU KIỆN):
1. ĐẶC BIỆT LƯU Ý: Phần mô tả ngắn gọn (như "Nhạc thư giản", "Bài 1", "Audio tự thu") LÀ HOÀN TOÀN HỢP LỆ VÀ SẠCH SẼ. Tuyệt đối KHÔNG trừ điểm hay bắt lỗi "Nghi ngờ" chỉ vì mô tả ngắn!
2. CHỈ TRỪ ĐIỂM KHI CÓ VI PHẠM THỰC SỰ theo 7 Quy tắc ứng xử:
   - Xúc phạm danh dự, mỉa mai khuyết tật thị giác / người khiếm thị.
   - Xúc phạm tôn giáo, nhà nước, phản động, chia rẽ dân tộc.
   - Nội dung khiêu dâm, quấy rối, ấu dâm, xúc phạm phụ nữ/trẻ em.
   - Spam rác, quảng cáo cờ bạc, lừa đảo.

QUY TẮC PHÂN HẠNG VÀ ĐIỂM SỐ:
- Score 75 - 100: "APPROVED" (Bài lành mạnh, không vi phạm quy tắc. Cho điểm 85-100 để TỰ ĐỘNG DUYỆT BÀI NGAY).
- Score 30 - 74: "FLAGGED" (Có chi tiết nghi ngờ hoặc quảng cáo rác, đưa vào HÀNG CHỜ DUYỆT THỦ CÔNG cho Admin/Reviewer).
- Score 0 - 29: "REJECTED" (Vi phạm nghiêm trọng quy tắc ứng xử, KHÔNG ĐƯỢC DUYỆT).

Trả về kết quả ĐÚNG định dạng JSON sau (không chứa bất kỳ chữ hay dấu markdown nào khác bên ngoài JSON):
{
  "score": <số nguyên từ 0 đến 100>,
  "status": "<'APPROVED' | 'FLAGGED' | 'REJECTED'>",
  "assess": "<'An toàn' | 'Nghi ngờ' | 'Vi phạm'>",
  "reason": "<Đoạn văn giải thích ngắn gọn lý do đánh giá>",
  "accessibility_notes": "<Gợi ý nhỏ nếu có, nhưng KHÔNG ĐƯỢC dùng làm lý do trừ điểm bài học>"
}`;

  for (const model of MODELS) {
    try {
      console.log(`[Gemini Lesson Moderation] Trying model: ${model}`);
      const response = await ai.models.generateContent({
        model,
        contents: [{ role: 'user', parts: [{ text: prompt }] }],
        config: { responseMimeType: 'application/json' },
      });

      const text = response.text;
      if (text) {
        try {
          const jsonResult = JSON.parse(text);
          const score = typeof jsonResult.score === 'number'
            ? jsonResult.score
            : parseInt(jsonResult.score || '90', 10) || 90;

          let status: 'APPROVED' | 'FLAGGED' | 'REJECTED' = jsonResult.status;
          if (!status) {
            if (score >= 75) status = 'APPROVED';
            else if (score >= 30) status = 'FLAGGED';
            else status = 'REJECTED';
          }

          return {
            score,
            status,
            assess: jsonResult.assess || (score >= 75 ? 'An toàn' : score >= 30 ? 'Nghi ngờ' : 'Vi phạm'),
            reason: jsonResult.reason || 'Đã kiểm duyệt qua hệ thống.',
            accessibility_notes: jsonResult.accessibility_notes || '',
          };
        } catch (e) {
          console.error(`[Gemini Lesson Moderation] JSON parse error from ${model}:`, e, text);
          continue;
        }
      }
    } catch (error) {
      console.error(`[Gemini Lesson Moderation] Error with ${model}:`, error);
      continue;
    }
  }

  console.error('[Gemini Lesson Moderation] All models failed');
  return null;
}

/**
 * Trợ lý Học tập AI Companion (AI Tutor Bot) giải đáp thắc mắc bài học audio cho học viên.
 */
export async function generateAITutorReply(
  lessonTitle: string,
  lessonDescription: string,
  currentTimestamp: string,
  userQuestion: string,
  chatHistory: { role: string; content: string }[]
): Promise<string> {
  const prompt = `Bạn là Trợ lý Học tập AI (AI Study Companion) của Hệ thống Audio Learning (ALS).
Nhiệm vụ của bạn là hỗ trợ giải thích, tóm tắt và hướng dẫn học viên tiếp thu bài học audio một cách dễ hiểu, sư phạm và truyền cảm hứng.

Thông tin bài học hiện tại:
- Tiêu đề bài học: "${lessonTitle || "Bài học Audio"}"
- Mô tả bài học: "${lessonDescription || "Không có mô tả"}"
- Mốc thời gian học viên đang nghe: ${currentTimestamp || "00:00"}

Câu hỏi của học viên: "${userQuestion}"

Yêu cầu trả lời:
1. Trả lời bằng tiếng Việt thân thiện, ngắn gọn, có cấu trúc (dùng định dạng Markdown).
2. Tập trung giải thích sâu các khái niệm được nhắc đến trong bài học.
3. Đưa ra 1 gợi ý ứng dụng thực tế hoặc 1 mẹo ghi nhớ.`;

  for (const modelName of MODELS) {
    try {
      const response = await ai.models.generateContent({
        model: modelName,
        contents: [prompt],
      });
      if (response.text) return response.text;
    } catch (err) {
      console.warn(`[AI Tutor Fallback] Model ${modelName} failed, trying next...`);
    }
  }
  return "Tôi hiểu thắc mắc của bạn. Bài học này nhấn mạnh vào việc lắng nghe chủ động và ghi nhớ các mốc thông tin chính. Bạn hãy tiếp tục lắng nghe các phần tiếp theo nhé!";
}


