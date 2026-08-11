"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { AlertTriangle, Plus, Loader2 } from "lucide-react";
import { formatDateTime, formatStatus } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang khiếu nại — Creator gửi khiếu nại khi audio bị từ chối
 */
export default function CreatorComplaintsPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [complaints, setComplaints] = useState<any[]>([]);
  const [rejectedLessons, setRejectedLessons] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [showModal, setShowModal] = useState(false);
  const [submitting, setSubmitting] = useState(false);

  const fetchComplaints = useCallback(async () => {
    setLoading(true);
    const { data: { user } } = await supabase.auth.getUser();
    const { data } = await supabase
      .from("complaints")
      .select("*, lessons!complaints_lesson_id_fkey(title)")
      .eq("complainant_id", user!.id)
      .order("created_at", { ascending: false });
    setComplaints(data || []);

    // Lấy bài học đang ở trạng thái chưa duyệt hoặc bị gỡ do vi phạm (is_approved = false)
    const { data: rejected } = await supabase
      .from("lessons")
      .select("id, title, rejection_reason, is_approved, is_hidden")
      .eq("creator_id", user!.id)
      .eq("is_approved", false);
    setRejectedLessons(rejected || []);
    setLoading(false);
  }, []);

  useEffect(() => { fetchComplaints(); }, [fetchComplaints]);

  async function handleSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setSubmitting(true);
    const fd = new FormData(e.currentTarget);
    const { data: { user } } = await supabase.auth.getUser();
    const lessonId = fd.get("lesson_id") as string;
    const subject = (fd.get("subject") as string).trim();
    const description = (fd.get("description") as string).trim();

    const { error } = await supabase.from("complaints").insert({
      complainant_id: user!.id,
      lesson_id: lessonId,
      subject,
      description,
    });
    if (error) showToast("error", error.message);
    else {
      if (lessonId) {
        await supabase.from("lessons").update({
          rejection_reason: `[ĐANG KHIẾU NẠI]: ${description}`,
          purge_status: "appeal_frozen",
          scheduled_purge_at: null,
        }).eq("id", lessonId);

        // Gửi thông báo đến Reviewers & Admins
        const { data: reviewers } = await supabase
          .from("profiles")
          .select("id")
          .in("role", ["admin", "content_reviewer"]);

        if (reviewers && reviewers.length > 0) {
          const notifs = reviewers.map((r: any) => ({
            user_id: r.id,
            type: "lesson_appeal_submitted",
            title: "📢 Đơn khiếu nại / kháng cáo bài học mới",
            body: `Tác giả gửi đơn khiếu nại cho bài học: ${description}`,
            data: { lesson_id: lessonId },
          }));
          await supabase.from("notifications").insert(notifs);
        }
      }
      showToast("success", "🎉 Đã gửi đơn khiếu nại / kháng cáo thành công!");
      setShowModal(false);
      fetchComplaints();
    }
    setSubmitting(false);
  }

  const statusColors: Record<string, string> = {
    pending: "bg-yellow-100 text-yellow-700", reviewing: "bg-blue-100 text-blue-700",
    resolved: "bg-green-100 text-green-700", dismissed: "bg-gray-100 text-gray-600",
  };

  return (
    <div>
      <div className="flex items-center justify-between mb-6">
        <div>
          <h1 className="text-2xl font-bold text-gray-900">Khiếu nại & Kháng cáo</h1>
          <p className="text-sm text-gray-500 mt-1">Gửi khiếu nại khi bài học bị từ chối duyệt hoặc bị gỡ bỏ do nhận báo cáo vi phạm</p>
        </div>
        <button onClick={() => setShowModal(true)} disabled={rejectedLessons.length === 0}
          className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl text-white text-sm font-semibold disabled:opacity-50 cursor-pointer"
          style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>
          <Plus className="w-4 h-4" /> Gửi khiếu nại / Kháng cáo
        </button>
      </div>

      <div className="space-y-3">
        {loading ? Array.from({ length: 2 }).map((_, i) => (
          <div key={i} className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
            <div className="skeleton h-5 w-48 mb-2" /><div className="skeleton h-4 w-64" />
          </div>
        )) : complaints.length === 0 ? (
          <div className="text-center py-12">
            <AlertTriangle className="w-12 h-12 text-gray-300 mx-auto mb-3" />
            <p className="text-gray-500 font-medium">Chưa có đơn khiếu nại nào</p>
          </div>
        ) : complaints.map((c) => (
          <div key={c.id} className="p-5 rounded-xl border bg-white shadow-xs" style={{ borderColor: "var(--border)" }}>
            <div className="flex items-start justify-between gap-3 mb-2">
              <div>
                <p className="text-sm font-semibold text-gray-900">{c.subject}</p>
                <p className="text-xs text-gray-400">Bài: {c.lessons?.title} · {formatDateTime(c.created_at)}</p>
              </div>
              <span className={`text-xs font-semibold px-2 py-1 rounded-full ${statusColors[c.status]}`}>
                {formatStatus(c.status)}
              </span>
            </div>
            <p className="text-sm text-gray-600 bg-gray-50 p-3 rounded-lg">{c.description}</p>
            {c.admin_response && (
              <div className="mt-3 p-3 rounded-lg text-sm" style={{ background: "var(--info-light)" }}>
                <p className="text-xs font-semibold text-blue-700 mb-1">Phản hồi từ Ban Quản Trị:</p>
                <p className="text-blue-800">{c.admin_response}</p>
              </div>
            )}
          </div>
        ))}
      </div>

      {/* Modal gửi khiếu nại */}
      {showModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4" onClick={() => setShowModal(false)}>
          <div className="absolute inset-0 bg-black/40" />
          <div className="relative bg-white rounded-2xl p-6 w-full max-w-md animate-scale-in" style={{ boxShadow: "var(--shadow-xl)" }}
            onClick={(e) => e.stopPropagation()}>
            <h3 className="text-lg font-bold text-gray-900 mb-4">Gửi khiếu nại / Kháng cáo</h3>
            <form onSubmit={handleSubmit} className="space-y-3">
              <select name="lesson_id" required
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }}>
                <option value="">— Chọn bài học bị từ chối / gỡ bỏ —</option>
                {rejectedLessons.map((l) => (
                  <option key={l.id} value={l.id}>
                    {l.title} {l.rejection_reason?.includes("BÁO CÁO VI PHẠM") || l.rejection_reason?.includes("BỊ GỠ") ? "(⚠️ Bị gỡ do vi phạm)" : "(Chưa duyệt)"}
                  </option>
                ))}
              </select>
              <input name="subject" required placeholder="Tiêu đề khiếu nại (VD: Kháng cáo gỡ bài học...)"
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              <textarea name="description" required placeholder="Nội dung giải trình chi tiết lý do khiếu nại..." rows={4}
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              <div className="flex gap-3 pt-2">
                <button type="button" onClick={() => setShowModal(false)}
                  className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl border hover:bg-gray-50" style={{ borderColor: "var(--border)" }}>Hủy</button>
                <button type="submit" disabled={submitting}
                  className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl text-white disabled:opacity-50"
                  style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>
                  {submitting ? <Loader2 className="w-4 h-4 animate-spin mx-auto" /> : "Gửi"}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
