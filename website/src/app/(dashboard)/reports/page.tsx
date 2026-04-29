"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { Flag, CheckCircle, XCircle } from "lucide-react";
import { formatDateTime, formatStatus } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang quản lý báo cáo vi phạm (Admin only)
 */
export default function ReportsPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [reports, setReports] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [statusFilter, setStatusFilter] = useState("pending");

  const fetchReports = useCallback(async () => {
    setLoading(true);
    let query = supabase
      .from("reports")
      .select("*, profiles!reports_reporter_id_fkey(full_name, username), lessons!reports_lesson_id_fkey(title, creator_id)")
      .order("created_at", { ascending: false });
    if (statusFilter) query = query.eq("status", statusFilter);
    const { data } = await query;
    setReports(data || []);
    setLoading(false);
  }, [statusFilter]);

  useEffect(() => { fetchReports(); }, [fetchReports]);

  async function updateStatus(id: string, status: string) {
    const { data: { user } } = await supabase.auth.getUser();
    const { error } = await supabase
      .from("reports")
      .update({ status, reviewed_by: user?.id, reviewed_at: new Date().toISOString() })
      .eq("id", id);
    if (error) showToast("error", error.message);
    else { showToast("success", "Đã cập nhật trạng thái"); fetchReports(); }
  }

  const statusColors: Record<string, string> = {
    pending: "bg-yellow-100 text-yellow-700", reviewed: "bg-blue-100 text-blue-700",
    resolved: "bg-green-100 text-green-700", dismissed: "bg-gray-100 text-gray-600",
  };

  return (
    <div>
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-900">Báo cáo vi phạm</h1>
        <p className="text-sm text-gray-500 mt-1">Quản lý báo cáo từ người dùng</p>
      </div>

      <div className="flex gap-2 mb-4 flex-wrap">
        {["pending", "reviewed", "resolved", "dismissed", ""].map((s) => (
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
        )) : reports.length === 0 ? (
          <div className="text-center py-12">
            <Flag className="w-12 h-12 text-gray-300 mx-auto mb-3" />
            <p className="text-gray-500">Không có báo cáo nào</p>
          </div>
        ) : reports.map((r) => (
          <div key={r.id} className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
            <div className="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-3 mb-3">
              <div>
                <p className="text-sm font-semibold text-gray-900">Bài học: {r.lessons?.title || "—"}</p>
                <p className="text-xs text-gray-400">Người báo cáo: {r.profiles?.full_name || r.profiles?.username} · {formatDateTime(r.created_at)}</p>
              </div>
              <span className={`text-xs font-semibold px-2 py-1 rounded-full self-start ${statusColors[r.status]}`}>
                {formatStatus(r.status)}
              </span>
            </div>
            <p className="text-sm text-gray-600 bg-gray-50 p-3 rounded-lg mb-3">{r.reason}</p>
            {r.status === "pending" && (
              <div className="flex gap-2">
                <button onClick={() => updateStatus(r.id, "resolved")}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-semibold rounded-lg bg-green-600 text-white hover:bg-green-700">
                  <CheckCircle className="w-3.5 h-3.5" /> Giải quyết
                </button>
                <button onClick={() => updateStatus(r.id, "dismissed")}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-semibold rounded-lg bg-gray-600 text-white hover:bg-gray-700">
                  <XCircle className="w-3.5 h-3.5" /> Bác bỏ
                </button>
              </div>
            )}
          </div>
        ))}
      </div>
    </div>
  );
}
