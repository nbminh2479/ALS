import { createAdminClient } from "@/lib/supabase/admin";
import { NextResponse } from "next/server";
import { cookies } from "next/headers";
import { signGuestEmail, verifyGuestSession } from "@/lib/utils/session";

export async function GET(request: Request) {
  try {
    const cookieStore = await cookies();
    const sessionCookie = cookieStore.get("guest_session")?.value;
    
    const email = verifyGuestSession(sessionCookie);
    if (!email) {
      return NextResponse.json({ error: "Không tìm thấy phiên hợp lệ" }, { status: 401 });
    }

    const adminClient = createAdminClient();
    const { data: applications, error: fetchError } = await adminClient
      .from("role_applications")
      .select("*")
      .eq("email", email)
      .order("created_at", { ascending: false });

    if (fetchError) {
      return NextResponse.json({ error: "Lỗi lấy dữ liệu" }, { status: 500 });
    }

    return NextResponse.json({ success: true, email, applications });
  } catch (error) {
    return NextResponse.json({ error: "Lỗi hệ thống" }, { status: 500 });
  }
}

export async function POST(request: Request) {
  try {
    const { email, otpCode } = await request.json();

    if (!email || !otpCode) {
      return NextResponse.json({ error: "Vui lòng cung cấp email và mã xác nhận" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    // Verify OTP
    const { data: otpData, error: otpError } = await adminClient
      .from("email_otps")
      .select("*")
      .eq("email", email)
      .eq("otp_code", otpCode)
      .gte("expires_at", new Date().toISOString())
      .order("created_at", { ascending: false })
      .limit(1)
      .single();

    if (otpError || !otpData) {
      return NextResponse.json({ error: "Mã xác thực không hợp lệ hoặc đã hết hạn" }, { status: 400 });
    }

    // Set guest session cookie (7 days)
    const signature = signGuestEmail(email);
    const cookieStore = await cookies();
    cookieStore.set("guest_session", signature, {
      httpOnly: true,
      secure: process.env.NODE_ENV === "production",
      sameSite: "lax",
      maxAge: 7 * 24 * 60 * 60 // 7 days
    });

    // Fetch applications
    const { data: applications, error: fetchError } = await adminClient
      .from("role_applications")
      .select("*")
      .eq("email", email)
      .order("created_at", { ascending: false });

    if (fetchError) {
      console.error("Lỗi lấy danh sách hồ sơ:", fetchError);
      return NextResponse.json({ error: "Lỗi hệ thống khi tải dữ liệu" }, { status: 500 });
    }

    return NextResponse.json({ success: true, applications });
  } catch (error: any) {
    console.error("Lỗi lookup application:", error);
    return NextResponse.json({ error: "Đã xảy ra lỗi hệ thống" }, { status: 500 });
  }
}

export async function DELETE() {
  try {
    const cookieStore = await cookies();
    cookieStore.delete("guest_session");
    return NextResponse.json({ success: true, message: "Đã xóa phiên làm việc thành công" });
  } catch (error) {
    return NextResponse.json({ error: "Lỗi hệ thống khi xóa phiên" }, { status: 500 });
  }
}
