import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { NextResponse } from "next/server";
import { cookies } from "next/headers";
import { verifyGuestSession } from "@/lib/utils/session";

export async function DELETE(request: Request) {
  try {
    const supabase = await createClient();
    const { data: { user } } = await supabase.auth.getUser();

    const { searchParams } = new URL(request.url);
    const appId = searchParams.get("id");
    const emailParam = searchParams.get("email");
    const otpCode = searchParams.get("otpCode");

    if (!appId) {
      return NextResponse.json({ error: "Thiếu ID đơn ứng tuyển" }, { status: 400 });
    }

    const adminClient = createAdminClient();
    let query = adminClient.from("role_applications").select("id, status").eq("id", appId);

    if (user) {
      // Authenticated user cancellation
      query = query.eq("user_id", user.id);
    } else {
      // Guest user cancellation
      const cookieStore = await cookies();
      const sessionCookie = cookieStore.get("guest_session")?.value;
      const sessionEmail = verifyGuestSession(sessionCookie);

      if (sessionEmail) {
        // Valid guest session
        query = query.eq("email", sessionEmail);
      } else if (emailParam && otpCode) {
        // Fallback to OTP verification
        const { data: otpData, error: otpError } = await adminClient
          .from("email_otps")
          .select("*")
          .eq("email", emailParam)
          .eq("otp_code", otpCode)
          .gte("expires_at", new Date().toISOString())
          .order("created_at", { ascending: false })
          .limit(1)
          .single();

        if (otpError || !otpData) {
          return NextResponse.json({ error: "Mã xác thực không hợp lệ hoặc đã hết hạn" }, { status: 400 });
        }
        query = query.eq("email", emailParam);
      } else {
        return NextResponse.json({ error: "Vui lòng đăng nhập hoặc cung cấp OTP để hủy đơn" }, { status: 401 });
      }
    }

    // Verify application exists and belongs to the user/email
    const { data: application } = await query.single();

    if (!application) {
      return NextResponse.json({ error: "Không tìm thấy đơn ứng tuyển hợp lệ" }, { status: 404 });
    }

    if (application.status !== "pending") {
      return NextResponse.json({ error: "Chỉ có thể xóa đơn đang ở trạng thái chờ duyệt" }, { status: 400 });
    }

    // Delete the application
    const { error: deleteError } = await adminClient
      .from("role_applications")
      .delete()
      .eq("id", appId);

    if (deleteError) {
      console.error("Lỗi xóa đơn:", deleteError);
      return NextResponse.json({ error: "Lỗi hệ thống khi xóa đơn ứng tuyển" }, { status: 500 });
    }

    return NextResponse.json({ success: true, message: "Đã hủy đơn ứng tuyển thành công" });
  } catch (error: any) {
    console.error("Lỗi cancel application:", error);
    return NextResponse.json({ error: "Đã xảy ra lỗi hệ thống" }, { status: 500 });
  }
}
