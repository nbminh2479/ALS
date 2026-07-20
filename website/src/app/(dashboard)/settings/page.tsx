import { createClient } from "@/lib/supabase/server";
import { Settings } from "lucide-react";
import AvatarUploader from "./AvatarUploader";
import SettingsForms from "./SettingsForms";

/**
 * Trang cài đặt — hiện tại hiển thị thông tin profile
 */
export default async function SettingsPage() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  const { data: profile } = await supabase
    .from("profiles")
    .select("*")
    .eq("id", user!.id)
    .single();

  return (
    <div className="max-w-2xl">
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-900">Cài đặt</h1>
        <p className="text-sm text-gray-500 mt-1">Thông tin tài khoản của bạn</p>
      </div>

      <div className="p-6 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
        <div className="flex items-center gap-4 mb-6 pb-6 border-b" style={{ borderColor: "var(--border)" }}>
          <AvatarUploader 
            currentAvatarUrl={profile?.avatar_url}
            userId={user!.id}
            initials={profile?.full_name?.charAt(0)?.toUpperCase() || profile?.username?.charAt(0)?.toUpperCase() || "U"}
          />
          <div>
            <p className="text-lg font-semibold text-gray-900">{profile?.full_name || profile?.username}</p>
            <p className="text-sm text-gray-500">@{profile?.username || "—"}</p>
            <p className="text-xs text-gray-400">Auth Email: {user?.email}</p>
          </div>
        </div>

        <div className="space-y-4">
          <div className="flex justify-between py-2">
            <span className="text-sm text-gray-500">User ID</span>
            <span className="text-sm font-mono text-gray-700">{user?.id?.slice(0, 8)}...</span>
          </div>
          <div className="flex justify-between py-2">
            <span className="text-sm text-gray-500">Vai trò</span>
            <span className="text-sm font-medium text-gray-900">{profile?.role}</span>
          </div>
          <div className="flex justify-between py-2">
            <span className="text-sm text-gray-500">Trạng thái</span>
            <span className={`text-xs font-semibold px-2 py-1 rounded-full ${profile?.is_active ? "bg-green-100 text-green-700" : "bg-red-100 text-red-700"}`}>
              {profile?.is_active ? "Hoạt động" : "Đã khóa"}
            </span>
          </div>
        </div>
      </div>

      <SettingsForms user={user} profile={profile} />
    </div>
  );
}
