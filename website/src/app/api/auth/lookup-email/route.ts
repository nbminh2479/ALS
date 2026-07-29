import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";

export async function GET(req: NextRequest) {
  const username = req.nextUrl.searchParams.get("username")?.trim();
  if (!username) {
    return NextResponse.json({ error: "Vui lòng nhập username" }, { status: 400 });
  }

  try {
    const admin = createAdminClient();
    const { data: profile } = await admin
      .from("profiles")
      .select("id")
      .eq("username", username)
      .maybeSingle();

    if (!profile) {
      return NextResponse.json({ error: "Username không tồn tại" }, { status: 404 });
    }

    const { data: userData } = await admin.auth.admin.getUserById(profile.id);
    if (!userData?.user?.email) {
      return NextResponse.json({ error: "Không tìm thấy email tương ứng cho username này" }, { status: 404 });
    }

    return NextResponse.json({ email: userData.user.email });
  } catch (e: any) {
    return NextResponse.json({ error: e.message || "Lỗi tra cứu thông tin" }, { status: 500 });
  }
}
