"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { BookOpen, Search, ChevronLeft, ChevronRight } from "lucide-react";
import { formatDateTime } from "@/lib/utils/format";

/**
 * Trang quản lý bài học (Admin: xem tất cả)
 */
export default function LessonsPage() {
  const supabase = createClient();
  const [lessons, setLessons] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState("");
  const [statusFilter, setStatusFilter] = useState("");
  const [page, setPage] = useState(0);
  const [total, setTotal] = useState(0);
  const pageSize = 20;

  const fetchLessons = useCallback(async () => {
    setLoading(true);
    let query = supabase
      .from("lessons")
      .select("*, profiles!lessons_creator_id_fkey(full_name, username), topics!lessons_topic_id_fkey(name)", { count: "exact" })
      .order("created_at", { ascending: false })
      .range(page * pageSize, (page + 1) * pageSize - 1);

    if (search) query = query.ilike("title", `%${search}%`);
    if (statusFilter === "approved") query = query.eq("is_approved", true);
    if (statusFilter === "pending") query = query.eq("is_approved", false);
    if (statusFilter === "hidden") query = query.eq("is_hidden", true);

    const { data, count } = await query;
    setLessons(data || []);
    setTotal(count || 0);
    setLoading(false);
  }, [page, search, statusFilter]);

  useEffect(() => { fetchLessons(); }, [fetchLessons]);

  const totalPages = Math.ceil(total / pageSize);

  return (
    <div>
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-900">Quản lý bài học</h1>
        <p className="text-sm text-gray-500 mt-1">Tổng cộng {total} bài học</p>
      </div>

      {/* Filters */}
      <div className="flex flex-col sm:flex-row gap-3 mb-4">
        <div className="relative flex-1 max-w-sm">
          <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" />
          <input type="text" placeholder="Tìm bài học..." value={search}
            onChange={(e) => { setSearch(e.target.value); setPage(0); }}
            className="w-full pl-10 pr-4 py-2.5 text-sm rounded-xl border bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500"
            style={{ borderColor: "var(--border)" }} />
        </div>
        <div className="flex gap-2">
          {[{ v: "", l: "Tất cả" }, { v: "approved", l: "Đã duyệt" }, { v: "pending", l: "Chờ duyệt" }, { v: "hidden", l: "Đã ẩn" }].map((f) => (
            <button key={f.v} onClick={() => { setStatusFilter(f.v); setPage(0); }}
              className={`px-3 py-1.5 text-sm font-medium rounded-lg transition-all ${
                statusFilter === f.v ? "bg-indigo-100 text-indigo-700" : "bg-white text-gray-500 hover:bg-gray-50"
              }`} style={{ border: "1px solid var(--border)" }}>{f.l}</button>
          ))}
        </div>
      </div>

      {/* Table */}
      <div className="bg-white rounded-xl border overflow-hidden" style={{ borderColor: "var(--border)" }}>
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead>
              <tr className="border-b" style={{ borderColor: "var(--border)", background: "var(--border-light)" }}>
                <th className="text-left text-xs font-semibold text-gray-500 uppercase px-4 py-3">Bài học</th>
                <th className="text-left text-xs font-semibold text-gray-500 uppercase px-4 py-3 hidden md:table-cell">Chủ đề</th>
                <th className="text-left text-xs font-semibold text-gray-500 uppercase px-4 py-3 hidden md:table-cell">Người đăng</th>
                <th className="text-left text-xs font-semibold text-gray-500 uppercase px-4 py-3">Trạng thái</th>
                <th className="text-right text-xs font-semibold text-gray-500 uppercase px-4 py-3 hidden lg:table-cell">Lượt nghe</th>
              </tr>
            </thead>
            <tbody>
              {loading ? Array.from({ length: 5 }).map((_, i) => (
                <tr key={i} className="border-b" style={{ borderColor: "var(--border-light)" }}>
                  <td className="px-4 py-3"><div className="skeleton h-4 w-40" /></td>
                  <td className="px-4 py-3 hidden md:table-cell"><div className="skeleton h-4 w-20" /></td>
                  <td className="px-4 py-3 hidden md:table-cell"><div className="skeleton h-4 w-24" /></td>
                  <td className="px-4 py-3"><div className="skeleton h-4 w-16" /></td>
                  <td className="px-4 py-3 hidden lg:table-cell"><div className="skeleton h-4 w-12 ml-auto" /></td>
                </tr>
              )) : lessons.map((l) => (
                <tr key={l.id} className="border-b hover:bg-gray-50 transition-colors" style={{ borderColor: "var(--border-light)" }}>
                  <td className="px-4 py-3">
                    <div className="flex items-center gap-3">
                      <div className="w-9 h-9 rounded-lg flex items-center justify-center flex-shrink-0"
                        style={{ background: "var(--primary-50)" }}>
                        <BookOpen className="w-4 h-4" style={{ color: "var(--primary)" }} />
                      </div>
                      <div className="min-w-0">
                        <p className="text-sm font-medium text-gray-900 truncate">{l.title}</p>
                        <p className="text-xs text-gray-400">{formatDateTime(l.created_at)}</p>
                      </div>
                    </div>
                  </td>
                  <td className="px-4 py-3 hidden md:table-cell text-sm text-gray-600">{l.topics?.name || "—"}</td>
                  <td className="px-4 py-3 hidden md:table-cell text-sm text-gray-600">{l.profiles?.full_name || l.profiles?.username || "—"}</td>
                  <td className="px-4 py-3">
                    <span className={`text-xs font-semibold px-2 py-1 rounded-full ${
                      l.is_hidden ? "bg-gray-100 text-gray-600" : l.is_approved ? "bg-green-100 text-green-700" : "bg-yellow-100 text-yellow-700"
                    }`}>
                      {l.is_hidden ? "Đã ẩn" : l.is_approved ? "Đã duyệt" : "Chờ duyệt"}
                    </span>
                  </td>
                  <td className="px-4 py-3 hidden lg:table-cell text-right text-sm text-gray-600">{l.listen_count}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        {totalPages > 1 && (
          <div className="flex items-center justify-between px-4 py-3 border-t" style={{ borderColor: "var(--border)" }}>
            <p className="text-sm text-gray-500">Trang {page + 1} / {totalPages}</p>
            <div className="flex gap-2">
              <button disabled={page === 0} onClick={() => setPage(page - 1)}
                className="p-2 rounded-lg border hover:bg-gray-50 disabled:opacity-40" style={{ borderColor: "var(--border)" }}><ChevronLeft className="w-4 h-4" /></button>
              <button disabled={page >= totalPages - 1} onClick={() => setPage(page + 1)}
                className="p-2 rounded-lg border hover:bg-gray-50 disabled:opacity-40" style={{ borderColor: "var(--border)" }}><ChevronRight className="w-4 h-4" /></button>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
