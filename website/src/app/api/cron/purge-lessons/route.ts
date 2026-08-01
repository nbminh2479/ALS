import { NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";

/**
 * API Route Handler chạy định kỳ (Vercel Cron hoặc Supabase pg_cron / Edge Function)
 * để tự động tiêu hủy file Audio MP3 của các bài học bị từ chối duyệt quá 3 ngày (72h)
 * mà KHÔNG CÓ khiếu nại (hoặc khiếu nại đã bị bác bỏ và hết hạn ân hạn).
 */
export async function GET(req: Request) {
  try {
    // 1. Kiểm tra Authorization Token nếu gọi từ bên ngoài
    const authHeader = req.headers.get("authorization");
    const cronSecret = process.env.CRON_SECRET;

    if (cronSecret && authHeader !== `Bearer ${cronSecret}`) {
      return NextResponse.json({ error: "Không có quyền truy cập" }, { status: 401 });
    }

    const adminClient = createAdminClient();

    // 2. Tìm các bài học bị từ chối duyệt, ở trạng thái pending_grace và đã vượt quá scheduled_purge_at
    const { data: expiredLessons, error: fetchErr } = await adminClient
      .from("lessons")
      .select("id, title, audio_url, creator_id")
      .eq("is_approved", false)
      .eq("purge_status", "pending_grace")
      .lte("scheduled_purge_at", new Date().toISOString());

    if (fetchErr) {
      console.error("[Cron Purge Lessons] Error fetching expired lessons:", fetchErr);
      return NextResponse.json({ error: fetchErr.message }, { status: 500 });
    }

    let purgedCount = 0;
    const errors: any[] = [];

    for (const lesson of expiredLessons || []) {
      try {
        // 3. Xóa tệp Audio MP3 khỏi Supabase Storage Bucket 'audio-lessons'
        if (lesson.audio_url) {
          const urlParts = lesson.audio_url.split("/audio-lessons/");
          if (urlParts[1]) {
            const filePath = decodeURIComponent(urlParts[1]);
            const { error: storageErr } = await adminClient.storage
              .from("audio-lessons")
              .remove([filePath]);

            if (storageErr) {
              console.warn(`[Cron Purge] Warning deleting storage file ${filePath}:`, storageErr);
            }
          }
        }

        // 4. Giữ lại Metadata bài học nhưng gán audio_url = null và đánh dấu đã purged
        const { error: updateErr } = await adminClient
          .from("lessons")
          .update({
            audio_url: null,
            purge_status: "purged",
            purged_at: new Date().toISOString(),
          })
          .eq("id", lesson.id);

        if (updateErr) {
          errors.push({ lesson_id: lesson.id, error: updateErr.message });
        } else {
          purgedCount++;

          // 5. Gửi thông báo cho Chủ kênh về việc tiêu hủy file audio bị từ chối
          await adminClient.from("notifications").insert({
            user_id: lesson.creator_id,
            type: "system",
            title: "File Audio bị từ chối đã bị tiêu hủy",
            body: `File audio của bài học "${lesson.title}" đã tự động bị tiêu hủy sau thời gian ân hạn do không được phê duyệt. Metadata bài học được lưu lại trong lịch sử kiểm duyệt.`,
            data: { lesson_id: lesson.id },
          });
        }
      } catch (itemErr: any) {
        console.error(`[Cron Purge] Error processing lesson ${lesson.id}:`, itemErr);
        errors.push({ lesson_id: lesson.id, error: itemErr.message });
      }
    }

    return NextResponse.json({
      success: true,
      purged_count: purgedCount,
      total_expired: expiredLessons?.length || 0,
      errors: errors.length > 0 ? errors : undefined,
    });
  } catch (err: any) {
    console.error("[Cron Purge Lessons] Exception:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
