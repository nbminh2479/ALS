"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { BookOpen, Eye, EyeOff, Trash2, Search } from "lucide-react";
import { formatDateTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";
import Link from "next/link";

/**
 * Trang bài học của tôi — Creator xem/quản lý bài đã đăng
 */
export default function MyLessonsPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [lessons, setLessons] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState("");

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
          <h1 className="text-2xl font-bold text-gray-900">Bài học của tôi</h1>
          <p className="text-sm text-gray-500 mt-1">{lessons.length} bài học</p>
        </div>
        <Link href="/creator/upload"
          className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl text-white text-sm font-semibold"
          style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>
          + Đăng bài mới
        </Link>
      </div>

      <div className="relative max-w-sm mb-4">
        <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" />
        <input type="text" placeholder="Tìm bài học..." value={search} onChange={(e) => setSearch(e.target.value)}
          className="w-full pl-10 pr-4 py-2.5 text-sm rounded-xl border bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500"
          style={{ borderColor: "var(--border)" }} />
      </div>

      <div className="space-y-3">
        {loading ? Array.from({ length: 3 }).map((_, i) => (
          <div key={i} className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
            <div className="skeleton h-5 w-48 mb-2" /><div className="skeleton h-4 w-32" />
          </div>
        )) : lessons.length === 0 ? (
          <div className="text-center py-12">
            <BookOpen className="w-12 h-12 text-gray-300 mx-auto mb-3" />
            <p className="text-gray-500 mb-3">Chưa có bài học nào</p>
            <Link href="/creator/upload" className="text-sm text-indigo-600 font-semibold hover:text-indigo-700">Đăng bài đầu tiên →</Link>
          </div>
        ) : lessons.map((l) => (
          <div key={l.id} className="p-5 rounded-xl border bg-white hover:shadow-sm transition-all" style={{ borderColor: "var(--border)" }}>
            <div className="flex items-start justify-between gap-3">
              <div className="flex-1 min-w-0">
                <div className="flex items-center gap-2 flex-wrap mb-1">
                  <p className="text-sm font-semibold text-gray-900">{l.title}</p>
                  <span className={`text-[10px] font-semibold px-1.5 py-0.5 rounded-full ${
                    l.is_hidden ? "bg-gray-100 text-gray-600" : l.is_approved ? "bg-green-100 text-green-700" : "bg-yellow-100 text-yellow-700"
                  }`}>
                    {l.is_hidden ? "Ẩn" : l.is_approved ? "Đã duyệt" : "Chờ duyệt"}
                  </span>
                </div>
                <p className="text-xs text-gray-400">{l.topics?.name || "—"} · {formatDateTime(l.created_at)} · {l.listen_count} lượt nghe · ⭐ {l.avg_rating}</p>
                {l.rejection_reason && (
                  <p className="mt-2 text-xs text-red-600 bg-red-50 px-2 py-1 rounded">Từ chối: {l.rejection_reason}</p>
                )}
              </div>
              <div className="flex gap-1 flex-shrink-0">
                <button onClick={() => toggleHidden(l.id, l.is_hidden)}
                  className="p-2 rounded-lg hover:bg-gray-100 transition-colors" title={l.is_hidden ? "Hiện bài" : "Ẩn bài"}>
                  {l.is_hidden ? <Eye className="w-4 h-4 text-gray-400" /> : <EyeOff className="w-4 h-4 text-gray-400" />}
                </button>
                <button onClick={() => deleteLesson(l.id)}
                  className="p-2 rounded-lg hover:bg-red-50 transition-colors" title="Xóa bài">
                  <Trash2 className="w-4 h-4 text-red-400" />
                </button>
              </div>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}
