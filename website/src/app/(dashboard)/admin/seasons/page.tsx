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
  Clock,
  Check,
  AlertTriangle,
  Play,
  Sliders,
  ShieldAlert,
} from "lucide-react";
import ConfirmModal from "@/components/ui/ConfirmModal";
import { useToast } from "@/components/ui/Toast";

export default function AdminSeasonsPage() {
  const [loading, setLoading] = useState(true);
  const [activeSeason, setActiveSeason] = useState<any>(null);
  const [seasonsHistory, setSeasonsHistory] = useState<any[]>([]);

  // New Season Form State
  const [newSeasonName, setNewSeasonName] = useState("");
  const [newSeasonEndDate, setNewSeasonEndDate] = useState("");
  const [startingNewSeason, setStartingNewSeason] = useState(false);
  const [finalizingSeason, setFinalizingSeason] = useState(false);

  // Detail Modal State
  const [selectedSeasonId, setSelectedSeasonId] = useState<string | null>(null);
  const [seasonDetail, setSeasonDetail] = useState<any>(null);
  const [loadingDetail, setLoadingDetail] = useState(false);

  // Active Season Config Form
  const [endDate, setEndDate] = useState("");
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
        } else {
          setEndDate("");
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
    if (!activeSeason) return;
    setSavingConfig(true);
    try {
      const res = await fetch("/api/admin/seasons", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          action: "update_active_config",
          target_season_id: activeSeason.id,
          end_date: endDate ? new Date(endDate).toISOString() : null,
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

  const handleFinalizeActiveSeason = () => {
    if (!activeSeason) {
      showToast("error", "Không có Mùa giải nào đang hoạt động để chốt.");
      return;
    }

    const topComm = activeSeason.current_top_community;
    const winnerName = topComm ? `"${topComm.name}" (${topComm.season_points || 0} XP)` : "Đang thi đua";

    openConfirm(
      "👑 XÁC NHẬN CHỐT MÙA GIẢI & VINH DANH QUÁN QUÂN",
      `Bạn có chắc chắn muốn CHỐT MÙA GIẢI "${activeSeason.name}" không?\n\n🏆 Đội Quán Quân Vô Địch: ${winnerName}\n\nSau khi chốt, thành tích mùa này sẽ được lưu danh vĩnh viễn và bắt đầu chuẩn bị cho mùa mới!`,
      async () => {
        setFinalizingSeason(true);
        try {
          const res = await fetch("/api/admin/seasons", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ action: "finalize_active_season" }),
          });
          const data = await res.json();
          if (res.ok && data.success) {
            showToast("success", data.message);
            fetchSeasonsData();
          } else {
            showToast("error", data.error || "Không thể chốt mùa giải");
          }
        } catch (e: any) {
          showToast("error", e.message || "Lỗi máy chủ");
        } finally {
          setFinalizingSeason(false);
        }
      },
      "warning",
      "Xác Nhận Chốt Mùa"
    );
  };

  const handleStartNewSeason = (e: React.FormEvent) => {
    e.preventDefault();
    if (!newSeasonName.trim()) {
      showToast("error", "Vui lòng nhập tên Mùa Giải mới");
      return;
    }

    const nextNum = seasonsHistory.length + 1;

    openConfirm(
      `🚀 XÁC NHẬN KHỞI ĐỘNG MÙA MỚI`,
      `Bạn có chắc chắn muốn khởi động mùa giải mới "${newSeasonName.trim()}" không?\n\n- Hệ thống sẽ lưu thành tích mùa trước vào Bảng Vàng và mở mùa giải mới cho tất cả các Cộng đồng!`,
      async () => {
        setStartingNewSeason(true);
        try {
          const res = await fetch("/api/admin/seasons", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
              action: "create_new_season",
              season_name: newSeasonName.trim(),
              end_date: newSeasonEndDate ? new Date(newSeasonEndDate).toISOString() : null,
            }),
          });
          const data = await res.json();
          if (res.ok && data.success) {
            showToast("success", data.message);
            setNewSeasonName("");
            setNewSeasonEndDate("");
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
      "info",
      "Khởi Động Mùa Mới"
    );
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

  const getTierBadge = (tier: string) => {
    switch (tier) {
      case "Diamond":
        return <span className="px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-cyan-50 text-cyan-700 border border-cyan-200">💎 Kim Cương</span>;
      case "Platinum":
        return <span className="px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-slate-100 text-slate-700 border border-slate-300">⚪ Bạch Kim</span>;
      case "Gold":
        return <span className="px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-amber-50 text-amber-700 border border-amber-200">🪙 Hạng Vàng</span>;
      case "Silver":
        return <span className="px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-gray-100 text-gray-700 border border-gray-200">🥈 Hạng Bạc</span>;
      default:
        return <span className="px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-orange-50 text-orange-700 border border-orange-200">🥉 Hạng Đồng</span>;
    }
  };

  return (
    <div className="space-y-8 pb-16">
      {/* Title Header */}
      <div className="relative overflow-hidden rounded-3xl bg-gradient-to-r from-slate-900 via-indigo-950 to-purple-950 p-8 text-white shadow-xl">
        <div className="flex flex-col md:flex-row items-start md:items-center justify-between gap-6 relative z-10">
          <div className="space-y-2">
            <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-amber-400/10 border border-amber-400/20 text-amber-300 text-xs font-bold uppercase tracking-wider">
              <ShieldCheck className="w-4 h-4 text-amber-400" />
              Hệ Thống Quản Lý Mùa Giải Đua Top
            </div>
            <h1 className="text-3xl md:text-4xl font-black tracking-tight text-white">
              Quản Lý <span className="text-amber-400">Mùa Giải Thi Đua</span>
            </h1>
            <p className="text-sm text-slate-300 max-w-2xl font-medium">
              Chốt kết quả Mùa Giải, vinh danh Đội Quán Quân, tùy chỉnh thời gian đếm ngược và quản trị trọng tài cho tất cả các Cộng đồng trên Audify.
            </p>
          </div>

          {activeSeason ? (
            <div className="bg-white/10 border border-white/15 p-5 rounded-2xl backdrop-blur-md text-center min-w-[220px]">
              <p className="text-xs text-slate-300 font-medium uppercase tracking-wider">Mùa Giải Đang Diễn Ra</p>
              <p className="text-xl font-black text-amber-400 flex items-center justify-center gap-2 mt-1">
                <Trophy className="w-5 h-5 text-amber-400" />
                {activeSeason.name}
              </p>
              <div className="inline-flex items-center gap-1.5 mt-2 px-3 py-1 rounded-full bg-emerald-500/20 text-emerald-300 border border-emerald-500/30 text-xs font-bold">
                <span className="w-2 h-2 rounded-full bg-emerald-400 animate-pulse"></span>
                Đang Thi Đua Trực Tiếp
              </div>
            </div>
          ) : (
            <div className="bg-white/10 border border-white/15 p-5 rounded-2xl backdrop-blur-md text-center min-w-[220px]">
              <p className="text-xs text-slate-300 font-medium uppercase tracking-wider">Trạng Thái</p>
              <p className="text-base font-bold text-slate-300 mt-1">Chưa Có Mùa Mở</p>
              <span className="inline-block mt-2 px-3 py-1 rounded-full bg-slate-700/60 text-slate-300 text-xs font-semibold">
                Sẵn Sàng Khởi Động
              </span>
            </div>
          )}
        </div>
      </div>

      {/* 2 KHỐI CHỨC NĂNG RÕ RÀNG */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* KHỐI 1: QUẢN LÝ & CHỐT MÙA HIỆN TẠI (TÙY CHỈNH THỜI GIAN ĐẾM NGƯỢC) */}
        <div className="p-6 rounded-3xl bg-white border border-slate-200 shadow-sm flex flex-col justify-between space-y-6">
          <div className="space-y-5">
            <div className="flex items-center justify-between border-b border-slate-100 pb-4">
              <div className="flex items-center gap-3">
                <div className="w-11 h-11 rounded-2xl bg-amber-50 border border-amber-200 flex items-center justify-center font-bold text-amber-600">
                  <Crown className="w-6 h-6" />
                </div>
                <div>
                  <h3 className="text-lg font-extrabold text-slate-900">Mùa Giải Đang Diễn Ra</h3>
                  <p className="text-xs text-slate-500">Tùy chỉnh thời gian kết thúc đếm ngược & Chốt Mùa Giải</p>
                </div>
              </div>

              {activeSeason && (
                <span className="px-3 py-1 rounded-full bg-amber-100 text-amber-800 text-xs font-extrabold border border-amber-200">
                  Mùa {activeSeason.season_number || activeSeason.calculated_season_number || 1}
                </span>
              )}
            </div>

            {activeSeason ? (
              <div className="space-y-4">
                {/* Thông tin đội đang dẫn đầu */}
                <div className="p-4 rounded-2xl bg-gradient-to-r from-amber-50 to-yellow-50/50 border border-amber-200/80 flex items-center justify-between">
                  <div className="flex items-center gap-3">
                    <div className="w-10 h-10 rounded-xl bg-amber-400 text-slate-950 font-black text-base flex items-center justify-center shadow-sm">
                      🥇
                    </div>
                    <div>
                      <p className="text-[11px] font-bold uppercase tracking-wider text-amber-800">Đội Tạm Dẫn Đầu (TOP 1)</p>
                      <h4 className="text-sm font-extrabold text-slate-900">
                        {activeSeason.current_top_community?.name || "Chưa có cộng đồng ghi điểm"}
                      </h4>
                      <div className="mt-0.5">
                        {getTierBadge(activeSeason.current_top_community?.tier || "Bronze")}
                      </div>
                    </div>
                  </div>
                  <span className="text-sm font-black text-amber-700 bg-white px-3 py-1.5 rounded-xl border border-amber-200 shadow-xs">
                    {(activeSeason.current_top_community?.season_points || 0).toLocaleString()} XP
                  </span>
                </div>

                <form onSubmit={handleSaveActiveConfig} className="space-y-4">
                  <div>
                    <label className="block text-xs font-bold text-slate-700 mb-1.5 flex items-center gap-1.5">
                      <Clock className="w-3.5 h-3.5 text-indigo-600" />
                      Tùy Chỉnh Thời Gian Kết Thúc Mùa Giải (Đếm ngược)
                    </label>
                    <input
                      type="datetime-local"
                      value={endDate}
                      onChange={(e) => setEndDate(e.target.value)}
                      className="w-full px-4 py-2.5 rounded-xl bg-slate-50 border border-slate-200 text-slate-900 text-xs font-medium focus:bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all"
                    />
                    <p className="text-[11px] text-slate-400 mt-1">
                      {endDate ? `⏳ Thời hạn: ${new Date(endDate).toLocaleString("vi-VN")}` : "Chưa cấu hình ngày kết thúc."}
                    </p>
                  </div>

                  <div className="flex flex-col sm:flex-row gap-3 pt-2">
                    <button
                      type="submit"
                      disabled={savingConfig}
                      className="flex-1 py-3 px-4 rounded-xl bg-slate-800 hover:bg-slate-700 text-white font-bold text-xs flex items-center justify-center gap-2 transition-all cursor-pointer disabled:opacity-50"
                    >
                      {savingConfig ? "Đang lưu..." : "💾 Cập Nhật Thời Gian"}
                    </button>

                    <button
                      type="button"
                      onClick={handleFinalizeActiveSeason}
                      disabled={finalizingSeason}
                      className="flex-1 py-3 px-4 rounded-xl bg-gradient-to-r from-amber-500 to-amber-600 hover:from-amber-400 hover:to-amber-500 text-slate-950 font-black text-xs flex items-center justify-center gap-2 shadow-md shadow-amber-500/20 transition-all cursor-pointer disabled:opacity-50"
                    >
                      <Crown className="w-4 h-4 text-slate-950" />
                      {finalizingSeason ? "Đang chốt..." : "👑 Chốt Mùa & Trao Cúp"}
                    </button>
                  </div>
                </form>
              </div>
            ) : (
              <div className="p-8 text-center bg-slate-50 rounded-2xl border border-dashed border-slate-200 space-y-2">
                <Trophy className="w-8 h-8 text-slate-400 mx-auto" />
                <p className="text-sm font-bold text-slate-700">Chưa có Mùa Giải nào đang hoạt động</p>
                <p className="text-xs text-slate-400">Vui lòng sử dụng form bên phải để khởi động mùa giải mới.</p>
              </div>
            )}
          </div>
        </div>

        {/* KHỐI 2: KHỞI ĐỘNG MÙA GIẢI MỚI */}
        <div className="p-6 rounded-3xl bg-white border border-slate-200 shadow-sm flex flex-col justify-between space-y-6">
          <div className="space-y-5">
            <div className="flex items-center justify-between border-b border-slate-100 pb-4">
              <div className="flex items-center gap-3">
                <div className="w-11 h-11 rounded-2xl bg-indigo-50 border border-indigo-200 flex items-center justify-center font-bold text-indigo-600">
                  <Play className="w-6 h-6" />
                </div>
                <div>
                  <h3 className="text-lg font-extrabold text-slate-900">Khởi Động Mùa Giải Mới</h3>
                  <p className="text-xs text-slate-500">Thiết lập và mở mùa giải thi đua tiếp theo</p>
                </div>
              </div>
            </div>

            <form onSubmit={handleStartNewSeason} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-slate-700 mb-1.5">Tên Mùa Giải Mới *</label>
                <input
                  type="text"
                  value={newSeasonName}
                  onChange={(e) => setNewSeasonName(e.target.value)}
                  placeholder="VD: Mùa 5 - Bứt Phá 2026"
                  required
                  className="w-full px-4 py-2.5 rounded-xl bg-slate-50 border border-slate-200 text-slate-900 text-xs font-medium focus:bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all"
                />
              </div>

              <div>
                <label className="block text-xs font-bold text-slate-700 mb-1.5 flex items-center gap-1.5">
                  <Clock className="w-3.5 h-3.5 text-indigo-600" />
                  Thời Gian Kết Thúc Mùa Giải (Đếm ngược)
                </label>
                <input
                  type="datetime-local"
                  value={newSeasonEndDate}
                  onChange={(e) => setNewSeasonEndDate(e.target.value)}
                  className="w-full px-4 py-2.5 rounded-xl bg-slate-50 border border-slate-200 text-slate-900 text-xs font-medium focus:bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all"
                />
                <p className="text-[11px] text-slate-400 mt-1">
                  {newSeasonEndDate ? `⏳ Dự kiến kết thúc: ${new Date(newSeasonEndDate).toLocaleString("vi-VN")}` : "Tùy chọn. Có thể thiết lập hoặc chỉnh sửa bất kỳ lúc nào."}
                </p>
              </div>

              <div className="pt-2">
                <button
                  type="submit"
                  disabled={startingNewSeason}
                  className="w-full py-3.5 rounded-xl text-white font-extrabold text-sm flex items-center justify-center gap-2 shadow-lg shadow-indigo-500/25 hover:brightness-105 active:scale-[0.99] transition-all cursor-pointer disabled:opacity-50"
                  style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}
                >
                  <RocketIcon className="w-4 h-4" />
                  {startingNewSeason ? "Đang khởi tạo mùa mới..." : "🚀 KHỞI ĐỘNG MÙA MỚI"}
                </button>
              </div>
            </form>
          </div>
        </div>
      </div>

      {/* BẢNG LỊCH SỬ CÁC MÙA GIẢI */}
      <div className="space-y-4">
        <div className="flex items-center justify-between">
          <h3 className="text-xl font-extrabold text-slate-900 flex items-center gap-2">
            <Sparkles className="w-5 h-5 text-amber-500" />
            Lịch Sử Các Mùa Giải Thi Đua
          </h3>
          <span className="text-xs font-medium text-slate-500">
            Tổng cộng: <strong>{seasonsHistory.length} mùa</strong>
          </span>
        </div>

        <div className="rounded-2xl border border-slate-200 bg-white overflow-hidden shadow-sm">
          <div className="overflow-x-auto"><table className="w-full text-left border-collapse min-w-[700px]">
            <thead>
              <tr className="border-b border-slate-200 bg-slate-50 text-slate-600 text-xs font-bold uppercase tracking-wider">
                <th className="p-4 text-center">STT</th>
                <th className="p-4">Tên Mùa Giải</th>
                <th className="p-4">Trạng Thái</th>
                <th className="p-4">Thời Gian Bắt Đầu</th>
                <th className="p-4">Đội Vô Địch 👑</th>
                <th className="p-4 text-right">Thao Tác</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 text-sm font-medium">
              {seasonsHistory.map((s, idx) => {
                const sttNumber = idx + 1;
                const isActive = s.status === "active";

                return (
                  <tr key={s.id} className="hover:bg-slate-50/80 transition-colors">
                    <td className="p-4 text-center">
                      <span className={`inline-flex items-center justify-center w-8 h-8 rounded-full text-xs font-black ${
                        isActive ? "bg-amber-100 text-amber-900 border border-amber-300" : "bg-slate-100 text-slate-700"
                      }`}>
                        #{sttNumber}
                      </span>
                    </td>
                    <td className="p-4 font-extrabold text-slate-900">
                      {s.name}
                    </td>
                    <td className="p-4">
                      {isActive ? (
                        <span className="px-3 py-1 rounded-full bg-emerald-50 text-emerald-700 border border-emerald-200 text-xs font-bold inline-flex items-center gap-1.5">
                          <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 animate-pulse"></span>
                          Đang Trực Tiếp
                        </span>
                      ) : (
                        <span className="px-3 py-1 rounded-full bg-slate-100 text-slate-600 border border-slate-200 text-xs font-semibold">
                          ✓ Đã Kết Thúc
                        </span>
                      )}
                    </td>
                    <td className="p-4 text-xs text-slate-600 font-medium">
                      <div>{new Date(s.start_date).toLocaleDateString("vi-VN")}</div>
                      {s.end_date && (
                        <div className="text-slate-400 text-[11px]">Đến: {new Date(s.end_date).toLocaleDateString("vi-VN")}</div>
                      )}
                    </td>
                    <td className="p-4 font-bold text-amber-600">
                      {s.winner ? (
                        <span className="inline-flex items-center gap-2 bg-amber-50 text-amber-900 px-3 py-1 rounded-xl border border-amber-200 text-xs">
                          👑 {s.winner.name}
                        </span>
                      ) : isActive ? (
                        <span className="text-xs text-amber-600 italic font-normal">🔥 Đang thi đua gay cấn</span>
                      ) : (
                        <span className="text-xs text-slate-400 italic font-normal">Chưa vinh danh</span>
                      )}
                    </td>
                    <td className="p-4 text-right">
                      <button
                        onClick={() => handleOpenDetailModal(s.id)}
                        className="px-4 py-2 rounded-xl bg-indigo-50 hover:bg-indigo-100 text-indigo-700 border border-indigo-200 font-bold text-xs inline-flex items-center gap-1.5 transition-all cursor-pointer"
                      >
                        <Eye className="w-3.5 h-3.5" />
                        Xem Bảng Xếp Hạng
                      </button>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table></div>
        </div>
      </div>

      {/* MODAL CHI TIẾT TỪNG MÙA GIẢI & BẢNG THAO TÁC TRỌNG TÀI ADMIN */}
      {selectedSeasonId && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-slate-900/60 backdrop-blur-sm overflow-y-auto">
          <div className="w-full max-w-5xl p-6 md:p-8 rounded-3xl bg-white border border-slate-200 shadow-2xl space-y-6 text-slate-900 animate-scale-up my-8 max-h-[90vh] flex flex-col">
            <div className="flex items-center justify-between border-b border-slate-100 pb-4 flex-shrink-0">
              <div className="flex items-center gap-3">
                <div className="w-12 h-12 rounded-2xl bg-amber-100 border border-amber-200 flex items-center justify-center text-amber-600">
                  <Trophy className="w-6 h-6" />
                </div>
                <div>
                  <h3 className="text-xl md:text-2xl font-black text-slate-900">
                    Chi Tiết & Bảng Vàng {seasonDetail?.season?.name || "Mùa Giải"}
                  </h3>
                  <p className="text-xs text-slate-500 font-medium">
                    Bảng xếp hạng tổng kết mùa, điểm thi đua và công cụ trọng tài Quản trị viên
                  </p>
                </div>
              </div>

              <button
                onClick={() => {
                  setSelectedSeasonId(null);
                  setSeasonDetail(null);
                }}
                className="w-9 h-9 rounded-full bg-slate-100 hover:bg-slate-200 text-slate-600 font-bold flex items-center justify-center transition-colors cursor-pointer"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            {loadingDetail ? (
              <div className="p-16 text-center text-slate-400 space-y-3">
                <div className="w-8 h-8 border-4 border-indigo-600 border-t-transparent rounded-full animate-spin mx-auto"></div>
                <p className="text-xs font-bold text-slate-600">Đang nạp bảng xếp hạng Mùa giải...</p>
              </div>
            ) : seasonDetail ? (
              <div className="flex-1 overflow-y-auto space-y-6 pr-1">
                {/* BANNER ĐỘI VÔ ĐỊCH / ĐỘI TẠM DẪN ĐẦU */}
                {seasonDetail.season?.winner ? (
                  <div className="p-5 rounded-2xl bg-gradient-to-r from-amber-500/15 via-yellow-500/10 to-amber-500/15 border border-amber-300 relative overflow-hidden flex flex-col sm:flex-row items-center justify-between gap-4">
                    <div className="flex items-center gap-4">
                      <div className="w-14 h-14 rounded-2xl bg-amber-400 text-slate-950 font-black text-2xl flex items-center justify-center shadow-md border-2 border-yellow-200 flex-shrink-0">
                        👑
                      </div>
                      <div>
                        <span className="px-2.5 py-0.5 rounded-full bg-amber-200 text-amber-900 border border-amber-300 text-[10px] font-black uppercase tracking-wider">
                          {seasonDetail.season.status === "active" ? "Đội Tạm Dẫn Đầu (TOP 1)" : "Đội Quán Quân Vô Địch"}
                        </span>
                        <h4 className="text-lg font-extrabold text-slate-900 mt-0.5">
                          {seasonDetail.season.winner.name}
                        </h4>
                        <div className="flex items-center gap-2 mt-1">
                          {getTierBadge(seasonDetail.season.winner.tier || "Bronze")}
                          <p className="text-xs text-slate-600 font-medium">
                            Tổng điểm: <strong className="text-amber-700">{(seasonDetail.season.winner.season_points || seasonDetail.season.winner.display_points || 0).toLocaleString()} XP</strong>
                          </p>
                        </div>
                      </div>
                    </div>
                    <span className="px-4 py-2 rounded-xl bg-amber-400 text-slate-950 font-black text-xs shadow-sm">
                      🏆 {seasonDetail.season.status === "active" ? "TOP 1 Hiện Tại" : "Quán Quân Mùa"}
                    </span>
                  </div>
                ) : (
                  <div className="p-4 rounded-xl bg-amber-50 border border-amber-200 text-center text-xs text-amber-900 font-medium">
                    🔥 Mùa giải hiện tại đang diễn ra trực tiếp! Đội dẫn đầu bảng sẽ được vinh danh Quán Quân khi chốt mùa.
                  </div>
                )}

                {/* THỐNG KÊ TỔNG QUAN 3 CARD */}
                <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
                  <div className="p-4 rounded-2xl bg-slate-50 border border-slate-200 text-center space-y-1">
                    <p className="text-xs text-slate-500 font-medium">Cộng Đồng Tham Gia</p>
                    <p className="text-2xl font-black text-indigo-600 flex items-center justify-center gap-1.5">
                      <Users className="w-5 h-5" />
                      {seasonDetail.stats?.total_communities || 0} Kênh
                    </p>
                  </div>

                  <div className="p-4 rounded-2xl bg-slate-50 border border-slate-200 text-center space-y-1">
                    <p className="text-xs text-slate-500 font-medium">Tổng Điểm XP Đã Tạo Ra</p>
                    <p className="text-2xl font-black text-amber-600 flex items-center justify-center gap-1.5">
                      <Flame className="w-5 h-5" />
                      {(seasonDetail.stats?.total_points_season || 0).toLocaleString()} XP
                    </p>
                  </div>

                  <div className="p-4 rounded-2xl bg-slate-50 border border-slate-200 text-center space-y-1">
                    <p className="text-xs text-slate-500 font-medium">Tổng Nhiệm Vụ Hoàn Thành</p>
                    <p className="text-2xl font-black text-purple-600 flex items-center justify-center gap-1.5">
                      <Layers className="w-5 h-5" />
                      {seasonDetail.stats?.total_missions || 0} Chặng
                    </p>
                  </div>
                </div>

                {/* HỘI VIÊN XUẤT SẮC NHẤT (MVP) */}
                {seasonDetail.topMember && (
                  <div className="p-4 rounded-2xl bg-gradient-to-r from-purple-50 to-indigo-50 border border-purple-200 flex items-center justify-between gap-4">
                    <div className="flex items-center gap-3">
                      <div className="w-10 h-10 rounded-full bg-purple-200 text-purple-800 border border-purple-300 flex items-center justify-center font-bold text-sm">
                        🌟
                      </div>
                      <div>
                        <span className="text-[10px] font-black text-purple-700 uppercase tracking-wider">Hội Viên Gánh Đội Xuất Sắc Nhất (MVP)</span>
                        <h5 className="font-extrabold text-sm text-slate-900">
                          {seasonDetail.topMember.profile?.full_name || seasonDetail.topMember.profile?.username || "Độc giả Audify"}
                        </h5>
                      </div>
                    </div>

                    <div className="text-right">
                      <span className="text-xs font-black text-purple-700 block">
                        +{(seasonDetail.topMember.points_contributed || 0).toLocaleString()} XP Đóng Góp
                      </span>
                      <span className="text-[11px] text-slate-500 font-medium">
                        🔥 Chuỗi: {seasonDetail.topMember.streak_count || 1} ngày
                      </span>
                    </div>
                  </div>
                )}

                {/* BẢNG XẾP HẠNG TẤT CẢ CỘNG ĐỒNG & CÔNG CỤ TRỌNG TÀI ADMIN */}
                <div className="space-y-3">
                  <div className="flex items-center justify-between">
                    <h4 className="text-base font-extrabold text-slate-900 flex items-center gap-2">
                      <Award className="w-4 h-4 text-amber-500" />
                      Bảng Xếp Hạng Đua Top Mùa Giải
                    </h4>
                    <span className="text-xs text-slate-500 font-bold">
                      {seasonDetail.rankings?.length || 0} Cộng đồng tham dự
                    </span>
                  </div>

                  <div className="rounded-2xl border border-slate-200 bg-white overflow-hidden shadow-xs">
                    <div className="overflow-x-auto"><table className="w-full text-left border-collapse min-w-[650px]">
                      <thead>
                        <tr className="border-b border-slate-200 bg-slate-50 text-slate-600 text-xs font-bold uppercase tracking-wider">
                          <th className="p-3.5 text-center">Hạng</th>
                          <th className="p-3.5">Cộng Đồng / Chủ Kênh</th>
                          <th className="p-3.5">Hạng Giải Đấu</th>
                          <th className="p-3.5 text-center">Hội Viên</th>
                          <th className="p-3.5 text-center">Trạng Thái</th>
                          <th className="p-3.5 text-right">Tổng XP Mùa</th>
                          <th className="p-3.5 text-right">Thao Tác</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-slate-100 text-xs font-medium">
                        {seasonDetail.rankings && seasonDetail.rankings.length > 0 ? (
                          seasonDetail.rankings.map((comm: any, idx: number) => (
                            <tr key={comm.id} className="hover:bg-slate-50 transition-colors">
                              <td className="p-3.5 text-center font-black">
                                {idx === 0 ? (
                                  <span className="w-6 h-6 rounded-full bg-amber-400 text-slate-950 font-black inline-flex items-center justify-center text-xs shadow-xs">1</span>
                                ) : idx === 1 ? (
                                  <span className="w-6 h-6 rounded-full bg-slate-300 text-slate-950 font-black inline-flex items-center justify-center text-xs shadow-xs">2</span>
                                ) : idx === 2 ? (
                                  <span className="w-6 h-6 rounded-full bg-amber-700 text-white font-black inline-flex items-center justify-center text-xs shadow-xs">3</span>
                                ) : (
                                  <span className="text-slate-400 font-bold">#{idx + 1}</span>
                                )}
                              </td>
                              <td className="p-3.5">
                                <div className="flex items-center gap-3">
                                  <div className="w-8 h-8 rounded-xl bg-purple-100 border border-purple-200 flex items-center justify-center font-bold text-purple-700 text-xs flex-shrink-0 overflow-hidden">
                                    {comm.logo_url ? <img src={comm.logo_url} alt="Logo" className="w-full h-full object-cover" /> : "🏰"}
                                  </div>
                                  <div>
                                    <p className="font-extrabold text-slate-900">{comm.name}</p>
                                    <p className="text-[10px] text-slate-400">Chủ kênh: {comm.creator?.full_name || comm.creator?.username || "Ẩn danh"}</p>
                                  </div>
                                </div>
                              </td>
                              <td className="p-3.5">
                                {getTierBadge(comm.tier)}
                              </td>
                              <td className="p-3.5 text-center font-bold text-slate-700">
                                {comm.member_count || 0}
                              </td>
                              <td className="p-3.5 text-center font-bold">
                                {comm.is_frozen ? (
                                  <span className="px-2 py-0.5 rounded-full bg-red-100 text-red-700 border border-red-200 text-[10px] font-black">
                                    🛑 Đình Chỉ
                                  </span>
                                ) : (
                                  <span className="px-2 py-0.5 rounded-full bg-emerald-100 text-emerald-700 border border-emerald-200 text-[10px] font-black">
                                    🔥 Đang Thi Đua
                                  </span>
                                )}
                              </td>
                              <td className="p-3.5 text-right font-black text-amber-700 text-sm">
                                {(comm.display_points || 0).toLocaleString()} XP
                              </td>
                              <td className="p-3.5 text-right">
                                <button
                                  onClick={() => {
                                    setModCommunity(comm);
                                    setShowModModal(true);
                                  }}
                                  className="px-3 py-1.5 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-800 font-bold text-[11px] inline-flex items-center gap-1 transition-all cursor-pointer"
                                >
                                  <Sliders className="w-3 h-3 text-slate-600" />
                                  Trọng Tài
                                </button>
                              </td>
                            </tr>
                          ))
                        ) : (
                          <tr>
                            <td colSpan={7} className="p-8 text-center text-slate-400 text-xs">
                              Chưa có cộng đồng nào tham gia mùa giải này.
                            </td>
                          </tr>
                        )}
                      </tbody>
                    </table></div>
                  </div>
                </div>
              </div>
            ) : null}

            <div className="border-t border-slate-100 pt-4 flex justify-end flex-shrink-0">
              <button
                onClick={() => {
                  setSelectedSeasonId(null);
                  setSeasonDetail(null);
                }}
                className="px-6 py-2.5 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-700 font-bold text-xs transition-all cursor-pointer"
              >
                Đóng Bảng Chi Tiết
              </button>
            </div>
          </div>
        </div>
      )}

      {/* MODAL TRỌNG TÀI QUẢN TRỊ CỘNG ĐỒNG */}
      {showModModal && modCommunity && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-slate-900/60 backdrop-blur-sm">
          <div className="w-full max-w-md p-6 rounded-3xl bg-white border border-slate-200 shadow-2xl space-y-5 text-slate-900 animate-scale-up">
            <div className="flex items-center justify-between border-b border-slate-100 pb-3">
              <div className="flex items-center gap-2.5">
                <ShieldAlert className="w-5 h-5 text-red-600" />
                <h4 className="font-extrabold text-base text-slate-900">Trọng Tài: {modCommunity.name}</h4>
              </div>
              <button onClick={() => setShowModModal(false)} className="w-8 h-8 rounded-full bg-slate-100 hover:bg-slate-200 flex items-center justify-center text-slate-500">
                <X className="w-4 h-4" />
              </button>
            </div>

            <form onSubmit={handleModerateCommunity} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-slate-700 mb-1.5">Hành động trọng tài</label>
                <select
                  value={modAction}
                  onChange={(e: any) => setModAction(e.target.value)}
                  className="w-full px-4 py-2.5 rounded-xl bg-slate-50 border border-slate-200 text-slate-900 text-xs font-medium focus:bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500"
                >
                  <option value="freeze">🛑 Đình chỉ thi đấu (Đóng băng cộng đồng)</option>
                  <option value="unfreeze">✅ Gỡ đình chỉ (Mở lại thi đấu)</option>
                  <option value="adjust">⚖️ Thưởng điểm / Trừ điểm vi phạm</option>
                </select>
              </div>

              {modAction === "adjust" && (
                <div>
                  <label className="block text-xs font-bold text-slate-700 mb-1.5">Số điểm cộng / trừ (XP)</label>
                  <input
                    type="number"
                    value={pointsDelta}
                    onChange={(e) => setPointsDelta(e.target.value === "" ? "" : Number(e.target.value))}
                    placeholder="VD: +500 (Thưởng) hoặc -200 (Phạt)"
                    required
                    className="w-full px-4 py-2.5 rounded-xl bg-slate-50 border border-slate-200 text-slate-900 text-xs font-medium focus:bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500"
                  />
                </div>
              )}

              <div>
                <label className="block text-xs font-bold text-slate-700 mb-1.5">Lý do trọng tài *</label>
                <textarea
                  value={modReason}
                  onChange={(e) => setModReason(e.target.value)}
                  placeholder="Nhập lý do thực hiện quyết định trọng tài này..."
                  required
                  rows={3}
                  className="w-full px-4 py-2 rounded-xl bg-slate-50 border border-slate-200 text-slate-900 text-xs font-medium focus:bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500"
                ></textarea>
              </div>

              <div className="flex justify-end gap-3 pt-2">
                <button
                  type="button"
                  onClick={() => setShowModModal(false)}
                  className="px-4 py-2 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-700 text-xs font-bold"
                >
                  Hủy Bỏ
                </button>
                <button
                  type="submit"
                  disabled={submittingMod}
                  className="px-5 py-2 rounded-xl bg-red-600 hover:bg-red-500 text-white text-xs font-black shadow-md shadow-red-600/20 disabled:opacity-50"
                >
                  {submittingMod ? "Đang xử lý..." : "Xác Nhận Trọng Tài"}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Confirmation Modal */}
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

function RocketIcon(props: any) {
  return (
    <svg
      {...props}
      xmlns="http://www.w3.org/2000/svg"
      width="24"
      height="24"
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="2"
      strokeLinecap="round"
      strokeLinejoin="round"
    >
      <path d="M4.5 16.5c-1.5 1.26-2 5-2 5s3.74-.5 5-2c.71-.84.7-2.13-.09-2.91a2.18 2.18 0 0 0-2.91-.09z" />
      <path d="m12 15-3-3a22 22 0 0 1 2-3.95A12.88 12.88 0 0 1 22 2c0 2.72-.78 7.5-6 11a22.35 22.35 0 0 1-4 2z" />
      <path d="M9 12H4s.55-3.03 2-4c1.62-1.08 5 0 5 0" />
      <path d="M12 15v5s3.03-.55 4-2c1.08-1.62 0-5 0-5" />
    </svg>
  );
}
