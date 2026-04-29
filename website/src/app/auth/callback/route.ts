import { createClient } from "@/lib/supabase/server";
import { NextResponse } from "next/server";

/**
 * Auth callback route — xử lý redirect từ Supabase Auth:
 * - Xác thực email → redirect trang thành công
 * - Reset password → redirect overview
 */
export async function GET(request: Request) {
  const { searchParams, origin } = new URL(request.url);
  const code = searchParams.get("code");
  const type = searchParams.get("type");
  const next = searchParams.get("next") ?? "/overview";

  if (code) {
    const supabase = await createClient();
    const { error } = await supabase.auth.exchangeCodeForSession(code);

    if (!error) {
      // Xác thực email → đăng xuất và chuyển đến trang thông báo thành công
      if (type === "signup" || type === "email") {
        await supabase.auth.signOut();
        return NextResponse.redirect(`${origin}/verify-success`);
      }
      // Recovery hoặc khác → redirect dashboard
      return NextResponse.redirect(`${origin}${next}`);
    }
  }

  return NextResponse.redirect(`${origin}/login?error=auth_callback_failed`);
}
