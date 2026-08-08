"use client";

import { useState, useEffect } from "react";
import {
  Trophy,
  Award,
  Zap,
  Calendar,
  Plus,
  RotateCcw,
  CheckCircle,
  Crown,
  Sparkles,
  Flame,
  ShieldCheck,
  Eye,
  Users,
  Layers,
  Star,
  X,
  Medal,
  Clock,
} from "lucide-react";
import ConfirmModal from "@/components/ui/ConfirmModal";
import { useToast } from "@/components/ui/Toast";

export default function AdminSeasonsPage() {
  const [loading, setLoading] = useState(true);
  const [activeSeason, setActiveSeason] = useState<any>(null);
  const [seasonsHistory, setSeasonsHistory] = useState<any[]>([]);
  const [newSeasonName, setNewSeasonName] = useState("");
  const [startingNewSeason, setStartingNewSeason] = useState(false);

  // Detail Modal State
  const [selectedSeasonId, setSelectedSeasonId] = useState<string | null>(null);
  const [seasonDetail, setSeasonDetail] = useState<any>(null);
  const [loadingDetail, setLoadingDetail] = useState(false);

  // Active Season Config Form
  const [endDate, setEndDate] = useState("");
  const [rewardsDesc, setRewardsDesc] = useState("");
  const [savingConfig, setSavingConfig] = useState(false);

  // Moderation Modal State
  const [showModModal, setShowModModal] = useState(false);
  const [modCommunity, setModCommunity] = useState<any>(null);
  const [modAction, setModAction] = useState<"freeze" | "unfreeze" | "adjust">("freeze");
  const [modReason, setModReason] = useState("");
  const [pointsDelta, setPointsDelta] = useState<number | "">("");
  const [submittingMod, setSubmittingMod] = useState(false);

  // Confirm Modal State
  const [confirmModal, setConfirmModal] = useState<{
    isOpen: boolean;
    title: string;
    message: string;
    confirmText?: string;
    variant?: "danger" | "warning" | "info";
    onConfirm: () => void;
  }>({
    isOpen: false,
    title: "",
    message: "",
    onConfirm: () => {},
  });

  const openConfirm = (
    title: string,
    message: string,
    onConfirm: () => void,
    variant: "danger" | "warning" | "info" = "warning",
    confirmText: string = "Xác Nhận"
  ) => {
    setConfirmModal({
      isOpen: true,
      title,
      message,
      variant,
      confirmText,
      onConfirm: () => {
        onConfirm();
        setConfirmModal((prev) => ({ ...prev, isOpen: false }));
      },
    });
  };

  const { showToast } = useToast();

  useEffect(() => {
    fetchSeasonsData();
  }, []);

  const fetchSeasonsData = async () => {
    setLoading(true);
    try {
      const res = await fetch("/api/admin/seasons");
      const data = await res.json();
      setActiveSeason(data.activeSeason || null);
      if (data.activeSeason) {
        if (data.activeSeason.end_date) {
          setEndDate(new Date(data.activeSeason.end_date).toISOString().slice(0, 16));
        }
        if (data.activeSeason.rewards_description) {
          setRewardsDesc(data.activeSeason.rewards_description);
        }
      }
      setSeasonsHistory(data.seasons || []);
    } catch (e) {
      console.error("Lỗi tải dữ liệu mùa giải:", e);
    } finally {
      setLoading(false);
    }
  };

  const handleSaveActiveConfig = async (e: React.FormEvent) => {
    e.preventDefault();
    setSavingConfig(true);
    try {
      const res = await fetch("/api/admin/seasons", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          action: "update_active_config",
          end_date: endDate,
          rewards_description: rewardsDesc,
        }),
      });
      const data = await res.json();
      if (res.ok && data.success) {
        showToast("success", data.message);
        fetchSeasonsData();
      } else {
        showToast("error", data.error || "Không thể lưu cấu hình");
      }
    } catch (e: any) {
      showToast("error", e.message || "Lỗi lưu cấu hình");
    } finally {
      setSavingConfig(false);
    }
  };

  const handleModerateCommunity = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!modCommunity) return;
    setSubmittingMod(true);
    try {
      const res = await fetch("/api/admin/communities/moderate", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          community_id: modCommunity.id,
          action: modAction === "adjust" ? "adjust_points" : modAction,
          reason: modReason,
          points_delta: modAction === "adjust" ? pointsDelta : undefined,
        }),
      });
      const data = await res.json();
      if (res.ok && data.success) {
        showToast("success", data.message);
        setShowModModal(false);
        setModReason("");
        setPointsDelta("");
        fetchSeasonsData();
        if (selectedSeasonId) handleOpenDetailModal(selectedSeasonId);
      } else {
        showToast("error", data.error || "Không thể thực hiện thao tác trọng tài");
      }
    } catch (e: any) {
      showToast("error", e.message || "Lỗi trọng tài");
    } finally {
      setSubmittingMod(false);
    }
  };

  const handleOpenDetailModal = async (seasonId: string) => {
    setSelectedSeasonId(seasonId);
    setLoadingDetail(true);
    setSeasonDetail(null);
    try {
      const res = await fetch(`/api/admin/seasons?season_id=${seasonId}`);
      const data = await res.json();
      if (res.ok) {
        setSeasonDetail(data);
      } else {
        showToast("error", data.error || "Không thể tải chi tiết Mùa giải");
      }
    } catch (e: any) {
      showToast("error", e.message || "Lỗi tải chi tiết");
    } finally {
      setLoadingDetail(false);
    }
  };

  const handleStartNewSeason = (e: React.FormEvent) => {
    e.preventDefault();
    if (!newSeasonName.trim()) {
      showToast("error", "Vui lòng nhập tên Mùa Giải mới");
      return;
    }

    openConfirm(
      "⚠️ XÁC NHẬN CHỐT MÙA CŨ & BẮT ĐẦU MÙA MỚI",
      `Bạn có chắc chắn muốn chốt Mùa Giải hiện tại và khởi động "${newSeasonName}" không?\n\n- Đội đang dẫn đầu sẽ được trao cúp Vô Địch 👑.\n- Điểm Thi Đua Mùa Giải của tất cả Cộng đồng sẽ được reset về 0 để khởi đầu mùa mới bình đẳng!`,
      async () => {
        setStartingNewSeason(true);
        try {
          const res = await fetch("/api/admin/seasons", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ season_name: newSeasonName }),
          });
          const data = await res.json();
          if (res.ok && data.success) {
            showToast("success", data.message);
            setNewSeasonName("");
            fetchSeasonsData();
          } else {
            showToast("error", data.error || "Không thể khởi động mùa mới");
          }
        } catch (e: any) {
          showToast("error", e.message || "Lỗi máy chủ");
        } finally {
          setStartingNewSeason(false);
        }
      },
      "warning",
      "Chốt Mùa & Mở Mùa Mới"
    );
  };

  const getTierBadge = (tier: string) => {
    switch (tier) {
      case "Diamond":
        return <span className="px-2.5 py-0.5 rounded-full text-[11px] font-black bg-cyan-500/20 text-cyan-300 border border-cyan-500/30">💎 Kim Cương</span>;
      case "Platinum":
        return <span className="px-2.5 py-0.5 rounded-full text-[11px] font-black bg-slate-300/20 text-slate-200 border border-slate-300/30">⚪ Bạch Kim</span>;
      case "Gold":
        return <span className="px-2.5 py-0.5 rounded-full text-[11px] font-black bg-amber-500/20 text-amber-300 border border-amber-500/30">🪙 Hạng Vàng</span>;
      case "Silver":
        return <span className="px-2.5 py-0.5 rounded-full text-[11px] font-black bg-gray-300/20 text-gray-200 border border-gray-300/30">🥈 Hạng Bạc</span>;
      default:
        return <span className="px-2.5 py-0.5 rounded-full text-[11px] font-black bg-orange-500/20 text-orange-300 border border-orange-500/30">🥉 Hạng Đồng</span>;
    }
  };

  return (
    <div className="space-y-8 pb-16 text-slate-900 dark:text-slate-100">
      {/* Title Header */}
      <div className="relative overflow-hidden rounded-3xl bg-gradient-to-r from-slate-900 via-indigo-950 to-purple-950 p-8 text-white shadow-xl">
        <div className="flex flex-col md:flex-row items-start md:items-center justify-between gap-6 relative z-10">
          <div className="space-y-2">
            <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-amber-400/10 border border-amber-400/20 text-amber-300 text-xs font-bold uppercase tracking-wider">
              <ShieldCheck className="w-4 h-4 text-amber-400" />
              Hệ Thống Admin Quản Lý Mùa Giải Đua Top
            </div>
            <h1 className="text-3xl md:text-4xl font-black tracking-tight text-white">
              Quản Lý <span className="text-amber-400">Mùa Giải Thi Đua</span>
            </h1>
            <p className="text-sm text-slate-300 max-w-2xl font-medium">
              Chốt kết quả Mùa Giải cũ, vinh danh Đội Vô Địch, xem chi tiết bảng xếp hạng và khởi động Mùa Giải mới cho toàn bộ các Cộng đồng Kênh trên Audify.
            </p>
          </div>

          {activeSeason && (
            <div className="bg-white/10 border border-white/10 p-4 rounded-2xl backdrop-blur-md text-center">
              <p className="text-xs text-slate-300 font-medium">Mùa Giải Đang Chạy</p>
              <p className="text-lg font-black text-amber-400 flex items-center justify-center gap-1.5 mt-0.5">
                <Trophy className="w-5 h-5 text-amber-400" />
                {activeSeason.name}
              </p>
              <span className="inline-flex items-center gap-1.5 mt-2 px-2.5 py-0.5 rounded-full bg-emerald-500/20 text-emerald-300 border border-emerald-500/30 text-[11px] font-bold">
                <span className="w-2 h-2 rounded-full bg-emerald-400 animate-ping"></span>
                Đang Thi Đua Trực Tiếp
              </span>
            </div>
          )}
        </div>
      </div>

      {/* 2 KHUNG ĐIỀU KHIỂN SỰ KIỆN MÙA GIẢI & PHẦN THƯỞNG */}
      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        {/* FORM 1: CHỐT MÙA CŨ & MỞ MÙA MỚI */}
        <div className="p-6 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-sm space-y-5">
          <div className="flex items-center gap-3 border-b border-slate-100 dark:border-slate-800 pb-4">
            <div className="w-10 h-10 rounded-xl bg-amber-100 dark:bg-amber-900/40 border border-amber-300 dark:border-amber-700 flex items-center justify-center font-bold text-amber-700 dark:text-amber-400">
              <Trophy className="w-5 h-5" />
            </div>
            <div>
              <h3 className="text-lg font-extrabold text-slate-900 dark:text-white">Chốt Mùa Giải & Khởi Động Mùa Mới</h3>
              <p className="text-xs text-slate-500 dark:text-slate-400">Tự động trao cúp cho Đội dẫn đầu và reset điểm mùa giải thi đua về 0</p>
            </div>
          </div>

          <form onSubmit={handleStartNewSeason} className="space-y-4">
            <div>
              <label className="block text-sm font-bold text-slate-900 dark:text-slate-200 mb-1.5">Tên Mùa Giải Mới *</label>
              <input
                type="text"
                value={newSeasonName}
                onChange={(e) => setNewSeasonName(e.target.value)}
                placeholder="VD: Mùa 2 - Bứt Phá Hè 2026"
                required
                className="w-full px-4 py-3 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-amber-500 font-medium text-xs"
              />
            </div>

            <button
              type="submit"
              disabled={startingNewSeason}
              className="w-full py-3 rounded-xl bg-amber-500 hover:bg-amber-400 text-slate-950 font-black text-sm flex items-center justify-center gap-2 shadow-lg shadow-amber-500/20 transition-all cursor-pointer disabled:opacity-50"
            >
              <RotateCcw className="w-4 h-4" />
              {startingNewSeason ? "Đang khởi tạo..." : "CHỐT MÙA CŨ & KHỞI ĐỘNG MÙA MỚI"}
            </button>
          </form>
        </div>

        {/* FORM 2: CẤU HÌNH ĐẾM NGƯỢC THỜI GIAN & PHẦN THƯỞNG MÙA GIẢI */}
        <div className="p-6 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-sm space-y-5">
          <div className="flex items-center gap-3 border-b border-slate-100 dark:border-slate-800 pb-4">
            <div className="w-10 h-10 rounded-xl bg-purple-100 dark:bg-purple-900/40 border border-purple-300 dark:border-purple-700 flex items-center justify-center font-bold text-purple-700 dark:text-purple-400">
              <Clock className="w-5 h-5" />
            </div>
            <div>
              <h3 className="text-lg font-extrabold text-slate-900 dark:text-white">Cấu Hình Đếm Ngược & Phần Thưởng</h3>
              <p className="text-xs text-slate-500 dark:text-slate-400">Đặt thời gian kết thúc Mùa giải và công bố phần thưởng TOP 1, 2, 3</p>
            </div>
          </div>

          <form onSubmit={handleSaveActiveConfig} className="space-y-4">
            <div>
              <label className="block text-sm font-bold text-slate-900 dark:text-slate-200 mb-1.5">Thời Gian Kết Thúc Mùa Giải (Đếm ngược)</label>
              <input
                type="datetime-local"
                value={endDate}
                onChange={(e) => setEndDate(e.target.value)}
                className="w-full px-4 py-2.5 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white font-medium text-xs"
              />
            </div>

            <div>
              <label className="block text-sm font-bold text-slate-900 dark:text-slate-200 mb-1.5">Mô Tả Phần Thưởng Mùa Giải (Công khai trên Bảng Vàng)</label>
              <textarea
                value={rewardsDesc}
                onChange={(e) => setRewardsDesc(e.target.value)}
                rows={2}
                placeholder="VD: 🥇 TOP 1: 5tr VNĐ + Cúp Gold&#10;🥈 TOP 2: 2tr VNĐ&#10;🥉 TOP 3: 1tr VNĐ"
                className="w-full px-4 py-2 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white font-medium text-xs"
              ></textarea>
            </div>

            <button
              type="submit"
              disabled={savingConfig}
              className="w-full py-3 rounded-xl bg-purple-600 hover:bg-purple-500 text-white font-black text-sm flex items-center justify-center gap-2 shadow-lg shadow-purple-600/20 cursor-pointer disabled:opacity-50"
            >
              {savingConfig ? "Đang lưu..." : "💾 CẬP NHẬT CẤU HÌNH MÙA GIẢI"}
            </button>
          </form>
        </div>
      </div>

      {/* BẢNG LỊCH SỬ CÁC MÙA GIẢI */}
      <div className="space-y-4">
        <h3 className="text-xl font-extrabold text-slate-900 dark:text-white flex items-center gap-2">
          <Sparkles className="w-5 h-5 text-amber-500" />
          Lịch Sử Các Mùa Giải Thi Đua
        </h3>

        <div className="rounded-2xl border border-slate-200 dark:border-slate-800 bg-white dark:bg-slate-900 overflow-hidden shadow-sm">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="border-b border-slate-200 dark:border-slate-800 bg-slate-100 dark:bg-slate-800/80 text-slate-700 dark:text-slate-300 text-xs font-bold uppercase tracking-wider">
                <th className="p-4 text-center">Mùa</th>
                <th className="p-4">Tên Mùa Giải</th>
                <th className="p-4">Trạng thái</th>
                <th className="p-4">Thời gian Bắt đầu</th>
                <th className="p-4">Đội Vô Địch 👑</th>
                <th className="p-4 text-right">Thao Tác</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 dark:divide-slate-800 text-sm">
              {seasonsHistory.map((s) => (
                <tr key={s.id} className="hover:bg-slate-50 dark:hover:bg-slate-800/50 transition-colors">
                  <td className="p-4 text-center font-black text-slate-700 dark:text-slate-300">
                    Mùa {s.season_number}
                  </td>
                  <td className="p-4 font-extrabold text-slate-900 dark:text-white">
                    {s.name}
                  </td>
                  <td className="p-4">
                    {s.status === "active" ? (
                      <span className="px-2.5 py-1 rounded-full bg-emerald-100 text-emerald-800 dark:bg-emerald-900/40 dark:text-emerald-300 border border-emerald-300 dark:border-emerald-700 text-xs font-bold">
                        🔥 Đang Trực Tiếp
                      </span>
                    ) : (
                      <span className="px-2.5 py-1 rounded-full bg-slate-200 text-slate-700 dark:bg-slate-800 dark:text-slate-400 border border-slate-300 dark:border-slate-700 text-xs font-bold">
                        ✓ Đã Kết Thúc
                      </span>
                    )}
                  </td>
                  <td className="p-4 text-xs text-slate-600 dark:text-slate-400 font-medium">
                    {new Date(s.start_date).toLocaleDateString("vi-VN")}
                  </td>
                  <td className="p-4 font-bold text-amber-600 dark:text-amber-400">
                    {s.winner ? (
                      <span className="flex items-center gap-2">
                        👑 {s.winner.name}
                      </span>
                    ) : (
                      <span className="text-xs text-slate-400 italic">Đang thi đua</span>
                    )}
                  </td>
                  <td className="p-4 text-right">
                    <button
                      onClick={() => handleOpenDetailModal(s.id)}
                      className="px-3.5 py-1.5 rounded-xl bg-purple-600 hover:bg-purple-500 text-white font-bold text-xs inline-flex items-center gap-1.5 shadow-sm cursor-pointer transition-all"
                    >
                      <Eye className="w-3.5 h-3.5" />
                      Xem & Quản Trị Mùa
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {/* MODAL CHI TIẾT TỪNG MÙA GIẢI & BẢNG THAO TÁC TRỌNG TÀI ADMIN */}
      {selectedSeasonId && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-slate-950/80 backdrop-blur-md overflow-y-auto">
          <div className="w-full max-w-5xl p-6 md:p-8 rounded-3xl bg-slate-900 border border-slate-800 shadow-2xl space-y-6 text-white animate-scale-up my-8 max-h-[90vh] flex flex-col">
            <div className="flex items-center justify-between border-b border-slate-800 pb-4 flex-shrink-0">
              <div>
                <h3 className="text-xl md:text-2xl font-black flex items-center gap-2.5 text-amber-400">
                  <Trophy className="w-6 h-6 text-amber-400" />
                  Chi Tiết & Quản Trị {seasonDetail?.season?.name || "Mùa Giải"}
                </h3>
                <p className="text-xs text-slate-400 font-medium">
                  Bảng xếp hạng tổng kết, Đội Vô Địch và Công cụ quản trị Trọng tài Admin (Đình chỉ / Cộng trừ điểm)
                </p>
              </div>

              <button
                onClick={() => {
                  setSelectedSeasonId(null);
                  setSeasonDetail(null);
                }}
                className="w-9 h-9 rounded-full bg-slate-800 hover:bg-slate-700 text-slate-300 font-bold flex items-center justify-center transition-colors cursor-pointer"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            {loadingDetail ? (
              <div className="p-12 text-center text-slate-400 space-y-3">
                <div className="w-8 h-8 border-4 border-amber-400 border-t-transparent rounded-full animate-spin mx-auto"></div>
                <p className="text-xs font-bold">Đang tải dữ liệu Mùa giải...</p>
              </div>
            ) : seasonDetail ? (
              <div className="flex-1 overflow-y-auto space-y-6 pr-2">
                {/* BANNER ĐỘI VÔ ĐỊCH */}
                {seasonDetail.season?.winner ? (
                  <div className="p-6 rounded-2xl bg-gradient-to-r from-amber-500/20 via-yellow-500/10 to-purple-500/20 border border-amber-500/40 relative overflow-hidden flex flex-col sm:flex-row items-center justify-between gap-4">
                    <div className="flex items-center gap-4">
                      <div className="w-16 h-16 rounded-2xl bg-amber-400 text-slate-950 font-black text-2xl flex items-center justify-center shadow-lg border-2 border-yellow-200 flex-shrink-0">
                        👑
                      </div>
                      <div>
                        <span className="px-2.5 py-0.5 rounded-full bg-amber-400/20 text-amber-300 border border-amber-400/30 text-[11px] font-black uppercase tracking-wider">
                          Đội Vô Địch Mùa Giải
                        </span>
                        <h4 className="text-xl font-extrabold text-white mt-1">
                          {seasonDetail.season.winner.name}
                        </h4>
                        <p className="text-xs text-slate-300 font-medium">
                          Tổng điểm thi đua tích lũy: <strong className="text-amber-400">{seasonDetail.season.winner.total_points} XP</strong>
                        </p>
                      </div>
                    </div>
                    <span className="px-4 py-2 rounded-xl bg-amber-400 text-slate-950 font-black text-xs shadow-md">
                      🏆 Quán Quân Mùa {seasonDetail.season.season_number}
                    </span>
                  </div>
                ) : (
                  <div className="p-4 rounded-xl bg-slate-800/60 border border-slate-700 text-center text-xs text-slate-300 font-medium">
                    🔥 Mùa giải hiện tại đang diễn ra trực tiếp! Đội dẫn đầu sẽ được vinh danh khi chốt mùa.
                  </div>
                )}

                {/* THỐNG KÊ TỔNG QUAN */}
                <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
                  <div className="p-4 rounded-2xl bg-slate-950 border border-slate-800 text-center space-y-1">
                    <p className="text-xs text-slate-400 font-medium">Cộng Đồng Tham Gia</p>
                    <p className="text-xl font-black text-cyan-400 flex items-center justify-center gap-1">
                      <Users className="w-4 h-4" />
                      {seasonDetail.stats?.total_communities || 0} Kênh
                    </p>
                  </div>

                  <div className="p-4 rounded-2xl bg-slate-950 border border-slate-800 text-center space-y-1">
                    <p className="text-xs text-slate-400 font-medium">Tổng Điểm XP Đã Tạo Ra</p>
                    <p className="text-xl font-black text-amber-400 flex items-center justify-center gap-1">
                      <Flame className="w-4 h-4" />
                      {seasonDetail.stats?.total_points_season || 0} XP
                    </p>
                  </div>

                  <div className="p-4 rounded-2xl bg-slate-950 border border-slate-800 text-center space-y-1">
                    <p className="text-xs text-slate-400 font-medium">Tổng Số Nhiệm Vụ Hoàn Thành</p>
                    <p className="text-xl font-black text-purple-400 flex items-center justify-center gap-1">
                      <Layers className="w-4 h-4" />
                      {seasonDetail.stats?.total_missions || 0} Chặng
                    </p>
                  </div>
                </div>

                {/* HỘI VIÊN XUẤT SẮC NHẤT (SEASON MVP MEMBER) */}
                {seasonDetail.topMember && (
                  <div className="p-4 rounded-2xl bg-slate-950 border border-purple-500/30 flex items-center justify-between gap-4">
                    <div className="flex items-center gap-3">
                      <div className="w-10 h-10 rounded-full bg-purple-500/20 text-purple-300 border border-purple-500/40 flex items-center justify-center font-bold text-sm">
                        🌟
                      </div>
                      <div>
                        <span className="text-[10px] font-black text-purple-400 uppercase tracking-wider">Hội Viên Gánh Đội Xuất Sắc Nhất Mùa (MVP)</span>
                        <h5 className="font-extrabold text-sm text-white">
                          {seasonDetail.topMember.profile?.full_name || seasonDetail.topMember.profile?.username || "Độc giả Audify"}
                        </h5>
                      </div>
                    </div>

                    <div className="text-right">
                      <span className="text-xs font-black text-amber-400 block">
                        +{seasonDetail.topMember.points_contributed} XP Đóng Góp
                      </span>
                      <span className="text-[11px] text-slate-400 font-medium">
                        🔥 Streak: {seasonDetail.topMember.streak_count} ngày
                      </span>
                    </div>
                  </div>
                )}

                {/* BẢNG XẾP HẠNG TẤT CẢ CỘNG ĐỒNG & CÔNG CỤ TRỌNG TÀI ADMIN */}
                <div className="space-y-3">
                  <h4 className="text-base font-extrabold text-white flex items-center gap-2">
                    <Medal className="w-4 h-4 text-amber-400" />
                    Bảng Xếp Hạng & Công Cụ Trọng Tài Quản Trị Cộng Đồng
                  </h4>

                  <div className="rounded-2xl border border-slate-800 bg-slate-950 overflow-hidden">
                    <table className="w-full text-left border-collapse">
                      <thead>
                        <tr className="border-b border-slate-800 bg-slate-900/90 text-slate-300 text-xs font-bold uppercase tracking-wider">
                          <th className="p-3.5 text-center">Hạng</th>
                          <th className="p-3.5">Cộng Đồng / Chủ Kênh</th>
                          <th className="p-3.5">Hạng Giải Đấu</th>
                          <th className="p-3.5 text-center">Trạng Thái</th>
                          <th className="p-3.5 text-right">Tổng XP</th>
                          <th className="p-3.5 text-right">Thao Tác Trọng Tài</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-slate-800 text-xs font-medium">
                        {seasonDetail.rankings?.map((comm: any, idx: number) => (
                          <tr key={comm.id} className="hover:bg-slate-900/60 transition-colors">
                            <td className="p-3.5 text-center font-black">
                              {idx === 0 ? (
                                <span className="w-6 h-6 rounded-full bg-amber-400 text-slate-950 font-black inline-flex items-center justify-center text-xs shadow-md">1</span>
                              ) : idx === 1 ? (
                                <span className="w-6 h-6 rounded-full bg-slate-300 text-slate-950 font-black inline-flex items-center justify-center text-xs shadow-md">2</span>
                              ) : idx === 2 ? (
                                <span className="w-6 h-6 rounded-full bg-amber-700 text-white font-black inline-flex items-center justify-center text-xs shadow-md">3</span>
                              ) : (
                                <span className="text-slate-400">#{idx + 1}</span>
                              )}
                            </td>
                            <td className="p-3.5">
                              <div className="flex items-center gap-3">
                                <div className="w-8 h-8 rounded-xl bg-purple-500/20 border border-purple-500/30 flex items-center justify-center font-bold text-purple-300 text-xs flex-shrink-0">
                                  {comm.logo_url ? <img src={comm.logo_url} alt="Logo" className="w-full h-full object-cover rounded-xl" /> : "🏰"}
                                </div>
                                <div>
                                  <p className="font-extrabold text-white">{comm.name}</p>
                                  <p className="text-[10px] text-slate-400">Chủ kênh: {comm.creator?.full_name || "Ẩn danh"}</p>
                                </div>
                              </div>
                            </td>
                            <td className="p-3.5">
                              {getTierBadge(comm.tier)}
                            </td>
                            <td className="p-3.5 text-center font-bold">
                              {comm.is_frozen ? (
                                <span className="px-2 py-0.5 rounded-full bg-red-500/20 text-red-300 border border-red-500/40 text-[10px] font-black">
                                  🛑 Đình Chỉ
                                </span>
                              ) : (
                                <span className="px-2 py-0.5 rounded-full bg-emerald-500/20 text-emerald-300 border border-emerald-500/40 text-[10px] font-black">
                                  🔥 Đang Thi Đua
                                </span>
                              )}
                            </td>
                            <td className="p-3.5 text-right font-black text-amber-400 text-sm">
                              {comm.total_points} XP
                              {comm.bonus_points ? (
                                <span className="block text-[10px] text-cyan-400">
                                  (Trọng tài: {comm.bonus_points > 0 ? `+${comm.bonus_points}` : comm.bonus_points} XP)
                                </span>
                              ) : null}
                            </td>
                            <td className="p-3.5 text-right">
                              <div className="flex items-center justify-end gap-1.5">
                                <button
                                  onClick={() => {
                                    setModCommunity(comm);
                                    setModAction(comm.is_frozen ? "unfreeze" : "freeze");
                                    setModReason(comm.freeze_reason || "");
                                    setShowModModal(true);
                                  }}
                                  className={`px-2.5 py-1 rounded-lg text-[11px] font-black cursor-pointer ${
                                    comm.is_frozen
                                      ? "bg-emerald-600 hover:bg-emerald-500 text-white"
                                      : "bg-red-600 hover:bg-red-500 text-white"
                                  }`}
                                >
                                  {comm.is_frozen ? "✅ Mở Lại" : "🛑 Đình Chỉ"}
                                </button>

                                <button
                                  onClick={() => {
                                    setModCommunity(comm);
                                    setModAction("adjust");
                                    setModReason("");
                                    setPointsDelta("");
                                    setShowModModal(true);
                                  }}
                                  className="px-2.5 py-1 rounded-lg bg-amber-500 hover:bg-amber-400 text-slate-950 font-black text-[11px] cursor-pointer"
                                >
                                  ⚖️ Thưởng/Phạt
                                </button>
                              </div>
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                </div>
              </div>
            ) : null}

            <div className="flex justify-end pt-2 flex-shrink-0">
              <button
                type="button"
                onClick={() => {
                  setSelectedSeasonId(null);
                  setSeasonDetail(null);
                }}
                className="px-6 py-2.5 rounded-xl bg-purple-600 hover:bg-purple-500 text-white font-black text-sm cursor-pointer shadow-lg shadow-purple-600/30"
              >
                Đóng Chi Tiết
              </button>
            </div>
          </div>
        </div>
      )}

      {/* MODAL TRỌNG TÀI QUẢN TRỊ CỘNG ĐỒNG */}
      {showModModal && modCommunity && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-slate-950/80 backdrop-blur-md">
          <div className="w-full max-w-md p-6 rounded-3xl bg-slate-900 border border-slate-800 text-white shadow-2xl space-y-5 animate-scale-up">
            <div className="flex items-center justify-between border-b border-slate-800 pb-3">
              <h4 className="font-extrabold text-base flex items-center gap-2 text-amber-400">
                <ShieldCheck className="w-5 h-5" />
                Trọng Tài Admin: {modCommunity.name}
              </h4>
              <button
                onClick={() => setShowModModal(false)}
                className="w-8 h-8 rounded-full bg-slate-800 text-slate-300 flex items-center justify-center font-bold"
              >
                ✕
              </button>
            </div>

            <form onSubmit={handleModerateCommunity} className="space-y-4 text-xs font-medium">
              {modAction === "adjust" ? (
                <div>
                  <label className="block text-slate-300 font-bold mb-1">Số Điểm Thưởng / Phạt (+XP hoặc -XP) *</label>
                  <input
                    type="number"
                    value={pointsDelta}
                    onChange={(e) => setPointsDelta(e.target.value === "" ? "" : Number(e.target.value))}
                    placeholder="VD: 5000 (Thưởng) hoặc -2000 (Phạt)"
                    required
                    className="w-full px-3.5 py-2.5 rounded-xl bg-slate-800 border border-slate-700 text-white font-bold text-sm"
                  />
                  <p className="text-[11px] text-slate-400 mt-1">Nhập số dương để cộng thưởng, nhập số âm để trừ phạt điểm.</p>
                </div>
              ) : (
                <div className="p-3 rounded-xl bg-red-500/10 border border-red-500/30 text-red-300">
                  <p className="font-bold">
                    {modAction === "freeze" ? "🛑 Xác nhận Đình chỉ thi đua Cộng đồng này?" : "✅ Xác nhận Gỡ đình chỉ thi đua?"}
                  </p>
                  <p className="text-[11px] mt-1 text-slate-300">
                    {modAction === "freeze"
                      ? "Khi bị đình chỉ, Cộng đồng sẽ tạm dừng thi đua trên Bảng Xếp Hạng."
                      : "Khi gỡ đình chỉ, Cộng đồng sẽ tiếp tục thi đua tích điểm bình thường."}
                  </p>
                </div>
              )}

              <div>
                <label className="block text-slate-300 font-bold mb-1">Lý Do / Ghi Chú Trọng Tài Admin *</label>
                <textarea
                  value={modReason}
                  onChange={(e) => setModReason(e.target.value)}
                  rows={2}
                  required
                  placeholder="Ghi rõ lý do thực hiện thao tác trọng tài..."
                  className="w-full px-3.5 py-2.5 rounded-xl bg-slate-800 border border-slate-700 text-white font-medium"
                ></textarea>
              </div>

              <div className="flex justify-end gap-3 pt-2">
                <button
                  type="button"
                  onClick={() => setShowModModal(false)}
                  className="px-4 py-2 rounded-xl bg-slate-800 text-slate-300 font-bold"
                >
                  Hủy
                </button>
                <button
                  type="submit"
                  disabled={submittingMod}
                  className="px-5 py-2 rounded-xl bg-amber-500 hover:bg-amber-400 text-slate-950 font-black shadow-md cursor-pointer disabled:opacity-50"
                >
                  {submittingMod ? "Đang xử lý..." : "Xác Nhận Thao Tác"}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* GLOBAL REUSABLE CONFIRM MODAL */}
      <ConfirmModal
        isOpen={confirmModal.isOpen}
        title={confirmModal.title}
        message={confirmModal.message}
        confirmText={confirmModal.confirmText}
        variant={confirmModal.variant}
        onConfirm={confirmModal.onConfirm}
        onCancel={() => setConfirmModal((prev) => ({ ...prev, isOpen: false }))}
      />
    </div>
  );
}
