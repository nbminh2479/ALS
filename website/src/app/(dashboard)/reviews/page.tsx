"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { ClipboardCheck, CheckCircle, XCircle, Play, Loader2 } from "lucide-react";
import { formatDateTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang duyệt bài — dành cho Content Reviewer (và Admin)
 */
export default function ReviewsPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [lessons, setLessons] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [tab, setTab] = useState<"pending" | "reviewed">("pending");
  const [selected, setSelected] = useState<any>(null);
  const [rejectionReason, setRejectionReason] = useState("");
  const [processing, setProcessing] = useState(false);

  const fetchLessons = useCallback(async () => {
    setLoading(true);
    const { data: { user } } = await supabase.auth.getUser();
    let query = supabase
      .from("lessons")
      .select("*, profiles!lessons_creator_id_fkey(full_name, username), topics!lessons_topic_id_fkey(name)")
      .order("created_at", { ascending: false });

    if (tab === "pending") {
      query = query.eq("is_approved", false);
    } else {
      query = query.eq("approved_by", user!.id);
    }
    const { data } = await query;
    setLessons(data || []);
    setLoading(false);
  }, [tab]);

  useEffect(() => { fetchLessons(); }, [fetchLessons]);

  async function handleApprove(lessonId: string) {
    setProcessing(true);
    const { data: { user } } = await supabase.auth.getUser();
    const { error } = await supabase
      .from("lessons")
      .update({ is_approved: true, approved_by: user!.id, approved_at: new Date().toISOString() })
      .eq("id", lessonId);
    if (error) showToast("error", error.message);
    else { showToast("success", "Đã duyệt bài học"); setSelected(null); fetchLessons(); }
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

    if (error) showToast("error", error.message);
    else { showToast("success", "Đã từ chối bài học"); setSelected(null); setRejectionReason(""); fetchLessons(); }
    setProcessing(false);
  }

  return (
    <div>
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-900">Duyệt bài học</h1>
        <p className="text-sm text-gray-500 mt-1">Xem xét và phê duyệt bài học audio</p>
      </div>

      <div className="flex gap-2 mb-4">
        <button onClick={() => setTab("pending")}
          className={`px-4 py-2 text-sm font-medium rounded-lg transition-all ${tab === "pending" ? "bg-indigo-100 text-indigo-700" : "bg-white text-gray-500 hover:bg-gray-50"}`}
          style={{ border: "1px solid var(--border)" }}>Chờ duyệt</button>
        <button onClick={() => setTab("reviewed")}
          className={`px-4 py-2 text-sm font-medium rounded-lg transition-all ${tab === "reviewed" ? "bg-indigo-100 text-indigo-700" : "bg-white text-gray-500 hover:bg-gray-50"}`}
          style={{ border: "1px solid var(--border)" }}>Đã duyệt</button>
      </div>

      <div className="space-y-3">
        {loading ? Array.from({ length: 3 }).map((_, i) => (
          <div key={i} className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
            <div className="skeleton h-5 w-48 mb-2" /><div className="skeleton h-4 w-32" />
          </div>
        )) : lessons.length === 0 ? (
          <div className="text-center py-12">
            <ClipboardCheck className="w-12 h-12 text-gray-300 mx-auto mb-3" />
            <p className="text-gray-500">{tab === "pending" ? "Không có bài chờ duyệt" : "Chưa duyệt bài nào"}</p>
          </div>
        ) : lessons.map((l) => (
          <div key={l.id} className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
            <div className="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-3 mb-3">
              <div>
                <p className="text-base font-semibold text-gray-900">{l.title}</p>
                <p className="text-xs text-gray-400">
                  {l.profiles?.full_name || l.profiles?.username} · {l.topics?.name || "—"} · {formatDateTime(l.created_at)}
                </p>
              </div>
              <span className={`text-xs font-semibold px-2 py-1 rounded-full self-start ${l.is_approved ? "bg-green-100 text-green-700" : "bg-yellow-100 text-yellow-700"}`}>
                {l.is_approved ? "Đã duyệt" : "Chờ duyệt"}
              </span>
            </div>

            {l.description && <p className="text-sm text-gray-600 mb-3">{l.description}</p>}

            {/* Audio player */}
            {l.audio_url && (
              <div className="mb-3">
                <audio controls className="w-full h-10 rounded-lg" preload="none">
                  <source src={l.audio_url} />
                </audio>
              </div>
            )}

            {/* Rejection reason hiển thị */}
            {l.rejection_reason && (
              <div className="mb-3 p-3 rounded-lg text-sm" style={{ background: "var(--danger-light)" }}>
                <p className="text-xs font-semibold text-red-700 mb-1">Lý do từ chối:</p>
                <p className="text-red-800">{l.rejection_reason}</p>
              </div>
            )}

            {/* Actions cho bài chờ duyệt */}
            {!l.is_approved && tab === "pending" && (
              <div className="flex gap-2 mt-3">
                <button onClick={() => handleApprove(l.id)} disabled={processing}
                  className="inline-flex items-center gap-1.5 px-4 py-2 text-sm font-semibold rounded-lg bg-green-600 text-white hover:bg-green-700 disabled:opacity-50">
                  {processing ? <Loader2 className="w-4 h-4 animate-spin" /> : <CheckCircle className="w-4 h-4" />} Duyệt
                </button>
                <button onClick={() => setSelected(selected?.id === l.id ? null : l)}
                  className="inline-flex items-center gap-1.5 px-4 py-2 text-sm font-semibold rounded-lg bg-red-600 text-white hover:bg-red-700">
                  <XCircle className="w-4 h-4" /> Từ chối
                </button>
              </div>
            )}

            {/* Form lý do từ chối */}
            {selected?.id === l.id && (
              <div className="mt-3 animate-fade-in">
                <textarea value={rejectionReason} onChange={(e) => setRejectionReason(e.target.value)}
                  placeholder="Nhập lý do từ chối..." rows={2}
                  className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-red-500 mb-2"
                  style={{ borderColor: "var(--border)" }} />
                <button onClick={() => handleReject(l.id)} disabled={processing}
                  className="px-4 py-2 text-sm font-semibold rounded-lg bg-red-600 text-white hover:bg-red-700 disabled:opacity-50">
                  {processing ? <Loader2 className="w-4 h-4 animate-spin" /> : "Xác nhận từ chối"}
                </button>
              </div>
            )}
          </div>
        ))}
      </div>
    </div>
  );
}
