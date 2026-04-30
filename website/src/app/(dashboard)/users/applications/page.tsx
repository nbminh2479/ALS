"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { CheckCircle, XCircle, FileText, Eye, Loader2, Download } from "lucide-react";
import { formatRoleName, formatDateTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang quản lý hồ sơ ứng tuyển cộng tác viên — Admin Only.
 *
 * Chức năng:
 * - Xem danh sách tất cả đơn ứng tuyển (pending/approved/rejected)
 * - Lọc theo trạng thái bằng filter buttons
 * - Xem file minh chứng (signedUrl từ Supabase Storage private bucket)
 * - Duyệt/từ chối hồ sơ qua API route /api/admin/applications
 *
 * Bảng: public.role_applications
 * - Join profiles qua FK role_applications_user_id_fkey để hiện tên/username
 * - RLS: "role_applications_select_admin" → admin xem tất cả đơn
 *
 * Storage: bucket "role-applications" (private)
 * - File minh chứng lưu tại path: `{user_id}/{uuid}.{ext}`
 * - Admin xem file qua createSignedUrl() (tạo URL tạm thời 1 giờ)
 */
export default function ApplicationsPage() {
  /** Supabase client khởi tạo từ @supabase/ssr createBrowserClient */
  const supabase = createClient();
  const { showToast } = useToast();

  /** Danh sách đơn ứng tuyển (join profiles để lấy tên, username, avatar) */
  const [apps, setApps] = useState<any[]>([]);
  /** Trạng thái loading khi đang fetch data */
  const [loading, setLoading] = useState(true);
  /** Bộ lọc status: "pending" | "approved" | "rejected" | "" (tất cả) */
  const [statusFilter, setStatusFilter] = useState("pending");
  /** Đơn đang chọn để duyệt/từ chối (hiện modal) */
  const [selectedApp, setSelectedApp] = useState<any>(null);
  /** Nội dung ghi chú của admin khi duyệt/từ chối */
  const [reviewNote, setReviewNote] = useState("");
  /** Trạng thái đang xử lý duyệt/từ chối */
  const [processing, setProcessing] = useState(false);

  /**
   * fetchApps: Lấy danh sách đơn ứng tuyển từ bảng role_applications.
   *
   * Sử dụng Supabase PostgREST query:
   * - .select("*, profiles!FK(...)") — join bảng profiles qua foreign key
   * - .order("created_at", {ascending: false}) — sắp xếp mới nhất trước
   * - .eq("status", filter) — lọc theo trạng thái nếu có
   *
   * RLS policy "role_applications_select_admin" cho phép admin xem tất cả.
   */
  const fetchApps = useCallback(async () => {
    setLoading(true);
    let query = supabase
      .from("role_applications")
      .select("*, profiles!role_applications_user_id_fkey(full_name, username, avatar_url, role)")
      .order("created_at", { ascending: false });

    if (statusFilter) query = query.eq("status", statusFilter);

    const { data, error } = await query;
    if (error) console.error("[APPS] Fetch error:", error);
    setApps(data || []);
    setLoading(false);
  }, [statusFilter]);

  useEffect(() => { fetchApps(); }, [fetchApps]);

  /**
   * handleViewFile: Tạo signed URL tạm thời để admin xem file minh chứng.
   *
   * Bucket "role-applications" là private → không dùng getPublicUrl được.
   * Dùng supabase.storage.from("role-applications").createSignedUrl(path, 3600)
   * → tạo URL có thời hạn 1 giờ (3600 giây) để download/xem file.
   *
   * @param path - Relative path trong bucket, VD: "{user_id}/{uuid}.pdf"
   */
  async function handleViewFile(path: string) {
    const { data, error } = await supabase.storage
      .from("role-applications")
      .createSignedUrl(path, 3600); // URL hết hạn sau 1 giờ

    if (error || !data?.signedUrl) {
      console.error("[APPS] SignedUrl error:", error);
      showToast("error", "Không thể mở file: " + (error?.message || "Lỗi không xác định"));
      return;
    }

    window.open(data.signedUrl, "_blank");
  }

  /**
   * handleReview: Gọi API /api/admin/applications để duyệt/từ chối hồ sơ.
   *
   * API route sử dụng Supabase service_role key (bypass RLS) để:
   * 1. Cập nhật status trong bảng role_applications
   * 2. Cập nhật role trong bảng profiles (nếu approved)
   * 3. Gửi email thông báo kết quả cho user qua Nodemailer
   * 4. Tạo notification trong bảng notifications
   *
   * @param appId - UUID của đơn ứng tuyển
   * @param userId - UUID của người nộp đơn
   * @param approved - true = duyệt, false = từ chối
   * @param requestedRole - Vai trò xin: "content_creator" | "content_reviewer"
   */
  async function handleReview(appId: string, userId: string, approved: boolean, requestedRole: string) {
    setProcessing(true);
    try {
      const res = await fetch("/api/admin/applications", {
        method: "PUT",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ appId, userId, approved, requestedRole, reviewNote }),
      });
      const data = await res.json();

      if (data.error) {
        showToast("error", data.error);
      } else {
        showToast("success", approved ? "Đã duyệt hồ sơ thành công" : "Đã từ chối hồ sơ");
        setSelectedApp(null);
        setReviewNote("");
        fetchApps();
      }
    } catch (err: any) {
      console.error("[APPS] Review error:", err);
      showToast("error", "Có lỗi xảy ra khi xử lý hồ sơ");
    }
    setProcessing(false);
  }

  /** Map status → CSS class cho badge hiển thị */
  const statusColors: Record<string, string> = {
    pending: "bg-yellow-100 text-yellow-700",
    approved: "bg-green-100 text-green-700",
    rejected: "bg-red-100 text-red-700",
  };

  return (
    <div>
      {/* === Header === */}
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-900">Hồ sơ ứng tuyển cộng tác viên</h1>
        <p className="text-sm text-gray-500 mt-1">Duyệt hồ sơ đăng ký vai trò content creator / reviewer</p>
      </div>

      {/* === Filter buttons: lọc theo status === */}
      <div className="flex gap-2 mb-4">
        {["pending", "approved", "rejected", ""].map((s) => (
          <button key={s} onClick={() => setStatusFilter(s)}
            className={`px-3 py-1.5 text-sm font-medium rounded-lg transition-all ${
              statusFilter === s ? "bg-indigo-100 text-indigo-700" : "bg-white text-gray-500 hover:bg-gray-50"
            }`} style={{ border: "1px solid var(--border)" }}>
            {s === "" ? "Tất cả" : s === "pending" ? "Chờ duyệt" : s === "approved" ? "Đã duyệt" : "Từ chối"}
          </button>
        ))}
      </div>

      {/* === Danh sách hồ sơ === */}
      <div className="space-y-3">
        {loading ? (
          /* Skeleton loading — 3 placeholder cards */
          Array.from({ length: 3 }).map((_, i) => (
            <div key={i} className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
              <div className="skeleton h-5 w-48 mb-2" />
              <div className="skeleton h-4 w-32" />
            </div>
          ))
        ) : apps.length === 0 ? (
          /* Empty state khi không có hồ sơ nào */
          <div className="text-center py-12">
            <FileText className="w-12 h-12 text-gray-300 mx-auto mb-3" />
            <p className="text-gray-500">Không có hồ sơ nào</p>
          </div>
        ) : apps.map((app) => (
          /* === Card hiển thị 1 hồ sơ === */
          <div key={app.id} className="p-5 rounded-xl border bg-white hover:shadow-sm transition-all" style={{ borderColor: "var(--border)" }}>
            {/* User info + status badge */}
            <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
              <div className="flex items-center gap-3">
                {/* Avatar: chữ cái đầu tiên của full_name */}
                <div className="w-10 h-10 rounded-full flex items-center justify-center text-white text-sm font-bold flex-shrink-0"
                  style={{ background: "linear-gradient(135deg, #6366f1, #818cf8)" }}>
                  {app.profiles?.full_name?.charAt(0) || "U"}
                </div>
                <div>
                  <p className="text-sm font-semibold text-gray-900">{app.profiles?.full_name || app.profiles?.username || "—"}</p>
                  <p className="text-xs text-gray-400">@{app.profiles?.username} · Xin vai trò: <strong>{formatRoleName(app.requested_role)}</strong></p>
                </div>
              </div>
              <div className="flex items-center gap-2">
                <span className={`text-xs font-semibold px-2 py-1 rounded-full ${statusColors[app.status]}`}>
                  {app.status === "pending" ? "Chờ duyệt" : app.status === "approved" ? "Đã duyệt" : "Từ chối"}
                </span>
                <span className="text-xs text-gray-400">{formatDateTime(app.created_at)}</span>
              </div>
            </div>

            {/* Lý do đăng ký */}
            <p className="mt-3 text-sm text-gray-600 bg-gray-50 p-3 rounded-lg">{app.reason}</p>

            {/* File minh chứng — dùng signedUrl để xem (bucket private) */}
            {app.evidence_urls && app.evidence_urls.length > 0 && (
              <div className="mt-3 flex gap-2 flex-wrap">
                {app.evidence_urls.map((path: string, i: number) => (
                  <button key={i} onClick={() => handleViewFile(path)}
                    className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium rounded-lg bg-indigo-50 text-indigo-600 hover:bg-indigo-100 transition-colors">
                    <Eye className="w-3.5 h-3.5" /> Xem file {i + 1}
                  </button>
                ))}
              </div>
            )}

            {/* Ghi chú admin — hiện nếu đã duyệt/từ chối */}
            {app.review_note && (
              <p className="mt-3 text-xs text-gray-500 italic">Ghi chú: {app.review_note}</p>
            )}

            {/* Nút Duyệt / Từ chối — chỉ hiện khi status = pending */}
            {app.status === "pending" && (
              <div className="mt-4 flex gap-2">
                <button onClick={() => { setSelectedApp(app); setReviewNote(""); }}
                  className="inline-flex items-center gap-1.5 px-4 py-2 text-sm font-semibold rounded-lg bg-green-600 text-white hover:bg-green-700 transition-all">
                  <CheckCircle className="w-4 h-4" /> Duyệt
                </button>
                <button onClick={() => { setSelectedApp({ ...app, _reject: true }); setReviewNote(""); }}
                  className="inline-flex items-center gap-1.5 px-4 py-2 text-sm font-semibold rounded-lg bg-red-600 text-white hover:bg-red-700 transition-all">
                  <XCircle className="w-4 h-4" /> Từ chối
                </button>
              </div>
            )}
          </div>
        ))}
      </div>

      {/* === Modal xác nhận duyệt/từ chối === */}
      {selectedApp && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4" onClick={() => setSelectedApp(null)}>
          {/* Overlay nền tối */}
          <div className="absolute inset-0 bg-black/40" />

          {/* Modal content — stopPropagation để click trong modal không đóng */}
          <div className="relative bg-white rounded-2xl p-6 w-full max-w-md animate-scale-in" style={{ boxShadow: "var(--shadow-xl)" }}
            onClick={(e) => e.stopPropagation()}>

            <h3 className="text-lg font-bold text-gray-900 mb-2">
              {selectedApp._reject ? "Từ chối hồ sơ" : "Duyệt hồ sơ"}
            </h3>

            <p className="text-sm text-gray-500 mb-4">
              {selectedApp._reject
                ? "Vui lòng nhập lý do từ chối. Lý do sẽ được gửi qua email cho người nộp."
                : "Xác nhận duyệt hồ sơ này? Người dùng sẽ được gán vai trò mới."}
            </p>

            {/* Textarea ghi chú — bắt buộc khi từ chối */}
            <textarea
              value={reviewNote}
              onChange={(e) => setReviewNote(e.target.value)}
              placeholder={selectedApp._reject ? "Lý do từ chối (bắt buộc)..." : "Ghi chú (tùy chọn)..."}
              rows={3}
              required={selectedApp._reject}
              className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500 mb-4"
              style={{ borderColor: "var(--border)" }}
            />

            <div className="flex gap-3">
              {/* Nút Hủy */}
              <button onClick={() => setSelectedApp(null)} disabled={processing}
                className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl border hover:bg-gray-50 transition-all" style={{ borderColor: "var(--border)" }}>
                Hủy
              </button>

              {/* Nút Xác nhận — gọi handleReview() với approved = !_reject */}
              <button
                disabled={processing || (selectedApp._reject && !reviewNote.trim())}
                onClick={() => handleReview(selectedApp.id, selectedApp.user_id, !selectedApp._reject, selectedApp.requested_role)}
                className={`flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl text-white transition-all disabled:opacity-50 ${
                  selectedApp._reject ? "bg-red-600 hover:bg-red-700" : "bg-green-600 hover:bg-green-700"
                }`}>
                {processing ? <Loader2 className="w-4 h-4 animate-spin mx-auto" /> : selectedApp._reject ? "Từ chối" : "Xác nhận duyệt"}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
