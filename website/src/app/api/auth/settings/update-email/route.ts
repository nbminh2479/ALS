import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { NextResponse } from "next/server";

export async function POST(request: Request) {
  try {
    const supabase = await createClient();
    const { data: { user } } = await supabase.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });
    }

    const { newEmail, otpCode, oldEmail } = await request.json();

    if (!newEmail || typeof newEmail !== "string" || !newEmail.trim()) {
      return NextResponse.json({ error: "Vui lòng nhập địa chỉ email mới" }, { status: 400 });
    }

    const cleanNewEmail = newEmail.trim().toLowerCase();
    const cleanOtpCode = typeof otpCode === "string" ? otpCode.trim() : "";

    // Kiểm tra định dạng email
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(cleanNewEmail)) {
      return NextResponse.json({ error: "Định dạng email không hợp lệ" }, { status: 400 });
    }

    if (cleanNewEmail.endsWith("@als.internal")) {
      return NextResponse.json({ error: "Không được sử dụng email nội bộ hệ thống" }, { status: 400 });
    }

    if (!cleanOtpCode) {
      return NextResponse.json({ error: "Vui lòng nhập mã xác thực (OTP)" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    const { data: profile } = await adminClient
      .from("profiles")
      .select("contact_email")
      .eq("id", user.id)
      .single();

    // Chỉ coi là có email cũ nếu contact_email thực sự tồn tại và không phải email ảo @als.internal
    const currentEmail = (profile?.contact_email && !profile.contact_email.endsWith("@als.internal"))
      ? profile.contact_email.toLowerCase()
      : null;

    // Kiểm tra xem email mới có đang bị tài khoản khác sử dụng hay không
    const { data: existingProfile } = await adminClient
      .from("profiles")
      .select("id")
      .eq("contact_email", cleanNewEmail)
      .neq("id", user.id)
      .maybeSingle();

    if (existingProfile) {
      return NextResponse.json({ 
        error: "Địa chỉ email này đã được liên kết với một tài khoản khác trong hệ thống." 
      }, { status: 400 });
    }

    if (currentEmail) {
      // Trường hợp 1: Tài khoản ĐÃ CÓ email liên kết -> Đổi sang email khác
      // Mã OTP được gửi về email cũ để xác minh quyền sở hữu
      const cleanOldEmail = typeof oldEmail === "string" ? oldEmail.trim().toLowerCase() : "";

      if (!cleanOldEmail || cleanOldEmail !== currentEmail) {
        return NextResponse.json({ error: "Email cũ không khớp với thông tin tài khoản" }, { status: 400 });
      }

      // Xác thực OTP từ email cũ
      const { data: otpRecords, error: otpError } = await adminClient
        .from("email_otps")
        .select("*")
        .eq("email", cleanOldEmail)
        .eq("otp_code", cleanOtpCode)
        .gte("expires_at", new Date().toISOString())
        .order("created_at", { ascending: false })
        .limit(1);

      if (otpError || !otpRecords || otpRecords.length === 0) {
        return NextResponse.json({ error: "Mã xác thực không hợp lệ hoặc đã hết hạn" }, { status: 400 });
      }
      
      // Xóa OTP cũ
      await adminClient.from("email_otps").delete().eq("email", cleanOldEmail);
    } else {
      // Trường hợp 2: Tài khoản CHƯA CÓ email liên kết (Trắng mail) -> Thêm email mới lần đầu
      // Mã OTP được gửi về chính email MỚI để đảm bảo người dùng không gõ sai email
      const { data: otpRecords, error: otpError } = await adminClient
        .from("email_otps")
        .select("*")
        .eq("email", cleanNewEmail)
        .eq("otp_code", cleanOtpCode)
        .gte("expires_at", new Date().toISOString())
        .order("created_at", { ascending: false })
        .limit(1);

      if (otpError || !otpRecords || otpRecords.length === 0) {
        return NextResponse.json({ error: "Mã xác thực không hợp lệ hoặc đã hết hạn" }, { status: 400 });
      }

      // Xóa OTP đã xác nhận
      await adminClient.from("email_otps").delete().eq("email", cleanNewEmail);
    }

    // Cập nhật contact_email trong bảng profiles
    const { error: updateError } = await adminClient
      .from("profiles")
      .update({ contact_email: cleanNewEmail })
      .eq("id", user.id);

    if (updateError) {
      console.error("Lỗi cập nhật email:", updateError);
      return NextResponse.json({ error: "Lỗi hệ thống khi cập nhật email" }, { status: 500 });
    }

    return NextResponse.json({ 
      success: true, 
      message: currentEmail ? "Cập nhật email thành công!" : "Liên kết email mới thành công!" 
    });
  } catch (error: any) {
    console.error("Lỗi update email:", error);
    return NextResponse.json({ error: "Lỗi hệ thống" }, { status: 500 });
  }
}
