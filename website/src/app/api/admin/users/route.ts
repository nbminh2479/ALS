import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { NextResponse } from "next/server";

/**
 * API tạo tài khoản mới (Admin only)
 * POST /api/admin/users
 */
export async function POST(request: Request) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });

  // Kiểm tra quyền admin
  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (profile?.role !== "admin") return NextResponse.json({ error: "Không có quyền" }, { status: 403 });

  const body = await request.json();
  const { email, password, username, fullName, role } = body;

  if (!email || !password || !username) {
    return NextResponse.json({ error: "Thiếu thông tin bắt buộc" }, { status: 400 });
  }

  // Dùng admin client để tạo user (bypass email confirmation)
  const adminClient = createAdminClient();
  const { data: newUser, error: authError } = await adminClient.auth.admin.createUser({
    email,
    password,
    email_confirm: true,
    user_metadata: { username, full_name: fullName || username, role: role || "user" },
  });

  if (authError) {
    return NextResponse.json({ error: authError.message }, { status: 400 });
  }

  // Cập nhật role trong profiles (trigger đã tạo profile tự động)
  if (newUser?.user && role && role !== "user") {
    await adminClient.from("profiles").update({ role, username, full_name: fullName }).eq("id", newUser.user.id);
  }

  return NextResponse.json({ success: true, userId: newUser?.user?.id });
}
