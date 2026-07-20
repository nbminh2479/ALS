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

    // Kiểm tra quyền admin
    const { data: profile } = await supabase
      .from("profiles")
      .select("role")
      .eq("id", user.id)
      .single();

    if (!profile || profile.role !== "admin") {
      return NextResponse.json({ error: "Không có quyền" }, { status: 403 });
    }

    const { userId } = await request.json();

    if (!userId) {
      return NextResponse.json({ error: "Thiếu userId" }, { status: 400 });
    }

    // Tạo mật khẩu ngẫu nhiên
    const newPassword = Math.random().toString(36).slice(-8) + "Aa1@";

    const adminClient = createAdminClient();
    const { error: updateError } = await adminClient.auth.admin.updateUserById(userId, {
      password: newPassword,
    });

    if (updateError) {
      console.error("Lỗi cấp lại mật khẩu:", updateError);
      return NextResponse.json({ error: "Lỗi hệ thống khi cấp lại mật khẩu" }, { status: 500 });
    }

    return NextResponse.json({ success: true, newPassword });
  } catch (error: any) {
    console.error("API error:", error);
    return NextResponse.json({ error: "Lỗi server" }, { status: 500 });
  }
}
