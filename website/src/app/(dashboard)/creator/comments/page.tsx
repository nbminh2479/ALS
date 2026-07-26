"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { MessageSquare, Trash2, Reply, ChevronLeft, ChevronRight } from "lucide-react";
import { formatRelativeTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang bình luận — Creator xem và trả lời bình luận trên bài học
 */
export default function CommentsPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [comments, setComments] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [replyTo, setReplyTo] = useState<string | null>(null);
  const [replyContent, setReplyContent] = useState("");
  const [page, setPage] = useState(0);
  const [total, setTotal] = useState(0);
  const pageSize = 10;

  const fetchComments = useCallback(async () => {
    setLoading(true);
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) { setLoading(false); return; }

    const { data: myLessons } = await supabase.from("lessons").select("id").eq("creator_id", user.id);
    const lessonIds = (myLessons || []).map((l: any) => l.id);

    if (lessonIds.length === 0) {
      setComments([]);
      setTotal(0);
      setLoading(false);
      return;
    }

    const { data, count } = await supabase
      .from("comments")
      .select("*, profiles!comments_user_id_fkey(full_name, username, avatar_url), lessons!comments_lesson_id_fkey(title)", { count: "exact" })
      .eq("is_deleted", false)
      .in("lesson_id", lessonIds)
      .order("created_at", { ascending: false })
      .range(page * pageSize, (page + 1) * pageSize - 1);

    setComments(data || []);
    setTotal(count || 0);
    setLoading(false);
  }, [page]);

  useEffect(() => { fetchComments(); }, [fetchComments]);

  const totalPages = Math.ceil(total / pageSize);

  async function handleDelete(id: string) {
    const { error } = await supabase.from("comments").update({ is_deleted: true }).eq("id", id);
    if (error) showToast("error", error.message);
    else { showToast("success", "Đã xóa bình luận"); fetchComments(); }
  }

  async function handleReply(lessonId: string, parentId: string) {
    if (!replyContent.trim()) return;
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return;

    const { data: userProfile } = await supabase.from("profiles").select("is_comment_disabled, comment_banned_until").eq("id", user.id).single();
    const isCommentBanned = userProfile?.is_comment_disabled || (userProfile?.comment_banned_until && new Date(userProfile.comment_banned_until) > new Date());
    if (isCommentBanned) {
      showToast("error", "Tài khoản của bạn đã bị khóa chức năng bình luận do vi phạm Quy tắc ứng xử.");
      return;
    }

    const { error } = await supabase.from("comments").insert({
      lesson_id: lessonId, user_id: user.id,
      parent_comment_id: parentId, content: replyContent,
    });
    if (error) showToast("error", error.message);
    else { showToast("success", "Đã trả lời"); setReplyTo(null); setReplyContent(""); fetchComments(); }
  }


  return (
    <div>
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-900">Bình luận</h1>
        <p className="text-sm text-gray-500 mt-1">Xem và trả lời bình luận trên bài học của bạn</p>
      </div>

      <div className="space-y-3">
        {loading ? Array.from({ length: 3 }).map((_, i) => (
          <div key={i} className="p-4 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
            <div className="skeleton h-4 w-48 mb-2" /><div className="skeleton h-4 w-64" />
          </div>
        )) : comments.length === 0 ? (
          <div className="text-center py-12">
            <MessageSquare className="w-12 h-12 text-gray-300 mx-auto mb-3" />
            <p className="text-gray-500">Chưa có bình luận nào</p>
          </div>
        ) : comments.map((c) => (
          <div key={c.id} className="p-4 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
            <div className="flex items-start gap-3">
              <div className="w-8 h-8 rounded-full flex items-center justify-center text-white text-xs font-bold flex-shrink-0"
                style={{ background: "linear-gradient(135deg, #06b6d4, #0891b2)" }}>
                {c.profiles?.full_name?.charAt(0) || "U"}
              </div>
              <div className="flex-1 min-w-0">
                <div className="flex items-center gap-2 mb-1">
                  <span className="text-sm font-semibold text-gray-900">{c.profiles?.full_name || c.profiles?.username}</span>
                  <span className="text-xs text-gray-400">{formatRelativeTime(c.created_at)}</span>
                  <span className="text-[10px] text-gray-400 bg-gray-100 px-1.5 py-0.5 rounded">{c.lessons?.title}</span>
                </div>
                <p className="text-sm text-gray-600">{c.content}</p>
                <div className="flex gap-2 mt-2">
                  <button onClick={() => { setReplyTo(replyTo === c.id ? null : c.id); setReplyContent(""); }}
                    className="text-xs text-indigo-600 hover:text-indigo-700 font-medium flex items-center gap-1">
                    <Reply className="w-3 h-3" /> Trả lời
                  </button>
                  <button onClick={() => handleDelete(c.id)}
                    className="text-xs text-red-500 hover:text-red-600 font-medium flex items-center gap-1">
                    <Trash2 className="w-3 h-3" /> Xóa
                  </button>
                </div>
                {replyTo === c.id && (
                  <div className="mt-2 flex gap-2 animate-fade-in">
                    <input value={replyContent} onChange={(e) => setReplyContent(e.target.value)}
                      placeholder="Nhập phản hồi..." className="flex-1 px-3 py-2 text-sm rounded-lg border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500"
                      style={{ borderColor: "var(--border)" }} />
                    <button onClick={() => handleReply(c.lesson_id, c.id)}
                      className="px-3 py-2 text-xs font-semibold rounded-lg text-white" style={{ background: "var(--primary)" }}>Gửi</button>
                  </div>
                )}
              </div>
            </div>
          </div>
        ))}
      </div>

      {/* Pagination */}
      {totalPages > 1 && (
        <div className="flex items-center justify-between px-4 py-3 mt-4 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
          <p className="text-sm text-gray-500">Trang {page + 1} / {totalPages} (Tổng {total} bình luận)</p>
          <div className="flex gap-2">
            <button disabled={page === 0} onClick={() => setPage(page - 1)}
              className="p-2 rounded-lg border hover:bg-gray-50 disabled:opacity-40 transition-all" style={{ borderColor: "var(--border)" }}>
              <ChevronLeft className="w-4 h-4" />
            </button>
            <button disabled={page >= totalPages - 1} onClick={() => setPage(page + 1)}
              className="p-2 rounded-lg border hover:bg-gray-50 disabled:opacity-40 transition-all" style={{ borderColor: "var(--border)" }}>
              <ChevronRight className="w-4 h-4" />
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
