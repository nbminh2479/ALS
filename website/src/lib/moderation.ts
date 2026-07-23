import { createAdminClient } from "@/lib/supabase/admin";
import { sendViolationNoticeEmail } from "./email";
import { CommentModerationResult } from "./gemini";

export interface EnforcementResult {
  success: boolean;
  actionTaken: string;
  severity: "none" | "mild" | "severe";
  error?: string;
}

/**
 * Tính toán hình thức xử phạt dựa trên Score và Lịch sử vi phạm của người dùng.
 */
export async function calculatePenalty(
  userId: string,
  score: number
): Promise<{
  severity: "none" | "mild" | "severe";
  actionTaken: string;
  bannedUntil: Date | null;
  commentBanned: boolean;
  isPermanentlyBanned: boolean;
}> {
  if (score <= 0) {
    return {
      severity: "none",
      actionTaken: "Không phát hiện vi phạm",
      bannedUntil: null,
      commentBanned: false,
      isPermanentlyBanned: false,
    };
  }

  const supabaseAdmin = createAdminClient();
  const isSevere = score >= 7;

  if (isSevere) {
    // Đếm số lần vi phạm nghiêm trọng trước đó
    const { count } = await supabaseAdmin
      .from("user_violations")
      .select("id", { count: "exact", head: true })
      .eq("user_id", userId)
      .eq("severity", "severe");

    const severeCount = count || 0;

    if (severeCount === 0) {
      // Lần 1: Khóa 3 ngày
      const bannedUntil = new Date();
      bannedUntil.setDate(bannedUntil.getDate() + 3);
      return {
        severity: "severe",
        actionTaken: "Xóa bình luận & Khóa tài khoản 3 ngày (Vi phạm nghiêm trọng lần 1)",
        bannedUntil,
        commentBanned: false,
        isPermanentlyBanned: false,
      };
    } else if (severeCount === 1) {
      // Lần 2: Khóa 7 ngày
      const bannedUntil = new Date();
      bannedUntil.setDate(bannedUntil.getDate() + 7);
      return {
        severity: "severe",
        actionTaken: "Xóa bình luận & Khóa tài khoản 7 ngày (Vi phạm nghiêm trọng lần 2)",
        bannedUntil,
        commentBanned: false,
        isPermanentlyBanned: false,
      };
    } else {
      // Lần 3 trở đi: Khóa vĩnh viễn
      return {
        severity: "severe",
        actionTaken: "Xóa bình luận & Khóa tài khoản vĩnh viễn (Tái phạm nghiêm trọng)",
        bannedUntil: null,
        commentBanned: true,
        isPermanentlyBanned: true,
      };
    }
  } else {
    // Vi phạm mức độ nhẹ/vừa (0 < score < 7)
    const { count } = await supabaseAdmin
      .from("user_violations")
      .select("id", { count: "exact", head: true })
      .eq("user_id", userId)
      .eq("severity", "mild");

    const mildCount = count || 0;

    if (mildCount === 0) {
      // Lần 1: Cảnh cáo
      return {
        severity: "mild",
        actionTaken: "Xóa bình luận & Cảnh cáo người dùng (Vi phạm nhẹ lần 1)",
        bannedUntil: null,
        commentBanned: false,
        isPermanentlyBanned: false,
      };
    } else if (mildCount === 1) {
      // Lần 2: Khóa chức năng bình luận
      return {
        severity: "mild",
        actionTaken: "Xóa bình luận & Khóa chức năng bình luận (Vi phạm nhẹ lần 2)",
        bannedUntil: null,
        commentBanned: true,
        isPermanentlyBanned: false,
      };
    } else if (mildCount === 2) {
      // Lần 3: Khóa tài khoản 7 ngày
      const bannedUntil = new Date();
      bannedUntil.setDate(bannedUntil.getDate() + 7);
      return {
        severity: "mild",
        actionTaken: "Xóa bình luận & Khóa tài khoản 7 ngày (Vi phạm nhẹ lần 3)",
        bannedUntil,
        commentBanned: true,
        isPermanentlyBanned: false,
      };
    } else {
      // Lần 4 trở đi: Khóa vĩnh viễn
      return {
        severity: "mild",
        actionTaken: "Xóa bình luận & Khóa tài khoản vĩnh viễn (Tái phạm nhẹ nhiều lần)",
        bannedUntil: null,
        commentBanned: true,
        isPermanentlyBanned: true,
      };
    }
  }
}

/**
 * Thực thi xử phạt vi phạm bình luận:
 * 1. Đánh dấu bình luận bị xóa (is_deleted = true)
 * 2. Cập nhật hồ sơ profile (banned_until, is_comment_disabled, is_active)
 * 3. Ghi log bảng user_violations
 * 4. Cập nhật bảng comment_reports (status = 'resolved')
 * 5. Gửi thông báo In-App + Email thông báo cho người dùng
 */
export async function enforceCommentPenalty(
  reportId: string,
  commentId: string,
  userId: string,
  moderationResult: CommentModerationResult
): Promise<EnforcementResult> {
  try {
    const supabaseAdmin = createAdminClient();
    const { Score, Assess, Reason, Comment } = moderationResult;

    if (Score <= 0) {
      // Đánh dấu báo cáo không vi phạm / bác bỏ
      await supabaseAdmin
        .from("comment_reports")
        .update({
          status: "dismissed",
          action_taken: "AI đánh giá không vi phạm",
          ai_result: moderationResult,
          ai_processed_at: new Date().toISOString(),
        })
        .eq("id", reportId);

      return {
        success: true,
        actionTaken: "Không vi phạm (Đã bác bỏ báo cáo)",
        severity: "none",
      };
    }

    // Tính toán mức án phạt
    const penalty = await calculatePenalty(userId, Score);

    // 1. Đánh dấu bình luận bị xóa
    if (commentId) {
      await supabaseAdmin
        .from("comments")
        .update({ is_deleted: true, updated_at: new Date().toISOString() })
        .eq("id", commentId);
    }

    // 2. Cập nhật Profile người dùng
    const profileUpdates: Record<string, any> = {
      updated_at: new Date().toISOString(),
    };

    if (penalty.isPermanentlyBanned) {
      profileUpdates.is_active = false;
      profileUpdates.is_comment_disabled = true;
    }
    if (penalty.bannedUntil) {
      profileUpdates.banned_until = penalty.bannedUntil.toISOString();
    }
    if (penalty.commentBanned) {
      profileUpdates.is_comment_disabled = true;
    }

    if (Object.keys(profileUpdates).length > 1) {
      await supabaseAdmin.from("profiles").update(profileUpdates).eq("id", userId);
    }

    // 3. Ghi log user_violations
    await supabaseAdmin.from("user_violations").insert({
      user_id: userId,
      comment_id: commentId || null,
      report_id: reportId || null,
      score: Score,
      assess: Assess,
      reason: Reason,
      severity: penalty.severity,
      action_taken: penalty.actionTaken,
    });

    // 4. Cập nhật status comment_reports
    await supabaseAdmin
      .from("comment_reports")
      .update({
        status: "resolved",
        action_taken: penalty.actionTaken,
        ai_result: moderationResult,
        ai_processed_at: new Date().toISOString(),
      })
      .eq("id", reportId);

    // 5. Lấy thông tin user để gửi email và thông báo In-App
    const { data: profile } = await supabaseAdmin
      .from("profiles")
      .select("full_name, username, contact_email")
      .eq("id", userId)
      .single();

    // Tạo thông báo In-App
    await supabaseAdmin.from("notifications").insert({
      user_id: userId,
      type: penalty.isPermanentlyBanned || penalty.bannedUntil ? "account_locked" : "system",
      title: "Thông báo xử lý vi phạm bình luận",
      body: `Bình luận của bạn bị xử lý do vi phạm Quy tắc ứng xử: "${Reason}". Hình thức xử lý: ${penalty.actionTaken}.`,
      data: { score: Score, comment: Comment, action: penalty.actionTaken },
    });

    // Gửi email cho người dùng
    const userEmail = profile?.contact_email;
    if (userEmail) {
      const displayName = profile.full_name || profile.username || "Người dùng";
      await sendViolationNoticeEmail(
        userEmail,
        displayName,
        Comment,
        Reason,
        Score,
        penalty.actionTaken
      );
    }

    return {
      success: true,
      actionTaken: penalty.actionTaken,
      severity: penalty.severity,
    };
  } catch (error: any) {
    console.error("[Enforce Penalty Error]:", error);
    return {
      success: false,
      actionTaken: "Lỗi thực thi",
      severity: "none",
      error: error.message || "Unknown error",
    };
  }
}
