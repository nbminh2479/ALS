"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { AlertTriangle, Loader2 } from "lucide-react";
import { formatDateTime, formatStatus } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang quản lý khiếu nại từ creator (Admin only)
 * Xử lý cả Khiếu nại bài học & Khiếu nại mở khóa Cộng đồng
 * Tự động gửi thông báo về Notification Dropdown của Chủ kênh khi duyệt hoặc bác bỏ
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

  useEffect(() => {
    fetchComplaints();
  }, [fetchComplaints]);

  async function handleResolve(complaintItem: any, status: string) {
    setProcessing(true);
    try {
      const res = await fetch("/api/admin/complaints/resolve", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          complaint_id: complaintItem.id,
          status,
          response: response ? response.trim() : null,
        }),
      });

      const data = await res.json();

      if (res.ok && data.success) {
        showToast("success", data.message);
        setSelected(null);
        setResponse("");
        fetchComplaints();
      } else {
        showToast("error", data.error || "Không thể xử lý khiếu nại");
      }
    } catch (err: any) {
      console.error("Lỗi xử lý khiếu nại:", err);
      showToast("error", err.message || "Lỗi máy chủ khi xử lý khiếu nại");
    } finally {
      setProcessing(false);
    }
  }

  const statusColors: Record<string, string> = {
    pending: "bg-yellow-100 text-yellow-700",
    reviewing: "bg-blue-100 text-blue-700",
    resolved: "bg-green-100 text-green-700",
    dismissed: "bg-gray-100 text-gray-600",
  };

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-black text-gray-900">Quản Lý Khiếu Nại</h1>
        <p className="text-sm text-gray-500 mt-1">
          Xem xét và giải quyết các đơn khiếu nại duyệt bài học hoặc mở khóa cộng đồng từ Content Creator
        </p>
      </div>

      <div className="flex gap-2 flex-wrap">
        {["pending", "reviewing", "resolved", "dismissed", ""].map((s) => (
          <button
            key={s}
            onClick={() => setStatusFilter(s)}
            className={`px-3.5 py-2 text-xs font-bold rounded-xl transition-all cursor-pointer ${
              statusFilter === s
                ? "bg-indigo-600 text-white shadow-sm shadow-indigo-500/20"
                : "bg-white text-gray-600 hover:bg-gray-50 border border-gray-200"
            }`}
          >
            {s === "" ? "Tất cả khiếu nại" : formatStatus(s)}
          </button>
        ))}
      </div>

      <div className="space-y-4">
        {loading ? (
          Array.from({ length: 3 }).map((_, i) => (
            <div key={i} className="p-5 rounded-2xl border border-gray-200 bg-white animate-pulse">
              <div className="h-5 bg-gray-200 rounded w-48 mb-2" />
              <div className="h-4 bg-gray-200 rounded w-32" />
            </div>
          ))
        ) : complaints.length === 0 ? (
          <div className="text-center py-16 bg-white rounded-2xl border border-gray-200">
            <AlertTriangle className="w-12 h-12 text-gray-300 mx-auto mb-3" />
            <p className="text-sm font-bold text-gray-500">Không có đơn khiếu nại nào</p>
          </div>
        ) : (
          complaints.map((c) => {
            const isCommunityAppeal =
              c.subject?.toLowerCase().includes("mở khóa cộng đồng") ||
              c.description?.includes("[ĐƠN KHIẾU NẠI MỞ KHÓA CỘNG ĐỒNG");

            return (
              <div
                key={c.id}
                className="p-5 rounded-2xl border border-gray-200 bg-white shadow-xs space-y-3"
              >
                <div className="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-3">
                  <div>
                    <div className="flex items-center gap-2">
                      {isCommunityAppeal ? (
                        <span className="px-2 py-0.5 rounded-full bg-purple-100 text-purple-800 text-[10px] font-black uppercase tracking-wider">
                          🏰 Mở Khóa Cộng Đồng
                        </span>
                      ) : (
                        <span className="px-2 py-0.5 rounded-full bg-blue-100 text-blue-800 text-[10px] font-black uppercase tracking-wider">
                          🎧 Bài Học Audio
                        </span>
                      )}
                      <p className="text-sm font-extrabold text-gray-900">{c.subject}</p>
                    </div>
                    <p className="text-xs text-gray-500 mt-1">
                      Tác giả: <strong>{c.profiles?.full_name || c.profiles?.username || "Ẩn danh"}</strong>
                      {!isCommunityAppeal && c.lessons?.title && (
                        <> · Bài học: <em>"{c.lessons.title}"</em></>
                      )}
                      {" "}· {formatDateTime(c.created_at)}
                    </p>
                  </div>
                  <span className={`text-xs font-bold px-3 py-1 rounded-full self-start ${statusColors[c.status] || "bg-gray-100 text-gray-600"}`}>
                    {formatStatus(c.status)}
                  </span>
                </div>

                <div className="p-3.5 rounded-xl bg-gray-50 border border-gray-100 text-xs text-gray-700 whitespace-pre-line leading-relaxed font-medium">
                  {c.description}
                </div>

                {c.admin_response && (
                  <div className="p-3.5 rounded-xl bg-blue-50/80 border border-blue-100 text-xs">
                    <p className="font-bold text-blue-900 mb-0.5">Phản hồi của Ban Quản Trị:</p>
                    <p className="text-blue-800 font-medium">{c.admin_response}</p>
                  </div>
                )}

                {(c.status === "pending" || c.status === "reviewing") && (
                  <div className="pt-2 border-t border-gray-100 space-y-3">
                    <textarea
                      value={selected?.id === c.id ? response : ""}
                      placeholder="Nhập nội dung phản hồi / lý do gửi về cho tác giả..."
                      rows={2}
                      onFocus={() => setSelected(c)}
                      onChange={(e) => {
                        setSelected(c);
                        setResponse(e.target.value);
                      }}
                      className="w-full px-4 py-2.5 text-xs rounded-xl border border-gray-200 bg-gray-50 focus:bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500"
                    />

                    <div className="flex flex-wrap items-center gap-2.5">
                      <button
                        type="button"
                        disabled={processing}
                        onClick={() => handleResolve(c, "resolved")}
                        className="px-4 py-2 text-xs font-black rounded-xl bg-emerald-600 hover:bg-emerald-500 text-white shadow-sm shadow-emerald-600/20 disabled:opacity-50 transition-all flex items-center gap-1.5 cursor-pointer"
                      >
                        {processing && selected?.id === c.id ? (
                          <Loader2 className="w-3.5 h-3.5 animate-spin" />
                        ) : isCommunityAppeal ? (
                          "🟢 Chấp nhận mở khóa"
                        ) : (
                          "🟢 Chấp nhận"
                        )}
                      </button>

                      <button
                        type="button"
                        disabled={processing}
                        onClick={() => handleResolve(c, "dismissed")}
                        className="px-4 py-2 text-xs font-bold rounded-xl bg-red-600 hover:bg-red-500 text-white shadow-sm shadow-red-600/20 disabled:opacity-50 transition-all flex items-center gap-1.5 cursor-pointer"
                      >
                        {processing && selected?.id === c.id ? (
                          <Loader2 className="w-3.5 h-3.5 animate-spin" />
                        ) : (
                          "🔴 Bác bỏ khiếu nại"
                        )}
                      </button>
                    </div>
                  </div>
                )}
              </div>
            );
          })
        )}
      </div>
    </div>
  );
}
