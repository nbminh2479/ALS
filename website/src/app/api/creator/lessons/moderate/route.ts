import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";
import { moderateLessonWithAI } from "@/lib/gemini";
import { NextResponse } from "next/server";

export async function POST(request: Request) {
  try {
    const supabase = await createClient();
    const { data: { user } } = await supabase.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });
    }

    const body = await request.json();
    const {
      lesson_id,
      file_path,
      title,
      description,
      topic_id,
      has_quiz,
      unassigned_questions_count,
    } = body;

    if (!lesson_id || !title || typeof title !== "string") {
      return NextResponse.json({ error: "Thiếu thông tin bài học" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    let topicName = "";
    if (topic_id) {
      const { data: topic } = await adminClient
        .from("topics")
        .select("name")
        .eq("id", topic_id)
        .single();
      if (topic?.name) {
        topicName = topic.name;
      }
    }

    // Tải tệp audio từ Supabase Storage (nếu có file_path)
    let audioBuffer: Buffer | null = null;
    let audioMimeType = "audio/mp3";

    if (file_path) {
      try {
        const { data: audioBlob, error: downloadError } = await adminClient.storage
          .from("audio-lessons")
          .download(file_path);

        if (!downloadError && audioBlob) {
          const arrayBuffer = await audioBlob.arrayBuffer();
          audioBuffer = Buffer.from(arrayBuffer);
          if (audioBlob.type) {
            audioMimeType = audioBlob.type;
          }
        }
      } catch (err) {
        console.warn("[Lesson Moderation] Could not download audio buffer:", err);
      }
    }

    // Gọi AI kiểm duyệt Multimodal chạy ngầm
    const moderationResult = await moderateLessonWithAI({
      title,
      description,
      topicName,
      audioBuffer,
      audioMimeType,
    });

    if (moderationResult) {
      const { score, status, reason } = moderationResult;

      // TH1: Trên 75 điểm -> Duyệt luôn tự động
      if (status === "APPROVED" || score >= 75) {
        await adminClient
          .from("lessons")
          .update({
            is_approved: true,
            approved_at: new Date().toISOString(),
            rejection_reason: null,
            purge_status: "none",
            scheduled_purge_at: null,
          })
          .eq("id", lesson_id);

        // Thông báo cho chủ kênh
        await adminClient.from("notifications").insert({
          user_id: user.id,
          type: "lesson_approved",
          title: "Bài học đã được duyệt",
          body: `Bài học "${title}" của bạn đã được hệ thống phê duyệt thành công và hiện đã lên sóng!`,
          data: { lesson_id },
        });
      } 
      // TH2: Nhỏ hơn 30 điểm -> Tự động Từ chối duyệt bài (Hẹn giờ xóa sau 3 ngày / 72h)
      else if (status === "REJECTED" || score < 30) {
        const cleanReason = `Bài học không được phê duyệt do vi phạm tiêu chuẩn nội dung: ${reason}`;
        const purgeDate = new Date(Date.now() + 3 * 24 * 60 * 60 * 1000).toISOString();
        await adminClient
          .from("lessons")
          .update({
            is_approved: false,
            rejection_reason: cleanReason,
            purge_status: "pending_grace",
            scheduled_purge_at: purgeDate,
          })
          .eq("id", lesson_id);

        // Thông báo cho chủ kênh
        await adminClient.from("notifications").insert({
          user_id: user.id,
          type: "lesson_rejected",
          title: "Bài học không được phê duyệt",
          body: `Bài học "${title}" không được phê duyệt. Lý do: ${reason}. Bạn có 3 ngày để khiếu nại trước khi file audio bị tiêu hủy.`,
          data: { lesson_id },
        });
      } 
      // TH3: Từ 30 đến dưới 75 điểm -> Đang chờ duyệt thủ công (Hẹn giờ xóa sau 3 ngày / 72h)
      else {
        const purgeDate = new Date(Date.now() + 3 * 24 * 60 * 60 * 1000).toISOString();
        await adminClient
          .from("lessons")
          .update({
            is_approved: false,
            rejection_reason: `[Cảnh báo nghi vấn - Điểm ${score}/100]: ${reason}`,
            purge_status: "pending_grace",
            scheduled_purge_at: purgeDate,
          })
          .eq("id", lesson_id);

        // Lấy danh sách tất cả Admin và Content Reviewers để gửi thông báo
        const { data: reviewers } = await adminClient
          .from("profiles")
          .select("id")
          .in("role", ["admin", "content_reviewer"]);

        if (reviewers && reviewers.length > 0) {
          const notifPayloads = reviewers.map((rev) => ({
            user_id: rev.id,
            type: "lesson_pending_review",
            title: "Bài học audio mới cần xem xét",
            body: `Bài học "${title}" ${topicName ? `(Chủ đề: ${topicName})` : ""} vừa được tải lên và đang trong hàng chờ xem xét duyệt.`,
            data: { lesson_id },
          }));
          await adminClient.from("notifications").insert(notifPayloads);
        }
      }
    }

    return NextResponse.json({ success: true, result: moderationResult });
  } catch (error: any) {
    console.error("[Lesson Moderation Async API Error]:", error);
    return NextResponse.json({ error: error.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
