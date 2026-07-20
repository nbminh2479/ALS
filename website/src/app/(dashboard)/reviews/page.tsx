"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { ClipboardCheck, CheckCircle, XCircle, Play, Loader2, Info, HelpCircle, ChevronDown, ChevronUp } from "lucide-react";
import { formatDateTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";
import { useAnime } from "@/hooks/useAnime";

/**
 * Component hiển thị thông tin bài trắc nghiệm đính kèm bài học để reviewer duyệt
 */
function LessonQuizReview({ lessonId }: { lessonId: string }) {
  const supabase = createClient();
  const [questions, setQuestions] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [expanded, setExpanded] = useState(false);

  useEffect(() => {
    supabase
      .from("quiz_questions")
      .select("*")
      .eq("lesson_id", lessonId)
      .order("order_index")
      .then(({ data }) => {
        setQuestions(data || []);
        setLoading(false);
      });
  }, [lessonId]);

  if (loading) {
    return <div className="text-xs text-gray-400 mt-2">Đang tải câu hỏi trắc nghiệm...</div>;
  }

  if (questions.length === 0) {
    return null; // Không có quiz đính kèm
  }

  return (
    <div className="mt-3 bg-white/50 backdrop-blur-sm p-4 rounded-xl border border-indigo-100 shadow-inner">
      <button
        type="button"
        onClick={() => setExpanded(!expanded)}
        className="flex items-center justify-between w-full text-xs font-bold text-indigo-700 hover:text-indigo-900 transition-colors focus:outline-none"
      >
        <span className="flex items-center gap-1.5">
          <HelpCircle className="w-4 h-4 text-indigo-500" />
          Bài kiểm tra trắc nghiệm đính kèm ({questions.length} câu hỏi)
        </span>
        {expanded ? <ChevronUp className="w-4 h-4 text-indigo-500" /> : <ChevronDown className="w-4 h-4 text-indigo-500" />}
      </button>

      {expanded && (
        <div className="mt-4 space-y-4 divide-y divide-indigo-50/50 animate-scale-in">
          {questions.map((q, idx) => (
            <div key={q.id} className={`pt-3 ${idx === 0 ? "pt-0 border-t-0" : ""}`}>
              <p className="text-xs font-bold text-gray-800 leading-relaxed mb-2">
                Câu {idx + 1}: {q.question_text}
              </p>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 pl-3">
                {q.options.map((opt: string, optIdx: number) => {
                  const isCorrect = q.correct_option_index === optIdx;
                  return (
                    <div
                      key={optIdx}
                      className={`text-xs p-2 rounded-lg border transition-all ${
                        isCorrect
                          ? "bg-emerald-50 border-emerald-200 text-emerald-700 font-semibold"
                          : "bg-white/80 border-gray-100 text-gray-600"
                      }`}
                    >
                      <span className="font-bold mr-1">{String.fromCharCode(65 + optIdx)}.</span>
                      {opt} {isCorrect && "✓"}
                    </div>
                  );
                })}
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}

/**
 * Trang duyệt bài — dành cho Content Reviewer (và Admin)
 */
export default function ReviewsPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [lessons, setLessons] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [loadingMore, setLoadingMore] = useState(false);
  const [tab, setTab] = useState<"pending" | "reviewed">("pending");
  const [selected, setSelected] = useState<any>(null);
  const [rejectionReason, setRejectionReason] = useState("");
  const [processing, setProcessing] = useState(false);
  
  // Phân trang
  const [page, setPage] = useState(0);
  const [hasMore, setHasMore] = useState(true);
  const PAGE_SIZE = 10;

  const { containerRef } = useAnime<HTMLDivElement>({ type: "stagger-fade-up", staggerDelay: 60 });

  const fetchLessons = useCallback(async (isLoadMore = false) => {
    if (!isLoadMore) {
      setLoading(true);
      setPage(0);
    } else {
      setLoadingMore(true);
    }

    const currentPage = isLoadMore ? page + 1 : 0;
    const from = currentPage * PAGE_SIZE;
    const to = from + PAGE_SIZE - 1;

    const { data: { user } } = await supabase.auth.getUser();
    let query = supabase
      .from("lessons")
      .select("*, profiles!lessons_creator_id_fkey(full_name, username, avatar_url), topics!lessons_topic_id_fkey(name)", { count: 'exact' })
      .order("created_at", { ascending: false })
      .range(from, to);

    if (tab === "pending") {
      query = query.eq("is_approved", false);
    } else {
      query = query.eq("approved_by", user!.id);
    }
    
    const { data, count } = await query;
    
    if (isLoadMore) {
      setLessons(prev => [...prev, ...(data || [])]);
    } else {
      setLessons(data || []);
    }
    
    setPage(currentPage);
    setHasMore(count !== null && (from + (data?.length || 0)) < count);
    setLoading(false);
    setLoadingMore(false);
  }, [tab, page]);

  // Khi đổi tab, load lại trang đầu
  useEffect(() => { 
    fetchLessons(false); 
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [tab]);

  const loadMore = () => {
    if (!loadingMore && hasMore) {
      fetchLessons(true);
    }
  };

  async function handleApprove(lessonId: string) {
    setProcessing(true);
    const { data: { user } } = await supabase.auth.getUser();
    const { error } = await supabase
      .from("lessons")
      .update({ is_approved: true, approved_by: user!.id, approved_at: new Date().toISOString() })
      .eq("id", lessonId);
      
    if (error) {
      showToast("error", error.message);
    } else { 
      showToast("success", "Đã duyệt bài học"); 
      setSelected(null); 
      // Xóa bài vừa duyệt khỏi danh sách hiện tại để không phải load lại từ đầu
      setLessons(prev => prev.filter(l => l.id !== lessonId));
    }
    setProcessing(false);
  }

  async function handleReject(lessonId: string) {
    if (!rejectionReason.trim()) { showToast("warning", "Vui lòng nhập lý do từ chối"); return; }
    setProcessing(true);
    const { error } = await supabase
      .from("lessons")
      .update({ rejection_reason: rejectionReason })
      .eq("id", lessonId);

    // Tạo notification cho creator
    const lesson = lessons.find((l) => l.id === lessonId);
    if (lesson) {
      await supabase.from("notifications").insert({
        user_id: lesson.creator_id,
        type: "lesson_rejected",
        title: "Bài học bị từ chối",
        body: `"${lesson.title}" bị từ chối. Lý do: ${rejectionReason}`,
        data: { lesson_id: lessonId },
      });
    }

    if (error) {
      showToast("error", error.message);
    } else { 
      showToast("success", "Đã từ chối bài học"); 
      setSelected(null); 
      setRejectionReason(""); 
      // Xóa bài vừa từ chối khỏi danh sách
      setLessons(prev => prev.filter(l => l.id !== lessonId));
    }
    setProcessing(false);
  }

  return (
    <div>
      <div className="mb-8">
        <h1 className="text-3xl font-bold text-gray-900 drop-shadow-sm">Duyệt bài học</h1>
        <p className="text-sm text-gray-500 mt-2">Xem xét và phê duyệt bài học audio từ Content Creator</p>
      </div>

      <div className="flex gap-3 mb-6 p-1 bg-white/40 backdrop-blur-md rounded-xl inline-flex border border-white/50">
        <button onClick={() => setTab("pending")}
          className={`px-5 py-2.5 text-sm font-bold rounded-lg transition-all ${tab === "pending" ? "bg-white text-indigo-700 shadow-sm" : "text-gray-500 hover:text-gray-700"}`}>
          Chờ duyệt
        </button>
        <button onClick={() => setTab("reviewed")}
          className={`px-5 py-2.5 text-sm font-bold rounded-lg transition-all ${tab === "reviewed" ? "bg-white text-indigo-700 shadow-sm" : "text-gray-500 hover:text-gray-700"}`}>
          Đã duyệt
        </button>
      </div>

      <div ref={containerRef} className="space-y-4">
        {loading ? Array.from({ length: 3 }).map((_, i) => (
          <div key={i} className="p-6 rounded-2xl glass border border-white/40">
            <div className="skeleton h-6 w-1/3 mb-3" /><div className="skeleton h-4 w-1/4" />
          </div>
        )) : lessons.length === 0 ? (
          <div className="text-center py-16 glass rounded-2xl border border-white/40">
            <ClipboardCheck className="w-16 h-16 text-indigo-200 mx-auto mb-4" />
            <p className="text-gray-600 font-medium">{tab === "pending" ? "Hiện không có bài nào chờ duyệt." : "Bạn chưa duyệt bài học nào."}</p>
          </div>
        ) : lessons.map((l) => (
          <div key={l.id} className="p-6 rounded-2xl glass border border-white/40 hover:shadow-lg transition-all">
            <div className="flex flex-col md:flex-row md:items-start justify-between gap-4 mb-4">
              <div className="flex gap-4">
                <div className="w-12 h-12 rounded-full flex items-center justify-center text-white font-bold flex-shrink-0 bg-gradient-to-br from-indigo-500 to-purple-600 shadow-inner">
                  {l.profiles?.full_name?.charAt(0) || l.profiles?.username?.charAt(0) || "U"}
                </div>
                <div>
                  <h3 className="text-xl font-bold text-gray-900 leading-tight mb-1">{l.title}</h3>
                  <div className="flex items-center gap-2 flex-wrap text-xs text-gray-500">
                    <span className="font-semibold text-gray-700">{l.profiles?.full_name || l.profiles?.username}</span>
                    <span>•</span>
                    <span className="bg-white/60 px-2 py-0.5 rounded-md">{l.topics?.name || "—"}</span>
                    <span>•</span>
                    <span>{formatDateTime(l.created_at)}</span>
                  </div>
                </div>
              </div>
              <span className={`text-xs font-bold px-3 py-1.5 rounded-full uppercase tracking-wider self-start flex-shrink-0 ${l.is_approved ? "bg-emerald-100/80 text-emerald-700" : "bg-amber-100/80 text-amber-700"}`}>
                {l.is_approved ? "Đã duyệt" : "Chờ duyệt"}
              </span>
            </div>

            {l.description && (
              <div className="mb-4 p-4 bg-white/40 rounded-xl border border-white/50">
                <p className="text-sm text-gray-700 leading-relaxed">{l.description}</p>
              </div>
            )}

            {/* Audio player */}
            {l.audio_url && (
              <div className="mb-4 bg-white/60 p-2 rounded-xl border border-white/60 shadow-sm">
                <audio controls className="w-full h-10" preload="none" style={{ borderRadius: "8px" }}>
                  <source src={l.audio_url} />
                </audio>
              </div>
            )}

            {/* Bài kiểm tra trắc nghiệm (nếu có) */}
            <LessonQuizReview lessonId={l.id} />

            {/* Rejection reason hiển thị */}
            {l.rejection_reason && (
              <div className="mb-4 p-4 rounded-xl border border-red-100 bg-red-50/80 backdrop-blur-sm flex gap-3 items-start">
                <Info className="w-5 h-5 text-red-500 flex-shrink-0 mt-0.5" />
                <div>
                  <p className="text-xs font-bold text-red-800 mb-1">Lý do từ chối:</p>
                  <p className="text-sm text-red-700">{l.rejection_reason}</p>
                </div>
              </div>
            )}

            {/* Actions cho bài chờ duyệt */}
            {!l.is_approved && tab === "pending" && (
              <div className="flex flex-wrap gap-3 mt-4 pt-4 border-t border-white/50">
                <button onClick={() => handleApprove(l.id)} disabled={processing}
                  className="flex-1 sm:flex-none inline-flex items-center justify-center gap-2 px-6 py-2.5 text-sm font-bold rounded-xl bg-emerald-500 text-white hover:bg-emerald-600 disabled:opacity-50 transition-all hover:scale-105 active:scale-95 shadow-md shadow-emerald-500/20">
                  {processing ? <Loader2 className="w-4 h-4 animate-spin" /> : <CheckCircle className="w-4 h-4" />} Duyệt bài
                </button>
                <button onClick={() => setSelected(selected?.id === l.id ? null : l)}
                  className="flex-1 sm:flex-none inline-flex items-center justify-center gap-2 px-6 py-2.5 text-sm font-bold rounded-xl bg-white text-red-600 border border-red-200 hover:bg-red-50 transition-all hover:scale-105 active:scale-95">
                  <XCircle className="w-4 h-4" /> Từ chối
                </button>
              </div>
            )}

            {/* Form lý do từ chối */}
            {selected?.id === l.id && (
              <div className="mt-4 p-4 bg-white/60 rounded-xl border border-red-100 animate-fade-in shadow-inner">
                <label className="block text-sm font-semibold text-gray-800 mb-2">Lý do từ chối <span className="text-red-500">*</span></label>
                <textarea value={rejectionReason} onChange={(e) => setRejectionReason(e.target.value)}
                  placeholder="Ghi rõ lý do bài học không đạt yêu cầu..." rows={3}
                  className="w-full px-4 py-3 text-sm rounded-xl border border-red-200 bg-white focus:outline-none focus:ring-2 focus:ring-red-500 mb-3 transition-all" />
                <div className="flex gap-2">
                  <button onClick={() => handleReject(l.id)} disabled={processing}
                    className="px-5 py-2.5 text-sm font-bold rounded-xl bg-red-600 text-white hover:bg-red-700 disabled:opacity-50 transition-all shadow-md shadow-red-600/20">
                    {processing ? <Loader2 className="w-4 h-4 animate-spin" /> : "Xác nhận từ chối"}
                  </button>
                  <button onClick={() => setSelected(null)}
                    className="px-5 py-2.5 text-sm font-bold rounded-xl bg-white text-gray-600 border border-gray-200 hover:bg-gray-50 transition-all">
                    Hủy
                  </button>
                </div>
              </div>
            )}
          </div>
        ))}
      </div>

      {hasMore && lessons.length > 0 && !loading && (
        <div className="mt-8 text-center animate-fade-in">
          <button
            onClick={loadMore}
            disabled={loadingMore}
            className="inline-flex items-center justify-center gap-2 px-8 py-3 text-sm font-bold rounded-xl bg-white/60 text-indigo-700 hover:bg-white/80 transition-all border border-indigo-200 shadow-sm hover:shadow-md disabled:opacity-50 glass"
          >
            {loadingMore ? <Loader2 className="w-5 h-5 animate-spin" /> : null}
            {loadingMore ? "Đang tải..." : "Tải thêm bài học"}
          </button>
        </div>
      )}
    </div>
  );
}
