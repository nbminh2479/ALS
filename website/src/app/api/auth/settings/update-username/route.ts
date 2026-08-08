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

    const { newUsername, otpCode, email } = await request.json();

    if (!newUsername || !otpCode || !email) {
      return NextResponse.json({ error: "Thiếu thông tin bắt buộc" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    // 1. Verify user hasn't changed username yet
    const { data: profile } = await adminClient
      .from("profiles")
      .select("username_changed, contact_email")
      .eq("id", user.id)
      .single();

    if (!profile) {
      return NextResponse.json({ error: "Không tìm thấy hồ sơ" }, { status: 404 });
    }

    if (profile.username_changed) {
      return NextResponse.json({ error: "Bạn đã đổi username 1 lần rồi, không thể đổi nữa." }, { status: 400 });
    }

    // Must have a contact email to change username, and OTP must be sent to that email
    const verificationEmail = (profile.contact_email && !profile.contact_email.endsWith("@als.internal"))
      ? profile.contact_email
      : null;

    if (!verificationEmail) {
      return NextResponse.json({ error: "Bạn cần liên kết email cá nhân trước khi đổi username" }, { status: 400 });
    }

    if (email !== verificationEmail) {
      return NextResponse.json({ error: "Email không khớp với tài khoản" }, { status: 400 });
    }

    // 2. Verify OTP
    const { data: otpRecords, error: otpError } = await adminClient
      .from("email_otps")
      .select("*")
      .eq("email", email)
      .eq("otp_code", otpCode)
      .gte("expires_at", new Date().toISOString())
      .order("created_at", { ascending: false })
      .limit(1);

    if (otpError || !otpRecords || otpRecords.length === 0) {
      return NextResponse.json({ error: "Mã xác thực không hợp lệ hoặc đã hết hạn" }, { status: 400 });
    }

    // 3. Verify username is unique
    const { data: existingUser } = await adminClient
      .from("profiles")
      .select("id")
      .eq("username", newUsername)
      .maybeSingle();

    if (existingUser) {
      return NextResponse.json({ error: "Username này đã được sử dụng" }, { status: 400 });
    }

    // 4. Update username and set username_changed to true
    const { error: updateError } = await adminClient
      .from("profiles")
      .update({
        username: newUsername,
        username_changed: true
      })
      .eq("id", user.id);

    if (updateError) {
      console.error("Lỗi cập nhật username:", updateError);
      return NextResponse.json({ error: "Lỗi cập nhật username" }, { status: 500 });
    }

    // Clean up OTP
    await adminClient.from("email_otps").delete().eq("email", email);

    return NextResponse.json({ success: true, message: "Đổi username thành công!" });
  } catch (error: any) {
    console.error("Lỗi update username:", error);
    return NextResponse.json({ error: "Lỗi hệ thống" }, { status: 500 });
  }
}
