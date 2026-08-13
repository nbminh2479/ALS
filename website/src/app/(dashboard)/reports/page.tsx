"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import {
  Flag,
  MessageSquare,
  CheckCircle,
  XCircle,
  Sparkles,
  ShieldAlert,
  Bot,
  Zap,
  RefreshCw,
  Sliders,
  AlertCircle,
  ChevronLeft,
  ChevronRight
} from "lucide-react";
import { formatDateTime, formatStatus } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";

interface AIResult {
  Comment: string;
  Assess: string;
  Reason: string;
  Score: number;
}

interface CommentReport {
  id: string;
  comment_id: string;
  reporter_id: string;
  reason: string;
  status: string;
  created_at: string;
  ai_result?: AIResult | null;
  ai_processed_at?: string | null;
  action_taken?: string | null;
  reporter?: { full_name?: string; username?: string };
  comment?: {
    id: string;
    content: string;
    is_deleted: boolean;
    user_id: string;
    author?: { full_name?: string; username?: string; role?: string };
    lesson?: { title?: string };
  };
}

export default function ReportsPage() {
  const supabase = createClient();
  const { showToast } = useToast();

  const [activeTab, setActiveTab] = useState<"comments" | "lessons">("comments");
  const [statusFilter, setStatusFilter] = useState("pending");
  const [loading, setLoading] = useState(true);
  const [page, setPage] = useState(0);
  const [total, setTotal] = useState(0);
  const pageSize = 10;

  // System settings for AI Moderation
  const [aiEnabled, setAiEnabled] = useState(true);
  const [autoEnforce, setAutoEnforce] = useState(false);
  const [reportThreshold, setReportThreshold] = useState(3);
  const [updatingSettings, setUpdatingSettings] = useState(false);

  // Reports data & aggregated counts
  const [commentReports, setCommentReports] = useState<CommentReport[]>([]);
  const [commentReportCounts, setCommentReportCounts] = useState<Record<string, number>>({});
  const [lessonReports, setLessonReports] = useState<any[]>([]);

  // Processing state
  const [processingId, setProcessingId] = useState<string | null>(null);

  // Fetch AI settings from server
  const fetchSettings = useCallback(async () => {
    try {
      const res = await fetch("/api/admin/reports/settings");
      if (res.ok) {
        const data = await res.json();
        setAiEnabled(Boolean(data.enabled));
        setAutoEnforce(Boolean(data.auto_enforce));
        setReportThreshold(Number(data.report_threshold) || 3);
      }
    } catch (e) {
      console.error("Lỗi lấy cấu hình AI:", e);
    }
  }, []);

  // Update AI settings
  const updateAiSetting = async (updates: { enabled?: boolean; auto_enforce?: boolean; report_threshold?: number }) => {
    setUpdatingSettings(true);
    const newEnabled = updates.enabled !== undefined ? updates.enabled : aiEnabled;
    const newAuto = updates.auto_enforce !== undefined ? updates.auto_enforce : autoEnforce;
    const newThreshold = updates.report_threshold !== undefined ? updates.report_threshold : reportThreshold;

    try {
      const res = await fetch("/api/admin/reports/settings", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ enabled: newEnabled, auto_enforce: newAuto, report_threshold: newThreshold }),
      });
      if (res.ok) {
        setAiEnabled(newEnabled);
        setAutoEnforce(newAuto);
        setReportThreshold(newThreshold);
        showToast("success", "Đã cập nhật cài đặt kiểm duyệt AI");
      } else {
        const err = await res.json();
        showToast("error", err.error || "Không thể lưu cài đặt");
      }
    } catch (e: any) {
      showToast("error", e.message || "Lỗi lưu cài đặt");
    } finally {
      setUpdatingSettings(false);
    }
  };

  // Fetch Comment Reports & count duplicates
  const fetchCommentReports = useCallback(async () => {
    setLoading(true);
    try {
      let query = supabase
        .from("comment_reports")
        .select(`
          *,
          reporter:profiles!comment_reports_reporter_id_fkey(full_name, username),
          comment:comments!comment_reports_comment_id_fkey(
            id, content, is_deleted, user_id,
            author:profiles!comments_user_id_fkey(full_name, username, role),
            lesson:comments_lesson_id_fkey(title)
          )
        `, { count: "exact" })
        .order("created_at", { ascending: false });

      if (statusFilter) query = query.eq("status", statusFilter);

      const { data, count, error } = await query.range(page * pageSize, (page + 1) * pageSize - 1);
      if (error) throw error;

      const rawReports = (data as any[]) || [];
      setCommentReports(rawReports);
      setTotal(count || 0);

      // Đếm số lượng lượt báo cáo của từng comment_id
      const countsMap: Record<string, number> = {};
      rawReports.forEach(r => {
        if (r.comment_id) {
          countsMap[r.comment_id] = (countsMap[r.comment_id] || 0) + 1;
        }
      });
      setCommentReportCounts(countsMap);
    } catch (e: any) {
      console.error("Lỗi tải báo cáo bình luận:", e);
    } finally {
      setLoading(false);
    }
  }, [supabase, statusFilter, page]);

  // Fetch Lesson Reports
  const fetchLessonReports = useCallback(async () => {
    setLoading(true);
    try {
      let query = supabase
        .from("reports")
        .select("*, profiles!reports_reporter_id_fkey(full_name, username), lessons!reports_lesson_id_fkey(title, creator_id)", { count: "exact" })
        .order("created_at", { ascending: false });

      if (statusFilter) query = query.eq("status", statusFilter);
      const { data, count, error } = await query.range(page * pageSize, (page + 1) * pageSize - 1);
      if (error) throw error;
      setLessonReports(data || []);
      setTotal(count || 0);
    } catch (e: any) {
      console.error("Lỗi tải báo cáo bài học:", e);
    } finally {
      setLoading(false);
    }
  }, [supabase, statusFilter, page]);

  useEffect(() => {
    fetchSettings();
  }, [fetchSettings]);

  useEffect(() => {
    if (activeTab === "comments") fetchCommentReports();
    else fetchLessonReports();
  }, [activeTab, fetchCommentReports, fetchLessonReports]);

  // Trigger Gemini AI analysis for a comment report
  const handleAnalyzeWithAI = async (reportId: string) => {
    setProcessingId(reportId);
    try {
      const res = await fetch("/api/admin/reports/analyze-comment", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ reportId }),
      });

      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Lỗi phân tích AI");

      if (data.enforced) {
        showToast("success", `AI đã tự động thực thi xử phạt: ${data.action_taken}`);
      } else {
        showToast("success", "Phân tích bằng AI hoàn tất!");
      }
      fetchCommentReports();
    } catch (e: any) {
      showToast("error", e.message || "Không thể phân tích bằng AI");
    } finally {
      setProcessingId(null);
    }
  };

  // Manually enforce penalty for a comment report
  const handleEnforceViolation = async (reportId: string, customResult?: AIResult) => {
    setProcessingId(reportId);
    try {
      const res = await fetch("/api/admin/reports/enforce-violation", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ reportId, customResult }),
      });

      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Lỗi thực thi");

      showToast("success", `Đã xử lý vi phạm: ${data.actionTaken}`);
      fetchCommentReports();
    } catch (e: any) {
      showToast("error", e.message || "Không thể thực thi xử phạt");
    } finally {
      setProcessingId(null);
    }
  };

  // Update comment report status (e.g. Dismiss)
  const updateCommentReportStatus = async (reportId: string, status: string) => {
    const { error } = await supabase
      .from("comment_reports")
      .update({ status, action_taken: status === "dismissed" ? "Bác bỏ báo cáo" : "Đã xử lý" })
      .eq("id", reportId);

    if (error) showToast("error", error.message);
    else {
      showToast("success", "Đã cập nhật trạng thái");
      fetchCommentReports();
    }
  };

  // Hàm gửi thông báo an toàn (Ưu tiên gọi RPC bảo mật để không bị chặn bởi RLS)
  const dispatchNotification = async (payload: {
    userId: string;
    type: string;
    title: string;
    body: string;
    data?: any;
  }) => {
    try {
      const { error: rpcErr } = await supabase.rpc("send_system_notification", {
        p_user_id: payload.userId,
        p_type: payload.type,
        p_title: payload.title,
        p_body: payload.body,
        p_data: payload.data || {},
      });
      if (!rpcErr) return;
    } catch (_) {}

    try {
      await supabase.from("notifications").insert({
        user_id: payload.userId,
        type: payload.type,
        title: payload.title,
        body: payload.body,
        data: payload.data || {},
        is_read: false,
      });
    } catch (err) {
      console.error("Error dispatching notification:", err);
    }
  };

  // Update lesson report status & enforce 7-tier community audio violation penalty
  const updateLessonReportStatus = async (reportItem: any, status: string) => {
    const { data: { user } } = await supabase.auth.getUser();
    const { error } = await supabase
      .from("reports")
      .update({ status, reviewed_by: user?.id, reviewed_at: new Date().toISOString() })
      .eq("id", reportItem.id);

    if (error) {
      showToast("error", error.message);
    } else {
      const lessonTitle = reportItem.lessons?.title || reportItem.title || "Bài học audio";
      const creatorId = reportItem.lessons?.creator_id;
      const reporterId = reportItem.reporter_id;

      if (status === "resolved") {
        // 1. Gỡ bài học vi phạm
        if (reportItem.lesson_id) {
          await supabase
            .from("lessons")
            .update({
              is_approved: false,
              is_hidden: true,
              rejection_reason: `[BỊ GỠ DO BÁO CÁO VI PHẠM]: Bài học đã bị gỡ theo quyết định của Ban Quản Trị sau khi xem xét báo cáo vi phạm.`,
            })
            .eq("id", reportItem.lesson_id);
        }

        // 2. Gửi thông báo kết quả (Chỉ xem, không điều hướng) cho người nộp báo cáo
        if (reporterId) {
          await dispatchNotification({
            userId: reporterId,
            type: "report_result",
            title: "✅ Báo cáo vi phạm của bạn đã được xử lý",
            body: `Cảm ơn bạn đã phản hồi. Báo cáo vi phạm đối với bài học "${lessonTitle}" đã được Ban Quản Trị chấp thuận và xử lý gỡ nội dung.`,
            data: { is_report_result: true, non_clickable: true, is_clickable: false, status: "approved" },
          });
        }

        // 3. Gửi thông báo kết quả (Chỉ xem, không điều hướng) cho Tác giả
        if (creatorId) {
          await dispatchNotification({
            userId: creatorId,
            type: "creator_warning",
            title: "⚠️ Bài học của bạn đã bị gỡ do vi phạm",
            body: `Bài học "${lessonTitle}" đã bị gỡ khỏi hệ thống do vi phạm quy chuẩn nội dung theo báo cáo người dùng.`,
            data: { is_report_result: true, non_clickable: true, is_clickable: false, is_taken_down: true },
          });
        }

        // 4. Kích hoạt Hệ thống 7 Mức Xử phạt Vi phạm Audio trong Lộ trình Cộng đồng
        if (reportItem.lesson_id) {
          try {
            const { data: penaltyRes, error: penaltyErr } = await supabase.rpc("process_community_audio_violation", {
              p_lesson_id: reportItem.lesson_id,
              p_admin_id: user?.id,
              p_reason: `Audio "${lessonTitle}" bị gỡ do vi phạm nội dung`,
            });
            if (penaltyRes?.processed) {
              showToast("info", `⚡ Đã áp dụng xử phạt Mức ${penaltyRes.violation_count}: ${penaltyRes.message}`);
            }
          } catch (pErr) {
            console.error("Penalty RPC error:", pErr);
          }
        }
      } else if (status === "dismissed") {
        // Gửi thông báo bác bỏ báo cáo (Chỉ xem, không điều hướng) cho người nộp báo cáo
        if (reporterId) {
          await dispatchNotification({
            userId: reporterId,
            type: "report_result",
            title: "ℹ️ Phản hồi kết quả báo cáo vi phạm",
            body: `Báo cáo vi phạm của bạn đối với bài học "${lessonTitle}" đã được Ban Quản Trị kiểm tra và không phát hiện vi phạm quy chế.`,
            data: { is_report_result: true, non_clickable: true, is_clickable: false, status: "dismissed" },
          });
        }
      }

      showToast("success", status === "resolved" ? "Đã xử lý vi phạm & gỡ bài học thành công" : "Đã bác bỏ báo cáo");
      fetchLessonReports();
    }
  };

  const statusColors: Record<string, string> = {
    pending: "bg-amber-50 text-amber-700 border-amber-200",
    reviewed: "bg-blue-50 text-blue-700 border-blue-200",
    resolved: "bg-emerald-50 text-emerald-700 border-emerald-200",
    dismissed: "bg-gray-100 text-gray-600 border-gray-200",
  };

  return (
    <div className="max-w-7xl mx-auto pb-12">
      {/* Header */}
      <div className="mb-6 flex flex-col md:flex-row md:items-center justify-between gap-4 bg-white p-6 rounded-2xl border shadow-sm" style={{ borderColor: "var(--border)" }}>
        <div>
          <div className="flex items-center gap-2">
            <h1 className="text-2xl font-extrabold text-gray-900 tracking-tight">Quản lý Báo cáo Vi phạm</h1>
            <span className="px-2.5 py-0.5 rounded-full text-xs font-semibold bg-indigo-50 text-indigo-700 border border-indigo-200 flex items-center gap-1">
              <Bot className="w-3.5 h-3.5" /> AI Integrated
            </span>
          </div>
          <p className="text-sm text-gray-500 mt-1">Kiểm duyệt và xử lý vi phạm quy tắc ứng xử trên toàn bộ hệ thống audio Audify</p>
        </div>

        {/* AI Moderation Admin Settings Controls */}
        <div className="flex flex-wrap items-center gap-4 bg-gray-50 p-3 rounded-xl border border-gray-200">
          {/* Toggle AI Enabled */}
          <div className="flex items-center gap-2.5">
            <Bot className={`w-5 h-5 ${aiEnabled ? "text-indigo-600" : "text-gray-400"}`} />
            <div>
              <span className="text-xs font-bold text-gray-800 block">Kiểm duyệt bằng AI</span>
              <span className="text-[10px] text-gray-500">Phân tích vi phạm qua Gemini</span>
            </div>
            <button
              disabled={updatingSettings}
              onClick={() => updateAiSetting({ enabled: !aiEnabled })}
              className={`relative inline-flex h-6 w-11 items-center rounded-full transition-colors focus:outline-none ${
                aiEnabled ? "bg-indigo-600" : "bg-gray-300"
              }`}
            >
              <span className={`inline-block h-4 w-4 transform rounded-full bg-white transition-transform ${aiEnabled ? "translate-x-6" : "translate-x-1"}`} />
            </button>
          </div>

          <div className="h-8 w-px bg-gray-200 hidden sm:block" />

          {/* Toggle Auto Enforce */}
          <div className="flex items-center gap-2.5">
            <Zap className={`w-5 h-5 ${autoEnforce && aiEnabled ? "text-amber-500 animate-pulse" : "text-gray-400"}`} />
            <div>
              <span className="text-xs font-bold text-gray-800 block">Tự động xử phạt</span>
              <span className="text-[10px] text-gray-500">AI tự xử lý khi vi phạm</span>
            </div>
            <button
              disabled={updatingSettings || !aiEnabled}
              onClick={() => updateAiSetting({ auto_enforce: !autoEnforce })}
              className={`relative inline-flex h-6 w-11 items-center rounded-full transition-colors focus:outline-none ${
                autoEnforce && aiEnabled ? "bg-amber-500" : "bg-gray-300"
              } ${!aiEnabled ? "opacity-50 cursor-not-allowed" : ""}`}
            >
              <span className={`inline-block h-4 w-4 transform rounded-full bg-white transition-transform ${autoEnforce && aiEnabled ? "translate-x-6" : "translate-x-1"}`} />
            </button>
          </div>

          <div className="h-8 w-px bg-gray-200 hidden sm:block" />

          {/* Threshold setting */}
          <div className="flex items-center gap-2.5">
            <Sliders className="w-5 h-5 text-indigo-600" />
            <div>
              <span className="text-xs font-bold text-gray-800 block">Ngưỡng báo cáo AI</span>
              <span className="text-[10px] text-gray-500">Tiết kiệm token API</span>
            </div>
            <select
              value={reportThreshold}
              disabled={updatingSettings || !aiEnabled}
              onChange={(e) => updateAiSetting({ report_threshold: parseInt(e.target.value, 10) })}
              className="text-xs font-bold bg-white border border-gray-300 rounded-lg px-2 py-1 text-gray-800 focus:ring-indigo-500 focus:border-indigo-500 cursor-pointer"
            >
              <option value={1}>1 lượt</option>
              <option value={2}>2 lượt</option>
              <option value={3}>3 lượt (mặc định)</option>
              <option value={5}>5 lượt</option>
              <option value={10}>10 lượt</option>
            </select>
          </div>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex items-center gap-2 mb-4 border-b border-gray-200 pb-2">
        <button
          onClick={() => setActiveTab("comments")}
          className={`flex items-center gap-2 px-4 py-2 text-sm font-bold rounded-xl transition-all ${
            activeTab === "comments"
              ? "bg-indigo-600 text-white shadow-sm"
              : "bg-white text-gray-600 hover:bg-gray-100 border border-gray-200"
          }`}
        >
          <MessageSquare className="w-4 h-4" /> Báo cáo Bình luận
        </button>
        <button
          onClick={() => setActiveTab("lessons")}
          className={`flex items-center gap-2 px-4 py-2 text-sm font-bold rounded-xl transition-all ${
            activeTab === "lessons"
              ? "bg-indigo-600 text-white shadow-sm"
              : "bg-white text-gray-600 hover:bg-gray-100 border border-gray-200"
          }`}
        >
          <Flag className="w-4 h-4" /> Báo cáo Bài học
        </button>
      </div>

      {/* Status Filter Pills */}
      <div className="flex gap-2 mb-6 flex-wrap">
        {[
          { id: "pending", label: "Đang chờ" },
          { id: "resolved", label: "Đã xử lý" },
          { id: "dismissed", label: "Đã bác bỏ" },
          { id: "", label: "Tất cả" },
        ].map((s) => (
          <button
            key={s.id}
            onClick={() => setStatusFilter(s.id)}
            className={`px-3.5 py-1.5 text-xs font-semibold rounded-lg transition-all ${
              statusFilter === s.id
                ? "bg-indigo-100 text-indigo-800 border border-indigo-300"
                : "bg-white text-gray-600 hover:bg-gray-50 border border-gray-200"
            }`}
          >
            {s.label}
          </button>
        ))}
      </div>

      {/* Main List */}
      {loading ? (
        <div className="space-y-4">
          {Array.from({ length: 3 }).map((_, i) => (
            <div key={i} className="p-6 rounded-2xl border bg-white animate-pulse" style={{ borderColor: "var(--border)" }}>
              <div className="h-5 bg-gray-200 rounded w-1/3 mb-3" />
              <div className="h-4 bg-gray-100 rounded w-2/3 mb-2" />
              <div className="h-16 bg-gray-50 rounded w-full" />
            </div>
          ))}
        </div>
      ) : activeTab === "comments" ? (
        /* Comment Reports List */
        commentReports.length === 0 ? (
          <div className="text-center py-16 bg-white rounded-2xl border" style={{ borderColor: "var(--border)" }}>
            <MessageSquare className="w-12 h-12 text-gray-300 mx-auto mb-3" />
            <p className="text-gray-500 font-medium">Không có báo cáo bình luận nào</p>
          </div>
        ) : (
          <div className="space-y-4">
            {commentReports.map((r) => {
              const aiResult = r.ai_result;
              const isProcessing = processingId === r.id;
              const authorRole = r.comment?.author?.role;
              const authorRoleBadge = authorRole === "content_creator" ? "Chủ kênh (Creator)" : "Người dùng";
              const totalReportsCount = commentReportCounts[r.comment_id] || 1;
              const isThresholdMet = totalReportsCount >= reportThreshold;

              return (
                <div key={r.id} className="p-6 rounded-2xl border bg-white shadow-xs hover:shadow-sm transition-shadow" style={{ borderColor: "var(--border)" }}>
                  {/* Top info header */}
                  <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2 mb-3 pb-3 border-b border-gray-100">
                    <div>
                      <div className="flex items-center gap-2 flex-wrap">
                        <span className="text-sm font-bold text-gray-900">
                          Bài học: {r.comment?.lesson?.title || "Không rõ bài học"}
                        </span>
                        <span className={`text-[11px] font-semibold px-2 py-0.5 rounded-full border ${
                          authorRole === "content_creator" ? "bg-purple-50 text-purple-700 border-purple-200" : "bg-gray-100 text-gray-700 border-gray-200"
                        }`}>
                          {authorRoleBadge}
                        </span>
                        <span className={`text-[11px] font-bold px-2 py-0.5 rounded-full border flex items-center gap-1 ${
                          isThresholdMet ? "bg-amber-100 text-amber-800 border-amber-300" : "bg-blue-50 text-blue-700 border-blue-200"
                        }`}>
                          <AlertCircle className="w-3 h-3" />
                          {totalReportsCount}/{reportThreshold} lượt báo cáo
                        </span>
                      </div>
                      <p className="text-xs text-gray-500 mt-1">
                        Người đăng: <strong className="text-gray-800">{r.comment?.author?.full_name || r.comment?.author?.username || "Ẩn danh"}</strong>
                        {" · "}
                        Người báo cáo: <strong className="text-gray-800">{r.reporter?.full_name || r.reporter?.username || "Ẩn danh"}</strong>
                        {" · "}
                        {formatDateTime(r.created_at)}
                      </p>
                    </div>

                    <span className={`text-xs font-bold px-3 py-1 rounded-full border self-start sm:self-center ${statusColors[r.status] || "bg-gray-100 text-gray-700"}`}>
                      {formatStatus(r.status)}
                    </span>
                  </div>

                  {/* Reported Comment Content */}
                  <div className="mb-4 bg-amber-50/50 border border-amber-200/70 p-4 rounded-xl">
                    <p className="text-xs font-bold text-amber-900 mb-1 flex items-center gap-1.5">
                      <MessageSquare className="w-3.5 h-3.5 text-amber-600" /> Nội dung bình luận bị báo cáo:
                    </p>
                    <p className={`text-sm text-gray-900 font-medium italic ${r.comment?.is_deleted ? "line-through text-red-500" : ""}`}>
                      "{r.comment?.content || "Nội dung không khả dụng"}"
                    </p>
                    {r.reason && (
                      <p className="text-xs text-amber-800 mt-2">
                        <strong>Lý do tố cáo từ người dùng:</strong> {r.reason}
                      </p>
                    )}
                  </div>

                  {/* AI Result Card (JSON Format based on YC.md) */}
                  {aiResult ? (
                    <div className="mb-4 bg-slate-900 text-slate-100 p-4 rounded-xl border border-slate-800 font-mono text-xs shadow-inner">
                      <div className="flex items-center justify-between border-b border-slate-800 pb-2 mb-3">
                        <div className="flex items-center gap-2">
                          <Sparkles className="w-4 h-4 text-amber-400" />
                          <span className="font-sans font-bold text-amber-400">Kết quả đánh giá từ Gemini AI (Result JSON)</span>
                        </div>
                        <span className={`px-2 py-0.5 rounded text-[10px] font-bold ${
                          aiResult.Score >= 7 ? "bg-red-900/80 text-red-200 border border-red-700" : aiResult.Score > 0 ? "bg-amber-900/80 text-amber-200 border border-amber-700" : "bg-emerald-900/80 text-emerald-200 border border-emerald-700"
                        }`}>
                          Score: {aiResult.Score}/10
                        </span>
                      </div>

                      <div className="space-y-1.5 font-sans">
                        <p><strong className="text-slate-400">Comment:</strong> {aiResult.Comment}</p>
                        <p><strong className="text-slate-400">Assess:</strong> <span className={aiResult.Score >= 7 ? "text-red-400 font-bold" : aiResult.Score > 0 ? "text-amber-400 font-bold" : "text-emerald-400"}>{aiResult.Assess}</span></p>
                        <p><strong className="text-slate-400">Reason:</strong> {aiResult.Reason}</p>
                        <p><strong className="text-slate-400">Score:</strong> <span className="text-amber-300 font-bold">{aiResult.Score}</span></p>
                      </div>

                      {r.action_taken && (
                        <div className="mt-3 pt-2 border-t border-slate-800 font-sans text-xs text-emerald-400 flex items-center gap-1.5">
                          <CheckCircle className="w-3.5 h-3.5" /> <strong>Đã thực thi:</strong> {r.action_taken}
                        </div>
                      )}
                    </div>
                  ) : (
                    <div className="mb-4 bg-gray-50 border border-gray-200 p-3 rounded-xl flex items-center justify-between text-xs text-gray-500">
                      <span className="flex items-center gap-1.5">
                        <Bot className="w-4 h-4 text-gray-400" />
                        {isThresholdMet
                          ? `Đã đạt ngưỡng báo cáo (${totalReportsCount}/${reportThreshold}). Sẵn sàng phân tích AI.`
                          : `Chưa đạt ngưỡng tự động AI (${totalReportsCount}/${reportThreshold} lượt).`}
                      </span>
                      {aiEnabled && (
                        <button
                          disabled={isProcessing}
                          onClick={() => handleAnalyzeWithAI(r.id)}
                          className="inline-flex items-center gap-1 px-3 py-1.5 rounded-lg bg-indigo-600 hover:bg-indigo-700 text-white font-semibold text-xs transition-colors disabled:opacity-50"
                        >
                          {isProcessing ? <RefreshCw className="w-3.5 h-3.5 animate-spin" /> : <Sparkles className="w-3.5 h-3.5 text-amber-300" />}
                          Phân tích AI ngay
                        </button>
                      )}
                    </div>
                  )}

                  {/* Actions for Pending Reports */}
                  {r.status === "pending" && (
                    <div className="flex flex-wrap items-center gap-2 pt-2 border-t border-gray-100">
                      {/* Button Phân tích bằng AI */}
                      {aiEnabled && !aiResult && (
                        <button
                          disabled={isProcessing}
                          onClick={() => handleAnalyzeWithAI(r.id)}
                          className="inline-flex items-center gap-1.5 px-3.5 py-2 text-xs font-bold rounded-xl bg-indigo-600 text-white hover:bg-indigo-700 transition-colors shadow-xs disabled:opacity-50"
                        >
                          {isProcessing ? <RefreshCw className="w-3.5 h-3.5 animate-spin" /> : <Sparkles className="w-3.5 h-3.5 text-amber-300" />}
                          Phân tích bằng AI
                        </button>
                      )}

                      {/* Button Thực thi xử phạt */}
                      <button
                        disabled={isProcessing}
                        onClick={() => handleEnforceViolation(r.id, aiResult || undefined)}
                        className="inline-flex items-center gap-1.5 px-3.5 py-2 text-xs font-bold rounded-xl bg-red-600 text-white hover:bg-red-700 transition-colors shadow-xs disabled:opacity-50"
                      >
                        {isProcessing ? <RefreshCw className="w-3.5 h-3.5 animate-spin" /> : <ShieldAlert className="w-3.5 h-3.5" />}
                        Phê duyệt & Xử phạt
                      </button>

                      {/* Button Bác bỏ */}
                      <button
                        disabled={isProcessing}
                        onClick={() => updateCommentReportStatus(r.id, "dismissed")}
                        className="inline-flex items-center gap-1.5 px-3.5 py-2 text-xs font-bold rounded-xl bg-gray-200 text-gray-700 hover:bg-gray-300 transition-colors disabled:opacity-50"
                      >
                        <XCircle className="w-3.5 h-3.5" /> Bác bỏ báo cáo
                      </button>
                    </div>
                  )}
                </div>
              );
            })}
          </div>
        )
      ) : (
        /* Lesson Reports List */
        lessonReports.length === 0 ? (
          <div className="text-center py-16 bg-white rounded-2xl border" style={{ borderColor: "var(--border)" }}>
            <Flag className="w-12 h-12 text-gray-300 mx-auto mb-3" />
            <p className="text-gray-500 font-medium">Không có báo cáo bài học nào</p>
          </div>
        ) : (
          <div className="space-y-4">
            {lessonReports.map((r) => (
              <div key={r.id} className="p-6 rounded-2xl border bg-white shadow-xs hover:shadow-sm transition-shadow" style={{ borderColor: "var(--border)" }}>
                <div className="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-3 mb-3">
                  <div>
                    <p className="text-sm font-bold text-gray-900">Bài học: {r.lessons?.title || "Không rõ bài học"}</p>
                    <p className="text-xs text-gray-500 mt-1">
                      Người báo cáo: {r.profiles?.full_name || r.profiles?.username || "Ẩn danh"} · {formatDateTime(r.created_at)}
                    </p>
                  </div>
                  <span className={`text-xs font-bold px-3 py-1 rounded-full border ${statusColors[r.status] || "bg-gray-100 text-gray-700"}`}>
                    {formatStatus(r.status)}
                  </span>
                </div>
                <p className="text-sm text-gray-700 bg-gray-50 p-3.5 rounded-xl border border-gray-200/70 mb-4">{r.reason}</p>
                {r.status === "pending" && (
                  <div className="flex gap-2">
                    <button
                      onClick={() => updateLessonReportStatus(r, "resolved")}
                      className="inline-flex items-center gap-1.5 px-3.5 py-1.5 text-xs font-bold rounded-xl bg-emerald-600 text-white hover:bg-emerald-700 transition-colors shadow-xs cursor-pointer"
                    >
                      <CheckCircle className="w-3.5 h-3.5" /> Giải quyết & Gỡ bài
                    </button>
                    <button
                      onClick={() => updateLessonReportStatus(r, "dismissed")}
                      className="inline-flex items-center gap-1.5 px-3.5 py-1.5 text-xs font-bold rounded-xl bg-gray-600 text-white hover:bg-gray-700 transition-colors shadow-xs cursor-pointer"
                    >
                      <XCircle className="w-3.5 h-3.5" /> Bác bỏ báo cáo
                    </button>
                  </div>
                )}
              </div>
            ))}
          </div>
        )
      )}

      {/* Pagination Bar */}
      {Math.ceil(total / pageSize) > 1 && (
        <div className="flex items-center justify-between px-4 py-3.5 mt-6 rounded-2xl border bg-white shadow-xs" style={{ borderColor: "var(--border)" }}>
          <p className="text-xs sm:text-sm font-semibold text-gray-600">
            Trang {page + 1} / {Math.ceil(total / pageSize)} (Tổng {total} báo cáo)
          </p>
          <div className="flex gap-2">
            <button
              disabled={page === 0}
              onClick={() => setPage(page - 1)}
              className="p-2 rounded-xl border hover:bg-gray-50 disabled:opacity-40 transition-all shadow-xs"
              style={{ borderColor: "var(--border)" }}
            >
              <ChevronLeft className="w-4 h-4" />
            </button>
            <button
              disabled={page >= Math.ceil(total / pageSize) - 1}
              onClick={() => setPage(page + 1)}
              className="p-2 rounded-xl border hover:bg-gray-50 disabled:opacity-40 transition-all shadow-xs"
              style={{ borderColor: "var(--border)" }}
            >
              <ChevronRight className="w-4 h-4" />
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
