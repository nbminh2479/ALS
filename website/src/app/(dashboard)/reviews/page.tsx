"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import {
  ClipboardCheck,
  CheckCircle2,
  XCircle,
  Play,
  Pause,
  Loader2,
  HelpCircle,
  ChevronDown,
  ChevronUp,
  Sparkles,
  Search,
  CheckSquare,
  Square,
  AlertTriangle,
  RotateCcw,
  RotateCw,
  Clock,
  User,
  Filter,
  Check,
  ChevronLeft,
  ChevronRight,
  MessageSquare,
  ShieldAlert,
  Send,
} from "lucide-react";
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
      .then(({ data }: any) => {
        setQuestions(data || []);
        setLoading(false);
      });
  }, [lessonId]);

  if (loading) {
    return <div className="text-xs text-gray-400 mt-2">Đang tải câu hỏi trắc nghiệm...</div>;
  }

  if (questions.length === 0) {
    return null;
  }

  return (
    <div className="mt-3 bg-indigo-50/40 p-4 rounded-2xl border border-indigo-100/70">
      <button
        type="button"
        onClick={() => setExpanded(!expanded)}
        className="flex items-center justify-between w-full text-xs font-bold text-indigo-700 hover:text-indigo-900 transition-colors focus:outline-none"
      >
        <span className="flex items-center gap-1.5">
          <HelpCircle className="w-4 h-4 text-indigo-500" />
          Bộ câu hỏi Quiz đính kèm ({questions.length} câu)
        </span>
        {expanded ? <ChevronUp className="w-4 h-4 text-indigo-500" /> : <ChevronDown className="w-4 h-4 text-indigo-500" />}
      </button>

      {expanded && (
        <div className="mt-4 space-y-3 divide-y divide-indigo-100/50 animate-scale-in">
          {questions.map((q, idx) => (
            <div key={q.id} className={`pt-3 ${idx === 0 ? "pt-0 border-t-0" : ""}`}>
              <p className="text-xs font-bold text-gray-800 leading-relaxed mb-2">
                Câu {idx + 1}: {q.question_text}
              </p>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 pl-2">
                {q.options.map((opt: string, optIdx: number) => {
                  const isCorrect = q.correct_option_index === optIdx;
                  return (
                    <div
                      key={optIdx}
                      className={`text-xs p-2 rounded-xl border transition-all ${
                        isCorrect
                          ? "bg-emerald-50 border-emerald-200 text-emerald-800 font-bold"
                          : "bg-white border-gray-100 text-gray-600"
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
 * Trang Workbench Duyệt Bài — dành cho Content Reviewer & Admin (Chuẩn YouTube Studio Moderation)
 */
export default function ReviewsPage() {
  const supabase = createClient();
  const { showToast } = useToast();

  const [lessons, setLessons] = useState<any[]>([]);
  const [complaints, setComplaints] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);

  // Tab & Filters
  const [tab, setTab] = useState<"pending" | "clean" | "flagged" | "appeals" | "reviewed">("pending");
  const [search, setSearch] = useState("");

  // Modal State cho Duyệt / Từ chối bài đăng
  const [rejectingLesson, setRejectingLesson] = useState<any>(null);
  const [rejectionReason, setRejectionReason] = useState("");
  const [processing, setProcessing] = useState(false);

  // Modal State cho Phản hồi Khiếu nại từ Tác giả
  const [selectedComplaint, setSelectedComplaint] = useState<any>(null);
  const [complaintResponse, setComplaintResponse] = useState("");

  // Bulk Selection State
  const [selectedIds, setSelectedIds] = useState<string[]>([]);
  const [isBulkProcessing, setIsBulkProcessing] = useState(false);

  // Pagination
  const [page, setPage] = useState(0);
  const [total, setTotal] = useState(0);
  const PAGE_SIZE = 10;

  const { containerRef } = useAnime<HTMLDivElement>({ type: "stagger-fade-up", staggerDelay: 60 });

  // Tải dữ liệu danh sách bài học hoặc khiếu nại
  const fetchLessons = useCallback(async () => {
    setLoading(true);
    const from = page * PAGE_SIZE;
    const to = from + PAGE_SIZE - 1;

    const {
      data: { user },
    } = await supabase.auth.getUser();

    if (tab === "appeals") {
      // Tải danh sách khiếu nại bài học chưa giải quyết
      let complaintQuery = supabase
        .from("complaints")
        .select(
          "*, profiles!complaints_complainant_id_fkey(full_name, username, avatar_url), lessons!complaints_lesson_id_fkey(id, title, description, audio_url, file_path, is_approved, rejection_reason, ai_score)",
          { count: "exact" }
        )
        .order("created_at", { ascending: false })
        .range(from, to);

      if (search) {
        complaintQuery = complaintQuery.ilike("subject", `%${search}%`);
      }

      const { data: complaintData, count: complaintCount } = await complaintQuery;
      setComplaints(complaintData || []);
      setTotal(complaintCount || 0);
      setLoading(false);
      return;
    }

    // Tải danh sách bài học
    let query = supabase
      .from("lessons")
      .select(
        "*, profiles!lessons_creator_id_fkey(full_name, username, avatar_url), topics!lessons_topic_id_fkey(name)",
        { count: "exact" }
      )
      .order("created_at", { ascending: false })
      .range(from, to);

    if (search) {
      query = query.ilike("title", `%${search}%`);
    }

    if (tab === "pending") {
      query = query.eq("is_approved", false);
    } else if (tab === "clean") {
      query = query.eq("is_approved", false).gte("ai_score", 75);
    } else if (tab === "flagged") {
      query = query.eq("is_approved", false).lt("ai_score", 75);
    } else if (tab === "reviewed") {
      query = query.eq("approved_by", user!.id);
    }

    const { data, count } = await query;
    setLessons(data || []);
    setTotal(count || 0);
    setLoading(false);
  }, [tab, page, search, supabase]);

  useEffect(() => {
    fetchLessons();
  }, [fetchLessons]);

  const totalPages = Math.ceil(total / PAGE_SIZE);

  // --- THAO TÁC DUYỆT BÀI ĐƠN LẺ VỚI KHÓA CHỐNG XUNG ĐỘT (CONCURRENT MODERATION LOCK) ---
  async function handleApprove(lessonId: string) {
    setProcessing(true);
    try {
      const {
        data: { user },
      } = await supabase.auth.getUser();

      // 1. KHOÁ LẠC QUAN: Kiểm tra xem bài học đã được ai duyệt trước đó vài giây chưa
      const { data: currentLesson } = await supabase
        .from("lessons")
        .select("is_approved, approved_by, profiles!lessons_approved_by_fkey(full_name, username)")
        .eq("id", lessonId)
        .single();

      if (currentLesson?.is_approved) {
        const reviewerName = (currentLesson.profiles as any)?.full_name || (currentLesson.profiles as any)?.username || "Kiểm duyệt viên khác";
        showToast("warning", `⚠️ Bài học này vừa được ${reviewerName} phê duyệt cách đây vài giây. Hệ thống đã tự động làm mới.`);
        fetchLessons();
        return;
      }

      // 2. Cập nhật có điều kiện .eq("is_approved", false) để đảm bảo tính nguyên tố (Atomic update)
      const { error } = await supabase
        .from("lessons")
        .update({
          is_approved: true,
          approved_by: user?.id,
          rejection_reason: null,
        })
        .eq("id", lessonId)
        .eq("is_approved", false);

      if (error) throw error;

      showToast("success", "Đã phê duyệt bài học thành công!");
      fetchLessons();
    } catch (err: any) {
      showToast("error", err.message || "Lỗi phê duyệt bài học");
    } finally {
      setProcessing(false);
    }
  }

  // --- THAO TÁC TỪ CHỐI BÀI ĐĂNG VỚI KHÓA NGUYÊN TỐ ---
  async function handleConfirmReject() {
    if (!rejectingLesson || !rejectionReason.trim()) {
      showToast("warning", "Vui lòng nhập lý do từ chối!");
      return;
    }

    setProcessing(true);
    try {
      // 1. Kiểm tra trạng thái nguyên tố trước khi từ chối
      const { data: currentLesson } = await supabase
        .from("lessons")
        .select("is_approved, approved_by, profiles!lessons_approved_by_fkey(full_name)")
        .eq("id", rejectingLesson.id)
        .single();

      if (currentLesson?.is_approved) {
        const reviewerName = (currentLesson.profiles as any)?.full_name || "Kiểm duyệt viên khác";
        showToast("warning", `⚠️ Bài học này đã được ${reviewerName} phê duyệt trước đó.`);
        setRejectingLesson(null);
        fetchLessons();
        return;
      }

      const { error } = await supabase
        .from("lessons")
        .update({
          is_approved: false,
          rejection_reason: rejectionReason.trim(),
        })
        .eq("id", rejectingLesson.id);

      if (error) throw error;

      showToast("success", "Đã từ chối bài học và gửi phản hồi tới tác giả.");
      setRejectingLesson(null);
      setRejectionReason("");
      fetchLessons();
    } catch (err: any) {
      showToast("error", err.message || "Lỗi từ chối bài học");
    } finally {
      setProcessing(false);
    }
  }

  // --- THAO TÁC DUYỆT HÀNG LOẠT (BULK APPROVE) VỚI KHÓA CHỐNG XUNG ĐỘT ---
  const handleBulkApprove = async () => {
    if (selectedIds.length === 0) return;
    if (!confirm(`Bạn có chắc chắn muốn phê duyệt cùng lúc ${selectedIds.length} bài học đã chọn?`)) return;

    setIsBulkProcessing(true);
    try {
      const {
        data: { user },
      } = await supabase.auth.getUser();

      const { error } = await supabase
        .from("lessons")
        .update({
          is_approved: true,
          approved_by: user?.id,
          rejection_reason: null,
        })
        .in("id", selectedIds)
        .eq("is_approved", false);

      if (error) throw error;

      showToast("success", `Đã duyệt thành công ${selectedIds.length} bài học!`);
      setSelectedIds([]);
      fetchLessons();
    } catch (err: any) {
      showToast("error", err.message || "Lỗi duyệt bài hàng loạt");
    } finally {
      setIsBulkProcessing(false);
    }
  };

  // --- THAO TÁC XỬ LÝ PHẢN HỒI KHIẾU NẠI TỪ TÁC GIẢ BÀI HỌC ---
  async function handleResolveComplaint(action: "resolve" | "dismiss") {
    if (!selectedComplaint || !complaintResponse.trim()) {
      showToast("warning", "Vui lòng nhập lời nhắn phản hồi cho người gửi khiếu nại!");
      return;
    }

    setProcessing(true);
    try {
      const {
        data: { user },
      } = await supabase.auth.getUser();

      if (action === "resolve") {
        // 1. Cập nhật khiếu nại thành 'resolved'
        await supabase
          .from("complaints")
          .update({
            status: "resolved",
            admin_response: complaintResponse.trim(),
            resolved_by: user?.id,
            resolved_at: new Date().toISOString(),
          })
          .eq("id", selectedComplaint.id);

        // 2. Phê duyệt & khôi phục bài học bị khiếu nại
        if (selectedComplaint.lesson_id) {
          await supabase
            .from("lessons")
            .update({
              is_approved: true,
              is_hidden: false,
              approved_by: user?.id,
              rejection_reason: null,
              purge_status: "none",
              scheduled_purge_at: null,
            })
            .eq("id", selectedComplaint.lesson_id);
        }

        // 3. Gửi thông báo cho tác giả bài học (Chỉ xem, không điều hướng)
        if (selectedComplaint.complainant_id) {
          try {
            await supabase.from("notifications").insert({
              user_id: selectedComplaint.complainant_id,
              type: "complaint_response",
              title: "🎉 Khiếu nại bài học đã được chấp thuận",
              body: `Bài học "${selectedComplaint.lessons?.title || "Audio"}" của bạn đã được Ban Quản Trị xem xét lại và khôi phục thành công trên nền tảng. ${complaintResponse.trim() ? `Phản hồi: "${complaintResponse.trim()}"` : ""}`,
              data: { is_report_result: true, non_clickable: true, is_clickable: false, lesson_id: selectedComplaint.lesson_id, complaint_id: selectedComplaint.id },
              is_read: false,
            });
          } catch (notifErr) {
            console.error("Error sending appeal resolved notif:", notifErr);
          }
        }

        showToast("success", "🎉 Đã chấp nhận khiếu nại & phê duyệt lại bài học!");
      } else {
        // Bác bỏ khiếu nại
        await supabase
          .from("complaints")
          .update({
            status: "dismissed",
            admin_response: complaintResponse.trim(),
            resolved_by: user?.id,
            resolved_at: new Date().toISOString(),
          })
          .eq("id", selectedComplaint.id);

        // Bác bỏ khiếu nại -> Mở lại đếm ngược ân hạn cuối cùng (24h) trước khi tiêu hủy file
        if (selectedComplaint.lesson_id) {
          const finalPurgeDate = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString();
          await supabase
            .from("lessons")
            .update({
              purge_status: "pending_grace",
              scheduled_purge_at: finalPurgeDate,
            })
            .eq("id", selectedComplaint.lesson_id);
        }

        // Gửi thông báo từ chối khiếu nại cho tác giả (Chỉ xem, không điều hướng)
        if (selectedComplaint.complainant_id) {
          try {
            await supabase.from("notifications").insert({
              user_id: selectedComplaint.complainant_id,
              type: "complaint_response",
              title: "❌ Khiếu nại bài học đã bị từ chối",
              body: `Đơn khiếu nại cho bài học "${selectedComplaint.lessons?.title || "Audio"}" đã bị từ chối. ${complaintResponse.trim() ? `Lý do: "${complaintResponse.trim()}"` : ""}`,
              data: { is_report_result: true, non_clickable: true, is_clickable: false, lesson_id: selectedComplaint.lesson_id, complaint_id: selectedComplaint.id },
              is_read: false,
            });
          } catch (notifErr) {
            console.error("Error sending appeal dismissed notif:", notifErr);
          }
        }

        showToast("info", "Đã bác bỏ khiếu nại của tác giả.");
      }

      setSelectedComplaint(null);
      setComplaintResponse("");
      fetchLessons();
    } catch (err: any) {
      showToast("error", err.message || "Lỗi xử lý khiếu nại");
    } finally {
      setProcessing(false);
    }
  }

  const toggleSelectAll = () => {
    if (selectedIds.length === lessons.length) {
      setSelectedIds([]);
    } else {
      setSelectedIds(lessons.map((l) => l.id));
    }
  };

  const toggleSelectOne = (id: string) => {
    setSelectedIds((prev) =>
      prev.includes(id) ? prev.filter((item) => item !== id) : [...prev, id]
    );
  };

  const quickRejectionReasons = [
    "Mô tả bài học quá ngắn hoặc thiếu thông tin cần thiết.",
    "Chất lượng âm thanh quá rè, nhiễu nền lớn ảnh hưởng trải nghiệm nghe.",
    "Nội dung audio chứa thông tin không phù hợp hoặc vi phạm Quy tắc ứng xử.",
    "Tiêu đề không đúng định dạng chuẩn hệ thống.",
  ];

  return (
    <div className="space-y-6 animate-fade-in pb-12">
      {/* Header & Title */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl lg:text-3xl font-extrabold text-gray-900 drop-shadow-sm flex items-center gap-2">
            <ClipboardCheck className="w-7 h-7 text-indigo-600" /> Workbench Duyệt Bài Học
          </h1>
          <p className="text-sm text-gray-500 mt-1">
            Bàn làm việc kiểm duyệt nội dung chuyên nghiệp dành cho Content Reviewer & Admin
          </p>
        </div>

        {/* Nút Duyệt Hàng Loạt (Bulk Approve) */}
        {tab !== "appeals" && selectedIds.length > 0 && (
          <button
            onClick={handleBulkApprove}
            disabled={isBulkProcessing}
            className="inline-flex items-center gap-2 px-5 py-2.5 rounded-2xl bg-emerald-600 text-white text-xs font-bold hover:bg-emerald-700 transition-all shadow-lg shadow-emerald-600/20"
          >
            <CheckCircle2 className="w-4 h-4" /> Phê duyệt {selectedIds.length} bài đã chọn
          </button>
        )}
      </div>

      {/* Filter Tabs & Search Bar */}
      <div className="flex flex-col md:flex-row md:items-center justify-between gap-4 bg-white p-4 rounded-3xl border border-gray-100 shadow-sm">
        <div className="flex items-center gap-1.5 overflow-x-auto scrollbar-none">
          <button
            onClick={() => { setTab("pending"); setPage(0); }}
            className={`px-4 py-2.5 rounded-2xl text-xs font-bold transition-all whitespace-nowrap ${
              tab === "pending"
                ? "bg-indigo-600 text-white shadow-md shadow-indigo-600/20"
                : "bg-gray-50 text-gray-600 hover:bg-gray-100"
            }`}
          >
            Tất cả bài chờ ({tab === "pending" ? total : "..."})
          </button>

          <button
            onClick={() => { setTab("clean"); setPage(0); }}
            className={`px-4 py-2.5 rounded-2xl text-xs font-bold transition-all whitespace-nowrap flex items-center gap-1.5 ${
              tab === "clean"
                ? "bg-emerald-600 text-white shadow-md shadow-emerald-600/20"
                : "bg-gray-50 text-gray-600 hover:bg-gray-100"
            }`}
          >
            <Sparkles className="w-3.5 h-3.5 text-amber-300" /> AI An toàn (≥ 75đ)
          </button>

          <button
            onClick={() => { setTab("flagged"); setPage(0); }}
            className={`px-4 py-2.5 rounded-2xl text-xs font-bold transition-all whitespace-nowrap flex items-center gap-1.5 ${
              tab === "flagged"
                ? "bg-amber-600 text-white shadow-md shadow-amber-600/20"
                : "bg-gray-50 text-gray-600 hover:bg-gray-100"
            }`}
          >
            <AlertTriangle className="w-3.5 h-3.5" /> AI Cần xem xét (30-74đ)
          </button>

          <button
            onClick={() => { setTab("appeals"); setPage(0); }}
            className={`px-4 py-2.5 rounded-2xl text-xs font-bold transition-all whitespace-nowrap flex items-center gap-1.5 ${
              tab === "appeals"
                ? "bg-red-600 text-white shadow-md shadow-red-600/20"
                : "bg-red-50 text-red-700 hover:bg-red-100 border border-red-100"
            }`}
          >
            <ShieldAlert className="w-3.5 h-3.5" /> Khiếu nại Bài học ({tab === "appeals" ? total : "..."})
          </button>

          <button
            onClick={() => { setTab("reviewed"); setPage(0); }}
            className={`px-4 py-2.5 rounded-2xl text-xs font-bold transition-all whitespace-nowrap ${
              tab === "reviewed"
                ? "bg-gray-900 text-white shadow-md"
                : "bg-gray-50 text-gray-600 hover:bg-gray-100"
            }`}
          >
            Lịch sử tôi đã duyệt
          </button>
        </div>

        {/* Search Input */}
        <div className="relative min-w-[220px]">
          <Search className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" />
          <input
            type="text"
            placeholder={tab === "appeals" ? "Tìm khiếu nại..." : "Tìm bài học..."}
            value={search}
            onChange={(e) => { setSearch(e.target.value); setPage(0); }}
            className="w-full pl-10 pr-4 py-2.5 text-xs rounded-2xl border border-gray-200 bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500"
          />
        </div>
      </div>

      {/* TAB 4: PHẢN HỒI KHIẾU NẠI TỪ TÁC GIẢ BÀI HỌC (APPEALS TAB) */}
      {tab === "appeals" ? (
        <div ref={containerRef} className="space-y-6">
          {loading ? (
            Array.from({ length: 2 }).map((_, i) => (
              <div key={i} className="p-6 rounded-3xl bg-white border border-gray-100 space-y-4">
                <div className="skeleton h-6 w-64" />
                <div className="skeleton h-20 w-full rounded-2xl" />
              </div>
            ))
          ) : complaints.length === 0 ? (
            <div className="text-center py-16 bg-white rounded-3xl border border-gray-100 shadow-sm">
              <ShieldAlert className="w-14 h-14 text-indigo-200 mx-auto mb-3" />
              <p className="text-gray-600 font-bold text-base">Không có khiếu nại bài học nào!</p>
              <p className="text-xs text-gray-400 mt-1">Các tác giả hiện tại không có khiếu nại về lý do từ chối bài.</p>
            </div>
          ) : (
            complaints.map((c) => {
              const complainantName = c.profiles?.full_name || c.profiles?.username || "Tác giả bài học";
              const lessonInfo = c.lessons || {};

              return (
                <div
                  key={c.id}
                  className="p-6 sm:p-8 rounded-3xl bg-white border border-red-100 shadow-sm transition-all hover:shadow-md flex flex-col gap-5"
                >
                  <div className="flex flex-col sm:flex-row sm:items-start justify-between gap-4 border-b border-gray-100 pb-4">
                    <div className="flex items-start gap-3">
                      <div className="w-10 h-10 rounded-full bg-red-100 text-red-700 flex items-center justify-center font-bold text-sm flex-shrink-0">
                        {c.profiles?.avatar_url ? (
                          <img src={c.profiles.avatar_url} className="w-full h-full object-cover rounded-full" />
                        ) : (
                          complainantName.charAt(0).toUpperCase()
                        )}
                      </div>
                      <div>
                        <span className="inline-block px-2.5 py-0.5 bg-red-50 text-red-700 rounded-md text-[11px] font-bold mb-1 border border-red-100">
                          Khiếu nại lý do từ chối bài
                        </span>
                        <h2 className="text-lg font-extrabold text-gray-900">{c.subject}</h2>
                        <p className="text-xs text-gray-500 mt-0.5">
                          Tác giả: <strong className="text-gray-800">{complainantName}</strong> · {formatDateTime(c.created_at)}
                        </p>
                      </div>
                    </div>

                    <span className={`text-xs font-bold px-3 py-1 rounded-full ${c.status === 'pending' ? 'bg-amber-100 text-amber-800' : c.status === 'resolved' ? 'bg-emerald-100 text-emerald-800' : 'bg-gray-100 text-gray-700'}`}>
                      {c.status === 'pending' ? 'Chờ xử lý' : c.status === 'resolved' ? 'Đã duyệt lại' : 'Đã bác bỏ'}
                    </span>
                  </div>

                  {/* Nội dung khiếu nại của Tác giả */}
                  <div className="p-4 rounded-2xl bg-amber-50/60 border border-amber-100 text-xs text-amber-950 space-y-1">
                    <p className="font-bold flex items-center gap-1 text-amber-900">
                      <MessageSquare className="w-4 h-4 text-amber-600" /> Nội dung giải trình từ tác giả:
                    </p>
                    <p className="leading-relaxed pl-5 font-medium">{c.description}</p>
                  </div>

                  {/* Bài học bị khiếu nại */}
                  {lessonInfo.title && (
                    <div className="p-4 rounded-2xl bg-gray-50 border border-gray-100 space-y-3">
                      <p className="text-xs font-bold text-gray-900">📌 Bài học bị từ chối trước đó: {lessonInfo.title}</p>
                      {lessonInfo.rejection_reason && (
                        <p className="text-xs text-red-600 bg-red-50 p-2.5 rounded-xl border border-red-100">
                          Lý do từ chối ban đầu: {lessonInfo.rejection_reason}
                        </p>
                      )}
                      {/* Player Audio nghe kiểm tra */}
                      <audio
                        controls
                        src={
                          lessonInfo.audio_url ||
                          (lessonInfo.file_path ? supabase.storage.from("audio-lessons").getPublicUrl(lessonInfo.file_path).data.publicUrl : "")
                        }
                        className="w-full h-10 outline-none rounded-xl"
                      />
                    </div>
                  )}

                  {/* Phản hồi đã có (nếu đã xử lý) */}
                  {c.admin_response && (
                    <div className="p-4 rounded-2xl bg-indigo-50/60 border border-indigo-100 text-xs text-indigo-950 space-y-1">
                      <p className="font-bold text-indigo-900">Phản hồi từ Kiểm duyệt viên:</p>
                      <p className="leading-relaxed pl-3 font-medium">{c.admin_response}</p>
                    </div>
                  )}

                  {/* Action Button xử lý khiếu nại */}
                  {c.status === "pending" && (
                    <div className="flex justify-end pt-2 border-t border-gray-100">
                      <button
                        onClick={() => { setSelectedComplaint(c); setComplaintResponse(""); }}
                        className="px-5 py-2.5 bg-indigo-600 text-white rounded-xl text-xs font-bold hover:bg-indigo-700 transition-all shadow-md shadow-indigo-600/20 flex items-center gap-1.5"
                      >
                        <MessageSquare className="w-4 h-4" /> Phản hồi & Xử lý Khiếu nại
                      </button>
                    </div>
                  )}
                </div>
              );
            })
          )}
        </div>
      ) : (
        /* MAIN MODERATION CARDS GRID (LESSONS PENDING / CLEAN / FLAGGED / REVIEWED) */
        <div className="space-y-6">
          {/* Select All Checkbox Bar */}
          {tab === "pending" && lessons.length > 0 && (
            <div className="flex items-center justify-between px-4 py-2 bg-indigo-50/40 rounded-2xl border border-indigo-100/60 text-xs font-bold text-indigo-900">
              <button onClick={toggleSelectAll} className="flex items-center gap-2 hover:text-indigo-700 transition-colors">
                {selectedIds.length === lessons.length ? (
                  <CheckSquare className="w-4 h-4 text-indigo-600" />
                ) : (
                  <Square className="w-4 h-4 text-gray-400" />
                )}
                <span>Chọn tất cả {lessons.length} bài học trên trang này</span>
              </button>
              <span>Đã chọn: {selectedIds.length} bài</span>
            </div>
          )}

          <div ref={containerRef} className="space-y-6">
            {loading ? (
              Array.from({ length: 3 }).map((_, i) => (
                <div key={i} className="p-6 rounded-3xl bg-white border border-gray-100 space-y-4">
                  <div className="skeleton h-6 w-64" />
                  <div className="skeleton h-20 w-full rounded-2xl" />
                </div>
              ))
            ) : lessons.length === 0 ? (
              <div className="text-center py-16 bg-white rounded-3xl border border-gray-100 shadow-sm">
                <ClipboardCheck className="w-14 h-14 text-indigo-200 mx-auto mb-3" />
                <p className="text-gray-600 font-bold text-base">Hàng chờ kiểm duyệt sạch sẽ!</p>
                <p className="text-xs text-gray-400 mt-1">Không có bài học nào cần duyệt trong mục này.</p>
              </div>
            ) : (
              lessons.map((lesson) => {
                const isSelected = selectedIds.includes(lesson.id);
                const aiScore = lesson.ai_score || 85;

                return (
                  <div
                    key={lesson.id}
                    className={`p-6 sm:p-8 rounded-3xl bg-white border transition-all hover:shadow-md relative flex flex-col gap-5 ${
                      isSelected ? "border-indigo-500 ring-2 ring-indigo-500/20 bg-indigo-50/10" : "border-gray-100"
                    }`}
                  >
                    {/* Header Card Info */}
                    <div className="flex flex-col sm:flex-row sm:items-start justify-between gap-4 border-b border-gray-100 pb-4">
                      <div className="flex items-start gap-3 min-w-0">
                        {tab === "pending" && (
                          <button onClick={() => toggleSelectOne(lesson.id)} className="mt-1 flex-shrink-0 text-indigo-600">
                            {isSelected ? <CheckSquare className="w-5 h-5" /> : <Square className="w-5 h-5 text-gray-300" />}
                          </button>
                        )}

                        <div className="w-10 h-10 rounded-full bg-gradient-to-tr from-indigo-500 to-purple-500 flex items-center justify-center text-white font-bold text-sm flex-shrink-0 border-2 border-white shadow-sm">
                          {lesson.profiles?.avatar_url ? (
                            <img src={lesson.profiles.avatar_url} className="w-full h-full object-cover rounded-full" />
                          ) : (
                            (lesson.profiles?.full_name || lesson.profiles?.username || "U").charAt(0).toUpperCase()
                          )}
                        </div>

                        <div className="min-w-0">
                          <div className="inline-block px-2.5 py-0.5 bg-indigo-50 text-indigo-600 rounded-md text-[11px] font-bold mb-1 border border-indigo-100">
                            {lesson.topics?.name || "Chưa phân loại"}
                          </div>
                          <h2 className="text-xl font-extrabold text-gray-900 leading-tight">{lesson.title}</h2>
                          <p className="text-xs text-gray-500 font-medium mt-1">
                            Tác giả: <span className="font-bold text-gray-800">{lesson.profiles?.full_name || lesson.profiles?.username}</span> ·{" "}
                            {formatDateTime(lesson.created_at)}
                          </p>
                        </div>
                      </div>

                      {/* AI Moderation Assessment Badge */}
                      <div className="flex-shrink-0">
                        <div
                          className={`px-3.5 py-2 rounded-2xl border text-xs font-bold flex items-center gap-2 ${
                            aiScore >= 75
                              ? "bg-emerald-50 border-emerald-200 text-emerald-800"
                              : aiScore >= 30
                              ? "bg-amber-50 border-amber-200 text-amber-800"
                              : "bg-red-50 border-red-200 text-red-800"
                          }`}
                        >
                          <Sparkles className="w-4 h-4 text-indigo-500" />
                          <span>Gemini AI: {aiScore}/100 điểm</span>
                        </div>
                      </div>
                    </div>

                    {/* Audio Player Workbench */}
                    <div className="bg-gray-900 p-4 sm:p-5 rounded-2xl text-white shadow-inner flex flex-col gap-3">
                      <div className="flex items-center justify-between text-xs text-gray-300 font-semibold">
                        <span>🎧 Kiểm tra Audio bài nghe</span>
                        <span className="text-[11px] bg-white/10 px-2 py-0.5 rounded">Phát trực tiếp</span>
                      </div>
                      <audio
                        controls
                        src={
                          lesson.audio_url ||
                          (lesson.file_path ? supabase.storage.from("audio-lessons").getPublicUrl(lesson.file_path).data.publicUrl : "")
                        }
                        className="w-full h-10 outline-none rounded-xl"
                      />
                    </div>

                    {/* Mô tả bài học */}
                    <div className="bg-gray-50 p-4 rounded-2xl border border-gray-100 text-xs text-gray-700 leading-relaxed whitespace-pre-wrap">
                      <p className="font-bold text-gray-900 mb-1">Mô tả bài đăng:</p>
                      {lesson.description || <span className="italic text-gray-400">Không có mô tả.</span>}
                    </div>

                    {/* Xem trước Quiz kiểm tra đính kèm */}
                    <LessonQuizReview lessonId={lesson.id} />

                    {/* Phản hồi từ chối trước đó (nếu có) */}
                    {lesson.rejection_reason && (
                      <div className="p-3.5 rounded-2xl bg-red-50 border border-red-100 text-xs text-red-700">
                        <p className="font-bold">Lý do chưa được duyệt trước đó:</p>
                        <p className="mt-0.5">{lesson.rejection_reason}</p>
                      </div>
                    )}

                    {/* Action Buttons Workbench */}
                    {tab === "pending" || tab === "clean" || tab === "flagged" ? (
                      <div className="flex flex-wrap items-center justify-end gap-3 pt-3 border-t border-gray-100">
                        <button
                          onClick={() => setRejectingLesson(lesson)}
                          disabled={processing}
                          className="px-5 py-2.5 rounded-xl border border-red-200 text-red-600 bg-red-50 hover:bg-red-100 text-xs font-bold transition-all flex items-center gap-1.5"
                        >
                          <XCircle className="w-4 h-4" /> Từ chối duyệt
                        </button>

                        <button
                          onClick={() => handleApprove(lesson.id)}
                          disabled={processing}
                          className="px-6 py-2.5 rounded-xl bg-emerald-600 text-white hover:bg-emerald-700 text-xs font-bold transition-all shadow-md shadow-emerald-600/20 flex items-center gap-1.5"
                        >
                          <CheckCircle2 className="w-4 h-4" /> Phê duyệt xuất bản
                        </button>
                      </div>
                    ) : (
                      <div className="flex justify-end pt-2">
                        <span className="text-xs font-bold text-emerald-700 bg-emerald-50 border border-emerald-100 px-3 py-1.5 rounded-xl flex items-center gap-1">
                          <CheckCircle2 className="w-4 h-4 text-emerald-600" /> Bài học đã xuất bản thành công
                        </span>
                      </div>
                    )}
                  </div>
                );
              })
            )}
          </div>
        </div>
      )}

      {/* Pagination Bar */}
      {totalPages > 1 && (
        <div className="flex items-center justify-between px-6 py-4 rounded-3xl bg-white border border-gray-100 shadow-sm">
          <p className="text-xs sm:text-sm font-semibold text-gray-600">
            Trang {page + 1} / {totalPages} (Tổng {total} mục)
          </p>
          <div className="flex items-center gap-2">
            <button
              disabled={page === 0}
              onClick={() => setPage(page - 1)}
              className="p-2 rounded-xl border border-gray-200 bg-white hover:bg-gray-50 disabled:opacity-40 transition-all shadow-xs"
            >
              <ChevronLeft className="w-4 h-4" />
            </button>
            <span className="text-xs font-bold px-3 py-1 bg-white border border-gray-200 rounded-xl text-indigo-600">
              {page + 1}
            </span>
            <button
              disabled={page >= totalPages - 1}
              onClick={() => setPage(page + 1)}
              className="p-2 rounded-xl border border-gray-200 bg-white hover:bg-gray-50 disabled:opacity-40 transition-all shadow-xs"
            >
              <ChevronRight className="w-4 h-4" />
            </button>
          </div>
        </div>
      )}

      {/* MODAL TỪ CHỐI BÀI ĐĂNG */}
      {rejectingLesson && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-gray-900/60 backdrop-blur-xs animate-fade-in"
          onClick={() => setRejectingLesson(null)}
        >
          <div
            className="bg-white rounded-3xl shadow-2xl p-6 sm:p-8 w-full max-w-md animate-scale-in space-y-4"
            onClick={(e) => e.stopPropagation()}
          >
            <h3 className="text-lg font-extrabold text-gray-900 flex items-center gap-2">
              <XCircle className="w-5 h-5 text-red-600" /> Từ chối duyệt bài học
            </h3>

            <p className="text-xs text-gray-500">
              Nhập lý do chi tiết hoặc chọn lý do mẫu dưới đây để gửi phản hồi cho tác giả bài học:
            </p>

            {/* Quick Reason Presets */}
            <div className="space-y-1.5">
              <p className="text-[11px] font-bold text-gray-700">Lý do gợi ý nhanh:</p>
              {quickRejectionReasons.map((r, i) => (
                <button
                  key={i}
                  type="button"
                  onClick={() => setRejectionReason(r)}
                  className="w-full text-left text-[11px] p-2 rounded-xl bg-gray-50 hover:bg-indigo-50 hover:text-indigo-700 border border-gray-200 transition-colors font-medium"
                >
                  • {r}
                </button>
              ))}
            </div>

            <div>
              <label className="block text-xs font-bold text-gray-700 mb-1">Nội dung phản hồi từ chối</label>
              <textarea
                rows={3}
                value={rejectionReason}
                onChange={(e) => setRejectionReason(e.target.value)}
                placeholder="Nhập lý do chi tiết..."
                className="w-full px-3.5 py-2.5 text-xs rounded-xl border border-gray-200 focus:outline-none focus:ring-2 focus:ring-red-500 bg-gray-50"
              />
            </div>

            <div className="flex gap-3 pt-2">
              <button
                type="button"
                onClick={() => setRejectingLesson(null)}
                className="flex-1 py-2.5 text-xs font-bold rounded-xl border border-gray-200 text-gray-600 hover:bg-gray-50"
              >
                Hủy bỏ
              </button>
              <button
                type="button"
                onClick={handleConfirmReject}
                disabled={processing || !rejectionReason.trim()}
                className="flex-1 py-2.5 text-xs font-bold rounded-xl text-white bg-red-600 hover:bg-red-700 shadow-md shadow-red-600/20 disabled:opacity-50"
              >
                Xác nhận từ chối
              </button>
            </div>
          </div>
        </div>
      )}

      {/* MODAL PHẢN HỒI KHIẾU NẠI TỪ TÁC GIẢ BÀI HỌC */}
      {selectedComplaint && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-gray-900/60 backdrop-blur-xs animate-fade-in"
          onClick={() => setSelectedComplaint(null)}
        >
          <div
            className="bg-white rounded-3xl shadow-2xl p-6 sm:p-8 w-full max-w-lg animate-scale-in space-y-4"
            onClick={(e) => e.stopPropagation()}
          >
            <h3 className="text-lg font-extrabold text-gray-900 flex items-center gap-2">
              <MessageSquare className="w-5 h-5 text-indigo-600" /> Phản hồi Khiếu nại từ Tác giả
            </h3>

            <div className="p-3 bg-amber-50 border border-amber-100 rounded-2xl text-xs space-y-1">
              <p className="font-bold text-amber-900">Khiếu nại: {selectedComplaint.subject}</p>
              <p className="text-amber-800">{selectedComplaint.description}</p>
            </div>

            <div>
              <label className="block text-xs font-bold text-gray-700 mb-1">
                Lời nhắn phản hồi tới Tác giả bài học *
              </label>
              <textarea
                rows={4}
                value={complaintResponse}
                onChange={(e) => setComplaintResponse(e.target.value)}
                placeholder="Nhập nội dung giải thích hoặc lý do quyết định lại..."
                className="w-full px-3.5 py-2.5 text-xs rounded-xl border border-gray-200 focus:outline-none focus:ring-2 focus:ring-indigo-500 bg-gray-50"
              />
            </div>

            <div className="flex flex-col sm:flex-row gap-2 pt-2">
              <button
                type="button"
                onClick={() => handleResolveComplaint("dismiss")}
                disabled={processing || !complaintResponse.trim()}
                className="flex-1 py-2.5 text-xs font-bold rounded-xl border border-red-200 text-red-600 bg-red-50 hover:bg-red-100 transition-colors disabled:opacity-50"
              >
                🔴 Bác bỏ khiếu nại
              </button>
              <button
                type="button"
                onClick={() => handleResolveComplaint("resolve")}
                disabled={processing || !complaintResponse.trim()}
                className="flex-1 py-2.5 text-xs font-bold rounded-xl text-white bg-emerald-600 hover:bg-emerald-700 shadow-md shadow-emerald-600/20 transition-colors disabled:opacity-50"
              >
                🟢 Chấp nhận & Phê duyệt bài
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
