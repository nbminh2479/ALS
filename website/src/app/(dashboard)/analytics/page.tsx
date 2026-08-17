"use client";

import { useState } from "react";
import { BarChart3, Download, Loader2, Database, Sparkles, FileSpreadsheet } from "lucide-react";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang thống kê & xuất CSV dữ liệu user_interaction_logs (Admin only)
 * Dữ liệu đầy đủ 100% cột đặc trưng dùng để huấn luyện mô hình Recommendation AI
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
      link.download = `user_interactions_dataset_${new Date().toISOString().split("T")[0]}.csv`;
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);
      URL.revokeObjectURL(url);
      showToast("success", "Đã xuất file CSV dữ liệu tương tác thành công!");
    } catch {
      showToast("error", "Có lỗi xảy ra khi xuất CSV");
    }
    setExporting(false);
  }

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold text-gray-900">Thống kê & Xuất Dữ liệu Tương tác</h1>
        <p className="text-sm text-gray-500 mt-1">Xuất toàn diện dữ liệu tương tác người dùng (Full Features) để phân tích & tái huấn luyện (Retrain) mô hình AI gợi ý bài học.</p>
      </div>

      {/* Thông tin schema */}
      <div className="p-5 rounded-2xl border bg-white shadow-sm" style={{ borderColor: "var(--border)" }}>
        <div className="flex items-center justify-between mb-4">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl flex items-center justify-center bg-indigo-50 text-indigo-600">
              <Database className="w-5 h-5" />
            </div>
            <div>
              <h3 className="text-sm font-semibold text-gray-900">Cấu trúc Bảng user_interaction_logs</h3>
              <p className="text-xs text-gray-400">Ghi nhận chuỗi hành vi học tập & chuyển tiếp Audio của người dùng khiếm thị</p>
            </div>
          </div>
          <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-medium bg-emerald-50 text-emerald-700 border border-emerald-200">
            <Sparkles className="w-3.5 h-3.5" />
            Sẵn sàng Retrain AI
          </span>
        </div>

        <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 mb-4">
          {[
            { type: "listen", desc: "Nghe & tiến trình bài học", color: "#6366f1" },
            { type: "recommendation_click", desc: "Next Audio / Gợi ý bài tiếp theo", color: "#ef4444" },
            { type: "complete", desc: "Hoàn thành 100% bài học", color: "#10b981" },
            { type: "quiz_attempt", desc: "Làm câu hỏi tương tác Quiz", color: "#f59e0b" },
            { type: "replay", desc: "Nghe lại audio", color: "#06b6d4" },
            { type: "add_playlist", desc: "Thêm vào Playlist yêu thích", color: "#8b5cf6" },
            { type: "search_click", desc: "Chọn bài từ Tìm kiếm", color: "#ec4899" },
            { type: "next_audio", desc: "Chuyển tiếp bài kế tiếp", color: "#f97316" },
          ].map((item) => (
            <div key={item.type} className="p-3 rounded-xl border bg-gray-50/50 hover:bg-gray-50 transition-colors" style={{ borderColor: "var(--border-light)" }}>
              <div className="flex items-center gap-2 mb-1.5">
                <div className="w-2 h-2 rounded-full" style={{ background: item.color }} />
                <p className="text-xs font-semibold text-gray-800">{item.type}</p>
              </div>
              <p className="text-[11px] text-gray-500 leading-tight">{item.desc}</p>
            </div>
          ))}
        </div>

        <div className="p-3.5 rounded-xl bg-blue-50/80 border border-blue-100 text-xs text-blue-800 flex items-start gap-2.5">
          <FileSpreadsheet className="w-4 h-4 text-blue-600 mt-0.5 shrink-0" />
          <div>
            <strong>Định dạng xuất chuẩn:</strong> File CSV được tự động làm phẳng (flatten) toàn bộ <strong>18 đặc trưng mô hình máy học</strong> (Source Topic, Next Audio ID, Next Topic ID, Tỉ lệ hoàn thành, Thời lượng nghe, Cùng nhóm chủ đề, Thói quen khung giờ,...), kèm mã hóa <strong>UTF-8 BOM</strong> tương thích hoàn hảo với Excel, Google Sheets, Pandas và Scikit-Learn.
          </div>
        </div>
      </div>

      {/* Export form */}
      <div className="p-6 rounded-2xl border bg-white shadow-sm" style={{ borderColor: "var(--border)" }}>
        <h3 className="text-lg font-semibold text-gray-900 mb-4">Bộ lọc & Xuất File CSV</h3>

        <div className="grid grid-cols-1 sm:grid-cols-3 gap-4 mb-5">
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1.5">Từ ngày</label>
            <input type="date" value={fromDate} onChange={(e) => setFromDate(e.target.value)}
              className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all"
              style={{ borderColor: "var(--border)" }} />
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1.5">Đến ngày</label>
            <input type="date" value={toDate} onChange={(e) => setToDate(e.target.value)}
              className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all"
              style={{ borderColor: "var(--border)" }} />
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1.5">Loại tương tác (Interaction Type)</label>
            <select value={interactionType} onChange={(e) => setInteractionType(e.target.value)}
              className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all"
              style={{ borderColor: "var(--border)" }}>
              <option value="">Tất cả tương tác (Khuyên dùng cho AI Training)</option>
              <option value="recommendation_click">recommendation_click (Chuyển tiếp bài kế tiếp)</option>
              <option value="listen">listen (Tiến trình & thời lượng nghe)</option>
              <option value="complete">complete (Hoàn thành bài học)</option>
              <option value="quiz_attempt">quiz_attempt (Làm Quiz)</option>
              <option value="replay">replay (Nghe lại)</option>
              <option value="add_playlist">add_playlist (Thêm playlist)</option>
              <option value="search_click">search_click (Chọn từ tìm kiếm)</option>
              <option value="next_audio">next_audio</option>
            </select>
          </div>
        </div>

        <div className="flex items-center gap-4">
          <button onClick={handleExport} disabled={exporting}
            className="inline-flex items-center gap-2 px-6 py-3 rounded-xl text-white text-sm font-semibold transition-all disabled:opacity-60 hover:brightness-105 active:scale-[0.98]"
            style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)", boxShadow: "0 4px 14px rgba(99, 102, 241, 0.35)" }}>
            {exporting ? <Loader2 className="w-5 h-5 animate-spin" /> : <Download className="w-5 h-5" />}
            {exporting ? "Đang xuất tập dữ liệu..." : "Xuất File CSV Huấn Luyện"}
          </button>
        </div>

        <p className="mt-3.5 text-xs text-gray-400">
          * Hỗ trợ xuất tối đa 20.000 bản ghi tương tác mới nhất theo điều kiện lọc thời gian đã chọn.
        </p>
      </div>
    </div>
  );
}
