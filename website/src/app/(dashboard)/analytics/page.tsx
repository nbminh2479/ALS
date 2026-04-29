"use client";

import { useState } from "react";
import { BarChart3, Download, Loader2 } from "lucide-react";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang thống kê & xuất CSV dữ liệu user_interaction_logs (Admin only)
 * Dữ liệu dùng để train model Decision Tree
 */
export default function AnalyticsPage() {
  const { showToast } = useToast();
  const [fromDate, setFromDate] = useState("");
  const [toDate, setToDate] = useState("");
  const [interactionType, setInteractionType] = useState("");
  const [exporting, setExporting] = useState(false);

  async function handleExport() {
    setExporting(true);
    try {
      const params = new URLSearchParams();
      if (fromDate) params.set("from", fromDate);
      if (toDate) params.set("to", toDate);
      if (interactionType) params.set("type", interactionType);

      const res = await fetch(`/api/admin/export-csv?${params.toString()}`);
      if (!res.ok) {
        const data = await res.json();
        showToast("error", data.error || "Lỗi xuất CSV");
        setExporting(false);
        return;
      }

      // Download file
      const blob = await res.blob();
      const url = URL.createObjectURL(blob);
      const link = document.createElement("a");
      link.href = url;
      link.download = `user_interactions_${new Date().toISOString().split("T")[0]}.csv`;
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);
      URL.revokeObjectURL(url);
      showToast("success", "Đã xuất file CSV thành công!");
    } catch {
      showToast("error", "Có lỗi xảy ra khi xuất CSV");
    }
    setExporting(false);
  }

  return (
    <div>
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-900">Thống kê & Export dữ liệu</h1>
        <p className="text-sm text-gray-500 mt-1">Xuất dữ liệu tương tác người dùng để training model AI</p>
      </div>

      {/* Thông tin schema */}
      <div className="p-5 rounded-xl border bg-white mb-6" style={{ borderColor: "var(--border)" }}>
        <div className="flex items-center gap-3 mb-4">
          <div className="w-10 h-10 rounded-lg flex items-center justify-center" style={{ background: "var(--primary-50)" }}>
            <BarChart3 className="w-5 h-5" style={{ color: "var(--primary)" }} />
          </div>
          <div>
            <h3 className="text-sm font-semibold text-gray-900">Bảng user_interaction_logs</h3>
            <p className="text-xs text-gray-400">Dữ liệu implicit từ hành vi người dùng khiếm thị</p>
          </div>
        </div>

        <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 mb-4">
          {[
            { type: "listen", desc: "Nghe bài học", color: "#6366f1" },
            { type: "replay", desc: "Nghe lại", color: "#06b6d4" },
            { type: "quiz_attempt", desc: "Làm quiz", color: "#f59e0b" },
            { type: "add_playlist", desc: "Thêm playlist", color: "#10b981" },
            { type: "complete", desc: "Hoàn thành", color: "#8b5cf6" },
            { type: "search_click", desc: "Click tìm kiếm", color: "#ec4899" },
            { type: "recommendation_click", desc: "Click gợi ý", color: "#ef4444" },
          ].map((item) => (
            <div key={item.type} className="p-3 rounded-lg border" style={{ borderColor: "var(--border-light)" }}>
              <div className="w-2 h-2 rounded-full mb-2" style={{ background: item.color }} />
              <p className="text-xs font-semibold text-gray-700">{item.type}</p>
              <p className="text-[10px] text-gray-400">{item.desc}</p>
            </div>
          ))}
        </div>
      </div>

      {/* Export form */}
      <div className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
        <h3 className="text-lg font-semibold text-gray-900 mb-4">Xuất dữ liệu CSV</h3>

        <div className="grid grid-cols-1 sm:grid-cols-3 gap-4 mb-4">
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1.5">Từ ngày</label>
            <input type="date" value={fromDate} onChange={(e) => setFromDate(e.target.value)}
              className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500"
              style={{ borderColor: "var(--border)" }} />
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1.5">Đến ngày</label>
            <input type="date" value={toDate} onChange={(e) => setToDate(e.target.value)}
              className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500"
              style={{ borderColor: "var(--border)" }} />
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1.5">Loại tương tác</label>
            <select value={interactionType} onChange={(e) => setInteractionType(e.target.value)}
              className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500"
              style={{ borderColor: "var(--border)" }}>
              <option value="">Tất cả</option>
              <option value="listen">listen</option>
              <option value="replay">replay</option>
              <option value="quiz_attempt">quiz_attempt</option>
              <option value="add_playlist">add_playlist</option>
              <option value="complete">complete</option>
              <option value="search_click">search_click</option>
              <option value="recommendation_click">recommendation_click</option>
            </select>
          </div>
        </div>

        <button onClick={handleExport} disabled={exporting}
          className="inline-flex items-center gap-2 px-6 py-3 rounded-xl text-white text-sm font-semibold transition-all disabled:opacity-60"
          style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)", boxShadow: "0 4px 14px rgba(99, 102, 241, 0.4)" }}>
          {exporting ? <Loader2 className="w-5 h-5 animate-spin" /> : <Download className="w-5 h-5" />}
          {exporting ? "Đang xuất..." : "Xuất CSV"}
        </button>

        <p className="mt-3 text-xs text-gray-400">
          File CSV chứa: User ID, Username, Lesson ID, Tên bài, Topic ID, Loại tương tác, Dữ liệu JSON, Thời gian.
          Tối đa 10.000 dòng mỗi lần xuất.
        </p>
      </div>
    </div>
  );
}
