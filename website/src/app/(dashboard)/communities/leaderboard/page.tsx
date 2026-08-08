"use client";

import { useState, useEffect } from "react";
import {
  Trophy,
  Users,
  Flame,
  Award,
  Sparkles,
  Zap,
  Crown,
  Medal,
} from "lucide-react";

export default function InterCommunityLeaderboardPage() {
  const [loading, setLoading] = useState(true);
  const [leaderboard, setLeaderboard] = useState<any[]>([]);
  const [topMVPs, setTopMVPs] = useState<any[]>([]);
  const [activeSeason, setActiveSeason] = useState<any>(null);

  useEffect(() => {
    fetchLeaderboard();
    fetchSeasonData();
  }, []);

  const fetchSeasonData = async () => {
    try {
      const res = await fetch("/api/admin/seasons");
      const data = await res.json();
      if (data.activeSeason) setActiveSeason(data.activeSeason);
    } catch (e) {}
  };

  const fetchLeaderboard = async () => {
    setLoading(true);
    try {
      const res = await fetch("/api/communities/leaderboard");
      const data = await res.json();
      setLeaderboard(data.leaderboard || []);
      setTopMVPs(data.topMVPs || []);
    } catch (e) {
      console.error("Lỗi tải Bảng xếp hạng:", e);
    } finally {
      setLoading(false);
    }
  };

  const top1 = leaderboard[0];
  const top2 = leaderboard[1];
  const top3 = leaderboard[2];

  const getTierBadge = (tier: string) => {
    switch (tier) {
      case "Diamond":
        return <span className="px-3 py-1 rounded-full text-xs font-extrabold bg-cyan-100 text-cyan-800 dark:bg-cyan-900/40 dark:text-cyan-300 border border-cyan-300 dark:border-cyan-700">💎 Kim Cương</span>;
      case "Platinum":
        return <span className="px-3 py-1 rounded-full text-xs font-extrabold bg-slate-200 text-slate-800 dark:bg-slate-800 dark:text-slate-200 border border-slate-300 dark:border-slate-600">⚪ Bạch Kim</span>;
      case "Gold":
        return <span className="px-3 py-1 rounded-full text-xs font-extrabold bg-amber-100 text-amber-900 dark:bg-amber-900/40 dark:text-amber-300 border border-amber-300 dark:border-amber-700">🪙 Hạng Vàng</span>;
      case "Silver":
        return <span className="px-3 py-1 rounded-full text-xs font-extrabold bg-gray-200 text-gray-800 dark:bg-gray-800 dark:text-gray-200 border border-gray-300 dark:border-gray-600">🥈 Hạng Bạc</span>;
      default:
        return <span className="px-3 py-1 rounded-full text-xs font-extrabold bg-orange-100 text-orange-900 dark:bg-orange-950/40 dark:text-orange-300 border border-orange-300 dark:border-orange-800">🥉 Hạng Đồng</span>;
    }
  };

  return (
    <div className="space-y-8 pb-16 text-slate-900 dark:text-slate-100">
      {/* Title & Banner Header */}
      <div className="relative overflow-hidden rounded-3xl bg-gradient-to-r from-slate-900 via-indigo-950 to-purple-950 border border-slate-800 p-8 shadow-xl text-white">
        <div className="flex flex-col md:flex-row items-start md:items-center justify-between gap-6 relative z-10">
          <div className="space-y-3">
            <div className="inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-amber-400/10 border border-amber-400/20 text-amber-300 text-xs font-bold uppercase tracking-wider">
              <Trophy className="w-4 h-4 text-amber-400" />
              {activeSeason?.name || "Giải Đấu Đua Top Cộng Đồng Audify 2026"}
            </div>
            <h1 className="text-3xl md:text-4xl font-black tracking-tight text-white">
              Bảng Vàng <span className="text-amber-400">Thi Đua Các Cộng Đồng</span>
            </h1>
            <p className="text-sm text-slate-300 max-w-2xl font-medium leading-relaxed">
              Bảng xếp hạng theo dõi thứ hạng và thành tích thi đua giữa các Cộng đồng Kênh trên nền tảng Audify.
            </p>
          </div>

          <div className="flex items-center gap-3 bg-white/10 border border-white/10 p-3.5 rounded-2xl backdrop-blur-md flex-shrink-0">
            <div className="w-10 h-10 rounded-xl bg-amber-400/20 border border-amber-400/30 flex items-center justify-center">
              <Zap className="w-5 h-5 text-amber-400" />
            </div>
            <div>
              <p className="text-[11px] text-slate-300 font-medium">Trạng thái Mùa Giải</p>
              <p className="text-xs font-extrabold text-emerald-400 flex items-center gap-1.5">
                <span className="w-2 h-2 rounded-full bg-emerald-400 animate-ping"></span>
                Đang Thi Đua Trực Tiếp
              </p>
            </div>
          </div>
        </div>
      </div>

      {/* TOP 3 PODIUM */}
      {leaderboard.length > 0 && (
        <div className="space-y-4">
          <div className="flex items-center justify-between">
            <h2 className="text-xl md:text-2xl font-black text-slate-900 dark:text-white flex items-center gap-2">
              <Crown className="w-6 h-6 text-amber-500" />
              Top 3 Cộng Đồng Xuất Sắc Nhất
            </h2>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-6 items-end pt-4">
            {/* TOP 2 (BẠC) */}
            {top2 ? (
              <div className="order-2 md:order-1 p-6 rounded-3xl bg-white dark:bg-slate-900 border-2 border-slate-200 dark:border-slate-800 shadow-md flex flex-col items-center text-center relative overflow-hidden backdrop-blur-xl transform hover:-translate-y-1 transition-all">
                <div className="absolute top-3 right-3 text-3xl font-black text-slate-300 dark:text-slate-700">#2</div>
                <div className="w-20 h-20 rounded-2xl bg-slate-100 dark:bg-slate-800 border-2 border-slate-300 dark:border-slate-700 flex items-center justify-center text-3xl mb-3 shadow-inner relative overflow-hidden">
                  {top2.logo_url ? <img src={top2.logo_url} className="w-full h-full object-cover rounded-2xl" /> : "🥈"}
                </div>
                <h3 className="font-extrabold text-slate-900 dark:text-white text-lg mb-1">{top2.name}</h3>
                <p className="text-xs text-slate-500 dark:text-slate-400 mb-3 font-medium">Chủ Kênh: {top2.creator?.full_name || top2.creator?.username}</p>
                <div className="mb-4">{getTierBadge(top2.tier)}</div>
                <p className="text-2xl font-black text-slate-800 dark:text-slate-200 flex items-center gap-1.5">
                  <Flame className="w-5 h-5 text-amber-500 fill-amber-500" />
                  {top2.total_points} XP
                </p>
              </div>
            ) : null}

            {/* TOP 1 (VÀNG - NHẤT) */}
            {top1 ? (
              <div className="order-1 md:order-2 p-7 rounded-3xl bg-gradient-to-b from-amber-500/10 via-amber-500/5 to-white dark:from-amber-950/40 dark:via-slate-900 dark:to-slate-900 border-2 border-amber-400 shadow-xl flex flex-col items-center text-center relative overflow-hidden backdrop-blur-2xl transform md:-translate-y-3 hover:-translate-y-4 transition-all">
                <div className="absolute top-3 right-3 text-4xl font-black text-amber-500/20">#1</div>
                <div className="w-22 h-22 rounded-2xl bg-amber-100 dark:bg-amber-900/50 border-2 border-amber-400 flex items-center justify-center text-4xl mb-3 shadow-md relative overflow-hidden">
                  {top1.logo_url ? <img src={top1.logo_url} className="w-full h-full object-cover rounded-2xl" /> : "🥇"}
                </div>
                <h3 className="font-black text-slate-900 dark:text-amber-300 text-xl mb-1">{top1.name}</h3>
                <p className="text-xs text-slate-600 dark:text-slate-300 mb-3 font-medium">Chủ Kênh: {top1.creator?.full_name || top1.creator?.username}</p>
                <div className="mb-4">{getTierBadge(top1.tier)}</div>
                <p className="text-3xl font-black text-amber-600 dark:text-amber-400 flex items-center gap-1.5">
                  <Flame className="w-6 h-6 text-amber-500 fill-amber-500" />
                  {top1.total_points} XP
                </p>
              </div>
            ) : null}

            {/* TOP 3 (ĐỒNG) */}
            {top3 ? (
              <div className="order-3 p-6 rounded-3xl bg-white dark:bg-slate-900 border-2 border-amber-200 dark:border-amber-950 shadow-md flex flex-col items-center text-center relative overflow-hidden backdrop-blur-xl transform hover:-translate-y-1 transition-all">
                <div className="absolute top-3 right-3 text-3xl font-black text-amber-800/20">#3</div>
                <div className="w-20 h-20 rounded-2xl bg-amber-50 dark:bg-amber-950/40 border-2 border-amber-300 dark:border-amber-800 flex items-center justify-center text-3xl mb-3 shadow-inner relative overflow-hidden">
                  {top3.logo_url ? <img src={top3.logo_url} className="w-full h-full object-cover rounded-2xl" /> : "🥉"}
                </div>
                <h3 className="font-extrabold text-slate-900 dark:text-white text-lg mb-1">{top3.name}</h3>
                <p className="text-xs text-slate-500 dark:text-slate-400 mb-3 font-medium">Chủ Kênh: {top3.creator?.full_name || top3.creator?.username}</p>
                <div className="mb-4">{getTierBadge(top3.tier)}</div>
                <p className="text-2xl font-black text-amber-700 dark:text-amber-400 flex items-center gap-1">
                  <Flame className="w-5 h-5 text-amber-500 fill-amber-500" />
                  {top3.total_points} XP
                </p>
              </div>
            ) : null}
          </div>
        </div>
      )}

      {/* FULL LEADERBOARD TABLE & MVP SIDEBAR */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-8 pt-2">
        {/* LEADERBOARD TABLE */}
        <div className="lg:col-span-2 space-y-4">
          <h2 className="text-xl font-extrabold text-slate-900 dark:text-white flex items-center gap-2">
            <Trophy className="w-5 h-5 text-amber-500" />
            Bảng Xếp Hạng Tất Cả Cộng Đồng
          </h2>

          <div className="rounded-2xl border border-slate-200 dark:border-slate-800 bg-white dark:bg-slate-900 overflow-hidden shadow-sm">
            <table className="w-full text-left border-collapse">
              <thead>
                <tr className="border-b border-slate-200 dark:border-slate-800 bg-slate-100 dark:bg-slate-800/80 text-slate-700 dark:text-slate-300 text-xs font-bold uppercase tracking-wider">
                  <th className="p-4 text-center">Hạng</th>
                  <th className="p-4">Cộng đồng</th>
                  <th className="p-4">Phân Hạng</th>
                  <th className="p-4 text-center">Thành viên</th>
                  <th className="p-4 text-right">Tổng Điểm</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 dark:divide-slate-800 text-sm">
                {leaderboard.map((item) => (
                  <tr key={item.id} className="hover:bg-slate-50 dark:hover:bg-slate-800/50 transition-colors">
                    <td className="p-4 text-center font-black text-base text-slate-700 dark:text-slate-300">
                      {item.rank === 1 ? "🥇" : item.rank === 2 ? "🥈" : item.rank === 3 ? "🥉" : `#${item.rank}`}
                    </td>
                    <td className="p-4">
                      <div className="flex items-center gap-3">
                        <div className="w-10 h-10 rounded-xl bg-purple-100 dark:bg-purple-950 border border-purple-200 dark:border-purple-800 flex items-center justify-center font-bold text-purple-700 dark:text-purple-300 overflow-hidden flex-shrink-0">
                          {item.logo_url ? <img src={item.logo_url} className="w-full h-full object-cover rounded-xl" /> : "🏰"}
                        </div>
                        <div>
                          <p className="font-extrabold text-slate-900 dark:text-white">
                            {item.name}
                          </p>
                          <p className="text-xs text-slate-500 dark:text-slate-400 font-medium">Chủ kênh: {item.creator?.full_name || item.creator?.username}</p>
                        </div>
                      </div>
                    </td>
                    <td className="p-4">{getTierBadge(item.tier)}</td>
                    <td className="p-4 text-center text-slate-700 dark:text-slate-300 font-bold">
                      <span className="inline-flex items-center gap-1">
                        <Users className="w-3.5 h-3.5 text-slate-400" />
                        {item.member_count}
                      </span>
                    </td>
                    <td className="p-4 text-right font-black text-amber-600 dark:text-amber-400">
                      {item.total_points} XP
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>

        {/* HALL OF FAME MVP SIDEBAR */}
        <div className="space-y-4">
          <h2 className="text-xl font-extrabold text-slate-900 dark:text-white flex items-center gap-2">
            <Sparkles className="w-5 h-5 text-amber-500" />
            Top Độc Giả Đóng Góp (MVP)
          </h2>

          <div className="p-6 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-sm space-y-4">
            <p className="text-xs text-slate-500 dark:text-slate-400 font-medium">Vinh danh các cá nhân tích cực đóng góp điểm thi đua nhất cho Đội của mình:</p>

            <div className="space-y-3">
              {topMVPs.map((mvp, idx) => (
                <div key={idx} className="p-3.5 rounded-xl bg-slate-50 dark:bg-slate-800/50 border border-slate-200 dark:border-slate-700/60 flex items-center justify-between hover:bg-slate-100 dark:hover:bg-slate-800 transition-colors">
                  <div className="flex items-center gap-3">
                    <div className="w-8 h-8 rounded-full bg-amber-100 dark:bg-amber-900/40 border border-amber-300 dark:border-amber-700 flex items-center justify-center font-black text-amber-800 dark:text-amber-400 text-xs">
                      #{idx + 1}
                    </div>
                    <div>
                      <p className="font-extrabold text-slate-900 dark:text-white text-sm">{mvp.user?.full_name || mvp.user?.username || "Độc giả xuất sắc"}</p>
                      <p className="text-xs text-purple-700 dark:text-purple-300 font-medium">Đội: {mvp.community?.name || "Kênh"}</p>
                    </div>
                  </div>
                  <div className="text-right">
                    <p className="font-black text-amber-600 dark:text-amber-400 text-sm">+{mvp.points_contributed} XP</p>
                    <p className="text-[11px] text-slate-500 dark:text-slate-400 font-bold">🔥 {mvp.streak_count} ngày</p>
                  </div>
                </div>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
