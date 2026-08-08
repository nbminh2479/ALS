import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { NextResponse } from "next/server";

/**
 * API kiểm tra xem địa chỉ email đã được liên kết với tài khoản nào khác hay chưa
 * POST /api/auth/settings/check-email
 */
export async function POST(request: Request) {
  try {
    const supabase = await createClient();
    const { data: { user } } = await supabase.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });
    }

    const { email } = await request.json();

    if (!email || typeof email !== "string" || !email.trim()) {
      return NextResponse.json({ available: false, message: "Email không được để trống" }, { status: 400 });
    }

    const cleanEmail = email.trim().toLowerCase();

    // Kiểm tra định dạng email
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(cleanEmail)) {
      return NextResponse.json({ available: false, message: "Định dạng email không hợp lệ" }, { status: 400 });
    }

    if (cleanEmail.endsWith("@als.internal")) {
      return NextResponse.json({ 
        available: false, 
        message: "Không được sử dụng email nội bộ hệ thống (@als.internal)" 
      }, { status: 400 });
    }

    const adminClient = createAdminClient();

    // 1. Kiểm tra trong bảng profiles (trường contact_email của các tài khoản khác)
    const { data: profileWithEmail, error: profileErr } = await adminClient
      .from("profiles")
      .select("id, username")
      .ilike("contact_email", cleanEmail)
      .neq("id", user.id)
      .maybeSingle();

    if (profileErr) {
      console.error("Lỗi truy vấn profiles check email:", profileErr);
    }

    if (profileWithEmail) {
      return NextResponse.json({ 
        available: false, 
        message: "Email này đã được liên kết với một tài khoản khác trong hệ thống." 
      });
    }

    // 2. Kiểm tra trong auth.users (các tài khoản đăng ký bằng email này)
    const { data: authUsers, error: authErr } = await adminClient.auth.admin.listUsers();
    if (!authErr && authUsers?.users) {
      const isAuthEmailTaken = authUsers.users.some(
        (u) => u.id !== user.id && 
               u.email?.toLowerCase() === cleanEmail && 
               !u.email?.endsWith("@als.internal")
      );

      if (isAuthEmailTaken) {
        return NextResponse.json({ 
          available: false, 
          message: "Email này đã được liên kết với một tài khoản khác trong hệ thống." 
        });
      }
    }

    return NextResponse.json({ 
      available: true, 
      message: "Email hợp lệ và có thể liên kết." 
    });
  } catch (error: any) {
    console.error("Lỗi check email:", error);
    return NextResponse.json({ error: "Lỗi hệ thống khi kiểm tra email" }, { status: 500 });
  }
}
