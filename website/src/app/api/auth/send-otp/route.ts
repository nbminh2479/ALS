import { createAdminClient } from "@/lib/supabase/admin";
import { sendOTP } from "@/lib/email";
import { NextResponse } from "next/server";

export async function POST(request: Request) {
  try {
    const { email } = await request.json();

    if (!email) {
      return NextResponse.json({ error: "Email là bắt buộc" }, { status: 400 });
    }

    // Generate a 6-digit OTP
    const otpCode = Math.floor(100000 + Math.random() * 900000).toString();
    
    // OTP expires in 5 minutes
    const expiresAt = new Date(Date.now() + 5 * 60 * 1000).toISOString();

    const adminClient = createAdminClient();

    // Store OTP in database
    const { error } = await adminClient
      .from("email_otps")
      .insert({
        email,
        otp_code: otpCode,
        expires_at: expiresAt
      });

    if (error) {
      console.error("Lỗi lưu OTP:", error);
      return NextResponse.json({ error: "Không thể lưu mã xác thực" }, { status: 500 });
    }

    // Send email
    await sendOTP(email, otpCode);

    return NextResponse.json({ success: true, message: "Mã xác thực đã được gửi" });
  } catch (error: any) {
    console.error("Lỗi gửi OTP:", error);
    return NextResponse.json({ error: "Đã xảy ra lỗi khi gửi mã xác thực" }, { status: 500 });
  }
}
