import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";
import { NextResponse } from "next/server";

export async function POST(request: Request) {
  try {
    const { lesson_id } = await request.json();
    if (!lesson_id) {
      return NextResponse.json({ error: "Thiếu lesson_id" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    // 1. Lấy listen_count hiện tại
    const { data: lesson } = await adminClient
      .from("lessons")
      .select("listen_count")
      .eq("id", lesson_id)
      .single();

    const currentCount = lesson?.listen_count || 0;
    const newCount = currentCount + 1;

    // 2. Cập nhật lượt nghe vào bảng lessons
    await adminClient
      .from("lessons")
      .update({ listen_count: newCount })
      .eq("id", lesson_id);

    // 3. Nếu người dùng đã đăng nhập, ghi log vào bảng listening_history
    try {
      const supabase = await createClient();
      const { data: { user } } = await supabase.auth.getUser();
      if (user) {
        await adminClient.from("listening_history").insert({
          user_id: user.id,
          lesson_id: lesson_id,
          listened_at: new Date().toISOString(),
        });
      }
    } catch (historyErr) {
      console.warn("[Listening History Log Warning]:", historyErr);
    }

    return NextResponse.json({ success: true, listen_count: newCount });
  } catch (error: any) {
    console.error("[Listen API Error]:", error);
    return NextResponse.json({ error: error.message || "Lỗi hệ thống" }, { status: 500 });
  }
}
