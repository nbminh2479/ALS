import { createClient } from "@/lib/supabase/server";
import { NextResponse } from "next/server";

/**
 * Auth callback route — xử lý redirect từ Supabase Auth:
 * - Xác thực email → redirect trang thành công
 * - Reset password → redirect /reset-password
 */
export async function GET(request: Request) {
  const { searchParams, origin } = new URL(request.url);
  const code = searchParams.get("code");
  const type = searchParams.get("type");
  const next = searchParams.get("next") ?? (type === "recovery" ? "/reset-password" : "/overview");

  if (code) {
    const supabase = await createClient();
    const { error } = await supabase.auth.exchangeCodeForSession(code);

    if (!error) {
      // Xác thực email → đăng xuất và chuyển đến trang thông báo thành công
      if (type === "signup" || type === "email") {
        await supabase.auth.signOut();
        return NextResponse.redirect(`${origin}/verify-success`);
      }
      // Recovery (Quên mật khẩu) → chuyển trực tiếp tới trang đặt lại mật khẩu mới
      if (type === "recovery") {
        return NextResponse.redirect(`${origin}/reset-password`);
      }
      // Chuyển hướng tới trang kế tiếp
      return NextResponse.redirect(`${origin}${next}`);
    }
  }

  return NextResponse.redirect(`${origin}/login?error=auth_callback_failed`);
}
