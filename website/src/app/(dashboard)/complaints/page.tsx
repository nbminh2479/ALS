"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { AlertTriangle, MessageSquare, Loader2 } from "lucide-react";
import { formatDateTime, formatStatus } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang quản lý khiếu nại từ creator (Admin only)
 */
export default function ComplaintsPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [complaints, setComplaints] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [statusFilter, setStatusFilter] = useState("pending");
  const [selected, setSelected] = useState<any>(null);
  const [response, setResponse] = useState("");
  const [processing, setProcessing] = useState(false);

  const fetchComplaints = useCallback(async () => {
    setLoading(true);
    let query = supabase
      .from("complaints")
      .select("*, profiles!complaints_complainant_id_fkey(full_name, username), lessons!complaints_lesson_id_fkey(title)")
      .order("created_at", { ascending: false });
    if (statusFilter) query = query.eq("status", statusFilter);
    const { data } = await query;
    setComplaints(data || []);
    setLoading(false);
  }, [statusFilter]);

  useEffect(() => { fetchComplaints(); }, [fetchComplaints]);

  async function handleResolve(complaintItem: any, status: string) {
    setProcessing(true);
    const { data: { user } } = await supabase.auth.getUser();
    
    // 1. Cập nhật trạng thái khiếu nại
    const { error } = await supabase
      .from("complaints")
      .update({
        status,
        admin_response: response || null,
        resolved_by: user?.id,
        resolved_at: new Date().toISOString()
      })
      .eq("id", complaintItem.id);

    if (error) {
      showToast("error", error.message);
    } else {
      // 2. Nếu chấp nhận khiếu nại (resolved), tự động phê duyệt & khôi phục bài học tương ứng
      if (status === "resolved" && complaintItem.lesson_id) {
        await supabase
          .from("lessons")
          .update({
            is_approved: true,
            is_hidden: false,
            approved_by: user?.id,
            rejection_reason: null,
            purge_status: "none",
            scheduled_purge_at: null,
          })
          .eq("id", complaintItem.lesson_id);
      } else if (status === "dismissed" && complaintItem.lesson_id) {
        const finalPurgeDate = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString();
        await supabase
          .from("lessons")
          .update({
            purge_status: "pending_grace",
            scheduled_purge_at: finalPurgeDate,
          })
          .eq("id", complaintItem.lesson_id);
      }

      // 3. Gửi thông báo kết quả khiếu nại cho tác giả (Chỉ xem, không điều hướng)
      if (complaintItem.complainant_id) {
        try {
          await supabase.from("notifications").insert({
            user_id: complaintItem.complainant_id,
            type: "complaint_response",
            title: status === "resolved" ? "🎉 Khiếu nại bài học đã được chấp thuận" : "❌ Khiếu nại bài học đã bị từ chối",
            body: status === "resolved"
              ? `Bài học "${complaintItem.lessons?.title || "Audio"}" của bạn đã được Ban Quản Trị chấp thuận khiếu nại và khôi phục thành công trên hệ thống. ${response ? `Phản hồi: "${response}"` : ""}`
              : `Đơn khiếu nại cho bài học "${complaintItem.lessons?.title || "Audio"}" đã bị từ chối. ${response ? `Lý do: "${response}"` : ""}`,
            data: { is_report_result: true, non_clickable: true, is_clickable: false, complaint_id: complaintItem.id },
            is_read: false,
          });
        } catch (notifErr) {
          console.error("Error sending complaint resolution notification:", notifErr);
        }
      }

      showToast("success", status === "resolved" ? "Đã chấp nhận khiếu nại & duyệt bài học!" : "Đã bác bỏ khiếu nại.");
      setSelected(null);
      setResponse("");
      fetchComplaints();
    }
    setProcessing(false);
  }

  const statusColors: Record<string, string> = {
    pending: "bg-yellow-100 text-yellow-700", reviewing: "bg-blue-100 text-blue-700",
    resolved: "bg-green-100 text-green-700", dismissed: "bg-gray-100 text-gray-600",
  };

  return (
    <div>
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-900">Khiếu nại</h1>
        <p className="text-sm text-gray-500 mt-1">Khiếu nại từ content creator về bài học bị từ chối</p>
      </div>

      <div className="flex gap-2 mb-4 flex-wrap">
        {["pending", "reviewing", "resolved", "dismissed", ""].map((s) => (
          <button key={s} onClick={() => setStatusFilter(s)}
            className={`px-3 py-1.5 text-sm font-medium rounded-lg transition-all ${
              statusFilter === s ? "bg-indigo-100 text-indigo-700" : "bg-white text-gray-500 hover:bg-gray-50"
            }`} style={{ border: "1px solid var(--border)" }}>
            {s === "" ? "Tất cả" : formatStatus(s)}
          </button>
        ))}
      </div>

      <div className="space-y-3">
        {loading ? Array.from({ length: 3 }).map((_, i) => (
          <div key={i} className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
            <div className="skeleton h-5 w-48 mb-2" /><div className="skeleton h-4 w-32" />
          </div>
        )) : complaints.length === 0 ? (
          <div className="text-center py-12">
            <AlertTriangle className="w-12 h-12 text-gray-300 mx-auto mb-3" />
            <p className="text-gray-500">Không có khiếu nại nào</p>
          </div>
        ) : complaints.map((c) => (
          <div key={c.id} className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
            <div className="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-3 mb-2">
              <div>
                <p className="text-sm font-semibold text-gray-900">{c.subject}</p>
                <p className="text-xs text-gray-400">
                  {c.profiles?.full_name || c.profiles?.username} · Bài: {c.lessons?.title || <span className="text-amber-600 font-bold">⚠️ Audio đã bị xóa bởi tác giả</span>} · {formatDateTime(c.created_at)}
                </p>
              </div>
              <span className={`text-xs font-semibold px-2 py-1 rounded-full self-start ${statusColors[c.status]}`}>
                {formatStatus(c.status)}
              </span>
            </div>
            <p className="text-sm text-gray-600 bg-gray-50 p-3 rounded-lg">{c.description}</p>
            {c.admin_response && (
              <div className="mt-3 p-3 rounded-lg text-sm" style={{ background: "var(--info-light)" }}>
                <p className="text-xs font-semibold text-blue-700 mb-1">Phản hồi admin:</p>
                <p className="text-blue-800">{c.admin_response}</p>
              </div>
            )}
            {(c.status === "pending" || c.status === "reviewing") && (
              <div className="mt-4">
                <textarea value={selected?.id === c.id ? response : ""} placeholder="Phản hồi..." rows={2}
                  onFocus={() => setSelected(c)}
                  onChange={(e) => { setSelected(c); setResponse(e.target.value); }}
                  className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500 mb-2"
                  style={{ borderColor: "var(--border)" }} />
                <div className="flex gap-2">
                  <button disabled={processing} onClick={() => handleResolve(c, "resolved")}
                    className="px-3.5 py-2 text-xs font-bold rounded-xl bg-emerald-600 text-white hover:bg-emerald-700 disabled:opacity-50 transition-colors">
                    {processing ? <Loader2 className="w-3.5 h-3.5 animate-spin" /> : "🟢 Chấp nhận & Duyệt bài"}
                  </button>
                  <button disabled={processing} onClick={() => handleResolve(c, "dismissed")}
                    className="px-3.5 py-2 text-xs font-bold rounded-xl bg-gray-600 text-white hover:bg-gray-700 disabled:opacity-50 transition-colors">
                    🔴 Bác bỏ khiếu nại
                  </button>
                </div>
              </div>
            )}
          </div>
        ))}
      </div>
    </div>
  );
}
