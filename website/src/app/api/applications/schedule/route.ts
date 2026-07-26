import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";
import { NextResponse } from "next/server";
import { sendInterviewEmail } from "@/lib/email";

export async function POST(request: Request) {
  try {
    const supabase = await createClient();
    const { data: { user } } = await supabase.auth.getUser();

    // Verify admin
    if (!user) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }
    const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
    if (profile?.role !== "admin") {
      return NextResponse.json({ error: "Forbidden" }, { status: 403 });
    }

    const { appId, interviewTime, interviewLink, message } = await request.json();

    if (!appId || !interviewTime || !interviewLink) {
      return NextResponse.json({ error: "Vui lòng cung cấp đủ thời gian và link phỏng vấn" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    // Lấy thông tin ứng viên (Sử dụng liên kết khóa ngoại rõ ràng để tránh lỗi mơ hồ)
    const { data: app, error: appError } = await adminClient
      .from("role_applications")
      .select("*, profiles!role_applications_user_id_fkey(full_name)")
      .eq("id", appId)
      .single();

    if (appError || !app) {
      return NextResponse.json({ error: "Không tìm thấy hồ sơ" }, { status: 404 });
    }

    // Xác định email và tên ứng viên
    let candidateEmail = app.email;
    let candidateName = app.full_name || app.profiles?.full_name || "Bạn";

    // Fallback cho tài khoản cũ chưa lưu trực tiếp email trên role_applications
    if (!candidateEmail && app.user_id) {
      const { data: authUserData, error: authUserError } = await adminClient.auth.admin.getUserById(app.user_id);
      if (!authUserError && authUserData?.user) {
        candidateEmail = authUserData.user.email;
        if (!candidateName || candidateName === "Bạn") {
          candidateName = authUserData.user.user_metadata?.full_name || "Bạn";
        }
      }
    }

    if (!candidateEmail) {
      return NextResponse.json({ error: "Không tìm thấy email của ứng viên" }, { status: 400 });
    }

    // Cập nhật Database
    const { error: updateError } = await adminClient
      .from("role_applications")
      .update({
        interview_time: interviewTime,
        interview_link: interviewLink,
      })
      .eq("id", appId);

    if (updateError) {
      console.error("Lỗi cập nhật lịch phỏng vấn:", updateError);
      return NextResponse.json({ error: "Lỗi hệ thống khi cập nhật lịch phỏng vấn" }, { status: 500 });
    }

    // Format thời gian hiển thị trong email
    const timeString = new Date(interviewTime).toLocaleString('vi-VN', {
      timeZone: 'Asia/Ho_Chi_Minh',
      dateStyle: 'full',
      timeStyle: 'short'
    });

    // Gửi Email thông báo
    await sendInterviewEmail(candidateEmail, candidateName, app.requested_role, timeString, message);

    return NextResponse.json({ success: true, message: "Đã xếp lịch và gửi email thành công" });
  } catch (error: any) {
    console.error("Lỗi schedule interview:", error);
    return NextResponse.json({ error: "Đã xảy ra lỗi hệ thống" }, { status: 500 });
  }
}
