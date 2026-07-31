import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";

export async function GET(request: NextRequest) {
  try {
    const { searchParams } = new URL(request.url);
    const username = searchParams.get("username")?.trim();

    if (!username) {
      return NextResponse.json({ error: "Thiếu username" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    // 1. Tìm profile theo username
    const { data: profile, error: profileErr } = await adminClient
      .from("profiles")
      .select("id")
      .eq("username", username)
      .maybeSingle();

    if (profileErr || !profile) {
      return NextResponse.json({ error: "Tên đăng nhập không tồn tại" }, { status: 404 });
    }

    // 2. Lấy email từ auth.users bằng Admin client
    const { data: userData, error: userErr } = await adminClient.auth.admin.getUserById(profile.id);

    if (userErr || !userData?.user?.email) {
      return NextResponse.json({ error: "Không tìm thấy email liên kết với tên đăng nhập này" }, { status: 404 });
    }

    return NextResponse.json({ success: true, email: userData.user.email });
  } catch (err: any) {
    console.error("[Lookup Email API Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
