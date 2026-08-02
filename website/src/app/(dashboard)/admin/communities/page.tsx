"use client";

import { useState, useEffect } from "react";
import {
  Users,
  ShieldAlert,
  Trash2,
  Lock,
  Unlock,
  Award,
  Search,
  RefreshCw,
  AlertTriangle,
  CheckCircle2,
  Building,
  ChevronLeft,
  ChevronRight,
  ShieldX,
} from "lucide-react";

interface Community {
  id: string;
  name: string;
  description: string;
  logo_url?: string;
  banner_url?: string;
  total_points: number;
  bonus_points: number;
  is_frozen: boolean;
  freeze_reason?: string;
  created_at: string;
  member_count?: number;
  owner_name?: string;
}

export default function AdminCommunitiesManagementPage() {
  const [communities, setCommunities] = useState<Community[]>([]);
  const [loading, setLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState("");
  const [filterStatus, setFilterStatus] = useState<"all" | "active" | "frozen">("all");

  // State Phân trang
  const [currentPage, setCurrentPage] = useState(1);
  const [pageSize, setPageSize] = useState(5);

  // State modal lý do tạm khóa / vô hiệu hóa
  const [freezeTarget, setFreezeTarget] = useState<Community | null>(null);
  const [freezeReason, setFreezeReason] = useState("");

  // State modal xóa cộng đồng
  const [deleteTarget, setDeleteTarget] = useState<Community | null>(null);

  // State modal cộng/trừ điểm
  const [pointTarget, setPointTarget] = useState<Community | null>(null);
  const [pointDelta, setPointDelta] = useState<number>(100);

  const [submitting, setSubmitting] = useState(false);
  const [actionMessage, setActionMessage] = useState<{ type: "success" | "error"; text: string } | null>(null);

  useEffect(() => {
    fetchCommunities();
  }, []);

  // Reset về trang 1 khi lọc hoặc tìm kiếm
  useEffect(() => {
    setCurrentPage(1);
  }, [searchQuery, filterStatus, pageSize]);

  const fetchCommunities = async () => {
    setLoading(true);
    try {
      const res = await fetch("/api/communities/leaderboard");
      const data = await res.json();
      setCommunities(data.leaderboard || []);
    } catch (e) {
      console.error("Lỗi tải danh sách cộng đồng:", e);
    } finally {
      setLoading(false);
    }
  };

  const handleModerateAction = async (payload: {
    community_id: string;
    action: "disable" | "enable" | "delete" | "adjust_points";
    reason?: string;
    points_delta?: number;
  }) => {
    setSubmitting(true);
    setActionMessage(null);
    try {
      const res = await fetch("/api/admin/communities/moderate", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload),
      });

      const data = await res.json();

      if (!res.ok) {
        throw new Error(data.error || "Thao tác thất bại");
      }

      setActionMessage({ type: "success", text: data.message });
      setFreezeTarget(null);
      setDeleteTarget(null);
      setPointTarget(null);
      setFreezeReason("");
      fetchCommunities();
    } catch (err: any) {
      setActionMessage({ type: "error", text: err.message || "Lỗi xử lý" });
    } finally {
      setSubmitting(false);
    }
  };

  const filteredCommunities = communities.filter((c) => {
    const matchesSearch =
      c.name.toLowerCase().includes(searchQuery.toLowerCase()) ||
      (c.description && c.description.toLowerCase().includes(searchQuery.toLowerCase()));

    if (filterStatus === "active") return matchesSearch && !c.is_frozen;
    if (filterStatus === "frozen") return matchesSearch && c.is_frozen;
    return matchesSearch;
  });

  // Tính toán phân trang
  const totalItems = filteredCommunities.length;
  const totalPages = Math.max(1, Math.ceil(totalItems / pageSize));
  const startIndex = (currentPage - 1) * pageSize;
  const paginatedCommunities = filteredCommunities.slice(startIndex, startIndex + pageSize);

  return (
    <div className="space-y-8 pb-16 text-slate-900 dark:text-slate-100">
      {/* Header Banner */}
      <div className="relative overflow-hidden rounded-3xl bg-gradient-to-r from-slate-900 via-indigo-950 to-purple-950 border border-slate-800 p-8 shadow-xl text-white">
        <div className="flex flex-col md:flex-row items-start md:items-center justify-between gap-6">
          <div className="space-y-2">
            <div className="inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-purple-400/10 border border-purple-400/20 text-purple-300 text-xs font-bold uppercase tracking-wider">
              <Building className="w-4 h-4 text-purple-400" />
              Quản Trị Hệ Thống ALS
            </div>
            <h1 className="text-3xl font-black text-white tracking-tight">
              Quản Lý Chuyên Sâu <span className="text-amber-400">Các Cộng Đồng</span>
            </h1>
            <p className="text-sm text-slate-300 max-w-xl font-medium">
              Kiểm soát trạng thái khóa/mở khóa, cộng trừ điểm thi đua và phân trang quản lý cho các Cộng đồng.
            </p>
          </div>

          <button
            onClick={fetchCommunities}
            className="flex items-center gap-2 px-4 py-2.5 rounded-xl bg-white/10 hover:bg-white/20 border border-white/15 text-white font-semibold text-sm transition-all"
          >
            <RefreshCw className={`w-4 h-4 ${loading ? "animate-spin" : ""}`} />
            Làm mới
          </button>
        </div>
      </div>

      {/* Thông báo kết quả thao tác */}
      {actionMessage && (
        <div
          className={`p-4 rounded-2xl border flex items-center justify-between gap-4 font-semibold text-sm ${
            actionMessage.type === "success"
              ? "bg-emerald-500/10 border-emerald-500/30 text-emerald-600 dark:text-emerald-400"
              : "bg-rose-500/10 border-rose-500/30 text-rose-600 dark:text-rose-400"
          }`}
        >
          <div className="flex items-center gap-3">
            {actionMessage.type === "success" ? (
              <CheckCircle2 className="w-5 h-5 flex-shrink-0" />
            ) : (
              <AlertTriangle className="w-5 h-5 flex-shrink-0" />
            )}
            <span>{actionMessage.text}</span>
          </div>
          <button
            onClick={() => setActionMessage(null)}
            className="text-xs opacity-70 hover:opacity-100 underline"
          >
            Đóng
          </button>
        </div>
      )}

      {/* Thanh Tìm Kiếm, Bộ Lọc & Chọn Số Lượng/Trang */}
      <div className="flex flex-col sm:flex-row items-center justify-between gap-4 bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-4 rounded-2xl shadow-sm">
        <div className="relative w-full sm:w-80">
          <Search className="w-4 h-4 absolute left-3.5 top-1/2 -translate-y-1/2 text-slate-400" />
          <input
            type="text"
            placeholder="Tìm theo tên Cộng đồng..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            className="w-full pl-10 pr-4 py-2 rounded-xl bg-slate-100 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 text-sm focus:outline-none focus:ring-2 focus:ring-amber-400"
          />
        </div>

        <div className="flex flex-wrap items-center gap-3 w-full sm:w-auto justify-between sm:justify-end">
          <div className="flex items-center gap-1.5">
            <button
              onClick={() => setFilterStatus("all")}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all ${
                filterStatus === "all"
                  ? "bg-slate-900 text-white dark:bg-slate-100 dark:text-slate-900"
                  : "bg-slate-100 text-slate-600 dark:bg-slate-800 dark:text-slate-400"
              }`}
            >
              Tất cả ({communities.length})
            </button>
            <button
              onClick={() => setFilterStatus("active")}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all ${
                filterStatus === "active"
                  ? "bg-emerald-600 text-white"
                  : "bg-slate-100 text-slate-600 dark:bg-slate-800 dark:text-slate-400"
              }`}
            >
              Hoạt động ({communities.filter((c) => !c.is_frozen).length})
            </button>
            <button
              onClick={() => setFilterStatus("frozen")}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all ${
                filterStatus === "frozen"
                  ? "bg-rose-600 text-white"
                  : "bg-slate-100 text-slate-600 dark:bg-slate-800 dark:text-slate-400"
              }`}
            >
              🔒 Đã khóa ({communities.filter((c) => c.is_frozen).length})
            </button>
          </div>

          <div className="flex items-center gap-2 text-xs font-semibold text-slate-500">
            <span>Hiển thị:</span>
            <select
              value={pageSize}
              onChange={(e) => setPageSize(Number(e.target.value))}
              className="px-2 py-1 rounded-lg bg-slate-100 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 text-slate-900 dark:text-slate-100 font-bold focus:outline-none"
            >
              <option value={5}>5 mục/trang</option>
              <option value={10}>10 mục/trang</option>
              <option value={20}>20 mục/trang</option>
            </select>
          </div>
        </div>
      </div>

      {/* Bảng Danh Sách Cộng Đồng */}
      <div className="bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 rounded-3xl overflow-hidden shadow-sm">
        {loading ? (
          <div className="p-12 text-center text-slate-500 font-medium">
            <RefreshCw className="w-8 h-8 animate-spin mx-auto mb-3 text-amber-500" />
            Đang tải danh sách quản trị Cộng đồng...
          </div>
        ) : paginatedCommunities.length === 0 ? (
          <div className="p-12 text-center text-slate-500 font-medium">
            Không tìm thấy Cộng đồng nào phù hợp.
          </div>
        ) : (
          <div>
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm border-collapse">
                <thead>
                  <tr className="border-b border-slate-200 dark:border-slate-800 bg-slate-50/50 dark:bg-slate-800/50 text-slate-500 dark:text-slate-400 text-xs font-bold uppercase tracking-wider">
                    <th className="py-4 px-6">Cộng đồng</th>
                    <th className="py-4 px-6">Thành viên</th>
                    <th className="py-4 px-6">Điểm XP Thi Đua</th>
                    <th className="py-4 px-6">Trạng thái</th>
                    <th className="py-4 px-6 text-right">Hành động Quản trị</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                  {paginatedCommunities.map((comm) => (
                    <tr
                      key={comm.id}
                      className={`transition-colors ${
                        comm.is_frozen
                          ? "bg-rose-500/5 dark:bg-rose-950/20 hover:bg-rose-500/10"
                          : "hover:bg-slate-50/50 dark:hover:bg-slate-800/30"
                      }`}
                    >
                      <td className="py-4 px-6">
                        <div className="flex items-center gap-3">
                          {/* Logo / Avatar kèm Badge Khóa nếu bị vô hiệu hóa */}
                          <div className="relative">
                            <div
                              className={`w-11 h-11 rounded-2xl font-extrabold flex items-center justify-center border text-base shadow-sm ${
                                comm.is_frozen
                                  ? "bg-rose-100 text-rose-600 dark:bg-rose-900/50 dark:text-rose-300 border-rose-300 dark:border-rose-700"
                                  : "bg-amber-100 text-amber-600 dark:bg-amber-900/30 dark:text-amber-400 border-amber-200 dark:border-amber-700/50"
                              }`}
                            >
                              {comm.name.charAt(0).toUpperCase()}
                            </div>
                            {comm.is_frozen && (
                              <div className="absolute -top-1 -right-1 w-5 h-5 rounded-full bg-rose-600 text-white flex items-center justify-center shadow-md">
                                <Lock className="w-3 h-3" />
                              </div>
                            )}
                          </div>

                          <div className="space-y-1">
                            <div className="flex items-center gap-2">
                              <p className="font-extrabold text-slate-900 dark:text-slate-100 text-base">
                                {comm.name}
                              </p>
                              {comm.is_frozen && (
                                <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-md bg-rose-600 text-white text-[10px] font-black uppercase tracking-wider shadow-sm">
                                  <ShieldX className="w-3 h-3" /> ĐÃ KHÓA
                                </span>
                              )}
                            </div>
                            <p className="text-xs text-slate-500 dark:text-slate-400 line-clamp-1 max-w-xs">
                              {comm.description || "Chưa có mô tả"}
                            </p>
                            {comm.is_frozen && comm.freeze_reason && (
                              <p className="text-[11px] font-medium text-rose-600 dark:text-rose-400 italic">
                                Lý do khóa: {comm.freeze_reason}
                              </p>
                            )}
                          </div>
                        </div>
                      </td>

                      <td className="py-4 px-6">
                        <div className="inline-flex items-center gap-1.5 px-3 py-1 rounded-xl bg-slate-100 dark:bg-slate-800 text-slate-700 dark:text-slate-300 text-xs font-bold">
                          <Users className="w-3.5 h-3.5 text-slate-400" />
                          {(comm.member_count || 1).toLocaleString()} thành viên
                        </div>
                      </td>

                      <td className="py-4 px-6">
                        <div className="font-extrabold text-amber-600 dark:text-amber-400 text-sm">
                          {(comm.total_points || 0).toLocaleString()} XP
                          {comm.bonus_points !== 0 && (
                            <span
                              className={`ml-1.5 text-xs font-bold ${
                                comm.bonus_points > 0 ? "text-emerald-500" : "text-rose-500"
                              }`}
                            >
                              ({comm.bonus_points > 0 ? "+" : ""}{comm.bonus_points})
                            </span>
                          )}
                        </div>
                      </td>

                      <td className="py-4 px-6">
                        {comm.is_frozen ? (
                          <div className="inline-flex items-center gap-1.5 px-3.5 py-1.5 rounded-full bg-rose-600 text-white text-xs font-black shadow-sm border border-rose-700">
                            <Lock className="w-3.5 h-3.5 animate-pulse" />
                            🔒 Đã Bị Khóa
                          </div>
                        ) : (
                          <div className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-emerald-500/10 border border-emerald-500/20 text-emerald-600 dark:text-emerald-400 text-xs font-bold">
                            <CheckCircle2 className="w-3.5 h-3.5" />
                            Đang hoạt động
                          </div>
                        )}
                      </td>

                      <td className="py-4 px-6 text-right">
                        <div className="flex items-center justify-end gap-2">
                          {/* Nút Cộng/Trừ Điểm */}
                          <button
                            onClick={() => setPointTarget(comm)}
                            title="Cộng/Trừ Điểm Trọng Tài"
                            className="p-2 rounded-xl bg-amber-500/10 text-amber-600 dark:text-amber-400 hover:bg-amber-500/20 transition-all"
                          >
                            <Award className="w-4 h-4" />
                          </button>

                          {/* Nút Khóa / Mở Khóa Lại */}
                          {comm.is_frozen ? (
                            <button
                              onClick={() =>
                                handleModerateAction({
                                  community_id: comm.id,
                                  action: "enable",
                                })
                              }
                              title="Mở khóa & Khôi phục Cộng đồng"
                              className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl bg-emerald-600 text-white hover:bg-emerald-700 text-xs font-bold shadow-sm transition-all"
                            >
                              <Unlock className="w-3.5 h-3.5" />
                              Mở khóa lại
                            </button>
                          ) : (
                            <button
                              onClick={() => setFreezeTarget(comm)}
                              title="Tạm vô hiệu hóa / Khóa Cộng đồng"
                              className="p-2 rounded-xl bg-orange-500/10 text-orange-600 dark:text-orange-400 hover:bg-orange-500/20 transition-all"
                            >
                              <Lock className="w-4 h-4" />
                            </button>
                          )}

                          {/* Nút Xóa vĩnh viễn */}
                          <button
                            onClick={() => setDeleteTarget(comm)}
                            title="Xóa Vĩnh Viễn Cộng Đồng"
                            className="p-2 rounded-xl bg-rose-500/10 text-rose-600 dark:text-rose-400 hover:bg-rose-500/20 transition-all"
                          >
                            <Trash2 className="w-4 h-4" />
                          </button>
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            {/* Thanh Điều Hướng Phân Trang (Pagination Footer) */}
            <div className="flex flex-col sm:flex-row items-center justify-between gap-4 p-4 border-t border-slate-200 dark:border-slate-800 bg-slate-50/50 dark:bg-slate-800/30 text-xs text-slate-500 dark:text-slate-400">
              <div>
                Hiển thị từ <strong className="text-slate-900 dark:text-slate-100">{startIndex + 1}</strong> đến{" "}
                <strong className="text-slate-900 dark:text-slate-100">{Math.min(startIndex + pageSize, totalItems)}</strong> trong tổng số{" "}
                <strong className="text-slate-900 dark:text-slate-100">{totalItems}</strong> Cộng đồng
              </div>

              <div className="flex items-center gap-2">
                <button
                  disabled={currentPage === 1}
                  onClick={() => setCurrentPage((prev) => Math.max(1, prev - 1))}
                  className="inline-flex items-center gap-1 px-3 py-1.5 rounded-xl border border-slate-200 dark:border-slate-700 font-bold hover:bg-slate-100 dark:hover:bg-slate-800 disabled:opacity-40 disabled:cursor-not-allowed transition-all"
                >
                  <ChevronLeft className="w-4 h-4" />
                  Trước
                </button>

                <span className="font-extrabold px-2 text-slate-900 dark:text-slate-100">
                  Trang {currentPage} / {totalPages}
                </span>

                <button
                  disabled={currentPage === totalPages}
                  onClick={() => setCurrentPage((prev) => Math.min(totalPages, prev + 1))}
                  className="inline-flex items-center gap-1 px-3 py-1.5 rounded-xl border border-slate-200 dark:border-slate-700 font-bold hover:bg-slate-100 dark:hover:bg-slate-800 disabled:opacity-40 disabled:cursor-not-allowed transition-all"
                >
                  Sau
                  <ChevronRight className="w-4 h-4" />
                </button>
              </div>
            </div>
          </div>
        )}
      </div>

      {/* Modal Tạm Vô Hiệu Hóa / Khóa */}
      {freezeTarget && (
        <div className="fixed inset-0 z-50 bg-black/60 backdrop-blur-sm flex items-center justify-center p-4">
          <div className="bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 rounded-3xl max-w-md w-full p-6 shadow-2xl space-y-4">
            <div className="flex items-center gap-3 text-orange-600 dark:text-orange-400">
              <ShieldAlert className="w-6 h-6" />
              <h3 className="text-lg font-bold">Khóa Cộng Đồng</h3>
            </div>
            <p className="text-sm text-slate-600 dark:text-slate-400">
              Bạn có chắc chắn muốn khóa Cộng đồng <strong className="text-slate-900 dark:text-slate-100">{freezeTarget.name}</strong>? Khi bị khóa, ký hiệu khóa 🔒 sẽ hiển thị rõ ràng và thành viên không thể tham gia thi đua.
            </p>
            <div>
              <label className="block text-xs font-bold text-slate-500 uppercase mb-1">
                Lý do khóa Cộng đồng:
              </label>
              <textarea
                rows={3}
                value={freezeReason}
                onChange={(e) => setFreezeReason(e.target.value)}
                placeholder="Nhập lý do khóa (ví dụ: Vi phạm quy chế thi đua...)"
                className="w-full p-3 rounded-xl bg-slate-100 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 text-sm focus:outline-none focus:ring-2 focus:ring-amber-400"
              />
            </div>
            <div className="flex items-center justify-end gap-3 pt-2">
              <button
                onClick={() => setFreezeTarget(null)}
                className="px-4 py-2 rounded-xl text-slate-600 dark:text-slate-400 font-semibold text-sm hover:bg-slate-100 dark:hover:bg-slate-800"
              >
                Hủy bỏ
              </button>
              <button
                disabled={submitting}
                onClick={() =>
                  handleModerateAction({
                    community_id: freezeTarget.id,
                    action: "disable",
                    reason: freezeReason,
                  })
                }
                className="px-4 py-2 rounded-xl bg-rose-600 text-white font-bold text-sm hover:bg-rose-700 transition-all"
              >
                {submitting ? "Đang khóa..." : "Xác nhận Khóa"}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal Xóa Vĩnh Viễn */}
      {deleteTarget && (
        <div className="fixed inset-0 z-50 bg-black/60 backdrop-blur-sm flex items-center justify-center p-4">
          <div className="bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 rounded-3xl max-w-md w-full p-6 shadow-2xl space-y-4">
            <div className="flex items-center gap-3 text-rose-600 dark:text-rose-400">
              <AlertTriangle className="w-6 h-6" />
              <h3 className="text-lg font-bold">Xóa Vĩnh Viễn Cộng Đồng</h3>
            </div>
            <p className="text-sm text-slate-600 dark:text-slate-400 leading-relaxed">
              CẢNH BÁO: Bạn sắp xóa vĩnh viễn Cộng đồng <strong className="text-slate-900 dark:text-slate-100">{deleteTarget.name}</strong>. Toàn bộ danh sách thành viên liên quan sẽ bị giải tán. Hành động này <strong className="text-rose-500">KHÔNG THỂ KHÔI PHỤC</strong>.
            </p>
            <div className="flex items-center justify-end gap-3 pt-2">
              <button
                onClick={() => setDeleteTarget(null)}
                className="px-4 py-2 rounded-xl text-slate-600 dark:text-slate-400 font-semibold text-sm hover:bg-slate-100 dark:hover:bg-slate-800"
              >
                Hủy bỏ
              </button>
              <button
                disabled={submitting}
                onClick={() =>
                  handleModerateAction({
                    community_id: deleteTarget.id,
                    action: "delete",
                  })
                }
                className="px-4 py-2 rounded-xl bg-rose-600 text-white font-bold text-sm hover:bg-rose-700 transition-all"
              >
                {submitting ? "Đang xóa..." : "Xác nhận Xóa Vĩnh Viễn"}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal Cộng / Trừ Điểm */}
      {pointTarget && (
        <div className="fixed inset-0 z-50 bg-black/60 backdrop-blur-sm flex items-center justify-center p-4">
          <div className="bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 rounded-3xl max-w-md w-full p-6 shadow-2xl space-y-4">
            <div className="flex items-center gap-3 text-amber-500">
              <Award className="w-6 h-6" />
              <h3 className="text-lg font-bold">Cộng / Trừ Điểm Trọng Tài</h3>
            </div>
            <p className="text-sm text-slate-600 dark:text-slate-400">
              Điều chỉnh điểm thưởng/phạt cho Cộng đồng <strong className="text-slate-900 dark:text-slate-100">{pointTarget.name}</strong>. Nhập số âm (VD: -500) để trừ điểm.
            </p>
            <div>
              <label className="block text-xs font-bold text-slate-500 uppercase mb-1">
                Số điểm thưởng / phạt (XP):
              </label>
              <input
                type="number"
                value={pointDelta}
                onChange={(e) => setPointDelta(Number(e.target.value))}
                className="w-full p-3 rounded-xl bg-slate-100 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 text-sm font-bold focus:outline-none focus:ring-2 focus:ring-amber-400"
              />
            </div>
            <div className="flex items-center justify-end gap-3 pt-2">
              <button
                onClick={() => setPointTarget(null)}
                className="px-4 py-2 rounded-xl text-slate-600 dark:text-slate-400 font-semibold text-sm hover:bg-slate-100 dark:hover:bg-slate-800"
              >
                Hủy bỏ
              </button>
              <button
                disabled={submitting}
                onClick={() =>
                  handleModerateAction({
                    community_id: pointTarget.id,
                    action: "adjust_points",
                    points_delta: pointDelta,
                  })
                }
                className="px-4 py-2 rounded-xl bg-amber-500 text-slate-950 font-bold text-sm hover:bg-amber-400 transition-all"
              >
                {submitting ? "Đang xử lý..." : "Cập nhật Điểm"}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
