"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { BookOpen, Eye, EyeOff, Trash2, Search } from "lucide-react";
import { formatDateTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";
import Link from "next/link";
import { useAnime } from "@/hooks/useAnime";

/**
 * Trang bài học của tôi — Creator xem/quản lý bài đã đăng
 */
export default function MyLessonsPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [lessons, setLessons] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState("");

  const { containerRef } = useAnime<HTMLDivElement>({ type: "stagger-fade-up", staggerDelay: 50 });

  const fetchLessons = useCallback(async () => {
    setLoading(true);
    const { data: { user } } = await supabase.auth.getUser();
    let query = supabase
      .from("lessons")
      .select("*, topics!lessons_topic_id_fkey(name)")
      .eq("creator_id", user!.id)
      .order("created_at", { ascending: false });
    if (search) query = query.ilike("title", `%${search}%`);
    const { data } = await query;
    setLessons(data || []);
    setLoading(false);
  }, [search]);

  useEffect(() => { fetchLessons(); }, [fetchLessons]);

  async function toggleHidden(id: string, isHidden: boolean) {
    const { error } = await supabase.from("lessons").update({ is_hidden: !isHidden }).eq("id", id);
    if (error) showToast("error", error.message);
    else { showToast("success", isHidden ? "Đã hiện bài" : "Đã ẩn bài"); fetchLessons(); }
  }

  async function deleteLesson(id: string) {
    if (!confirm("Xóa bài học này? Thao tác không thể hoàn tác.")) return;
    const { error } = await supabase.from("lessons").delete().eq("id", id);
    if (error) showToast("error", error.message);
    else { showToast("success", "Đã xóa bài học"); fetchLessons(); }
  }

  return (
    <div>
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 mb-6">
        <div>
          <h1 className="text-3xl font-bold text-gray-900 drop-shadow-sm">Bài học của tôi</h1>
          <p className="text-sm text-gray-500 mt-2">{lessons.length} bài học</p>
        </div>
        <Link href="/creator/upload"
          className="inline-flex items-center gap-2 px-5 py-2.5 rounded-xl text-white text-sm font-semibold hover:scale-105 active:scale-95 transition-all"
          style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)", boxShadow: "0 4px 14px rgba(99, 102, 241, 0.4)" }}>
          + Đăng bài mới
        </Link>
      </div>

      <div className="relative max-w-sm mb-6 animate-fade-in">
        <Search className="absolute left-4 top-1/2 -translate-y-1/2 w-5 h-5 text-gray-400" />
        <input type="text" placeholder="Tìm bài học..." value={search} onChange={(e) => setSearch(e.target.value)}
          className="w-full pl-12 pr-4 py-3 text-sm rounded-xl border border-white/40 glass focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all placeholder:text-gray-400" />
      </div>

      <div ref={containerRef} className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-6">
        {loading ? Array.from({ length: 6 }).map((_, i) => (
          <div key={i} className="p-6 rounded-2xl glass border border-white/40">
            <div className="skeleton h-6 w-3/4 mb-3" />
            <div className="skeleton h-4 w-1/2 mb-2" />
            <div className="skeleton h-4 w-1/3" />
          </div>
        )) : lessons.length === 0 ? (
          <div className="col-span-full text-center py-16 glass rounded-2xl border border-white/40">
            <BookOpen className="w-16 h-16 text-indigo-200 mx-auto mb-4" />
            <p className="text-gray-600 font-medium mb-3">Chưa có bài học nào</p>
            <Link href="/creator/upload" className="inline-block px-4 py-2 bg-indigo-50 text-sm text-indigo-600 rounded-lg font-semibold hover:bg-indigo-100 transition-colors">Đăng bài đầu tiên →</Link>
          </div>
        ) : lessons.map((l) => (
          <div key={l.id} className="group p-6 rounded-2xl glass border border-white/40 hover:shadow-xl transition-all hover:-translate-y-1 relative overflow-hidden">
            <div className="absolute top-0 right-0 p-4 opacity-0 group-hover:opacity-100 transition-opacity flex gap-2">
              <button onClick={() => toggleHidden(l.id, l.is_hidden)}
                className="p-2 bg-white/80 backdrop-blur-md rounded-full shadow-sm hover:bg-white transition-colors text-gray-600 hover:text-indigo-600" title={l.is_hidden ? "Hiện bài" : "Ẩn bài"}>
                {l.is_hidden ? <Eye className="w-4 h-4" /> : <EyeOff className="w-4 h-4" />}
              </button>
              <button onClick={() => deleteLesson(l.id)}
                className="p-2 bg-white/80 backdrop-blur-md rounded-full shadow-sm hover:bg-white transition-colors text-gray-600 hover:text-red-600" title="Xóa bài">
                <Trash2 className="w-4 h-4" />
              </button>
            </div>

            <div className="mb-4 pr-16">
              <div className="flex items-center gap-2 flex-wrap mb-2">
                <h3 className="text-lg font-bold text-gray-900 leading-tight">{l.title}</h3>
              </div>
              <span className={`inline-block text-[11px] font-bold px-2 py-1 rounded-full uppercase tracking-wider ${
                l.is_hidden ? "bg-gray-200/80 text-gray-600" : l.is_approved ? "bg-emerald-100/80 text-emerald-700" : "bg-amber-100/80 text-amber-700"
              }`}>
                {l.is_hidden ? "Đã Ẩn" : l.is_approved ? "Đã duyệt" : "Chờ duyệt"}
              </span>
            </div>

            <div className="space-y-1.5 mt-auto border-t border-gray-100/50 pt-4">
              <p className="text-xs text-gray-500 flex items-center gap-2">
                <span className="w-1.5 h-1.5 rounded-full bg-indigo-400"></span>
                Chủ đề: <span className="font-medium text-gray-700">{l.topics?.name || "—"}</span>
              </p>
              <p className="text-xs text-gray-500 flex items-center gap-2">
                <span className="w-1.5 h-1.5 rounded-full bg-indigo-400"></span>
                Đăng ngày: <span className="font-medium text-gray-700">{formatDateTime(l.created_at)}</span>
              </p>
              <div className="flex items-center gap-4 mt-2">
                <p className="text-xs font-semibold text-gray-600 bg-white/50 px-2 py-1 rounded-md">🎧 {l.listen_count} lượt nghe</p>
                <p className="text-xs font-semibold text-gray-600 bg-white/50 px-2 py-1 rounded-md">⭐ {l.avg_rating}</p>
              </div>
            </div>

            {l.rejection_reason && (
              <div className="mt-4 p-3 bg-red-50/80 backdrop-blur border border-red-100 rounded-xl">
                <p className="text-xs font-semibold text-red-800 mb-0.5">Lý do từ chối:</p>
                <p className="text-xs text-red-600 leading-relaxed">{l.rejection_reason}</p>
              </div>
            )}
          </div>
        ))}
      </div>
    </div>
  );
}
