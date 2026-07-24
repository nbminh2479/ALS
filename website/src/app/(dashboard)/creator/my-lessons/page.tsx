"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { BookOpen, Eye, EyeOff, Trash2, Search, Headphones, Star, PlayCircle, ChevronLeft, ChevronRight } from "lucide-react";
import { formatDateTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";
import Link from "next/link";
import { useAnime } from "@/hooks/useAnime";
import LessonDetailManager from "./LessonDetailManager";
import PlaylistsManager from "./PlaylistsManager";

/**
 * Trang bài học của tôi — Creator xem/quản lý bài đã đăng (Giao diện Studio All-in-one)
 */
export default function MyLessonsPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [lessons, setLessons] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState("");
  const [page, setPage] = useState(0);
  const [total, setTotal] = useState(0);
  const pageSize = 10;
  
  const [mainTab, setMainTab] = useState<"audio" | "playlists" | "quizzes" | "comments">("audio");
  const [selectedLesson, setSelectedLesson] = useState<any | null>(null);
  const [playingId, setPlayingId] = useState<string | null>(null);

  const { containerRef } = useAnime<HTMLDivElement>({ type: "stagger-fade-up", staggerDelay: 50 });

  const fetchLessons = useCallback(async () => {
    setLoading(true);
    const { data: { user } } = await supabase.auth.getUser();
    let query = supabase
      .from("lessons")
      .select("*, topics!lessons_topic_id_fkey(name), listening_history(count), comments(count)", { count: "exact" })
      .eq("creator_id", user!.id)
      .order("created_at", { ascending: false })
      .range(page * pageSize, (page + 1) * pageSize - 1);
    if (search) query = query.ilike("title", `%${search}%`);
    const { data, count } = await query;
    const visibleLessons = (data || []).filter((l: any) => !l.rejection_reason?.startsWith("[BANNED]"));
    setLessons(visibleLessons);
    setTotal(count || 0);
    setLoading(false);
  }, [search, page]);

  const totalPages = Math.ceil(total / pageSize);

  useEffect(() => { 
    if (mainTab === "audio") fetchLessons(); 
  }, [fetchLessons, mainTab]);

  async function toggleHidden(id: string, isHidden: boolean, e?: React.MouseEvent) {
    if (e) e.stopPropagation();
    const { error } = await supabase.from("lessons").update({ is_hidden: !isHidden }).eq("id", id);
    if (error) showToast("error", error.message);
    else { showToast("success", isHidden ? "Đã hiện bài" : "Đã ẩn bài"); fetchLessons(); }
  }

  async function deleteLesson(id: string, e?: React.MouseEvent) {
    if (e) e.stopPropagation();
    if (!confirm("Bạn có chắc chắn muốn xóa bài học này? Thao tác không thể hoàn tác.")) return;

    try {
      // 1. Xóa các câu hỏi trắc nghiệm liên quan
      await supabase.from("quiz_questions").delete().eq("lesson_id", id);

      // 2. Xóa các bình luận liên quan
      await supabase.from("comments").delete().eq("lesson_id", id);

      // 3. GIỮ LẠI LỊCH SỬ KHIẾU NẠI (COMPLAINTS AUDIT LOG) CHUẨN YOUTUBE
      // Không xóa bảng complaints để giữ nguyên nhật ký kiểm duyệt transparency audit log cho Admin/Reviewer

      // 4. Xóa bài học trong bảng lessons
      const { error } = await supabase.from("lessons").delete().eq("id", id);
      if (error) throw error;

      // 5. Xóa mốc phân đoạn & ghi chú khỏi localStorage
      try {
        localStorage.removeItem(`als_segments_${id}`);
        localStorage.removeItem(`als_notes_${id}`);
      } catch (err) {}

      showToast("success", "🎉 Đã xóa bài học! Lịch sử khiếu nại (nếu có) vẫn được lưu giữ trên nhật ký kiểm duyệt.");
      fetchLessons();
    } catch (err: any) {
      showToast("error", "Lỗi khi xóa bài học: " + (err.message || ""));
    }
  }

  if (selectedLesson) {
    return (
      <LessonDetailManager 
        lesson={selectedLesson} 
        onBack={() => setSelectedLesson(null)} 
        onUpdate={fetchLessons}
      />
    );
  }

  return (
    <div className="animate-fade-in">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3 sm:gap-4 mb-4 sm:mb-6">
        <div>
          <h1 className="text-xl sm:text-2xl lg:text-3xl font-bold text-gray-900 drop-shadow-sm">Nội dung của Kênh</h1>
          <p className="text-xs sm:text-sm text-gray-500 mt-1">Quản lý các bài học audio bạn đã xuất bản</p>
        </div>
        <Link href="/creator/upload"
          className="flex justify-center items-center gap-2 px-5 py-2.5 rounded-xl text-white text-sm font-semibold hover:scale-105 active:scale-95 transition-all w-full sm:w-auto"
          style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)", boxShadow: "0 4px 14px rgba(99, 102, 241, 0.4)" }}>
          + Đăng bài mới
        </Link>
      </div>

      {/* YouTube Studio Style Tabs */}
      <div className="flex items-center gap-4 sm:gap-6 border-b border-gray-200/60 mb-4 sm:mb-6 overflow-x-auto scrollbar-hide">
        <button 
          onClick={() => setMainTab("audio")}
          className={`pb-3 text-sm font-bold whitespace-nowrap transition-colors ${mainTab === "audio" ? "text-indigo-600 border-b-2 border-indigo-600" : "text-gray-500 hover:text-gray-900"}`}
        >Audio</button>
        <button 
          onClick={() => setMainTab("playlists")}
          className={`pb-3 text-sm font-bold whitespace-nowrap transition-colors ${mainTab === "playlists" ? "text-indigo-600 border-b-2 border-indigo-600" : "text-gray-500 hover:text-gray-900"}`}
        >Danh sách phát</button>
        <button 
          onClick={() => setMainTab("quizzes")}
          className={`pb-3 text-sm font-bold whitespace-nowrap transition-colors ${mainTab === "quizzes" ? "text-indigo-600 border-b-2 border-indigo-600" : "text-gray-500 hover:text-gray-900"}`}
        >Bài kiểm tra (Quiz)</button>
        <button 
          onClick={() => setMainTab("comments")}
          className={`pb-3 text-sm font-bold whitespace-nowrap transition-colors ${mainTab === "comments" ? "text-indigo-600 border-b-2 border-indigo-600" : "text-gray-500 hover:text-gray-900"}`}
        >Bình luận</button>
      </div>

      {mainTab === "playlists" && <PlaylistsManager />}
      
      {mainTab === "quizzes" && (
        <div className="py-16 text-center bg-white/60 backdrop-blur-md rounded-2xl border border-white/40">
           <p className="text-gray-500 font-medium">Tính năng quản lý Quiz tổng hợp đang được phát triển.</p>
        </div>
      )}

      {mainTab === "comments" && (
        <div className="py-16 text-center bg-white/60 backdrop-blur-md rounded-2xl border border-white/40">
           <p className="text-gray-500 font-medium">Tính năng quản lý Bình luận tổng hợp đang được phát triển.</p>
        </div>
      )}

      {mainTab === "audio" && (
        <>
          <div className="flex items-center gap-4 mb-4 sm:mb-6">
            <div className="relative w-full sm:max-w-sm animate-fade-in">
              <Search className="absolute left-4 top-1/2 -translate-y-1/2 w-5 h-5 text-gray-400" />
              <input type="text" placeholder="Lọc âm thanh..." value={search} onChange={(e) => setSearch(e.target.value)}
                className="w-full pl-12 pr-4 py-2.5 text-sm rounded-xl border border-white/40 glass focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all placeholder:text-gray-400 bg-white/50" />
            </div>
          </div>

          <div ref={containerRef}>
            
            {/* Mobile View */}
            <div className="md:hidden flex flex-col gap-3">
              {loading ? (
                Array.from({ length: 3 }).map((_, i) => (
                  <div key={i} className="bg-white rounded-2xl p-4 shadow-sm border border-gray-100 flex gap-3 animate-pulse">
                    <div className="w-20 h-16 bg-gray-100 rounded-xl"></div>
                    <div className="flex-1 space-y-2 py-1">
                      <div className="h-4 bg-gray-200 rounded w-full"></div>
                      <div className="h-3 bg-gray-200 rounded w-1/2"></div>
                    </div>
                  </div>
                ))
              ) : lessons.length === 0 ? (
                <div className="py-16 text-center bg-white rounded-2xl border border-gray-100 shadow-sm">
                  <BookOpen className="w-12 h-12 text-indigo-200 mx-auto mb-3" />
                  <p className="text-gray-500 font-medium mb-3">Chưa có bài học nào</p>
                  <Link href="/creator/upload" className="inline-block px-4 py-2 bg-indigo-50 text-sm text-indigo-600 rounded-lg font-semibold hover:bg-indigo-100 transition-colors">
                    Đăng bài đầu tiên →
                  </Link>
                </div>
              ) : (
                lessons.map((l) => (
                  <div key={l.id} className="bg-white rounded-2xl p-4 shadow-sm border border-gray-100 flex flex-col gap-3 cursor-pointer hover:shadow-md transition-all active:scale-[0.99]" onClick={() => setSelectedLesson(l)}>
                    <div className="flex gap-3">
                      <div className="w-20 h-16 bg-gray-50 border border-gray-100 rounded-xl flex items-center justify-center flex-shrink-0 text-indigo-400 relative overflow-hidden">
                        <div className="absolute inset-0 opacity-10 bg-indigo-500"></div>
                        <Headphones className="w-5 h-5 relative z-10" />
                      </div>
                      <div className="flex-1 min-w-0 flex flex-col justify-center">
                        <p className="font-bold text-gray-900 line-clamp-2 text-sm leading-snug">{l.title}</p>
                        <p className="text-[11px] text-gray-500 truncate mt-1">{formatDateTime(l.created_at).split(" ")[0]} • {l.listen_count || 0} lượt nghe</p>
                        {l.rejection_reason && (
                          <p className="text-[10px] text-red-600 mt-1 line-clamp-1 font-semibold">Bị từ chối: {l.rejection_reason}</p>
                        )}
                      </div>
                    </div>
                    <div className="flex items-center gap-2 mt-1">
                       <span className={`px-2 py-0.5 rounded-md text-[10px] font-bold ${l.is_hidden ? "bg-gray-100 text-gray-600" : "bg-emerald-50 text-emerald-600"}`}>
                         {l.is_hidden ? "Đã ẩn" : "Công khai"}
                       </span>
                       <span className={`px-2 py-0.5 rounded-md text-[10px] font-bold ${
                         l.is_approved 
                           ? "bg-blue-50 text-blue-600" 
                           : (l.rejection_reason && !l.rejection_reason.includes("Cảnh báo nghi vấn"))
                           ? "bg-red-50 text-red-600"
                           : "bg-amber-50 text-amber-600"
                       }`}>
                         {l.is_approved ? "Đã duyệt" : (l.rejection_reason && !l.rejection_reason.includes("Cảnh báo nghi vấn")) ? "Không được duyệt" : "Đang chờ duyệt"}
                       </span>
                    </div>
                    <div className="flex items-center gap-4 mt-1 pt-3 border-t border-gray-50">
                      <Link href={`/creator/my-lessons/${l.id}`} onClick={(e) => e.stopPropagation()} className="text-[11px] font-bold text-indigo-600 flex items-center gap-1 uppercase tracking-wide">
                        <PlayCircle className="w-3.5 h-3.5"/> Chi tiết
                      </Link>
                      <button onClick={(e) => toggleHidden(l.id, l.is_hidden, e)} className="text-[11px] font-bold text-gray-500 hover:text-indigo-600 flex items-center gap-1 uppercase tracking-wide">
                        {l.is_hidden ? <Eye className="w-3.5 h-3.5"/> : <EyeOff className="w-3.5 h-3.5"/>} {l.is_hidden ? "Hiện" : "Ẩn"}
                      </button>
                      <button onClick={(e) => deleteLesson(l.id, e)} className="text-[11px] font-bold text-gray-400 hover:text-red-600 flex items-center gap-1 uppercase tracking-wide ml-auto">
                        <Trash2 className="w-3.5 h-3.5" /> Xóa
                      </button>
                    </div>
                  </div>
                ))
              )}
            </div>

            {/* Desktop View */}
            <div className="hidden md:block bg-white/60 backdrop-blur-md rounded-2xl border border-white/40 shadow-sm overflow-hidden">
              <div className="overflow-x-auto">
                <table className="w-full text-left border-collapse min-w-[1000px]">
                  <thead>
                    <tr className="border-b border-gray-200/60 bg-gray-50/50">
                      <th className="p-4 w-12"><input type="checkbox" className="rounded border-gray-300 text-indigo-600 focus:ring-indigo-500"/></th>
                      <th className="p-4 text-xs font-semibold text-gray-500 uppercase tracking-wider">Audio</th>
                      <th className="p-4 text-xs font-semibold text-gray-500 uppercase tracking-wider whitespace-nowrap">Chế độ hiển thị</th>
                      <th className="p-4 text-xs font-semibold text-gray-500 uppercase tracking-wider whitespace-nowrap">Hạn chế</th>
                      <th className="p-4 text-xs font-semibold text-gray-500 uppercase tracking-wider whitespace-nowrap">Ngày</th>
                      <th className="p-4 text-xs font-semibold text-gray-500 uppercase tracking-wider text-right whitespace-nowrap">Lượt nghe</th>
                      <th className="p-4 text-xs font-semibold text-gray-500 uppercase tracking-wider text-right whitespace-nowrap">Số bình luận</th>
                      <th className="p-4 text-xs font-semibold text-gray-500 uppercase tracking-wider text-right whitespace-nowrap">Đánh giá (%)</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-100/60">
                    {loading ? (
                      Array.from({ length: 5 }).map((_, i) => (
                        <tr key={i} className="animate-pulse">
                          <td className="p-4"><div className="h-4 bg-gray-200/50 rounded w-4"></div></td>
                          <td className="p-4"><div className="h-12 bg-gray-200/50 rounded-lg w-full max-w-[250px]"></div></td>
                          <td className="p-4"><div className="h-5 bg-gray-200/50 rounded w-16"></div></td>
                          <td className="p-4"><div className="h-5 bg-gray-200/50 rounded w-16"></div></td>
                          <td className="p-4"><div className="h-5 bg-gray-200/50 rounded w-24"></div></td>
                          <td className="p-4"><div className="h-5 bg-gray-200/50 rounded w-10 ml-auto"></div></td>
                          <td className="p-4"><div className="h-5 bg-gray-200/50 rounded w-10 ml-auto"></div></td>
                          <td className="p-4"><div className="h-5 bg-gray-200/50 rounded w-10 ml-auto"></div></td>
                        </tr>
                      ))
                    ) : lessons.length === 0 ? (
                      <tr>
                        <td colSpan={8} className="py-16 text-center">
                          <BookOpen className="w-12 h-12 text-indigo-200 mx-auto mb-3" />
                          <p className="text-gray-500 font-medium mb-3">Chưa có bài học nào</p>
                          <Link href="/creator/upload" className="inline-block px-4 py-2 bg-indigo-50 text-sm text-indigo-600 rounded-lg font-semibold hover:bg-indigo-100 transition-colors">
                            Đăng bài đầu tiên →
                          </Link>
                        </td>
                      </tr>
                    ) : (
                      lessons.map((l) => (
                        <tr key={l.id} 
                          className="group hover:bg-gray-50/50 transition-colors relative cursor-pointer"
                          onClick={() => setSelectedLesson(l)}
                        >
                          <td className="p-4 align-top pt-5" onClick={(e) => e.stopPropagation()}>
                            <input type="checkbox" className="rounded border-gray-300 text-indigo-600 focus:ring-indigo-500"/>
                          </td>
                          <td className="p-4 max-w-[350px]">
                            <div className="flex gap-4">
                              <div className="w-24 h-16 bg-gray-100 rounded-lg flex items-center justify-center flex-shrink-0 text-indigo-400 relative overflow-hidden">
                                 <div className="absolute inset-0 opacity-10 bg-indigo-500"></div>
                                <Headphones className="w-6 h-6 relative z-10" />
                              </div>
                              <div className="min-w-0 flex flex-col justify-center w-full">
                                <p className="font-bold text-gray-900 line-clamp-2" title={l.title}>{l.title}</p>
                                <p className="text-[11px] text-gray-500 truncate mt-0.5">{l.topics?.name || "Chưa phân loại"}</p>
                                
                                {/* Hover Actions (YouTube Studio Style) */}
                                <div className="flex items-center gap-4 mt-2 opacity-0 group-hover:opacity-100 transition-opacity">
                                  <Link href={`/creator/my-lessons/${l.id}`} onClick={(e) => e.stopPropagation()} 
                                    className="text-[11px] font-bold text-indigo-500 hover:text-indigo-700 flex items-center gap-1 uppercase tracking-wider">
                                    <PlayCircle className="w-3.5 h-3.5"/> Xem Chi Tiết
                                  </Link>
                                  <button onClick={(e) => toggleHidden(l.id, l.is_hidden, e)} 
                                    className="text-[11px] font-bold text-gray-500 hover:text-indigo-600 flex items-center gap-1 uppercase tracking-wider">
                                    {l.is_hidden ? <Eye className="w-3.5 h-3.5"/> : <EyeOff className="w-3.5 h-3.5"/>} {l.is_hidden ? "Hiện" : "Ẩn"}
                                  </button>
                                  <button onClick={(e) => deleteLesson(l.id, e)} 
                                    className="text-[11px] font-bold text-gray-500 hover:text-red-600 flex items-center gap-1 uppercase tracking-wider">
                                      <Trash2 className="w-3.5 h-3.5" /> Xóa
                                    </button>
                                  </div>
                              </div>
                            </div>
                            {l.rejection_reason && !l.is_approved && !l.rejection_reason.includes("Cảnh báo nghi vấn") && (
                              <div className="mt-3 text-[11px] text-red-600 bg-red-50 p-2 rounded-md border border-red-100">
                                <span className="font-bold">Chưa được phê duyệt:</span> {l.rejection_reason.replace(/^Bài học không đạt tiêu chuẩn nội dung quy định:\s*/, "")}
                              </div>
                            )}
                          </td>
                          <td className="p-4 whitespace-nowrap align-top pt-5">
                            <div className="flex flex-col gap-1.5">
                              <span className={`inline-flex w-max items-center px-2 py-0.5 rounded text-[11px] font-bold tracking-wide ${
                                l.is_hidden ? "bg-gray-200 text-gray-600" : "bg-emerald-100 text-emerald-700"
                              }`}>
                                {l.is_hidden ? "Đã ẩn" : "Công khai"}
                              </span>
                              <span className={`inline-flex w-max items-center px-2 py-0.5 rounded text-[11px] font-bold tracking-wide ${
                                l.is_approved 
                                  ? "bg-blue-100 text-blue-700" 
                                  : (l.rejection_reason && !l.rejection_reason.includes("Cảnh báo nghi vấn"))
                                  ? "bg-red-100 text-red-700"
                                  : "bg-amber-100 text-amber-700"
                              }`}>
                                {l.is_approved ? "Đã duyệt" : (l.rejection_reason && !l.rejection_reason.includes("Cảnh báo nghi vấn")) ? "Không được duyệt" : "Đang chờ duyệt"}
                              </span>
                            </div>
                          </td>
                          <td className="p-4 text-sm text-gray-600 whitespace-nowrap align-top pt-5">
                             {l.is_approved ? "Không có" : (l.rejection_reason && !l.rejection_reason.includes("Cảnh báo nghi vấn")) ? "Vi phạm quy định" : "Cần xem xét"}
                          </td>
                          <td className="p-4 text-sm text-gray-600 whitespace-nowrap align-top pt-5">
                            <div className="flex flex-col">
                              <span className="font-medium text-gray-900">{formatDateTime(l.created_at).split(" ")[0]}</span>
                              <span className="text-[11px]">Đã tải lên</span>
                            </div>
                          </td>
                          <td className="p-4 text-sm font-medium text-gray-900 text-right align-top pt-5">
                            {l.listening_history?.[0]?.count ?? l.listen_count ?? 0}
                          </td>
                          <td className="p-4 text-sm text-gray-900 text-right align-top pt-5">
                            {l.allow_comments ? (l.comments?.[0]?.count ?? 0) : "Tắt"}
                          </td>
                          <td className="p-4 text-sm text-gray-900 text-right align-top pt-5">
                            <div className="flex flex-col items-end gap-1">
                              <span className="font-medium flex items-center gap-1">{l.avg_rating || "0.0"} <Star className="w-3 h-3 text-yellow-500 fill-yellow-500" /></span>
                              <span className="text-[11px] text-gray-500">{l.rating_count || 0} lượt thích</span>
                            </div>
                          </td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
              </div>

              {/* Pagination Bar */}
              {totalPages > 1 && (
                <div className="flex items-center justify-between px-6 py-4 border-t border-gray-200/60 bg-white/40 backdrop-blur-md">
                  <p className="text-xs sm:text-sm font-semibold text-gray-600">
                    Trang {page + 1} / {totalPages} (Tổng {total} bài học)
                  </p>
                  <div className="flex gap-2">
                    <button
                      disabled={page === 0}
                      onClick={() => setPage(page - 1)}
                      className="p-2 rounded-xl border border-gray-200 bg-white hover:bg-gray-50 disabled:opacity-40 transition-all shadow-sm"
                    >
                      <ChevronLeft className="w-4 h-4" />
                    </button>
                    <button
                      disabled={page >= totalPages - 1}
                      onClick={() => setPage(page + 1)}
                      className="p-2 rounded-xl border border-gray-200 bg-white hover:bg-gray-50 disabled:opacity-40 transition-all shadow-sm"
                    >
                      <ChevronRight className="w-4 h-4" />
                    </button>
                  </div>
                </div>
              )}
            </div>
          </div>
        </>
      )}
    </div>
  );
}
