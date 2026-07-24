import { createClient } from "@/lib/supabase/server";
import { Users, BookOpen, ClipboardCheck, Flag, Headphones, UserCheck } from "lucide-react";
import Link from "next/link";
import CreatorDashboard from "./CreatorDashboard";
import AdminDashboard from "./AdminDashboard";

/**
 * Trang tổng quan — hiển thị thống kê theo role.
 * Admin: tất cả stats. Creator: stats bài học. Reviewer: stats duyệt bài.
 */
export default async function OverviewPage() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  const { data: profile } = await supabase
    .from("profiles")
    .select("role")
    .eq("id", user!.id)
    .single();

  const role = profile?.role || "user";

  if (role === "admin") {
    return <AdminDashboard />;
  }

  if (role === "content_creator") {
    return <CreatorDashboard user={user!} />;
  }

  // Lấy thống kê
  const [
    { count: totalUsers },
    { count: totalLessons },
    { count: pendingReviews },
    { count: pendingReports },
    { count: pendingApps },
    { count: pendingComplaints },
  ] = await Promise.all([
    supabase.from("profiles").select("*", { count: "exact", head: true }),
    supabase.from("lessons").select("*", { count: "exact", head: true }),
    supabase.from("lessons").select("*", { count: "exact", head: true }).eq("is_approved", false),
    supabase.from("reports").select("*", { count: "exact", head: true }).eq("status", "pending"),
    supabase.from("role_applications").select("*", { count: "exact", head: true }).eq("status", "pending"),
    supabase.from("complaints").select("*", { count: "exact", head: true }).eq("status", "pending"),
  ]);

  // Stats cards data theo role
  const adminStats = [
    { label: "Tổng người dùng", value: totalUsers || 0, icon: Users, color: "#6366f1", bg: "#eef2ff", href: "/users" },
    { label: "Tổng bài học", value: totalLessons || 0, icon: BookOpen, color: "#06b6d4", bg: "#ecfeff", href: "/lessons" },
    { label: "Chờ duyệt", value: pendingReviews || 0, icon: ClipboardCheck, color: "#f59e0b", bg: "#fef3c7", href: "/reviews" },
    { label: "Báo cáo mới", value: pendingReports || 0, icon: Flag, color: "#ef4444", bg: "#fee2e2", href: "/reports" },
    { label: "Hồ sơ ứng tuyển", value: pendingApps || 0, icon: UserCheck, color: "#10b981", bg: "#d1fae5", href: "/users/applications" },
  ];

  // Creator stats
  let creatorStats: typeof adminStats = [];
  if (role === "content_creator") {
    const { count: myLessons } = await supabase.from("lessons").select("*", { count: "exact", head: true }).eq("creator_id", user!.id);
    const { count: approvedLessons } = await supabase.from("lessons").select("*", { count: "exact", head: true }).eq("creator_id", user!.id).eq("is_approved", true);
    const { count: myPending } = await supabase.from("lessons").select("*", { count: "exact", head: true }).eq("creator_id", user!.id).eq("is_approved", false);
    creatorStats = [
      { label: "Bài học của tôi", value: myLessons || 0, icon: BookOpen, color: "#6366f1", bg: "#eef2ff", href: "/creator/my-lessons" },
      { label: "Đã duyệt", value: approvedLessons || 0, icon: ClipboardCheck, color: "#10b981", bg: "#d1fae5", href: "/creator/my-lessons" },
      { label: "Chờ duyệt", value: myPending || 0, icon: Headphones, color: "#f59e0b", bg: "#fef3c7", href: "/creator/my-lessons" },
    ];
  }

  // Reviewer stats
  let reviewerStats: typeof adminStats = [];
  if (role === "content_reviewer") {
    const { count: toReview } = await supabase.from("lessons").select("*", { count: "exact", head: true }).eq("is_approved", false);
    const { count: reviewed } = await supabase.from("lessons").select("*", { count: "exact", head: true }).eq("approved_by", user!.id);
    reviewerStats = [
      { label: "Chờ duyệt", value: toReview || 0, icon: ClipboardCheck, color: "#f59e0b", bg: "#fef3c7", href: "/reviews" },
      { label: "Đã duyệt", value: reviewed || 0, icon: BookOpen, color: "#10b981", bg: "#d1fae5", href: "/reviews" },
    ];
  }

  const stats = role === "admin" ? adminStats : role === "content_creator" ? creatorStats : role === "content_reviewer" ? reviewerStats : [];

  return (
    <div>
      <div className="mb-6">
        <h1 className="text-2xl lg:text-3xl font-bold text-gray-900">Tổng quan</h1>
        <p className="text-sm text-gray-500 mt-1">Chào mừng bạn quay trở lại!</p>
      </div>

      {/* Stats Grid */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-5 gap-4 mb-8">
        {stats.map((stat) => {
          const Icon = stat.icon;
          return (
            <Link key={stat.label} href={stat.href}
              className="group p-5 rounded-xl border bg-white hover:shadow-md transition-all"
              style={{ borderColor: "var(--border)" }}>
              <div className="flex items-center justify-between mb-3">
                <div className="w-10 h-10 rounded-lg flex items-center justify-center" style={{ background: stat.bg }}>
                  <Icon className="w-5 h-5" style={{ color: stat.color }} />
                </div>
              </div>
              <p className="text-2xl font-bold text-gray-900">{stat.value}</p>
              <p className="text-sm text-gray-500 mt-1">{stat.label}</p>
            </Link>
          );
        })}
      </div>

      {/* User role message */}
      {role === "user" && (
        <div className="p-6 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
          <h2 className="text-lg font-semibold text-gray-900 mb-2">Bạn đang dùng tài khoản người dùng</h2>
          <p className="text-sm text-gray-500 mb-4">
            Để truy cập các tính năng quản lý nội dung, bạn cần đăng ký vai trò cộng tác viên.
          </p>
          <Link href="/apply-role"
            className="inline-flex items-center gap-2 px-4 py-2 rounded-lg text-white text-sm font-semibold transition-all"
            style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>
            <UserCheck className="w-4 h-4" />
            Đăng ký cộng tác viên
          </Link>
        </div>
      )}

      {/* Hoạt động gần đây (Admin) */}
      {role === "admin" && (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
          {/* Bài học mới */}
          <RecentLessons />
          {/* Reports mới */}
          <RecentReports />
        </div>
      )}
    </div>
  );
}

/** Bài học mới nhất (component phụ) */
async function RecentLessons() {
  const supabase = await createClient();
  const { data: lessons } = await supabase
    .from("lessons")
    .select("id, title, is_approved, created_at, profiles!lessons_creator_id_fkey(full_name)")
    .order("created_at", { ascending: false })
    .limit(5);

  return (
    <div className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
      <h3 className="text-lg font-semibold text-gray-900 mb-4">Bài học mới nhất</h3>
      <div className="space-y-3">
        {(lessons || []).map((lesson) => (
          <div key={lesson.id} className="flex items-center justify-between py-2 border-b last:border-0" style={{ borderColor: "var(--border-light)" }}>
            <div className="min-w-0 flex-1">
              <p className="text-sm font-medium text-gray-900 truncate">{lesson.title}</p>
              <p className="text-xs text-gray-400">
                {(lesson.profiles as unknown as { full_name: string } | null)?.full_name || "—"}
              </p>
            </div>
            <span className={`text-xs font-semibold px-2 py-1 rounded-full ${lesson.is_approved ? "bg-green-100 text-green-700" : "bg-yellow-100 text-yellow-700"}`}>
              {lesson.is_approved ? "Đã duyệt" : "Chờ duyệt"}
            </span>
          </div>
        ))}
        {(!lessons || lessons.length === 0) && (
          <p className="text-sm text-gray-400 text-center py-4">Chưa có bài học nào</p>
        )}
      </div>
    </div>
  );
}

/** Reports gần đây (component phụ) */
async function RecentReports() {
  const supabase = await createClient();
  const { data: reports } = await supabase
    .from("reports")
    .select("id, reason, status, created_at, profiles!reports_reporter_id_fkey(full_name)")
    .order("created_at", { ascending: false })
    .limit(5);

  const statusColors: Record<string, string> = {
    pending: "bg-yellow-100 text-yellow-700",
    reviewed: "bg-blue-100 text-blue-700",
    resolved: "bg-green-100 text-green-700",
    dismissed: "bg-gray-100 text-gray-700",
  };

  return (
    <div className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
      <h3 className="text-lg font-semibold text-gray-900 mb-4">Báo cáo gần đây</h3>
      <div className="space-y-3">
        {(reports || []).map((report) => (
          <div key={report.id} className="flex items-center justify-between py-2 border-b last:border-0" style={{ borderColor: "var(--border-light)" }}>
            <div className="min-w-0 flex-1">
              <p className="text-sm font-medium text-gray-900 truncate">{report.reason}</p>
              <p className="text-xs text-gray-400">
                {(report.profiles as unknown as { full_name: string } | null)?.full_name || "—"}
              </p>
            </div>
            <span className={`text-xs font-semibold px-2 py-1 rounded-full ${statusColors[report.status] || ""}`}>
              {report.status}
            </span>
          </div>
        ))}
        {(!reports || reports.length === 0) && (
          <p className="text-sm text-gray-400 text-center py-4">Chưa có báo cáo nào</p>
        )}
      </div>
    </div>
  );
}
