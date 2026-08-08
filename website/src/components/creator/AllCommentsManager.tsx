"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import {
  MessageSquare,
  Trash2,
  Reply,
  Search,
  Filter,
  Bot,
  Send,
  Loader2,
  BookOpen,
  ChevronLeft,
  ChevronRight,
  User,
} from "lucide-react";
import { formatRelativeTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";

interface CommentItem {
  id: string;
  lesson_id: string;
  user_id: string;
  content: string;
  created_at: string;
  parent_comment_id?: string;
  profiles?: {
    full_name?: string;
    username?: string;
    avatar_url?: string;
  };
  lessons?: {
    title: string;
  };
}

export default function AllCommentsManager() {
  const supabase = createClient();
  const { showToast } = useToast();

  const [comments, setComments] = useState<CommentItem[]>([]);
  const [lessons, setLessons] = useState<{ id: string; title: string }[]>([]);
  const [loading, setLoading] = useState(true);

  const [search, setSearch] = useState("");
  const [selectedLessonId, setSelectedLessonId] = useState<string>("all");

  const [replyToId, setReplyToId] = useState<string | null>(null);
  const [replyText, setReplyText] = useState("");
  const [isSendingReply, setIsSendingReply] = useState(false);

  const [page, setPage] = useState(0);
  const [total, setTotal] = useState(0);
  const pageSize = 10;

  const fetchComments = useCallback(async () => {
    setLoading(true);
    const {
      data: { user },
    } = await supabase.auth.getUser();
    if (!user) {
      setLoading(false);
      return;
    }

    // 1. Lấy danh sách các bài học của Creator
    const { data: myLessons } = await supabase
      .from("lessons")
      .select("id, title")
      .eq("creator_id", user.id);

    const lessonList = myLessons || [];
    setLessons(lessonList);

    const lessonIds = lessonList.map((l: any) => l.id);
    if (lessonIds.length === 0) {
      setComments([]);
      setTotal(0);
      setLoading(false);
      return;
    }

    // 2. Truy vấn danh sách Bình luận trên các bài học của Creator
    let query = supabase
      .from("comments")
      .select("*, profiles!comments_user_id_fkey(full_name, username, avatar_url), lessons!comments_lesson_id_fkey(title)", { count: "exact" })
      .eq("is_deleted", false)
      .in("lesson_id", lessonIds)
      .order("created_at", { ascending: false });

    if (selectedLessonId !== "all") {
      query = query.eq("lesson_id", selectedLessonId);
    }

    const { data, count, error } = await query.range(page * pageSize, (page + 1) * pageSize - 1);

    if (error) {
      console.error("Lỗi tải bình luận:", error);
    } else {
      setComments(data || []);
      setTotal(count || 0);
    }
    setLoading(false);
  }, [page, selectedLessonId, supabase]);

  useEffect(() => {
    fetchComments();

    const channel = supabase
      .channel("realtime_all_comments_manager")
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "comments" },
        () => {
          fetchComments();
        }
      )
      .subscribe();

    return () => {
      supabase.removeChannel(channel);
    };
  }, [fetchComments, supabase]);

  // Xóa bình luận
  const handleDeleteComment = async (id: string) => {
    if (!confirm("Bạn có chắc muốn xóa bình luận này?")) return;

    const { error } = await supabase.from("comments").update({ is_deleted: true }).eq("id", id);
    if (error) {
      showToast("error", "Không thể xóa bình luận: " + error.message);
    } else {
      showToast("success", "🗑️ Đã xóa bình luận!");
      fetchComments();
    }
  };

  // Trả lời trực tiếp bình luận với tư cách Chủ kênh
  const handleSendReply = async (lessonId: string, parentCommentId: string) => {
    if (!replyText.trim()) return;

    setIsSendingReply(true);
    try {
      const {
        data: { user },
      } = await supabase.auth.getUser();
      if (!user) throw new Error("Chưa đăng nhập");

      const { error } = await supabase.from("comments").insert({
        lesson_id: lessonId,
        user_id: user.id,
        content: replyText.trim(),
        parent_comment_id: parentCommentId,
      });

      if (error) throw error;

      showToast("success", "🎉 Đã gửi câu trả lời cho học viên!");
      setReplyToId(null);
      setReplyText("");
      fetchComments();
    } catch (err: any) {
      showToast("error", err.message || "Lỗi khi trả lời bình luận");
    } finally {
      setIsSendingReply(false);
    }
  };

  // Lọc bình luận theo từ khóa
  const filteredComments = comments.filter((c) => {
    if (!search.trim()) return true;
    const q = search.toLowerCase();
    return (
      c.content?.toLowerCase().includes(q) ||
      c.profiles?.full_name?.toLowerCase().includes(q) ||
      c.profiles?.username?.toLowerCase().includes(q) ||
      c.lessons?.title?.toLowerCase().includes(q)
    );
  });

  const totalPages = Math.ceil(total / pageSize);

  return (
    <div className="space-y-6 animate-fade-in">
      {/* 3 Thẻ Chỉ Số Thống Kê Tổng Quan */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <div className="p-4 rounded-2xl bg-white border border-purple-100 shadow-sm flex items-center gap-3">
          <div className="w-12 h-12 rounded-xl bg-purple-50 text-purple-600 flex items-center justify-center font-bold">
            <MessageSquare className="w-6 h-6" />
          </div>
          <div>
            <p className="text-xs font-bold text-gray-500 uppercase tracking-wider">Tổng Số Bình Luận</p>
            <p className="text-xl font-extrabold text-purple-950">{total} bình luận</p>
          </div>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-indigo-100 shadow-sm flex items-center gap-3">
          <div className="w-12 h-12 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center font-bold">
            <Bot className="w-6 h-6" />
          </div>
          <div>
            <p className="text-xs font-bold text-gray-500 uppercase tracking-wider">Hệ Thống Auto-Reply</p>
            <p className="text-xl font-extrabold text-indigo-950">Đang hoạt động</p>
          </div>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-emerald-100 shadow-sm flex items-center gap-3">
          <div className="w-12 h-12 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center font-bold">
            <BookOpen className="w-6 h-6" />
          </div>
          <div>
            <p className="text-xs font-bold text-gray-500 uppercase tracking-wider">Tổng Bài Học</p>
            <p className="text-xl font-extrabold text-emerald-950">{lessons.length} bài audio</p>
          </div>
        </div>
      </div>

      {/* Thanh Tìm Kiếm & Bộ Lọc Bài Học */}
      <div className="p-4 rounded-2xl bg-white border border-gray-100 shadow-sm flex flex-col sm:flex-row items-center justify-between gap-3">
        <div className="relative w-full sm:w-80">
          <Search className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" />
          <input
            type="text"
            placeholder="Tìm kiếm nội dung bình luận..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2 text-xs rounded-xl border border-gray-200 bg-gray-50 focus:bg-white focus:border-indigo-500 outline-none transition-all"
          />
        </div>

        <div className="flex items-center gap-2 w-full sm:w-auto">
          <Filter className="w-4 h-4 text-gray-500" />
          <select
            value={selectedLessonId}
            onChange={(e) => {
              setSelectedLessonId(e.target.value);
              setPage(0);
            }}
            className="w-full sm:w-64 p-2 text-xs rounded-xl border border-gray-200 bg-gray-50 focus:bg-white focus:border-indigo-500 outline-none transition-all font-semibold text-gray-700"
          >
            <option value="all">📚 Tất cả các bài học Audio ({lessons.length})</option>
            {lessons.map((l) => (
              <option key={l.id} value={l.id}>
                {l.title}
              </option>
            ))}
          </select>
        </div>
      </div>

      {/* Danh Sách Bình Luận Tổng Hợp */}
      {loading ? (
        <div className="p-12 text-center bg-white rounded-2xl border border-gray-100 shadow-sm space-y-2">
          <Loader2 className="w-8 h-8 text-indigo-600 animate-spin mx-auto" />
          <p className="text-xs font-bold text-gray-600">Đang tải danh sách Bình luận tổng hợp...</p>
        </div>
      ) : filteredComments.length === 0 ? (
        <div className="p-12 text-center bg-white rounded-2xl border border-gray-100 shadow-sm space-y-2">
          <MessageSquare className="w-10 h-10 text-gray-300 mx-auto" />
          <p className="text-sm font-bold text-gray-700">Chưa có bình luận nào</p>
          <p className="text-xs text-gray-400">Khi học viên bình luận trên các bài audio, danh sách sẽ hiển thị tại đây.</p>
        </div>
      ) : (
        <div className="space-y-3">
          {filteredComments.map((c) => (
            <div
              key={c.id}
              className="p-4 rounded-3xl bg-white border border-gray-100 hover:border-indigo-100 shadow-sm space-y-3 transition-all"
            >
              <div className="flex items-start justify-between gap-3">
                <div className="flex items-start gap-3">
                  <div className="w-9 h-9 rounded-full bg-gradient-to-tr from-indigo-500 to-purple-600 flex items-center justify-center text-white text-xs font-bold shadow-sm flex-shrink-0">
                    {c.profiles?.avatar_url ? (
                      <img src={c.profiles.avatar_url} className="w-full h-full object-cover rounded-full" />
                    ) : (
                      (c.profiles?.full_name || c.profiles?.username || "U").charAt(0).toUpperCase()
                    )}
                  </div>
                  <div>
                    <div className="flex items-center gap-2">
                      <span className="text-xs font-extrabold text-gray-900">
                        {c.profiles?.full_name || c.profiles?.username || "Độc giả"}
                      </span>
                      <span className="text-[10px] text-gray-400 font-medium">
                        • {formatRelativeTime(c.created_at)}
                      </span>
                    </div>
                    <p className="text-[11px] text-indigo-600 font-extrabold mt-0.5 flex items-center gap-1">
                      <BookOpen className="w-3 h-3 text-indigo-500" />
                      {c.lessons?.title || "Bài học Audio"}
                    </p>
                  </div>
                </div>

                <div className="flex items-center gap-1">
                  <button
                    type="button"
                    onClick={() => {
                      setReplyToId(replyToId === c.id ? null : c.id);
                      setReplyText("");
                    }}
                    className="px-2.5 py-1 rounded-xl bg-indigo-50 hover:bg-indigo-100 text-indigo-600 text-xs font-bold transition-all flex items-center gap-1"
                  >
                    <Reply className="w-3.5 h-3.5" /> Trả lời
                  </button>
                  <button
                    type="button"
                    onClick={() => handleDeleteComment(c.id)}
                    className="p-1.5 rounded-xl text-gray-400 hover:text-red-600 hover:bg-red-50 transition-all"
                    title="Xóa bình luận"
                  >
                    <Trash2 className="w-4 h-4" />
                  </button>
                </div>
              </div>

              {/* Nội dung bình luận */}
              <div className="p-3 bg-gray-50/70 rounded-2xl border border-gray-100 text-xs text-gray-800 leading-relaxed font-medium">
                "{c.content}"
              </div>

              {/* Khung nhập phản hồi trực tiếp */}
              {replyToId === c.id && (
                <div className="pt-2 flex gap-2 animate-fade-in">
                  <input
                    type="text"
                    value={replyText}
                    onChange={(e) => setReplyText(e.target.value)}
                    onKeyDown={(e) => e.key === "Enter" && handleSendReply(c.lesson_id, c.id)}
                    placeholder="Nhập câu trả lời trực tiếp của Chủ kênh..."
                    className="flex-1 p-2.5 rounded-xl text-xs bg-gray-50 border border-gray-200 focus:bg-white focus:border-indigo-500 outline-none"
                  />
                  <button
                    type="button"
                    onClick={() => handleSendReply(c.lesson_id, c.id)}
                    disabled={isSendingReply || !replyText.trim()}
                    className="px-4 py-2.5 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white text-xs font-extrabold transition-all disabled:opacity-50 flex items-center gap-1.5"
                  >
                    {isSendingReply ? <Loader2 className="w-3.5 h-3.5 animate-spin" /> : <Send className="w-3.5 h-3.5" />}
                    Gửi
                  </button>
                </div>
              )}
            </div>
          ))}
        </div>
      )}

      {/* Phân Trang */}
      {totalPages > 1 && (
        <div className="flex items-center justify-between p-4 rounded-2xl bg-white border border-gray-100 shadow-sm text-xs">
          <p className="text-gray-500 font-medium">
            Trang <strong className="text-gray-900">{page + 1}</strong> / {totalPages} (Tổng {total} bình luận)
          </p>
          <div className="flex gap-2">
            <button
              disabled={page === 0}
              onClick={() => setPage(page - 1)}
              className="p-2 rounded-xl border border-gray-200 hover:bg-gray-50 disabled:opacity-40 transition-all cursor-pointer"
            >
              <ChevronLeft className="w-4 h-4" />
            </button>
            <button
              disabled={page >= totalPages - 1}
              onClick={() => setPage(page + 1)}
              className="p-2 rounded-xl border border-gray-200 hover:bg-gray-50 disabled:opacity-40 transition-all cursor-pointer"
            >
              <ChevronRight className="w-4 h-4" />
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
