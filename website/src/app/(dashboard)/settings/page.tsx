import { createClient } from "@/lib/supabase/server";
import { Settings } from "lucide-react";
import AvatarUploader from "./AvatarUploader";
import SettingsForms from "./SettingsForms";
import CopyUserIdButton from "./CopyUserIdButton";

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
    <div className="max-w-4xl mx-auto space-y-6 pb-12 animate-fade-in">
      <div>
        <h1 className="text-2xl font-extrabold text-gray-900">Cài đặt</h1>
        <p className="text-sm text-gray-500 mt-1">Quản lý thông tin cá nhân, bảo mật và cấu hình trình phát Audio</p>
      </div>

      {/* THẺ THÔNG TIN TÀI KHOẢN */}
      <div className="p-6 rounded-2xl border bg-white shadow-sm" style={{ borderColor: "var(--border)" }}>
        <div className="flex items-center gap-4 mb-6 pb-6 border-b border-gray-100">
          <AvatarUploader 
            currentAvatarUrl={profile?.avatar_url}
            userId={user!.id}
            initials={profile?.full_name?.charAt(0)?.toUpperCase() || profile?.username?.charAt(0)?.toUpperCase() || "U"}
          />
          <div>
            <p className="text-lg font-bold text-gray-900">{profile?.full_name || profile?.username}</p>
            <p className="text-sm font-semibold text-indigo-600">@{profile?.username || "—"}</p>
            <p className="text-xs text-gray-400 mt-0.5">Auth Email: {user?.email}</p>
          </div>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-3 gap-4 text-xs">
          <div className="p-3 bg-gray-50 rounded-xl border border-gray-100 flex flex-col justify-between">
            <span className="text-gray-500 font-semibold">User ID</span>
            <CopyUserIdButton userId={user?.id || ""} />
          </div>
          <div className="p-3 bg-gray-50 rounded-xl border border-gray-100 flex flex-col justify-between">
            <span className="text-gray-500 font-semibold">Vai trò hệ thống</span>
            <span className="font-bold text-indigo-700 capitalize mt-1">{profile?.role || "user"}</span>
          </div>
          <div className="p-3 bg-gray-50 rounded-xl border border-gray-100 flex flex-col justify-between">
            <span className="text-gray-500 font-semibold">Trạng thái tài khoản</span>
            <span className={`w-max font-extrabold px-2.5 py-0.5 rounded-full mt-1 ${profile?.is_active ? "bg-emerald-100 text-emerald-700" : "bg-red-100 text-red-700"}`}>
              {profile?.is_active ? "🟢 Hoạt động" : "🔴 Đã khóa"}
            </span>
          </div>
        </div>
      </div>

      <SettingsForms user={user} profile={profile} />
    </div>
  );
}
