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
import AllQuizzesManager from "@/components/creator/AllQuizzesManager";
import AllCommentsManager from "@/components/creator/AllCommentsManager";

import ConfirmModal from "@/components/ui/ConfirmModal";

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
  const [pageSize, setPageSize] = useState(10);
  
  const [mainTab, setMainTab] = useState<"audio" | "playlists" | "quizzes" | "comments">("audio");
  const [selectedLesson, setSelectedLesson] = useState<any | null>(null);
  const [playingId, setPlayingId] = useState<string | null>(null);

  // State quản lý khiếu nại duyệt bài
  const [appealLesson, setAppealLesson] = useState<any | null>(null);
  const [appealDescription, setAppealDescription] = useState<string>("");
  const [submittingAppeal, setSubmittingAppeal] = useState<boolean>(false);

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
    variant: "danger" | "warning" | "info" = "danger",
    confirmText: string = "Xác Nhận Xóa"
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

  const { containerRef } = useAnime<HTMLDivElement>({ type: "stagger-fade-up", staggerDelay: 50 });

  const fetchLessons = useCallback(async (isSilent = false) => {
    if (!isSilent) setLoading(true);
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      if (!isSilent) setLoading(false);
      return;
    }
    let query = supabase
      .from("lessons")
      .select("*, topics!lessons_topic_id_fkey(name), listening_history(count), comments(count)", { count: "exact" })
      .eq("creator_id", user.id)
      .order("created_at", { ascending: false })
      .range(page * pageSize, (page + 1) * pageSize - 1);
    if (search) query = query.ilike("title", `%${search}%`);
    const { data, count } = await query;
    const visibleLessons = (data || []).filter((l: any) => !l.rejection_reason?.startsWith("[BANNED]"));
    setLessons(visibleLessons);
    setTotal(count || 0);
    if (!isSilent) setLoading(false);
  }, [search, page, pageSize]);

  const totalPages = Math.ceil(total / pageSize);

  useEffect(() => { 
    if (mainTab !== "audio") return;

    // Tải dữ liệu ban đầu có hiệu ứng Loading
    fetchLessons(false); 

    // 1. Đăng ký Supabase Realtime tự động lắng nghe thay đổi (Nâng cấp Silent Update không giật trang)
    const channel = supabase
      .channel("realtime_creator_my_lessons")
      .on(
        "postgres_changes",
        {
          event: "*",
          schema: "public",
          table: "lessons",
        },
        () => {
          fetchLessons(true); // Cập nhật ngầm không làm giật trang/load lại
        }
      )
      .subscribe();

    // 2. Polling thông minh (CHỈ chạy quét ngầm khi có bài học đang chờ duyệt, nếu đã duyệt hết sẽ dừng hẳn để tiết kiệm băng thông)
    const hasPendingLesson = lessons.some((l) => !l.is_approved);
    let pollInterval: NodeJS.Timeout | null = null;

    if (hasPendingLesson) {
      pollInterval = setInterval(() => {
        fetchLessons(true); // Cập nhật ngầm 5s/lần cho đến khi duyệt xong
      }, 5000);
    }

    return () => {
      supabase.removeChannel(channel);
      if (pollInterval) clearInterval(pollInterval);
    };
  }, [fetchLessons, mainTab, lessons.length > 0 && lessons.some((l) => !l.is_approved)]);

  async function toggleHidden(id: string, isHidden: boolean, isApproved: boolean, e?: React.MouseEvent) {
    if (e) e.stopPropagation();
    if (!isApproved) {
      showToast("warning", "Bài học chưa được phê duyệt nên bắt buộc ở chế độ Bị ẩn.");
      return;
    }
    const { error } = await supabase.from("lessons").update({ is_hidden: !isHidden }).eq("id", id);
    if (error) showToast("error", error.message);
    else { showToast("success", isHidden ? "Đã hiện bài" : "Đã ẩn bài"); fetchLessons(); }
  }

  const handleSendAppeal = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!appealLesson || !appealDescription.trim()) {
      showToast("warning", "Vui lòng nhập lý do khiếu nại.");
      return;
    }

    setSubmittingAppeal(true);
    try {
      const { data: { user } } = await supabase.auth.getUser();

      const isTakenDown = appealLesson.rejection_reason?.includes("BÁO CÁO VI PHẠM") || appealLesson.rejection_reason?.includes("BỊ GỠ");
      const subject = isTakenDown
        ? `Khiếu nại (kháng cáo) gỡ bài học vi phạm: ${appealLesson.title}`
        : `Khiếu nại phê duyệt bài học: ${appealLesson.title}`;

      const { error: complaintErr } = await supabase.from("complaints").insert({
        complainant_id: user!.id,
        lesson_id: appealLesson.id,
        subject,
        description: appealDescription.trim(),
      });

      if (complaintErr) throw complaintErr;

      await supabase.from("lessons").update({
        rejection_reason: `[ĐANG KHIẾU NẠI]: ${appealDescription.trim()}`,
        purge_status: "appeal_frozen",
        scheduled_purge_at: null,
      }).eq("id", appealLesson.id);

      const { data: reviewers } = await supabase
        .from("profiles")
        .select("id")
        .in("role", ["admin", "content_reviewer"]);

      if (reviewers && reviewers.length > 0) {
        const notifs = reviewers.map((r: any) => ({
          user_id: r.id,
          type: "lesson_appeal_submitted",
          title: isTakenDown ? "📢 Đơn kháng cáo gỡ bài học vi phạm mới" : "📢 Đơn khiếu nại phê duyệt bài học mới",
          body: `Tác giả gửi đơn ${isTakenDown ? "kháng cáo gỡ bài học" : "khiếu nại duyệt bài"} "${appealLesson.title}": ${appealDescription.trim()}`,
          data: { lesson_id: appealLesson.id, is_taken_down: isTakenDown },
        }));
        await supabase.from("notifications").insert(notifs);
      }

      showToast("success", "🎉 Đã gửi đơn khiếu nại thành công! Đội ngũ Ban Quản Trị sẽ xem xét lại bài học của bạn.");
      setAppealLesson(null);
      setAppealDescription("");
      fetchLessons();
    } catch (err: any) {
      showToast("error", "Lỗi khi gửi đơn khiếu nại: " + (err.message || String(err)));
    }
    setSubmittingAppeal(false);
  };

  function deleteLesson(id: string, e?: React.MouseEvent) {
    if (e) e.stopPropagation();
    openConfirm(
      "Xóa Bài Học Audio",
      "Bạn có chắc chắn muốn xóa bài học này không? Thao tác này không thể hoàn tác.",
      async () => {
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

          showToast("success", "🎉 Đã xóa bài học!");
          fetchLessons();
        } catch (err: any) {
          showToast("error", "Lỗi khi xóa bài học: " + (err.message || ""));
        }
      },
      "danger",
      "Xóa Bài Học"
    );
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
      
      {mainTab === "quizzes" && <AllQuizzesManager />}

      {mainTab === "comments" && <AllCommentsManager />}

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
                          <p className={`text-[10px] mt-1 line-clamp-1 font-semibold ${
                            l.rejection_reason.includes("ĐANG KHIẾU NẠI") ? "text-amber-600" : "text-red-600"
                          }`}>
                            {l.rejection_reason.includes("BÁO CÁO VI PHẠM") ? "⚠️ Bị gỡ: " : l.rejection_reason.includes("ĐANG KHIẾU NẠI") ? "⏳ " : "Bị từ chối: "}
                            {l.rejection_reason}
                          </p>
                        )}
                      </div>
                    </div>
                    <div className="flex items-center gap-2 mt-1">
                       <span className={`px-2 py-0.5 rounded-md text-[10px] font-bold ${
                         !l.is_approved 
                           ? (l.rejection_reason?.includes("BÁO CÁO VI PHẠM") || l.rejection_reason?.includes("BỊ GỠ"))
                             ? "bg-red-100 text-red-700 border border-red-200"
                             : "bg-amber-100 text-amber-700 border border-amber-200"
                           : l.is_hidden 
                           ? "bg-gray-100 text-gray-600" 
                           : "bg-emerald-50 text-emerald-600"
                       }`}>
                         {!l.is_approved 
                           ? (l.rejection_reason?.includes("BÁO CÁO VI PHẠM") || l.rejection_reason?.includes("BỊ GỠ")) 
                             ? "🔒 Bị gỡ do vi phạm" 
                             : "🔒 Bị ẩn (Chưa duyệt)" 
                           : l.is_hidden ? "Đã ẩn" : "Công khai"}
                       </span>
                       <span className={`px-2 py-0.5 rounded-md text-[10px] font-bold ${
                         l.is_approved 
                           ? "bg-blue-50 text-blue-600" 
                           : l.rejection_reason?.includes("ĐANG KHIẾU NẠI")
                           ? "bg-purple-50 text-purple-600"
                           : (l.rejection_reason && !l.rejection_reason.includes("Cảnh báo nghi vấn"))
                           ? "bg-red-50 text-red-600"
                           : "bg-amber-50 text-amber-600"
                       }`}>
                         {l.is_approved 
                           ? "Đã duyệt" 
                           : l.rejection_reason?.includes("ĐANG KHIẾU NẠI")
                           ? "Đang khiếu nại"
                           : (l.rejection_reason && (l.rejection_reason.includes("BÁO CÁO VI PHẠM") || l.rejection_reason.includes("BỊ GỠ")))
                           ? "Bị gỡ xuống"
                           : (l.rejection_reason && !l.rejection_reason.includes("Cảnh báo nghi vấn")) 
                           ? "Không được duyệt" 
                           : "Đang chờ duyệt"}
                       </span>
                    </div>
                    <div className="flex items-center gap-4 mt-1 pt-3 border-t border-gray-50">
                      <Link href={`/creator/my-lessons/${l.id}`} onClick={(e) => e.stopPropagation()} className="text-[11px] font-bold text-indigo-600 flex items-center gap-1 uppercase tracking-wide">
                        <PlayCircle className="w-3.5 h-3.5"/> Chi tiết
                      </Link>
                      <button onClick={(e) => toggleHidden(l.id, l.is_hidden, l.is_approved, e)} className="text-[11px] font-bold text-gray-500 hover:text-indigo-600 flex items-center gap-1 uppercase tracking-wide">
                        {l.is_hidden ? <Eye className="w-3.5 h-3.5"/> : <EyeOff className="w-3.5 h-3.5"/>} {l.is_hidden ? "Hiện" : "Ẩn"}
                      </button>
                      {!l.is_approved && (
                        <button
                          type="button"
                          onClick={(e) => {
                            e.stopPropagation();
                            setAppealLesson(l);
                            setAppealDescription("");
                          }}
                          className="text-[11px] font-bold text-amber-600 hover:text-amber-700 flex items-center gap-1 uppercase tracking-wide"
                        >
                          📢 {l.rejection_reason?.includes("ĐANG KHIẾU NẠI") ? "Cập Nhật Khiếu Nại" : "Kháng Cáo"}
                        </button>
                      )}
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
                                  <button onClick={(e) => toggleHidden(l.id, l.is_hidden, l.is_approved, e)} 
                                    className="text-[11px] font-bold text-gray-500 hover:text-indigo-600 flex items-center gap-1 uppercase tracking-wider">
                                    {l.is_hidden ? <Eye className="w-3.5 h-3.5"/> : <EyeOff className="w-3.5 h-3.5"/>} {l.is_hidden ? "Hiện" : "Ẩn"}
                                  </button>
                                  {!l.is_approved && (
                                    <button
                                      type="button"
                                      onClick={(e) => {
                                        e.stopPropagation();
                                        setAppealLesson(l);
                                        setAppealDescription("");
                                      }}
                                      className="text-[11px] font-bold text-amber-600 hover:text-amber-700 flex items-center gap-1 uppercase tracking-wider"
                                    >
                                      📢 {l.rejection_reason?.includes("ĐANG KHIẾU NẠI") ? "Cập Nhật Khiếu Nại" : "Kháng Cáo"}
                                    </button>
                                  )}
                                  <button onClick={(e) => deleteLesson(l.id, e)} 
                                    className="text-[11px] font-bold text-gray-500 hover:text-red-600 flex items-center gap-1 uppercase tracking-wider">
                                      <Trash2 className="w-3.5 h-3.5" /> Xóa
                                    </button>
                                  </div>
                              </div>
                            </div>
                            {l.rejection_reason && !l.is_approved && (
                              <div className={`mt-3 text-[11px] p-3 rounded-xl border space-y-2 ${
                                l.rejection_reason.includes("ĐANG KHIẾU NẠI")
                                  ? "bg-purple-50/90 text-purple-800 border-purple-200"
                                  : l.rejection_reason.includes("BÁO CÁO VI PHẠM") || l.rejection_reason.includes("BỊ GỠ")
                                  ? "bg-red-50/90 text-red-800 border-red-200"
                                  : "bg-amber-50/90 text-amber-800 border-amber-200"
                              }`}>
                                <p>
                                  <strong className="font-extrabold">
                                    {l.rejection_reason.includes("BÁO CÁO VI PHẠM") || l.rejection_reason.includes("BỊ GỠ")
                                      ? "⚠️ Bài học bị gỡ xuống do vi phạm:"
                                      : l.rejection_reason.includes("ĐANG KHIẾU NẠI")
                                      ? "⏳ Đang trong quá trình khiếu nại:"
                                      : "Chưa được phê duyệt:"}
                                  </strong> {l.rejection_reason.replace(/^Bài học không đạt tiêu chuẩn nội dung quy định:\s*/, "")}
                                </p>
                                <div className="flex items-center justify-between pt-1 border-t border-gray-200/60" onClick={(e) => e.stopPropagation()}>
                                  <span className="text-[10px] text-gray-600 italic">
                                    {l.rejection_reason.includes("BÁO CÁO VI PHẠM") || l.rejection_reason.includes("BỊ GỠ")
                                      ? "Nếu bạn cho rằng nội dung hợp lệ và bị báo cáo nhầm, hãy gửi đơn kháng cáo."
                                      : "Nếu bạn cho rằng hệ thống từ chối nhầm, hãy gửi đơn khiếu nại."}
                                  </span>
                                  <button
                                    type="button"
                                    onClick={() => {
                                      setAppealLesson(l);
                                      setAppealDescription("");
                                    }}
                                    className="px-3 py-1 bg-red-600 hover:bg-red-700 text-white rounded-lg font-bold text-[11px] transition-all flex items-center gap-1 cursor-pointer shadow-2xs"
                                  >
                                    📢 {l.rejection_reason.includes("BÁO CÁO VI PHẠM") || l.rejection_reason.includes("BỊ GỠ") ? "Kháng Cáo Gỡ Bài" : "Khiếu Nại Duyệt Bài"}
                                  </button>
                                </div>
                              </div>
                            )}
                          </td>
                          <td className="p-4 whitespace-nowrap align-top pt-5">
                            <div className="flex flex-col gap-1.5">
                              <span className={`inline-flex w-max items-center px-2 py-0.5 rounded text-[11px] font-bold tracking-wide ${
                                !l.is_approved 
                                  ? (l.rejection_reason?.includes("BÁO CÁO VI PHẠM") || l.rejection_reason?.includes("BỊ GỠ"))
                                    ? "bg-red-100 text-red-700 border border-red-200"
                                    : "bg-amber-100 text-amber-700 border border-amber-200"
                                  : l.is_hidden 
                                  ? "bg-gray-200 text-gray-600" 
                                  : "bg-emerald-100 text-emerald-700"
                              }`}>
                                {!l.is_approved 
                                  ? (l.rejection_reason?.includes("BÁO CÁO VI PHẠM") || l.rejection_reason?.includes("BỊ GỠ"))
                                    ? "🔒 Bị gỡ do vi phạm" 
                                    : "🔒 Bị ẩn (Chưa duyệt)" 
                                  : l.is_hidden ? "Đã ẩn" : "Công khai"}
                              </span>
                              <span className={`inline-flex w-max items-center px-2 py-0.5 rounded text-[11px] font-bold tracking-wide ${
                                l.is_approved 
                                  ? "bg-blue-100 text-blue-700" 
                                  : l.rejection_reason?.includes("ĐANG KHIẾU NẠI")
                                  ? "bg-purple-100 text-purple-700"
                                  : (l.rejection_reason && (l.rejection_reason.includes("BÁO CÁO VI PHẠM") || l.rejection_reason.includes("BỊ GỠ")))
                                  ? "bg-red-100 text-red-700"
                                  : (l.rejection_reason && !l.rejection_reason.includes("Cảnh báo nghi vấn"))
                                  ? "bg-red-100 text-red-700"
                                  : "bg-amber-100 text-amber-700"
                              }`}>
                                {l.is_approved 
                                  ? "Đã duyệt" 
                                  : l.rejection_reason?.includes("ĐANG KHIẾU NẠI")
                                  ? "Đang khiếu nại"
                                  : (l.rejection_reason && (l.rejection_reason.includes("BÁO CÁO VI PHẠM") || l.rejection_reason.includes("BỊ GỠ")))
                                  ? "Bị gỡ xuống"
                                  : (l.rejection_reason && !l.rejection_reason.includes("Cảnh báo nghi vấn")) 
                                  ? "Không được duyệt" 
                                  : "Đang chờ duyệt"}
                              </span>
                            </div>
                          </td>
                          <td className="p-4 text-sm text-gray-600 whitespace-nowrap align-top pt-5">
                             {l.is_approved 
                               ? "Không có" 
                               : (l.rejection_reason && (l.rejection_reason.includes("BÁO CÁO VI PHẠM") || l.rejection_reason.includes("BỊ GỠ")))
                               ? "Báo cáo vi phạm"
                               : (l.rejection_reason && !l.rejection_reason.includes("Cảnh báo nghi vấn")) 
                               ? "Vi phạm quy định" 
                               : "Cần xem xét"}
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
            </div>

                        {/* Pagination Bar (Phân trang 10 bài/trang, Responsive cho cả Mobile & Desktop) */}
            {total > 0 && (
              <div className="flex flex-col md:flex-row items-center justify-between gap-4 p-4 rounded-2xl border border-gray-200/80 bg-white/80 backdrop-blur-md shadow-xs mt-4">
                <div className="flex flex-wrap items-center gap-3 text-xs sm:text-sm font-semibold text-gray-600">
                  <span>
                    Hiển thị <strong className="text-indigo-600">{Math.min(page * pageSize + 1, total)} - {Math.min((page + 1) * pageSize, total)}</strong> trên tổng số <strong className="text-gray-900">{total}</strong> bài học
                  </span>
                  
                  <div className="flex items-center gap-1.5 text-xs text-gray-500 pl-2 border-l border-gray-200">
                    <span>Số lượng:</span>
                    <select
                      value={pageSize}
                      onChange={(e) => {
                        setPageSize(Number(e.target.value));
                        setPage(0);
                      }}
                      className="px-2 py-1 rounded-lg bg-gray-50 border border-gray-200 text-xs font-bold text-gray-700 focus:bg-white focus:outline-none"
                    >
                      <option value={10}>10 bài / trang</option>
                      <option value={20}>20 bài / trang</option>
                      <option value={50}>50 bài / trang</option>
                    </select>
                  </div>
                </div>

                <div className="flex items-center gap-1.5 overflow-x-auto max-w-full pb-1 sm:pb-0">
                  <button
                    disabled={page === 0}
                    onClick={() => setPage(0)}
                    title="Trang đầu"
                    className="px-2.5 py-1.5 rounded-xl border border-gray-200 bg-white hover:bg-gray-50 text-xs font-bold text-gray-600 disabled:opacity-40 transition-all cursor-pointer shadow-2xs"
                  >
                    «
                  </button>

                  <button
                    disabled={page === 0}
                    onClick={() => setPage(page - 1)}
                    className="p-1.5 sm:px-3 sm:py-1.5 rounded-xl border border-gray-200 bg-white hover:bg-gray-50 text-xs font-bold text-gray-700 disabled:opacity-40 transition-all flex items-center gap-1 cursor-pointer shadow-2xs"
                  >
                    <ChevronLeft className="w-4 h-4" />
                    <span className="hidden sm:inline">Trước</span>
                  </button>

                  <div className="flex items-center gap-1">
                    {Array.from({ length: Math.max(1, Math.min(5, totalPages)) }).map((_, idx) => {
                      let p = idx;
                      if (totalPages > 5) {
                        if (page >= 3 && page < totalPages - 2) {
                          p = page - 2 + idx;
                        } else if (page >= totalPages - 2) {
                          p = totalPages - 5 + idx;
                        }
                      }
                      const isActive = p === page;

                      return (
                        <button
                          key={p}
                          onClick={() => setPage(p)}
                          className={`w-8 h-8 rounded-xl text-xs font-extrabold transition-all cursor-pointer ${
                            isActive
                              ? "bg-indigo-600 text-white shadow-md shadow-indigo-500/25"
                              : "bg-white hover:bg-gray-50 text-gray-700 border border-gray-200"
                          }`}
                        >
                          {p + 1}
                        </button>
                      );
                    })}
                  </div>

                  <button
                    disabled={page >= totalPages - 1}
                    onClick={() => setPage(page + 1)}
                    className="p-1.5 sm:px-3 sm:py-1.5 rounded-xl border border-gray-200 bg-white hover:bg-gray-50 text-xs font-bold text-gray-700 disabled:opacity-40 transition-all flex items-center gap-1 cursor-pointer shadow-2xs"
                  >
                    <span className="hidden sm:inline">Sau</span>
                    <ChevronRight className="w-4 h-4" />
                  </button>

                  <button
                    disabled={page >= totalPages - 1}
                    onClick={() => setPage(totalPages - 1)}
                    title="Trang cuối"
                    className="px-2.5 py-1.5 rounded-xl border border-gray-200 bg-white hover:bg-gray-50 text-xs font-bold text-gray-600 disabled:opacity-40 transition-all cursor-pointer shadow-2xs"
                  >
                    »
                  </button>
                </div>
              </div>
            )}
          </div>
        </>
      )}

      {/* MODAL KHIẾU NẠI / KHÁNG CÁO BÀI HỌC */}
      {appealLesson && (
        <div className="fixed inset-0 z-50 bg-slate-950/60 backdrop-blur-xs flex items-center justify-center p-4 animate-fade-in">
          <div className="bg-white rounded-3xl p-6 max-w-lg w-full shadow-2xl border border-gray-100 space-y-4">
            <div className="flex items-center justify-between border-b border-gray-100 pb-3">
              <h3 className="text-base font-extrabold text-gray-900 flex items-center gap-2">
                📢 {appealLesson.rejection_reason?.includes("BÁO CÁO VI PHẠM") || appealLesson.rejection_reason?.includes("BỊ GỠ")
                  ? "Gửi Đơn Kháng Cáo Gỡ Bài Học Vi Phạm"
                  : "Gửi Đơn Khiếu Nại Phê Duyệt Bài Học"}
              </h3>
              <button
                type="button"
                onClick={() => setAppealLesson(null)}
                className="text-gray-400 hover:text-gray-600 font-bold text-sm cursor-pointer"
              >
                ✕
              </button>
            </div>

            <div className="p-3.5 bg-indigo-50/70 rounded-2xl border border-indigo-100 space-y-1">
              <p className="text-xs font-extrabold text-indigo-900 truncate">
                Bài học: {appealLesson.title}
              </p>
              {appealLesson.rejection_reason && (
                <p className="text-[11px] text-red-600 font-medium line-clamp-2">
                  Lý do bị từ chối / gỡ bài: {appealLesson.rejection_reason}
                </p>
              )}
            </div>

            <form onSubmit={handleSendAppeal} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-gray-800 mb-1.5">
                  Nội dung / Lý do giải trình kháng cáo <span className="text-red-500">*</span>
                </label>
                <textarea
                  required
                  rows={4}
                  value={appealDescription}
                  onChange={(e) => setAppealDescription(e.target.value)}
                  placeholder="Mô tả rõ lý do bạn muốn Ban Quản Trị xem xét lại bài học (Ví dụ: Nội dung hoàn toàn tự sản xuất và có bản quyền, âm thanh chất lượng tốt, không vi phạm các điều khoản cộng đồng, bị người dùng báo cáo spam ác ý...)..."
                  className="w-full p-3 text-xs rounded-xl border border-gray-200 focus:outline-none focus:ring-2 focus:ring-indigo-500 bg-gray-50/50"
                />
              </div>

              <div className="flex items-center justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setAppealLesson(null)}
                  className="px-4 py-2 bg-gray-100 hover:bg-gray-200 text-gray-700 rounded-xl text-xs font-bold transition-all cursor-pointer"
                >
                  Hủy bỏ
                </button>
                <button
                  type="submit"
                  disabled={submittingAppeal}
                  className="px-5 py-2 bg-indigo-600 hover:bg-indigo-700 text-white rounded-xl text-xs font-extrabold transition-all flex items-center gap-1.5 shadow-md cursor-pointer disabled:opacity-60"
                >
                  {submittingAppeal ? "Đang gửi đơn..." : "🚀 Gửi Đơn Kháng Cáo"}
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
