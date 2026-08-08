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

    const { email, purpose, isNewEmail } = await request.json();

    if (!email || typeof email !== "string" || !email.trim()) {
      return NextResponse.json({ error: "Email là bắt buộc" }, { status: 400 });
    }

    const cleanEmail = email.trim().toLowerCase();

    // Kiểm tra định dạng email cơ bản
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(cleanEmail)) {
      return NextResponse.json({ error: "Định dạng email không hợp lệ" }, { status: 400 });
    }

    if (cleanEmail.endsWith("@als.internal")) {
      return NextResponse.json({ error: "Không được sử dụng email nội bộ hệ thống" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    const { data: profile } = await adminClient
      .from("profiles")
      .select("contact_email")
      .eq("id", user.id)
      .single();

    const allowedEmail = (profile?.contact_email && !profile.contact_email.endsWith("@als.internal")) 
      ? profile.contact_email.toLowerCase()
      : null;

    const isLinkingNewEmail = isNewEmail || purpose === "link_new_email" || !allowedEmail;

    if (isLinkingNewEmail) {
      // Kiểm tra xem email mới này đã được tài khoản khác liên kết chưa
      const { data: existingProfile } = await adminClient
        .from("profiles")
        .select("id")
        .eq("contact_email", cleanEmail)
        .neq("id", user.id)
        .maybeSingle();

      if (existingProfile) {
        return NextResponse.json({ 
          error: "Địa chỉ email này đã được liên kết với một tài khoản khác trong hệ thống." 
        }, { status: 400 });
      }
    } else {
      // Đang yêu cầu OTP từ email cũ hiện tại
      if (cleanEmail !== allowedEmail) {
        return NextResponse.json({ error: "Email không khớp với tài khoản của bạn" }, { status: 403 });
      }
    }

    // Generate a 6-digit OTP
    const otpCode = Math.floor(100000 + Math.random() * 900000).toString();
    
    // OTP expires in 5 minutes
    const expiresAt = new Date(Date.now() + 5 * 60 * 1000).toISOString();

    // Store OTP in database
    const { error } = await adminClient
      .from("email_otps")
      .insert({
        email: cleanEmail,
        otp_code: otpCode,
        expires_at: expiresAt
      });

    if (error) {
      console.error("Lỗi lưu OTP settings:", error);
      return NextResponse.json({ error: "Không thể lưu mã xác thực" }, { status: 500 });
    }

    // Xác định ngữ cảnh để gửi email với nội dung tương ứng
    let emailPurpose: "link_email" | "change_email" | "change_username" = "link_email";
    if (!isLinkingNewEmail) {
      emailPurpose = purpose === "change_username" ? "change_username" : "change_email";
    }

    // Send email
    await sendOTP(cleanEmail, otpCode, emailPurpose);

    return NextResponse.json({ 
      success: true, 
      message: isLinkingNewEmail 
        ? "Mã xác thực đã được gửi đến địa chỉ email mới của bạn." 
        : "Mã xác thực đã được gửi đến email của bạn." 
    });
  } catch (error: any) {
    console.error("Lỗi gửi OTP settings:", error);
    return NextResponse.json({ error: "Đã xảy ra lỗi khi gửi mã xác thực" }, { status: 500 });
  }
}
