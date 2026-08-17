"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { CheckCircle, XCircle, FileText, Eye, Loader2, Calendar, Sparkles, AlertTriangle } from "lucide-react";
import { formatRoleName, formatDateTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";

export default function ApplicationsPage() {
  const supabase = createClient();
  const { showToast } = useToast();

  const [apps, setApps] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [statusFilter, setStatusFilter] = useState("pending");
  const [selectedApp, setSelectedApp] = useState<any>(null);
  const [reviewNote, setReviewNote] = useState("");
  const [processing, setProcessing] = useState(false);
  const [analyzingId, setAnalyzingId] = useState<string | null>(null);
  const [analyzingProgress, setAnalyzingProgress] = useState(0);
  const [analyzingError, setAnalyzingError] = useState<{ appId: string; message: string } | null>(null);

  // States for scheduling interview
  const [schedulingApp, setSchedulingApp] = useState<any>(null);
  const [scheduleTime, setScheduleTime] = useState("");
  const [scheduleLink, setScheduleLink] = useState("");
  const [scheduleMessage, setScheduleMessage] = useState("");

  const fetchApps = useCallback(async () => {
    setLoading(true);
    let query = supabase
      .from("role_applications")
      .select("*, profiles!role_applications_user_id_fkey(full_name, username, avatar_url, role)")
      .order("created_at", { ascending: false });

    if (statusFilter) query = query.eq("status", statusFilter);

    const { data, error } = await query;
    if (error) console.error("[APPS] Fetch error:", error);
    setApps(data || []);
    setLoading(false);
  }, [statusFilter]);

  useEffect(() => { fetchApps(); }, [fetchApps]);

  async function handleViewFile(path: string) {
    let relativePath = path;
    if (path.startsWith("http")) {
      const parts = path.split("/role-applications/");
      if (parts.length > 1) {
        relativePath = parts[1];
      }
    }

    const { data, error } = await supabase.storage
      .from("role-applications")
      .createSignedUrl(relativePath, 3600);

    if (error || !data?.signedUrl) {
      console.error("[APPS] SignedUrl error:", error);
      showToast("error", "Không thể mở file: " + (error?.message || "Lỗi không xác định"));
      return;
    }

    window.open(data.signedUrl, "_blank");
  }

  async function handleReview(appId: string, userId: string, approved: boolean, requestedRole: string) {
    setProcessing(true);
    try {
      const res = await fetch("/api/admin/applications", {
        method: "PUT",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ appId, userId, approved, requestedRole, reviewNote }),
      });
      const data = await res.json();

      if (data.error) {
        showToast("error", data.error);
      } else {
        showToast("success", approved ? "Đã duyệt hồ sơ thành công" : "Đã từ chối hồ sơ");
        setSelectedApp(null);
        setReviewNote("");
        fetchApps();
      }
    } catch (err: any) {
      console.error("[APPS] Review error:", err);
      showToast("error", "Có lỗi xảy ra khi xử lý hồ sơ");
    }
    setProcessing(false);
  }

  async function handleSchedule() {
    if (!scheduleTime || !scheduleLink) {
      showToast("error", "Vui lòng nhập đủ thời gian và link phỏng vấn");
      return;
    }
    setProcessing(true);
    try {
      const res = await fetch("/api/applications/schedule", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          appId: schedulingApp.id,
          interviewTime: scheduleTime,
          interviewLink: scheduleLink,
          message: scheduleMessage
        })
      });
      const data = await res.json();
      if (res.ok && data.success) {
        showToast("success", data.message);
        setSchedulingApp(null);
        fetchApps();
      } else {
        showToast("error", data.error || "Lỗi xếp lịch");
      }
    } catch (e) {
      showToast("error", "Lỗi hệ thống");
    }
    setProcessing(false);
  }

  async function handleAnalyzeCV(appId: string) {
    setAnalyzingId(appId);
    setAnalyzingProgress(10);
    setAnalyzingError(null);

    const interval = setInterval(() => {
      setAnalyzingProgress((prev) => {
        if (prev < 35) return prev + 6;
        if (prev < 70) return prev + 4;
        if (prev < 92) return prev + 2;
        return prev;
      });
    }, 250);

    try {
      const res = await fetch("/api/admin/analyze-cv", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ appId }),
      });
      const data = await res.json();
      clearInterval(interval);
      setAnalyzingProgress(100);

      if (res.ok && data.success) {
        showToast("success", `Phân tích hoàn tất! Điểm AI: ${data.ai_score}/100`);
        setApps(prev => prev.map(a => a.id === appId ? { ...a, ai_score: data.ai_score, ai_summary: data.ai_summary } : a));
        setAnalyzingError(null);
      } else {
        const errorMsg = data.error || "Không thể phân tích CV";
        showToast("error", errorMsg);
        setAnalyzingError({ appId, message: errorMsg });
      }
    } catch (err: any) {
      clearInterval(interval);
      const errorMsg = "Lỗi kết nối hệ thống khi gọi phân tích CV: " + (err?.message || "");
      showToast("error", errorMsg);
      setAnalyzingError({ appId, message: errorMsg });
    } finally {
      setTimeout(() => {
        setAnalyzingId(null);
        setAnalyzingProgress(0);
      }, 400);
    }
  }

  const statusColors: Record<string, string> = {
    pending: "bg-yellow-100 text-yellow-700",
    approved: "bg-green-100 text-green-700",
    rejected: "bg-red-100 text-red-700",
  };

  return (
    <div>
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-900">Hồ sơ ứng tuyển cộng tác viên</h1>
        <p className="text-sm text-gray-500 mt-1">Duyệt hồ sơ đăng ký vai trò content creator / reviewer</p>
      </div>

      <div className="flex gap-2 mb-4">
        {["pending", "approved", "rejected", ""].map((s) => (
          <button key={s} onClick={() => setStatusFilter(s)}
            className={`px-3 py-1.5 text-sm font-medium rounded-lg transition-all ${
              statusFilter === s ? "bg-indigo-100 text-indigo-700" : "bg-white text-gray-500 hover:bg-gray-50"
            }`} style={{ border: "1px solid var(--border)" }}>
            {s === "" ? "Tất cả" : s === "pending" ? "Chờ duyệt" : s === "approved" ? "Đã duyệt" : "Từ chối"}
          </button>
        ))}
      </div>

      <div className="space-y-3">
        {loading ? (
          Array.from({ length: 3 }).map((_, i) => (
            <div key={i} className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
              <div className="skeleton h-5 w-48 mb-2" />
              <div className="skeleton h-4 w-32" />
            </div>
          ))
        ) : apps.length === 0 ? (
          <div className="text-center py-12">
            <FileText className="w-12 h-12 text-gray-300 mx-auto mb-3" />
            <p className="text-gray-500">Không có hồ sơ nào</p>
          </div>
        ) : apps.map((app) => (
          <div key={app.id} className="p-5 rounded-xl border bg-white hover:shadow-sm transition-all" style={{ borderColor: "var(--border)" }}>
            <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
              <div className="flex items-center gap-3">
                <div className="w-10 h-10 rounded-full flex items-center justify-center text-white text-sm font-bold flex-shrink-0"
                  style={{ background: "linear-gradient(135deg, #6366f1, #818cf8)" }}>
                  {app.profiles?.full_name?.charAt(0) || app.full_name?.charAt(0) || "U"}
                </div>
                <div>
                  <div className="flex items-center gap-2">
                    <p className="text-sm font-semibold text-gray-900">{app.profiles?.full_name || app.full_name || "—"}</p>
                    {app.application_code && (
                      <span className="text-xs font-mono bg-gray-100 text-gray-600 px-1.5 py-0.5 rounded border border-gray-200">
                        #{app.application_code}
                      </span>
                    )}
                  </div>
                  <p className="text-xs text-gray-400">{app.email || app.profiles?.email} · Xin vai trò: <strong>{formatRoleName(app.requested_role)}</strong></p>
                </div>
              </div>
              <div className="flex flex-col items-end gap-2">
                <div className="flex items-center gap-2">
                  <span className={`text-xs font-semibold px-2 py-1 rounded-full ${statusColors[app.status]}`}>
                    {app.status === "pending" ? "Chờ duyệt" : app.status === "approved" ? "Đã duyệt" : "Từ chối"}
                  </span>
                  <span className="text-xs text-gray-400">{formatDateTime(app.created_at)}</span>
                </div>
                {app.ai_score !== undefined && app.ai_score !== null && (
                  <div className={`flex items-center gap-1.5 px-2.5 py-1.5 rounded-full border text-xs font-bold shadow-sm ${
                    app.ai_score >= 80 ? "bg-green-50 text-green-700 border-green-200" :
                    app.ai_score >= 50 ? "bg-yellow-50 text-yellow-700 border-yellow-200" :
                    "bg-red-50 text-red-700 border-red-200"
                  }`}>
                    ✨ AI Score: {app.ai_score}/100
                  </div>
                )}
                {app.interview_time && (
                  <span className="text-xs font-medium text-blue-600 bg-blue-50 px-2 py-1 rounded">
                    Đã xếp lịch: {new Date(app.interview_time).toLocaleString('vi-VN')}
                  </span>
                )}
              </div>
            </div>

            <p className="mt-3 text-sm text-gray-600 bg-gray-50 p-3 rounded-lg">{app.reason}</p>

            {app.ai_summary && (
              <div className="mt-3 p-4 bg-indigo-50/50 border border-indigo-100 rounded-xl relative overflow-hidden">
                <div className="absolute top-0 left-0 w-1 h-full bg-indigo-400"></div>
                <p className="text-xs font-bold text-indigo-900 mb-1 flex items-center gap-1.5">
                  ✨ Đánh giá tự động từ Gemini AI:
                </p>
                <div className="text-sm text-indigo-800 leading-relaxed whitespace-pre-wrap">
                  {app.ai_summary.split('**').map((part: string, idx: number) => 
                    idx % 2 === 1 ? <strong key={idx} className="font-extrabold text-indigo-950">{part}</strong> : part
                  )}
                </div>
              </div>
            )}

            {app.evidence_urls && app.evidence_urls.length > 0 && (
              <div className="mt-3 flex gap-2 flex-wrap items-center">
                {app.evidence_urls.map((path: string, i: number) => (
                  <button key={i} onClick={() => handleViewFile(path)}
                    className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium rounded-lg bg-indigo-50 text-indigo-600 hover:bg-indigo-100 transition-colors">
                    <Eye className="w-3.5 h-3.5" /> Xem file {i + 1}
                  </button>
                ))}
                <button
                  onClick={() => handleAnalyzeCV(app.id)}
                  disabled={analyzingId === app.id}
                  className={`inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-semibold rounded-lg transition-all ${
                    app.ai_score !== null && app.ai_score !== undefined
                      ? "bg-amber-50 text-amber-700 hover:bg-amber-100 border border-amber-200"
                      : "bg-purple-600 text-white hover:bg-purple-700 shadow-sm"
                  } disabled:opacity-50`}
                >
                  {analyzingId === app.id ? (
                    <><Loader2 className="w-3.5 h-3.5 animate-spin" /> Đang phân tích ({analyzingProgress}%)...</>
                  ) : (
                    <><Sparkles className="w-3.5 h-3.5" /> {app.ai_score !== null && app.ai_score !== undefined ? "Phân tích lại" : "✨ Phân tích CV bằng AI"}</>
                  )}
                </button>

                {analyzingId === app.id && (
                  <div className="w-full mt-3 p-3.5 bg-gradient-to-r from-purple-50 via-indigo-50 to-purple-50 rounded-2xl border border-purple-200/80 shadow-xs animate-fade-in space-y-2">
                    <div className="flex items-center justify-between text-xs font-bold text-purple-950">
                      <span className="flex items-center gap-2">
                        <Loader2 className="w-4 h-4 animate-spin text-purple-600" />
                        {analyzingProgress < 30
                          ? "Đang tải tệp hồ sơ CV..."
                          : analyzingProgress < 65
                          ? "Gemini AI đang đọc & trích xuất kỹ năng..."
                          : analyzingProgress < 95
                          ? "Đang chấm điểm & phân tích mức độ phù hợp..."
                          : "Hoàn tất phân tích!"}
                      </span>
                      <span className="font-mono text-xs font-extrabold text-purple-700 bg-white/80 px-2 py-0.5 rounded-lg border border-purple-200">
                        {analyzingProgress}%
                      </span>
                    </div>
                    <div className="w-full bg-purple-200/50 rounded-full h-2.5 overflow-hidden p-0.5 border border-purple-200">
                      <div
                        className="bg-gradient-to-r from-purple-600 via-indigo-600 to-purple-500 h-full rounded-full transition-all duration-300 ease-out shadow-xs"
                        style={{ width: `${analyzingProgress}%` }}
                      />
                    </div>
                  </div>
                )}

                {analyzingError && analyzingError.appId === app.id && (
                  <div className="w-full mt-3 p-3.5 bg-red-50/90 border border-red-200 rounded-2xl flex items-start gap-3 text-xs text-red-900 animate-fade-in shadow-xs">
                    <div className="p-1.5 bg-red-100 rounded-lg shrink-0 mt-0.5">
                      <AlertTriangle className="w-4 h-4 text-red-600" />
                    </div>
                    <div className="flex-1 min-w-0">
                      <p className="font-bold text-red-950">Thông báo lỗi từ Gemini AI:</p>
                      <p className="mt-0.5 text-red-800 leading-relaxed break-words">{analyzingError.message}</p>
                    </div>
                    <button
                      onClick={() => handleAnalyzeCV(app.id)}
                      className="px-3 py-1.5 bg-red-600 hover:bg-red-700 text-white rounded-xl font-bold shrink-0 transition-colors shadow-xs"
                    >
                      Thử lại
                    </button>
                  </div>
                )}
              </div>
            )}

            {app.review_note && (
              <p className="mt-3 text-xs text-gray-500 italic">Ghi chú: {app.review_note}</p>
            )}

            {app.status === "pending" && (
              <div className="mt-4 flex flex-wrap gap-2">
                <button onClick={() => { setSelectedApp(app); setReviewNote(""); }}
                  className="inline-flex items-center gap-1.5 px-4 py-2 text-sm font-semibold rounded-lg bg-green-600 text-white hover:bg-green-700 transition-all">
                  <CheckCircle className="w-4 h-4" /> Duyệt
                </button>
                <button onClick={() => { setSelectedApp({ ...app, _reject: true }); setReviewNote(""); }}
                  className="inline-flex items-center gap-1.5 px-4 py-2 text-sm font-semibold rounded-lg bg-red-600 text-white hover:bg-red-700 transition-all">
                  <XCircle className="w-4 h-4" /> Từ chối
                </button>
                <button onClick={() => { 
                    setSchedulingApp(app); 
                    setScheduleTime(""); 
                    setScheduleLink(""); 
                    setScheduleMessage(""); 
                  }}
                  className="inline-flex items-center gap-1.5 px-4 py-2 text-sm font-semibold rounded-lg bg-blue-600 text-white hover:bg-blue-700 transition-all ml-auto">
                  <Calendar className="w-4 h-4" /> Lên lịch phỏng vấn
                </button>
              </div>
            )}
          </div>
        ))}
      </div>

      {/* Modal Duyệt / Từ chối */}
      {selectedApp && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4" onClick={() => setSelectedApp(null)}>
          <div className="absolute inset-0 bg-black/40" />
          <div className="relative bg-white rounded-2xl p-6 w-full max-w-md animate-scale-in" style={{ boxShadow: "var(--shadow-xl)" }} onClick={(e) => e.stopPropagation()}>
            <h3 className="text-lg font-bold text-gray-900 mb-2">
              {selectedApp._reject ? "Từ chối hồ sơ" : "Duyệt hồ sơ"}
            </h3>
            <p className="text-sm text-gray-500 mb-4">
              {selectedApp._reject
                ? "Vui lòng nhập lý do từ chối. Lý do sẽ được gửi qua email cho người nộp."
                : "Xác nhận duyệt hồ sơ này? Người dùng sẽ được gán vai trò mới."}
            </p>
            <textarea
              value={reviewNote}
              onChange={(e) => setReviewNote(e.target.value)}
              placeholder={selectedApp._reject ? "Lý do từ chối (bắt buộc)..." : "Ghi chú (tùy chọn)..."}
              rows={3}
              required={selectedApp._reject}
              className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500 mb-4"
              style={{ borderColor: "var(--border)" }}
            />
            <div className="flex gap-3">
              <button onClick={() => setSelectedApp(null)} disabled={processing}
                className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl border hover:bg-gray-50 transition-all" style={{ borderColor: "var(--border)" }}>
                Hủy
              </button>
              <button
                disabled={processing || (selectedApp._reject && !reviewNote.trim())}
                onClick={() => handleReview(selectedApp.id, selectedApp.user_id, !selectedApp._reject, selectedApp.requested_role)}
                className={`flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl text-white transition-all disabled:opacity-50 ${
                  selectedApp._reject ? "bg-red-600 hover:bg-red-700" : "bg-green-600 hover:bg-green-700"
                }`}>
                {processing ? <Loader2 className="w-4 h-4 animate-spin mx-auto" /> : selectedApp._reject ? "Từ chối" : "Xác nhận duyệt"}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal Lên lịch phỏng vấn */}
      {schedulingApp && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4" onClick={() => setSchedulingApp(null)}>
          <div className="absolute inset-0 bg-black/40" />
          <div className="relative bg-white rounded-2xl p-6 w-full max-w-md animate-scale-in" style={{ boxShadow: "var(--shadow-xl)" }} onClick={(e) => e.stopPropagation()}>
            <h3 className="text-lg font-bold text-gray-900 mb-2">
              Lên lịch Phỏng vấn Online
            </h3>
            <p className="text-sm text-gray-500 mb-4">
              Hệ thống sẽ gửi một email tự động đến ứng viên báo giờ phỏng vấn.
            </p>
            
            <div className="space-y-3 mb-4">
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">Thời gian</label>
                <input type="datetime-local" value={scheduleTime} onChange={(e) => setScheduleTime(e.target.value)} required
                  className="w-full px-4 py-2 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-blue-500" />
              </div>
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">Link Meet / Zoom</label>
                <input type="url" value={scheduleLink} onChange={(e) => setScheduleLink(e.target.value)} required placeholder="https://meet.google.com/..."
                  className="w-full px-4 py-2 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-blue-500" />
              </div>
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">Lời nhắn (tuỳ chọn)</label>
                <textarea value={scheduleMessage} onChange={(e) => setScheduleMessage(e.target.value)} rows={2} placeholder="Nhắc ứng viên mở camera, chuẩn bị CCCD..."
                  className="w-full px-4 py-2 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-blue-500" />
              </div>
            </div>

            <div className="flex gap-3">
              <button onClick={() => setSchedulingApp(null)} disabled={processing}
                className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl border hover:bg-gray-50 transition-all">
                Hủy
              </button>
              <button
                disabled={processing || !scheduleTime || !scheduleLink}
                onClick={handleSchedule}
                className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl text-white bg-blue-600 hover:bg-blue-700 transition-all disabled:opacity-50">
                {processing ? <Loader2 className="w-4 h-4 animate-spin mx-auto" /> : "Gửi Email & Lưu"}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
