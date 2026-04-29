import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

/**
 * Trang gốc — redirect tự động:
 * - Đã đăng nhập → /overview (dashboard)
 * - Chưa đăng nhập → /login
 */
export default async function HomePage() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();

  if (user) {
    redirect("/overview");
  } else {
    redirect("/login");
  }
}
