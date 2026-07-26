import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { sendOTP } from "@/lib/email";
import { NextResponse } from "next/server";

export async function POST(request: Request) {
  try {
    const supabase = await createClient();
    const { data: { user } } = await supabase.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });
    }

    const { email } = await request.json();

    if (!email) {
      return NextResponse.json({ error: "Email là bắt buộc" }, { status: 400 });
    }

    const { data: profile } = await supabase.from("profiles").select("contact_email").eq("id", user.id).single();
    const allowedEmail = profile?.contact_email || user.email;

    if (email !== allowedEmail) {
      return NextResponse.json({ error: "Email không khớp với tài khoản của bạn" }, { status: 403 });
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
      console.error("Lỗi lưu OTP settings:", error);
      return NextResponse.json({ error: "Không thể lưu mã xác thực" }, { status: 500 });
    }

    // Send email
    await sendOTP(email, otpCode);

    return NextResponse.json({ success: true, message: "Mã xác thực đã được gửi" });
  } catch (error: any) {
    console.error("Lỗi gửi OTP settings:", error);
    return NextResponse.json({ error: "Đã xảy ra lỗi khi gửi mã xác thực" }, { status: 500 });
  }
}
