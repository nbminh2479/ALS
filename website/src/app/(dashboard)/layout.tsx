import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import Sidebar from "@/components/layout/Sidebar";
import Header from "@/components/layout/Header";
import type { UserRole } from "@/types/database";

/**
 * Dashboard layout — bọc tất cả trang trong (dashboard).
 * Kiểm tra auth + lấy profile, render sidebar + header theo role.
 */
export default async function DashboardLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const supabase = await createClient();

  // Kiểm tra đăng nhập
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) {
    redirect("/login");
  }

  // Lấy profile
  const { data: profile } = await supabase
    .from("profiles")
    .select("role, username, full_name, avatar_url, is_active")
    .eq("id", user.id)
    .single();

  // Tài khoản bị khóa
  if (profile && !profile.is_active) {
    redirect("/login?error=account_disabled");
  }

  const role = (profile?.role || "user") as UserRole;

  return (
    <div className="flex min-h-screen" style={{ background: "var(--background)" }}>
      {/* Sidebar */}
      <Sidebar role={role} username={profile?.username} avatarUrl={profile?.avatar_url} />

      {/* Main area — dịch sang phải khi có sidebar */}
      <div className="flex-1 flex flex-col lg:ml-64 min-h-screen pb-16 lg:pb-0">
        {/* Header */}
        <Header
          role={role}
          username={profile?.username}
          fullName={profile?.full_name}
          avatarUrl={profile?.avatar_url}
        />

        {/* Page content */}
        <main className="flex-1 p-4 lg:p-6 animate-fade-in">
          {children}
        </main>
      </div>
    </div>
  );
}
