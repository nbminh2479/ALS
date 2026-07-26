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

    if (!newEmail) {
      return NextResponse.json({ error: "Thiếu email mới" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    const { data: profile } = await adminClient
      .from("profiles")
      .select("contact_email")
      .eq("id", user.id)
      .single();

    const currentEmail = profile?.contact_email || user.email;

    // If changing email (not first time), verify OTP sent to old email
    if (currentEmail) {
      if (!otpCode || !oldEmail) {
         return NextResponse.json({ error: "Yêu cầu mã xác thực từ email cũ" }, { status: 400 });
      }

      if (oldEmail !== currentEmail) {
        return NextResponse.json({ error: "Email cũ không khớp" }, { status: 400 });
      }

      // Verify OTP
      const { data: otpRecords, error: otpError } = await adminClient
        .from("email_otps")
        .select("*")
        .eq("email", oldEmail)
        .eq("otp_code", otpCode)
        .gte("expires_at", new Date().toISOString())
        .order("created_at", { ascending: false })
        .limit(1);

      if (otpError || !otpRecords || otpRecords.length === 0) {
        return NextResponse.json({ error: "Mã xác thực không hợp lệ hoặc đã hết hạn" }, { status: 400 });
      }
      
      // Clean up OTP
      await adminClient.from("email_otps").delete().eq("email", oldEmail);
    }

    // Update contact_email in profile
    const { error: updateError } = await adminClient
      .from("profiles")
      .update({ contact_email: newEmail })
      .eq("id", user.id);

    if (updateError) {
      console.error("Lỗi cập nhật email:", updateError);
      return NextResponse.json({ error: "Lỗi cập nhật email" }, { status: 500 });
    }

    return NextResponse.json({ success: true, message: "Cập nhật email thành công!" });
  } catch (error: any) {
    console.error("Lỗi update email:", error);
    return NextResponse.json({ error: "Lỗi hệ thống" }, { status: 500 });
  }
}
