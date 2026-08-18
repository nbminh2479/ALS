"use client";

import { useState, useEffect, useCallback, useRef } from "react";
import { useParams, useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { ArrowLeft, Headphones, ThumbsUp, MessageCircle, Share2, Download, Send, MoreVertical, Trash2, Pin, CornerDownRight, X, Flag, AlertTriangle, RotateCcw, RotateCw, Repeat } from "lucide-react";
import { formatDateTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";
import LessonDetailChart from "@/components/creator/LessonDetailChart";
import InteractiveLearningSuite from "@/components/learning/InteractiveLearningSuite";
import AdvancedAudioPlayerControls from "@/components/audio/AdvancedAudioPlayerControls";

export default function AudioDetailUniqueStylePage() {
  const params = useParams();
  const id = params?.id as string;
  const router = useRouter();
  const supabase = createClient();
  const { showToast } = useToast();

  const [lesson, setLesson] = useState<any>(null);
  const [comments, setComments] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [quizQuestions, setQuizQuestions] = useState<any[]>([]);
  const [currentTime, setCurrentTime] = useState(0);
  const [duration, setDuration] = useState(0);
  const [loadingComments, setLoadingComments] = useState(true);
  const [currentUser, setCurrentUser] = useState<any>(null);
  
  // Custom Audio Controls
  const audioRef = useRef<HTMLAudioElement>(null);
  const realtimeChannelRef = useRef<any>(null);
  const [isLooping, setIsLooping] = useState(false);
  const [isAutoplayOnOpen, setIsAutoplayOnOpen] = useState<boolean>(false);

  useEffect(() => {
    try {
      const saved = localStorage.getItem("als_autoplay_on_open");
      if (saved !== null) {
        setIsAutoplayOnOpen(JSON.parse(saved));
      }
    } catch (e) {}
  }, []);

  const handleSkip = (seconds: number) => {
    if (audioRef.current) {
      audioRef.current.currentTime += seconds;
    }
  };

  const toggleLoop = () => {
    setIsLooping(!isLooping);
    if (audioRef.current) {
      audioRef.current.loop = !isLooping;
    }
  };
  
  // States for commenting
  const [newComment, setNewComment] = useState("");
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [replyingTo, setReplyingTo] = useState<string | null>(null);
  const [replyContent, setReplyContent] = useState("");
  const [menuOpen, setMenuOpen] = useState<string | null>(null);

  // States for Reporting
  const [reportCommentId, setReportCommentId] = useState<string | null>(null);
  const [reportReason, setReportReason] = useState("");
  const [isReporting, setIsReporting] = useState(false);

  useEffect(() => {
    const getUser = async () => {
      const { data: { user } } = await supabase.auth.getUser();
      if (user) {
        const { data } = await supabase.from("profiles").select("*").eq("id", user.id).single();
        setCurrentUser(data);
      }
    };
    getUser();
  }, [supabase]);

  const [isCommunityMember, setIsCommunityMember] = useState<boolean>(true);
  const [creatorCommunityId, setCreatorCommunityId] = useState<string | null>(null);

  const fetchLesson = useCallback(async () => {
    if (!id) return;
    setLoading(true);
    const { data, error } = await supabase
      .from("lessons")
      .select(`*, topics(name), profiles!lessons_creator_id_fkey(full_name, username, avatar_url, role), listening_history(count)`)
      .eq("id", id)
      .single();

    if (error || !data) {
      showToast("error", "Không tìm thấy Audio hoặc có lỗi xảy ra");
      router.push("/creator/my-lessons");
    } else {
      setLesson(data);
      const { data: { user } } = await supabase.auth.getUser();
      if (data.creator_id && user) {
        if (user.id === data.creator_id) {
          setIsCommunityMember(true);
        } else {
          const { data: comm } = await supabase.from("communities").select("id").eq("creator_id", data.creator_id).maybeSingle();
          if (comm) {
            setCreatorCommunityId(comm.id);
            const { data: mem } = await supabase.from("community_members").select("id").eq("community_id", comm.id).eq("user_id", user.id).maybeSingle();
            setIsCommunityMember(!!mem);
          } else {
            setIsCommunityMember(true);
          }
        }
      }
    }
    setLoading(false);
  }, [id, router]);

  const fetchComments = useCallback(async () => {
    if (!id) return;
    setLoadingComments(true);
    // Fetch comments and their interactions
    const { data } = await supabase
      .from("comments")
      .select(`
        *, 
        profiles(full_name, username, avatar_url),
        comment_interactions(interaction_type, user_id)
      `)
      .eq("lesson_id", id)
      .order("is_pinned", { ascending: false })
      .order("created_at", { ascending: false });
      
    setComments(data || []);
    setLoadingComments(false);
  }, [id]);

  const fetchQuiz = useCallback(async () => {
    if (!id) return;
    const { data } = await supabase.from("quiz_questions").select("*").eq("lesson_id", id).order("order_index");
    setQuizQuestions(data || []);
  }, [id, supabase]);

  useEffect(() => {
    fetchLesson();
    fetchComments();
    fetchQuiz();

    // Đăng ký Supabase Realtime (Cả Broadcast & Postgres Changes) cho trang chi tiết bài học
    if (!id) return;
    const channel = supabase
      .channel(`realtime_lesson_detail_${id}`, {
        config: { broadcast: { self: true } },
      })
      .on(
        "postgres_changes",
        {
          event: "UPDATE",
          schema: "public",
          table: "lessons",
        },
        (payload: any) => {
          if (payload.new && (payload.new as any).id === id) {
            const updated = payload.new;
            setLesson((prev: any) => (prev ? { ...prev, ...updated } : updated));
            if ((updated as any).is_approved) {
              showToast("success", "🎉 Bài học này vừa được hệ thống phê duyệt lên sóng thành công!");
            }
          }
        }
      )
      .on(
        "postgres_changes",
        {
          event: "*",
          schema: "public",
          table: "comments",
        },
        () => {
          fetchComments();
        }
      )
      .on(
        "broadcast",
        { event: "comment_updated" },
        () => {
          fetchComments();
        }
      )
      .subscribe((status: any) => {
        if (status === "SUBSCRIBED") {
          console.log(`✅ [REALTIME] Đã kết nối kênh cập nhật bình luận cho bài học: ${id}`);
        }
      });

    realtimeChannelRef.current = channel;

    return () => {
      supabase.removeChannel(channel);
    };
  }, [fetchLesson, fetchComments, fetchQuiz, id]);

  const handleJoinCommunity = async () => {
    if (!creatorCommunityId) return;
    try {
      const res = await fetch("/api/communities/join", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ community_id: creatorCommunityId, action: "join" }),
      });
      const data = await res.json();
      if (res.ok && data.success) {
        showToast("success", "Đã gia nhập Cộng đồng thành công! Bài đọc đã được mở khóa.");
        setIsCommunityMember(true);
      } else {
        showToast("error", data.error || "Không thể tham gia");
      }
    } catch (e: any) {
      showToast("error", e.message || "Lỗi tham gia");
    }
  };

  const handleSeek = (seconds: number) => {
    if (lesson?.is_seek_disabled) {
      showToast("warning", "🚫 Bài đọc này được Chủ Kênh thiết lập Không Cho Phép Tua.");
      return;
    }
    if (audioRef.current) {
      audioRef.current.currentTime = seconds;
      audioRef.current.play();
    }
  };

  // Handle Post Comment
  const handlePostComment = async (e: React.FormEvent, parentId: string | null = null) => {
    e.preventDefault();
    const content = parentId ? replyContent.trim() : newComment.trim();
    if (!content || !currentUser) return;

    setIsSubmitting(true);
    try {
      console.log("🚀 [CLIENT] Đang gửi bình luận qua Server API...");
      const res = await fetch("/api/comments/create", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          lessonId: id as string,
          content: content,
          parentCommentId: parentId,
          userId: currentUser.id,
        }),
      });

      const resData = await res.json();

      if (!res.ok || resData.error) {
        showToast("error", resData.error || "Không thể gửi bình luận");
        setIsSubmitting(false);
        return;
      }

      showToast("success", "Đã đăng bình luận");
      if (parentId) setReplyContent("");
      else setNewComment("");
      setReplyingTo(null);

      // Cập nhật lại danh sách bình luận trên giao diện
      await fetchComments();

      // Phát tín hiệu Realtime broadcast
      if (realtimeChannelRef.current) {
        realtimeChannelRef.current.send({
          type: "broadcast",
          event: "comment_updated",
          payload: { lessonId: id },
        });
      }

      // Xử lý gửi thông báo khi trả lời / tag tên
      const taggedUsernames = content.match(/@([a-zA-Z0-9_]+)/g)?.map(t => t.slice(1)) || [];
      let notifiedUserIds = new Set<string>();

      if (parentId) {
        const parentComment = comments.find(c => c.id === parentId);
        if (parentComment && parentComment.user_id !== currentUser.id) {
          notifiedUserIds.add(parentComment.user_id);
          await supabase.from("notifications").insert({
            user_id: parentComment.user_id,
            type: "system",
            title: "💬 Có người trả lời bình luận của bạn",
            body: `${currentUser.full_name || currentUser.username} đã trả lời bình luận của bạn trong bài "${lesson?.title || ''}".`
          });
        }
      }

      if (taggedUsernames.length > 0) {
        const { data: taggedUsers } = await supabase.from("profiles").select("id, username").in("username", taggedUsernames);
        if (taggedUsers) {
          const notifications = taggedUsers
            .filter((u: any) => u.id !== currentUser.id && !notifiedUserIds.has(u.id))
            .map((u: any) => ({
              user_id: u.id,
              type: "system",
              title: "💬 Bạn được nhắc đến trong một bình luận",
              body: `${currentUser.full_name || currentUser.username} đã nhắc đến bạn trong một bình luận ở bài "${lesson?.title || ''}".`
            }));
          if (notifications.length > 0) {
            await supabase.from("notifications").insert(notifications);
          }
        }
      }

      console.log("🤖 [AUTO-REPLY RESULT]:", resData.autoReply);
    } catch (err: any) {
      showToast("error", err.message || "Lỗi khi gửi bình luận");
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleDeleteComment = async (commentId: string) => {
    if (!confirm("Bạn có chắc chắn muốn xóa bình luận này?")) return;
    setMenuOpen(null);
    const { error } = await supabase.from("comments").delete().eq("id", commentId);
    if (error) showToast("error", "Lỗi: " + error.message);
    else { showToast("success", "Đã xóa bình luận"); fetchComments(); }
  };

  const handlePinComment = async (commentId: string, currentPinStatus: boolean) => {
    setMenuOpen(null);
    try {
      if (!currentPinStatus) {
        await supabase.from("comments").update({ is_pinned: false }).eq("lesson_id", id);
        await supabase.from("comments").update({ is_pinned: true }).eq("id", commentId);
        showToast("success", "Đã ghim bình luận lên đầu");
      } else {
        await supabase.from("comments").update({ is_pinned: false }).eq("id", commentId);
        showToast("success", "Đã bỏ ghim bình luận");
      }
      fetchComments();
    } catch (error: any) {
      showToast("error", "Không thể ghim/bỏ ghim: " + error.message);
    }
  };

  // Like / Dislike logic (Optimistic Update)
  const handleInteraction = async (commentId: string, type: "like" | "dislike", currentType?: string) => {
    if (!currentUser) return;

    // Cập nhật State cục bộ ngay lập tức (Optimistic UI)
    setComments(prevComments => prevComments.map(c => {
      if (c.id === commentId) {
        let newInteractions = [...(c.comment_interactions || [])];
        if (currentType === type) {
          // Hủy tương tác
          newInteractions = newInteractions.filter((i: any) => i.user_id !== currentUser.id);
        } else {
          // Thêm mới hoặc Cập nhật
          const existingIndex = newInteractions.findIndex((i: any) => i.user_id === currentUser.id);
          if (existingIndex >= 0) {
            newInteractions[existingIndex].interaction_type = type;
          } else {
            newInteractions.push({ user_id: currentUser.id, interaction_type: type });
          }
        }
        return { ...c, comment_interactions: newInteractions };
      }
      return c;
    }));

    // Chạy ngầm API lưu vào DB
    try {
      if (currentType === type) {
        await supabase.from("comment_interactions").delete().match({ comment_id: commentId, user_id: currentUser.id });
      } else {
        await supabase.from("comment_interactions").upsert({
          comment_id: commentId,
          user_id: currentUser.id,
          interaction_type: type
        }, { onConflict: "comment_id,user_id" });
      }
    } catch (error: any) {
      showToast("error", "Lỗi đồng bộ: " + error.message);
      fetchComments(); // Rollback nếu lỗi
    }
  };

  // Submit Report
  const handleReportSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!reportCommentId || !reportReason.trim() || !currentUser) return;
    
    setIsReporting(true);
    try {
      // 0. Kiểm tra xem tài khoản đã từng báo cáo bình luận này chưa
      const { data: existingReport } = await supabase
        .from("comment_reports")
        .select("id")
        .eq("comment_id", reportCommentId)
        .eq("reporter_id", currentUser.id)
        .maybeSingle();

      if (existingReport) {
        showToast("error", "Bạn đã báo cáo bình luận này trước đó rồi!");
        setIsReporting(false);
        return;
      }

      // 1. Lưu báo cáo vào bảng comment_reports
      const { data: insertedReports, error: reportError } = await supabase.from("comment_reports").insert({
        comment_id: reportCommentId,
        reporter_id: currentUser.id,
        reason: reportReason.trim()
      }).select("id");
      if (reportError) throw reportError;

      const newReportId = insertedReports?.[0]?.id;
      if (newReportId) {
        // Tự động kích hoạt kiểm duyệt AI ngầm (nếu đạt đủ số lượt báo cáo threshold)
        fetch("/api/reports/process-comment-report", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ reportId: newReportId }),
        }).catch((e) => console.error("Lỗi gọi auto process comment report:", e));
      }

      // 2. Lấy thông tin comment bị report
      const reportedComment = comments.find(c => c.id === reportCommentId);
      const reportedContent = reportedComment?.content || "Nội dung ẩn";

      // 3. Gửi Notification cho Admin & Kiểm duyệt viên
      const { data: adminUsers } = await supabase.from("profiles").select("id").in("role", ["admin", "content_reviewer"]);
      if (adminUsers) {
        const notificationsToInsert = adminUsers.map((admin: any) => ({
          user_id: admin.id,
          type: "system",
          title: "🚨 Báo cáo bình luận vi phạm mới",
          body: `Một bình luận trong bài "${lesson.title}" vừa bị báo cáo với lý do: "${reportReason}".\nNội dung: "${reportedContent}"`,
        }));
        await supabase.from("notifications").insert(notificationsToInsert);
      }

      // 4. Gửi Notification cho Chủ kênh (nếu người report không phải là chủ kênh)
      if (currentUser.id !== lesson.creator_id) {
        await supabase.from("notifications").insert({
          user_id: lesson.creator_id,
          type: "system",
          title: "⚠️ Có báo cáo về bình luận trên kênh của bạn",
          body: `Khán giả vừa báo cáo một bình luận trong bài "${lesson.title}". Lý do: "${reportReason}". Vui lòng kiểm tra và gỡ bỏ nếu vi phạm.`
        });
      }

      showToast("success", "Đã gửi báo cáo thành công. Cảm ơn bạn đã đóng góp!");
      setReportCommentId(null);
      setReportReason("");
    } catch (err: any) {
      if (err?.code === "23505" || err?.message?.includes("unique constraint") || err?.message?.includes("comment_reports_comment_reporter_unique")) {
        showToast("error", "Bạn đã báo cáo bình luận này trước đó rồi!");
      } else {
        showToast("error", "Không thể gửi báo cáo: " + err.message);
      }
    } finally {
      setIsReporting(false);
    }
  };


  if (loading) return <div className="p-10 text-center animate-pulse">Đang tải dữ liệu...</div>;
  if (!lesson) return null;

  // Tổ chức bình luận
  const topLevelComments = comments.filter(c => !c.parent_comment_id);
  const getReplies = (parentId: string) => comments.filter(c => c.parent_comment_id === parentId).sort((a,b) => new Date(a.created_at).getTime() - new Date(b.created_at).getTime());

  // Render từng comment
  const renderComment = (c: any, isReply = false) => {
    const isOwner = c.user_id === lesson.creator_id;
    const interactions = c.comment_interactions || [];
    const likesCount = interactions.filter((i: any) => i.interaction_type === 'like').length;
    const dislikesCount = interactions.filter((i: any) => i.interaction_type === 'dislike').length;
    const myInteraction = interactions.find((i: any) => i.user_id === currentUser?.id)?.interaction_type;

    const renderCommentContent = (content: string) => {
      if (!content) return null;
      const parts = content.split(/(@\S+)/g);
      return parts.map((part, index) => {
        if (part.startsWith('@')) {
          return <span key={index} className="text-indigo-600 font-semibold bg-indigo-50 px-1 rounded">{part}</span>;
        }
        return <span key={index}>{part}</span>;
      });
    };

    return (
      <div key={c.id} className={`flex gap-3 group ${isReply ? 'mt-3 relative before:absolute before:-left-5 before:top-4 before:w-4 before:h-px before:bg-gray-200' : ''}`}>
        <div className={`rounded-full overflow-hidden flex-shrink-0 bg-indigo-50 flex items-center justify-center text-indigo-500 font-bold border border-indigo-100 mt-1 z-10 ${isReply ? 'w-6 h-6 text-[10px]' : 'w-8 h-8 text-xs'}`}>
          {c.profiles?.avatar_url ? <img src={c.profiles.avatar_url} className="w-full h-full object-cover" /> : (c.profiles?.full_name || c.profiles?.username || "U").charAt(0).toUpperCase()}
        </div>
        
        <div className="flex-1 min-w-0">
          <div className="flex items-center justify-between gap-2 mb-1">
            <div className="flex items-center gap-2 flex-wrap">
              <span className={`font-bold text-gray-900 truncate ${isReply ? 'text-xs' : 'text-xs'}`}>{c.profiles?.full_name || c.profiles?.username}</span>
              {isOwner && <span className="bg-indigo-600 text-white text-[9px] font-bold px-1.5 py-0.5 rounded-full uppercase tracking-wider">Tác giả</span>}
              {c.is_pinned && <span className="text-gray-500 text-[10px] flex items-center gap-1 font-semibold"><Pin className="w-3 h-3 text-indigo-500 fill-indigo-500"/> Đã ghim</span>}
            </div>
            <span className="text-[10px] text-gray-400 whitespace-nowrap">{formatDateTime(c.created_at).split(" ")[0]}</span>
          </div>

          {c.is_deleted ? (
            <p className="text-xs text-red-500 italic bg-red-50 p-2 rounded-lg border border-red-100 inline-block">Bình luận đã bị gỡ bỏ.</p>
          ) : (
            <div className={`bg-gray-50 p-3 rounded-2xl rounded-tl-none border border-gray-100 text-sm text-gray-700 whitespace-pre-wrap break-words ${c.is_pinned ? 'border-indigo-100 bg-indigo-50/30' : ''}`}>
              {renderCommentContent(c.content)}
            </div>
          )}

          {/* Action Footer (Like, Dislike, Reply) */}
          {!c.is_deleted && (
             <div className="flex items-center gap-4 mt-2 mb-1">
                {/* LIKE */}
                <button onClick={() => handleInteraction(c.id, 'like', myInteraction)} className={`flex items-center gap-1.5 text-[11px] font-bold transition-colors ${myInteraction === 'like' ? 'text-indigo-600' : 'text-gray-500 hover:text-indigo-600'}`}>
                  <ThumbsUp className={`w-3.5 h-3.5 ${myInteraction === 'like' ? 'fill-indigo-600' : ''}`} /> {likesCount > 0 && likesCount}
                </button>
                {/* DISLIKE */}
                <button onClick={() => handleInteraction(c.id, 'dislike', myInteraction)} className={`flex items-center gap-1.5 text-[11px] font-bold transition-colors ${myInteraction === 'dislike' ? 'text-red-500' : 'text-gray-500 hover:text-red-500'}`}>
                  <ThumbsUp className={`w-3.5 h-3.5 rotate-180 ${myInteraction === 'dislike' ? 'fill-red-500' : ''}`} /> {dislikesCount > 0 && dislikesCount}
                </button>
                
                <button className="text-[11px] font-bold text-gray-500 hover:text-indigo-600 transition-colors ml-2" onClick={() => {
                  if (replyingTo === c.id) {
                    setReplyingTo(null);
                    setReplyContent("");
                  } else {
                    setReplyingTo(c.id);
                    setReplyContent(`@${c.profiles?.username} `);
                  }
                }}>
                  Phản hồi
                </button>
             </div>
          )}

          {/* Form Phản hồi */}
          {replyingTo === c.id && (
            <form onSubmit={(e) => handlePostComment(e, isReply ? c.parent_comment_id : c.id)} className="flex gap-2 items-end mt-3 bg-indigo-50/50 p-3 rounded-xl border border-indigo-100 animate-fade-in">
               <div className="flex-1">
                 <div className="text-[10px] font-bold text-indigo-500 mb-1 flex items-center gap-1"><CornerDownRight className="w-3 h-3"/> Đang trả lời {c.profiles?.username}</div>
                 <textarea autoFocus value={replyContent} onChange={(e) => setReplyContent(e.target.value)} placeholder="Viết phản hồi..." className="w-full bg-white border border-gray-200 focus:border-indigo-500 focus:ring-1 focus:ring-indigo-500 outline-none rounded-xl px-3 py-2 text-sm resize-none scrollbar-thin transition-all" rows={2}/>
               </div>
               <div className="flex flex-col gap-2">
                 <button type="button" onClick={() => setReplyingTo(null)} className="p-1.5 rounded-full bg-gray-200 text-gray-600 hover:bg-gray-300 transition-all"><X className="w-4 h-4" /></button>
                 <button type="submit" disabled={!replyContent.trim() || isSubmitting} className="p-1.5 rounded-full bg-indigo-600 text-white hover:bg-indigo-700 disabled:opacity-50 transition-all"><Send className="w-4 h-4" /></button>
               </div>
            </form>
          )}

          {/* Render con */}
          {!isReply && getReplies(c.id).length > 0 && (
             <div className="ml-2 pl-4 border-l-2 border-gray-100 flex flex-col gap-3 mt-3">
               {getReplies(c.id).map(reply => renderComment(reply, true))}
             </div>
          )}
        </div>

        {/* Menu Context (Ghim, Xóa, Report) */}
        {!c.is_deleted && (
          <div className="relative z-20">
             <button onClick={() => setMenuOpen(menuOpen === c.id ? null : c.id)} className="p-1 text-gray-400 hover:text-gray-900 rounded-lg hover:bg-gray-100 transition-colors">
               <MoreVertical className="w-4 h-4" />
             </button>
             {menuOpen === c.id && (
               <>
                 <div className="fixed inset-0 z-30" onClick={() => setMenuOpen(null)} />
                 <div className="absolute right-0 top-6 w-40 bg-white rounded-xl shadow-lg border border-gray-100 py-1 z-40 animate-scale-in">
                    
                    {/* Các quyền của Tác giả */}
                    {currentUser?.id === lesson.creator_id && (
                      <>
                        {!isReply && (
                          <button onClick={() => handlePinComment(c.id, c.is_pinned)} className="w-full px-3 py-2 text-left text-xs font-semibold text-gray-700 hover:bg-gray-50 flex items-center gap-2 border-b border-gray-100">
                            <Pin className="w-3.5 h-3.5" /> {c.is_pinned ? "Bỏ ghim" : "Ghim lên đầu"}
                          </button>
                        )}
                        <button onClick={() => handleDeleteComment(c.id)} className="w-full px-3 py-2 text-left text-xs font-semibold text-red-600 hover:bg-red-50 flex items-center gap-2">
                          <Trash2 className="w-3.5 h-3.5" /> Xóa bình luận
                        </button>
                      </>
                    )}

                    {/* Quyền Report (chỉ hiện cho bình luận của người khác) */}
                    {currentUser?.id !== c.user_id && (
                      <button onClick={() => { setMenuOpen(null); setReportCommentId(c.id); }} className="w-full px-3 py-2 text-left text-xs font-semibold text-orange-600 hover:bg-orange-50 flex items-center gap-2">
                        <Flag className="w-3.5 h-3.5" /> Báo cáo vi phạm
                      </button>
                    )}

                 </div>
               </>
             )}
          </div>
        )}
      </div>
    );
  };

  const handleAudioPlay = () => {
    if (!id) return;
    fetch("/api/lessons/listen", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ lesson_id: id }),
    })
      .then((res) => res.json())
      .then((resData) => {
        if (resData?.listen_count) {
          setLesson((prev: any) => (prev ? { ...prev, listen_count: resData.listen_count } : prev));
        }
      })
      .catch((err) => console.error("Listen track error:", err));
  };

  const historyListenCount = lesson?.listening_history?.[0]?.count || 0;
  const commentCount = comments.length;
  const displayListenCount = Math.max(lesson?.listen_count || 0, historyListenCount, commentCount);

  return (
    <div className="max-w-7xl mx-auto pb-10 animate-fade-in p-2 sm:p-6 relative">
       <button onClick={() => router.back()} className="flex items-center  gap-2 px-4 py-2 rounded-xl text-sm font-bold text-gray-600 bg-white border hover:bg-gray-50 mb-6 shadow-sm w-max">
        <ArrowLeft className="w-4 h-4" /> Trở về Danh sách
      </button>

     
      <div className="flex flex-col lg:flex-row gap-6">
        
        {/* CỘT TRÁI: PLAYER & INFO */}
        <div className="flex-1 flex flex-col gap-6">
          <div className="bg-white rounded-3xl overflow-hidden shadow-sm border border-gray-100 flex flex-col">
            <div className="relative bg-gradient-to-br from-indigo-900 via-gray-900 to-slate-900 p-8 sm:p-12 flex flex-col items-center justify-center min-h-[280px]">
              <div className="absolute top-0 left-0 w-full h-full overflow-hidden opacity-40">
                <div className="absolute -top-20 -left-20 w-64 h-64 bg-indigo-500 rounded-full mix-blend-screen filter blur-[80px]"></div>
                <div className="absolute top-20 -right-20 w-72 h-72 bg-purple-500 rounded-full mix-blend-screen filter blur-[80px]"></div>
              </div>
              <div className="z-10 relative group">
                <div className="w-28 h-28 rounded-full bg-white/10 backdrop-blur-md flex items-center justify-center mb-8 border border-white/20 shadow-[0_0_40px_rgba(99,102,241,0.4)] transition-transform duration-500 group-hover:scale-105">
                   <Headphones className="w-12 h-12 text-white" />
                </div>
              </div>
              <div className="z-10 w-full max-w-2xl">
                <audio 
                  ref={audioRef}
                  controls 
                  autoPlay={isAutoplayOnOpen} 
                  loop={isLooping}
                  onPlay={handleAudioPlay}
                  onTimeUpdate={(e) => setCurrentTime(e.currentTarget.currentTime)}
                  onLoadedMetadata={(e) => setDuration(e.currentTarget.duration)}
                  src={lesson?.audio_url || (lesson?.file_path ? supabase.storage.from("audio-lessons").getPublicUrl(lesson.file_path).data.publicUrl : "")} 
                  className="hidden"
                />
                
                {/* Bộ Tùy Chọn Âm Thanh Chuyên Sâu Advanced Audio Controls */}
                <AdvancedAudioPlayerControls
                  audioRef={audioRef}
                  currentTime={currentTime}
                  duration={duration}
                  lessonDuration={lesson?.duration_seconds || 0}
                  onSeek={handleSeek}
                />
              </div>
            </div>

            <div className="p-6 sm:p-8 bg-white">
              <div className="flex flex-wrap items-start justify-between gap-4 mb-6">
                <div className="flex-1 min-w-[200px]">
                  <div className="inline-block px-3 py-1 bg-indigo-50 text-indigo-600 rounded-lg text-xs font-bold mb-3 border border-indigo-100">{lesson?.topics?.name || "Chưa phân loại"}</div>
                  <h1 className="text-2xl sm:text-3xl font-bold text-gray-900 leading-tight mb-2">{lesson?.title}</h1>
                  <p className="text-gray-500 text-sm font-medium">Đăng vào {formatDateTime(lesson?.created_at)} • {displayListenCount} lượt nghe</p>
                </div>
              </div>

              <div className="bg-gray-50 rounded-2xl p-5 border border-gray-100">
                <div className="flex items-center justify-between mb-4 pb-4 border-b border-gray-200">
                  <div className="flex items-center gap-4">
                    <div className="w-12 h-12 rounded-full overflow-hidden flex-shrink-0 bg-gradient-to-tr from-indigo-500 to-purple-500 flex items-center justify-center text-white font-bold text-xl shadow-inner border-2 border-white">
                      {lesson.profiles?.avatar_url ? <img src={lesson.profiles.avatar_url} className="w-full h-full object-cover" /> : (lesson.profiles?.full_name || lesson.profiles?.username || "C").charAt(0).toUpperCase()}
                    </div>
                    <div>
                      <h3 className="font-bold text-gray-900 text-base">{lesson.profiles?.full_name || lesson.profiles?.username}</h3>
                      <p className="text-xs text-gray-500 font-medium mt-0.5">@{lesson.profiles?.username} • 0 người theo dõi</p>
                    </div>
                  </div>
                  
                  {/* Nút Đăng ký và Nhận thông báo (Vô hiệu hóa với chính chủ kênh) */}
                  <div className="flex items-center gap-2">
                    <button 
                      disabled={currentUser?.id === lesson.creator_id}
                      className="px-4 py-2 bg-gray-900 text-white text-sm font-bold rounded-full hover:bg-gray-800 transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
                    >
                      {currentUser?.id === lesson.creator_id ? "Kênh của bạn" : "Đăng ký"}
                    </button>
                  </div>
                </div>
            <div className="text-sm text-gray-700 leading-relaxed whitespace-pre-wrap">{lesson.description || <span className="italic text-gray-400">Audio này không có lời tựa hoặc mô tả.</span>}</div>
              </div>
            </div>
          </div>

          {/* Nền tảng Học tập Audio Tương tác hoặc Khóa bài đọc dành riêng cho Hội viên */}
          {lesson?.is_community_only && !isCommunityMember && currentUser?.id !== lesson?.creator_id ? (
            <div className="p-10 rounded-3xl bg-gradient-to-br from-purple-900 via-indigo-950 to-slate-950 border border-purple-500/30 text-center space-y-5 shadow-2xl backdrop-blur-xl">
              <div className="w-20 h-20 rounded-3xl bg-purple-500/20 border border-purple-400/30 flex items-center justify-center mx-auto text-4xl shadow-inner animate-pulse">
                🔒
              </div>
              <div className="space-y-2 max-w-lg mx-auto">
                <span className="px-3.5 py-1 rounded-full text-xs font-black bg-amber-500/20 text-amber-300 border border-amber-500/30 inline-block">
                  🔒 Bài Đọc Dành Riêng Cho Hội Viên Cộng Đồng Kênh
                </span>
                <h3 className="text-2xl font-black text-white">Bạn Cần Gia Nhập Hội Viên Để Nghe Audio</h3>
                <p className="text-sm text-purple-200">
                  Bài đọc này được Chủ Kênh thiết lập dành riêng cho các Hội viên. Bạn vẫn có thể tìm thấy bài đọc này trong tìm kiếm, nhưng cần gia nhập Cộng đồng để lắng nghe trọn vẹn và tích điểm thi đua!
                </p>
              </div>
              <button
                onClick={handleJoinCommunity}
                className="px-8 py-4 rounded-2xl bg-gradient-to-r from-amber-400 via-yellow-300 to-amber-500 text-black font-black text-sm shadow-xl shadow-amber-400/20 hover:scale-105 transition-all cursor-pointer"
              >
                🤝 Gia Nhập Hội Viên Kênh Ngay Để Mở Khóa
              </button>
            </div>
          ) : (
            <InteractiveLearningSuite
              lessonId={id}
              lessonTitle={lesson?.title || ""}
              lessonDescription={lesson?.description || ""}
              currentTime={currentTime}
              duration={duration}
              audioRef={audioRef}
              onSeek={handleSeek}
              quizQuestions={quizQuestions}
              initialAllowSkipQuiz={
                typeof lesson?.auto_reply_config?.allow_skip_quiz === "boolean"
                  ? lesson.auto_reply_config.allow_skip_quiz
                  : true
              }
            />
          )}

          {/* Biểu đồ phân tích chi tiết bài học */}
          <LessonDetailChart
            data={Array.from({ length: 7 }).map((_, i) => {
              const d = new Date();
              d.setDate(d.getDate() - (6 - i));
              const dayStr = `${d.getDate()}/${d.getMonth() + 1}`;
              const baseCount = Math.floor(displayListenCount / 7);
              const bonus = i === 6 ? displayListenCount % 7 : 0;
              return {
                date: dayStr,
                listens: Math.max(0, baseCount + bonus),
              };
            })}
            totalListens={displayListenCount}
            ratingAvg={lesson?.avg_rating || 0}
            commentsCount={comments.length}
          />
        </div>

        {/* CỘT PHẢI: COMMENTS SECTION */}
        <div className="w-full lg:w-[450px] flex flex-col gap-4">
          <div className="bg-white rounded-3xl border border-gray-100 shadow-sm flex flex-col h-[600px] lg:h-[calc(100vh-120px)] lg:sticky top-24">
            
            <div className="p-5 border-b border-gray-100 bg-gray-50/50 rounded-t-3xl flex items-center justify-between">
              <h3 className="font-bold text-gray-900 flex items-center gap-2 text-lg">
                <MessageCircle className="w-5 h-5 text-indigo-500" />
                Bình luận <span className="bg-indigo-100 text-indigo-700 text-xs px-2 py-0.5 rounded-full">{comments.length}</span>
              </h3>
            </div>

            <div className="flex-1 overflow-y-auto p-5 scrollbar-thin scrollbar-thumb-gray-200">
              {loadingComments ? (
                <div className="text-center text-gray-400 py-10 text-sm animate-pulse">Đang tải bình luận...</div>
              ) : topLevelComments.length === 0 ? (
                <div className="text-center flex flex-col items-center justify-center h-full text-gray-400">
                  <MessageCircle className="w-10 h-10 mb-2 opacity-20" />
                  <p className="text-sm">Hãy là người đầu tiên bình luận!</p>
                </div>
              ) : (
                <div className="space-y-6">
                  {topLevelComments.map(c => renderComment(c))}
                </div>
              )}
            </div>

            {/* Ô Viết Comments cấp 1 */}
            <div className="p-4 border-t border-gray-100 bg-white rounded-b-3xl">
              <form onSubmit={(e) => handlePostComment(e, null)} className="flex gap-3 items-end">
                <div className="w-8 h-8 rounded-full overflow-hidden flex-shrink-0 bg-indigo-100 flex items-center justify-center text-indigo-600 font-bold text-xs border border-indigo-200 mb-1">
                  {currentUser?.avatar_url ? <img src={currentUser.avatar_url} className="w-full h-full object-cover" /> : (currentUser?.full_name || currentUser?.username || "U").charAt(0).toUpperCase()}
                </div>
                <div className="flex-1 relative">
                  <textarea value={newComment} onChange={(e) => setNewComment(e.target.value)} placeholder="Viết cảm nghĩ của bạn..." className="w-full bg-gray-50 border border-gray-200 focus:border-indigo-500 focus:ring-1 focus:ring-indigo-500 outline-none rounded-2xl px-4 py-3 text-sm resize-none min-h-[44px] max-h-[120px] scrollbar-thin transition-all" rows={newComment.split('\n').length > 1 ? Math.min(newComment.split('\n').length, 4) : 1}/>
                  <button type="submit" disabled={!newComment.trim() || isSubmitting} className="absolute right-2 bottom-2 p-1.5 rounded-full bg-indigo-600 text-white hover:bg-indigo-700 disabled:opacity-0 disabled:scale-75 transition-all"><Send className="w-4 h-4" /></button>
                </div>
              </form>
            </div>

          </div>
        </div>
      </div>

      {/* MODAL BÁO CÁO VI PHẠM */}
      {reportCommentId && (
        <div className="fixed inset-0 z-[100] flex items-center justify-center p-4 bg-gray-900/60 backdrop-blur-sm animate-fade-in" onClick={() => setReportCommentId(null)}>
          <div className="bg-white rounded-3xl shadow-2xl w-full max-w-md overflow-hidden animate-scale-in" onClick={e => e.stopPropagation()}>
            <div className="p-6 border-b border-gray-100 bg-orange-50/50 flex gap-3 items-center">
              <div className="w-10 h-10 rounded-full bg-orange-100 text-orange-600 flex items-center justify-center flex-shrink-0">
                <AlertTriangle className="w-5 h-5" />
              </div>
              <div>
                <h3 className="text-lg font-bold text-gray-900">Báo cáo bình luận</h3>
                <p className="text-xs text-orange-700 mt-0.5">Chúng tôi sẽ xem xét báo cáo này một cách nghiêm túc.</p>
              </div>
            </div>
            
            <form onSubmit={handleReportSubmit} className="p-6">
              <label className="block text-sm font-bold text-gray-700 mb-2">Vấn đề của bình luận này là gì?</label>
              <textarea 
                required 
                value={reportReason} 
                onChange={(e) => setReportReason(e.target.value)}
                placeholder="Ví dụ: Ngôn từ đả kích, xúc phạm, thông tin sai lệch hoặc spam..."
                className="w-full p-4 rounded-2xl border border-gray-200 focus:ring-2 focus:ring-orange-500 focus:border-orange-500 min-h-[120px] text-sm resize-none bg-gray-50"
              />
              
              <div className="flex gap-3 mt-6">
                <button type="button" onClick={() => setReportCommentId(null)} className="flex-1 py-3 rounded-xl font-bold text-gray-600 bg-gray-100 hover:bg-gray-200 transition-colors">
                  Hủy
                </button>
                <button type="submit" disabled={isReporting || !reportReason.trim()} className="flex-1 py-3 rounded-xl font-bold text-white bg-orange-600 hover:bg-orange-700 disabled:opacity-50 transition-colors">
                  {isReporting ? "Đang gửi..." : "Gửi Báo cáo"}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      <style jsx global>{`
        .custom-audio-player { border-radius: 12px; }
        .custom-audio-player::-webkit-media-controls-panel { background-color: rgba(255, 255, 255, 0.1); }
        .custom-audio-player::-webkit-media-controls-current-time-display,
        .custom-audio-player::-webkit-media-controls-time-remaining-display { color: white; font-family: inherit; }
      `}</style>
    </div>
  );
}
