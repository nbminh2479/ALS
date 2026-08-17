import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";

export async function POST(request: NextRequest) {
  try {
    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });
    }

    const adminClient = createAdminClient();

    // Kiểm tra quyền Admin
    const { data: profile } = await adminClient
      .from("profiles")
      .select("role")
      .eq("id", user.id)
      .single();

    if (!profile || (profile.role !== "admin" && profile.role !== "superadmin")) {
      return NextResponse.json({ error: "Chỉ Quản trị viên mới có quyền xử lý khiếu nại" }, { status: 403 });
    }

    const body = await request.json();
    const { complaint_id, status, response } = body;

    if (!complaint_id || !status) {
      return NextResponse.json({ error: "Thiếu dữ liệu khiếu nại" }, { status: 400 });
    }

    // 1. Lấy thông tin đơn khiếu nại
    const { data: complaint, error: compErr } = await adminClient
      .from("complaints")
      .select("*, lessons(title)")
      .eq("id", complaint_id)
      .single();

    if (compErr || !complaint) {
      return NextResponse.json({ error: "Không tìm thấy đơn khiếu nại" }, { status: 404 });
    }

    const isCommunityAppeal =
      complaint.subject?.toLowerCase().includes("mở khóa cộng đồng") ||
      complaint.description?.includes("[ĐƠN KHIẾU NẠI MỞ KHÓA CỘNG ĐỒNG");

    let targetCommId: string | null = null;
    let targetCommName: string = "Cộng đồng của bạn";

    if (isCommunityAppeal) {
      const idMatch = complaint.description?.match(/ID:\s*([a-f0-9\-]+)/i);
      if (idMatch && idMatch[1]) {
        targetCommId = idMatch[1];
      }

      const nameMatch = complaint.description?.match(/Cộng đồng:\s*([^\(]+)/i);
      if (nameMatch && nameMatch[1]) {
        targetCommName = nameMatch[1].trim();
      } else if (complaint.subject) {
        targetCommName = complaint.subject.replace(/^Khiếu nại mở khóa cộng đồng:\s*/i, "").trim();
      }
    }

    // 2. Cập nhật bảng complaints
    const { error: updateErr } = await adminClient
      .from("complaints")
      .update({
        status,
        admin_response: response ? response.trim() : null,
        resolved_by: user.id,
        resolved_at: new Date().toISOString(),
      })
      .eq("id", complaint_id);

    if (updateErr) {
      return NextResponse.json({ error: updateErr.message }, { status: 500 });
    }

    // 3. Thực hiện Nghiệp vụ mở khóa cộng đồng hoặc duyệt bài học
    if (isCommunityAppeal) {
      if (status === "resolved") {
        let commQuery = adminClient.from("communities").update({
          is_frozen: false,
          freeze_reason: null,
        });

        if (targetCommId) {
          commQuery = commQuery.eq("id", targetCommId);
        } else if (complaint.complainant_id) {
          commQuery = commQuery.eq("creator_id", complaint.complainant_id);
        }

        const { error: unfreezeErr } = await commQuery;
        if (unfreezeErr) {
          console.error("Lỗi unfreeze cộng đồng:", unfreezeErr);
        }

        // Gửi thông báo đến Chủ kênh
        if (complaint.complainant_id) {
          await adminClient.from("notifications").insert({
            user_id: complaint.complainant_id,
            type: "system",
            title: "🎉 Khiếu nại mở khóa cộng đồng đã được chấp thuận",
            body: `Cộng đồng "${targetCommName}" của bạn đã được Ban Quản Trị chấp thuận mở khóa và khôi phục hoạt động bình thường.${response ? ` Phản hồi từ Admin: "${response.trim()}"` : ""}`,
            data: { is_report_result: true, non_clickable: true, is_clickable: false, complaint_id: complaint.id },
            is_read: false,
          });
        }
      } else {
        // Bác bỏ khiếu nại cộng đồng
        if (complaint.complainant_id) {
          await adminClient.from("notifications").insert({
            user_id: complaint.complainant_id,
            type: "system",
            title: "❌ Khiếu nại mở khóa cộng đồng đã bị từ chối",
            body: `Đơn khiếu nại mở khóa cho cộng đồng "${targetCommName}" đã bị Ban Quản Trị từ chối.${response ? ` Lý do: "${response.trim()}"` : ""}`,
            data: { is_report_result: true, non_clickable: true, is_clickable: false, complaint_id: complaint.id },
            is_read: false,
          });
        }
      }
    } else {
      // Khiếu nại bài học Audio
      if (status === "resolved" && complaint.lesson_id) {
        await adminClient
          .from("lessons")
          .update({
            is_approved: true,
            is_hidden: false,
            approved_by: user.id,
            rejection_reason: null,
            purge_status: "none",
            scheduled_purge_at: null,
          })
          .eq("id", complaint.lesson_id);

        if (complaint.complainant_id) {
          await adminClient.from("notifications").insert({
            user_id: complaint.complainant_id,
            type: "system",
            title: "🎉 Khiếu nại bài học đã được chấp thuận",
            body: `Bài học "${complaint.lessons?.title || "Audio"}" của bạn đã được Ban Quản Trị chấp thuận khiếu nại và khôi phục thành công trên hệ thống.${response ? ` Phản hồi từ Admin: "${response.trim()}"` : ""}`,
            data: { is_report_result: true, non_clickable: true, is_clickable: false, complaint_id: complaint.id },
            is_read: false,
          });
        }
      } else if (status === "dismissed" && complaint.lesson_id) {
        const finalPurgeDate = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString();
        await adminClient
          .from("lessons")
          .update({
            purge_status: "pending_grace",
            scheduled_purge_at: finalPurgeDate,
          })
          .eq("id", complaint.lesson_id);

        if (complaint.complainant_id) {
          await adminClient.from("notifications").insert({
            user_id: complaint.complainant_id,
            type: "system",
            title: "❌ Khiếu nại bài học đã bị từ chối",
            body: `Đơn khiếu nại cho bài học "${complaint.lessons?.title || "Audio"}" đã bị từ chối.${response ? ` Lý do: "${response.trim()}"` : ""}`,
            data: { is_report_result: true, non_clickable: true, is_clickable: false, complaint_id: complaint.id },
            is_read: false,
          });
        }
      }
    }

    return NextResponse.json({
      success: true,
      message: status === "resolved" ? "Đã chấp nhận khiếu nại & gửi thông báo thành công!" : "Đã bác bỏ khiếu nại & gửi thông báo thành công!",
    });
  } catch (err: any) {
    console.error("[API Resolve Complaint Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
