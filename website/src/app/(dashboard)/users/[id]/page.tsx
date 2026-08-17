"use client";

import { useState, useEffect, useCallback } from "react";
import { useParams, useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { ArrowLeft, ShieldAlert, Headphones, PlayCircle, MessageCircle, ChevronLeft, ChevronRight, Trash2, Clock, EyeOff } from "lucide-react";
import { formatDateTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";

export default function AdminUserChannelPage() {
  const params = useParams();
  const id = params?.id as string;
  const router = useRouter();
  const supabase = createClient();
  const { showToast } = useToast();

  const [profile, setProfile] = useState<any>(null);
  const [lessons, setLessons] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [playingId, setPlayingId] = useState<string | null>(null);

  // Phân trang
  const [page, setPage] = useState(0);
  const [total, setTotal] = useState(0);
  const pageSize = 10;

  // Thống kê kênh
  const [stats, setStats] = useState({ totalListens: 0, totalRatings: 0 });

  // Modal Gỡ bài
  const [showBanModal, setShowBanModal] = useState<string | null>(null);
  const [banReason, setBanReason] = useState("");
  const [isBanning, setIsBanning] = useState(false);

  // Modal Bình luận
  const [showCommentsModal, setShowCommentsModal] = useState<string | null>(null); // lessonId
  const [comments, setComments] = useState<any[]>([]);
  const [loadingComments, setLoadingComments] = useState(false);

  const fetchData = useCallback(async () => {
    if (!id || id === "applications") return;
    setLoading(true);
    
    // Fetch profile
    const { data: profileData } = await supabase.from("profiles").select("*").eq("id", id).single();
    if (profileData) setProfile(profileData);

    // Fetch lessons with pagination
    const { data: lessonsData, count, error } = await supabase
      .from("lessons")
      .select("*, topics(name)", { count: "exact" })
      .eq("creator_id", id)
      .order("created_at", { ascending: false })
      .range(page * pageSize, (page + 1) * pageSize - 1);

    if (!error && lessonsData) {
      setLessons(lessonsData);
      setTotal(count || 0);
      
      // Calculate basic stats for current page (can be expanded to full query)
      const listens = lessonsData.reduce((acc: number, curr: any) => acc + (curr.listen_count || 0), 0);
      setStats({ totalListens: listens, totalRatings: lessonsData.reduce((acc: number, curr: any) => acc + (curr.rating_count || 0), 0) });
    }
    setLoading(false);
  }, [id, page]);

  useEffect(() => { fetchData(); }, [fetchData]);

  // Fetch comments khi mở modal
  useEffect(() => {
    if (!showCommentsModal) return;
    const fetchComments = async () => {
      setLoadingComments(true);
      const { data } = await supabase
        .from("comments")
        .select("*, profiles(full_name, username, avatar_url)")
        .eq("lesson_id", showCommentsModal)
        .order("created_at", { ascending: false });
      setComments(data || []);
      setLoadingComments(false);
    };
    fetchComments();
  }, [showCommentsModal]);

  const handleBanLesson = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!showBanModal || !banReason.trim()) return;
    setIsBanning(true);
    try {
      const { error: updateError } = await supabase.from("lessons")
        .update({ is_approved: false, is_hidden: true, rejection_reason: `[BANNED] ${banReason}` })
        .eq("id", showBanModal);
      if (updateError) throw updateError;

      const lessonTitle = lessons.find(l => l.id === showBanModal)?.title || "Audio";
      await supabase.from("notifications").insert({
        user_id: id, type: "system", title: "Audio của bạn đã bị Admin gỡ bỏ",
        body: `Bài học "${lessonTitle}" đã bị gỡ do vi phạm: ${banReason}.`,
        is_read: false
      });

      showToast("success", "Đã gỡ bài học thành công");
      setShowBanModal(null);
      setBanReason("");
      fetchData();
    } catch (err: any) {
      showToast("error", err.message);
    } finally {
      setIsBanning(false);
    }
  };

  const handleDeleteComment = async (commentId: string) => {
    if (!confirm("Xác nhận gỡ bình luận vi phạm này? Người dùng sẽ không thể xem bình luận này nữa.")) return;
    const { error } = await supabase.from("comments").update({ is_deleted: true }).eq("id", commentId);
    if (error) {
      showToast("error", "Lỗi khi xóa bình luận: " + error.message);
    } else {
      showToast("success", "Đã gỡ bình luận");
      setComments(comments.map(c => c.id === commentId ? { ...c, is_deleted: true } : c));
    }
  };

  const isLessonBanned = (l: any) => l.rejection_reason?.startsWith("[BANNED]");
  const totalPages = Math.ceil(total / pageSize);

  return (
    <div className="max-w-6xl mx-auto animate-fade-in p-6">
      <div className="flex items-center gap-4 mb-8">
        <button onClick={() => router.push("/users")} className="p-2 rounded-full hover:bg-gray-100 transition-colors bg-white shadow-sm border border-gray-200">
          <ArrowLeft className="w-5 h-5 text-gray-700" />
        </button>
        <div>
          <h1 className="text-2xl font-bold text-gray-900">Chi tiết Kênh & Bài học</h1>
          <p className="text-sm text-gray-500">Quản lý nội dung của người dùng</p>
        </div>
      </div>

      {profile && (
        <div className="bg-white rounded-2xl border mb-6 shadow-sm overflow-hidden" style={{ borderColor: "var(--border)" }}>
          <div className="h-24 bg-gradient-to-r from-indigo-500 to-purple-600"></div>
          <div className="px-8 pb-6 relative">
            <div className="flex flex-col md:flex-row gap-6 md:items-end -mt-10 mb-4">
              <div className="w-24 h-24 rounded-full flex flex-shrink-0 items-center justify-center text-white text-4xl font-bold bg-indigo-500 overflow-hidden shadow-xl border-4 border-white">
                {profile.avatar_url ? (
                  <img src={profile.avatar_url} alt="Avatar" className="w-full h-full object-cover" />
                ) : (
                  (profile.full_name || profile.username || "U").charAt(0).toUpperCase()
                )}
              </div>
              <div className="flex-1">
                <h2 className="text-2xl font-bold text-gray-900">{profile.full_name || profile.username}</h2>
                <p className="text-gray-500 font-medium">@{profile.username}</p>
              </div>
              <div className="flex gap-3">
                <span className="px-3 py-1.5 rounded-full bg-blue-100 text-blue-700 text-xs font-bold uppercase tracking-wider">
                  {profile.role.replace("_", " ")}
                </span>
                <span className={`px-3 py-1.5 rounded-full text-xs font-bold uppercase tracking-wider ${profile.is_active ? "bg-green-100 text-green-700" : "bg-red-100 text-red-700"}`}>
                  {profile.is_active ? "Đang hoạt động" : "Bị khóa"}
                </span>
              </div>
            </div>
            
            <div className="flex gap-8 mt-6 pt-6 border-t border-gray-100">
              <div>
                <p className="text-sm text-gray-500 mb-1">Tổng số Audio</p>
                <p className="text-xl font-bold text-gray-900">{total}</p>
              </div>
              <div>
                <p className="text-sm text-gray-500 mb-1">Lượt nghe (trang này)</p>
                <p className="text-xl font-bold text-indigo-600">{stats.totalListens}</p>
              </div>
            </div>
          </div>
        </div>
      )}

      <div className="bg-white rounded-2xl border shadow-sm overflow-hidden" style={{ borderColor: "var(--border)" }}>
        <div className="p-5 border-b flex justify-between items-center bg-gray-50" style={{ borderColor: "var(--border)" }}>
          <h3 className="font-bold text-lg text-gray-900">Danh sách Audio</h3>
        </div>
        
        {loading ? (
          <div className="p-12 text-center text-gray-500">Đang tải dữ liệu...</div>
        ) : lessons.length === 0 ? (
          <div className="p-12 text-center text-gray-500 flex flex-col items-center">
            <Headphones className="w-12 h-12 text-gray-300 mb-3" />
            <p>Người dùng này chưa có bài học nào.</p>
          </div>
        ) : (
          <>
            <div className="divide-y" style={{ borderColor: "var(--border-light)" }}>
              {lessons.map(l => {
                const banned = isLessonBanned(l);
                return (
                  <div key={l.id} className={`p-5 flex gap-5 transition-all ${banned ? "bg-red-50/40 opacity-80" : "hover:bg-gray-50"}`}>
                    <div className={`w-32 h-20 rounded-xl flex items-center justify-center flex-shrink-0 relative overflow-hidden shadow-sm ${banned ? "bg-red-100 text-red-400" : "bg-indigo-50 text-indigo-400"}`}>
                      <Headphones className="w-8 h-8 relative z-10" />
                      {!banned && (
                        <button onClick={() => setPlayingId(playingId === l.id ? null : l.id)} 
                          className="absolute inset-0 z-20 flex items-center justify-center bg-black/40 opacity-0 hover:opacity-100 transition-opacity">
                          <PlayCircle className="w-8 h-8 text-white" />
                        </button>
                      )}
                    </div>
                    
                    <div className="flex-1 min-w-0 flex flex-col justify-center">
                      <div className="flex items-start justify-between gap-4">
                        <div>
                          <p className={`font-bold text-lg text-gray-900 line-clamp-1 ${banned ? "line-through text-gray-500" : ""}`}>{l.title}</p>
                          <div className="flex items-center gap-3 text-xs text-gray-500 mt-1.5 font-medium">
                            <span className="bg-gray-100 px-2 py-0.5 rounded text-gray-600">{l.topics?.name || "Chưa phân loại"}</span>
                            <span className="flex items-center gap-1"><Clock className="w-3.5 h-3.5" /> {formatDateTime(l.created_at)}</span>
                            <span className="flex items-center gap-1"><Headphones className="w-3.5 h-3.5" /> {l.listen_count || 0} lượt nghe</span>
                          </div>
                        </div>
                        
                        {!banned ? (
                          <div className="flex items-center gap-2">
                            <button onClick={() => setShowCommentsModal(l.id)} className="px-3 py-1.5 rounded-lg bg-gray-100 text-gray-700 text-xs font-bold hover:bg-gray-200 transition-colors flex items-center gap-1.5">
                              <MessageCircle className="w-3.5 h-3.5"/> Bình luận
                            </button>
                            <button onClick={() => setShowBanModal(l.id)} className="px-3 py-1.5 rounded-lg bg-red-50 text-red-600 text-xs font-bold hover:bg-red-100 transition-colors flex items-center gap-1.5 border border-red-100">
                              <ShieldAlert className="w-3.5 h-3.5"/> Gỡ bài
                            </button>
                          </div>
                        ) : (
                          <span className="px-3 py-1.5 rounded-lg bg-red-100 text-red-700 text-xs font-bold uppercase flex items-center gap-1.5">
                            <EyeOff className="w-3.5 h-3.5" /> Đã gỡ
                          </span>
                        )}
                      </div>

                      {banned && (
                        <div className="mt-3 text-sm text-red-700 font-medium bg-red-100/50 p-3 rounded-lg border border-red-200 inline-block w-max">
                          <strong>Lý do gỡ:</strong> {l.rejection_reason.replace("[BANNED] ", "")}
                        </div>
                      )}

                      {playingId === l.id && !banned && (
                        <div className="mt-4 bg-gray-100 p-2 rounded-xl">
                          <audio controls autoPlay src={l.audio_url || (l.file_path ? supabase.storage.from("audio-lessons").getPublicUrl(l.file_path).data.publicUrl : "")} className="h-10 w-full" onEnded={() => setPlayingId(null)} />
                        </div>
                      )}
                    </div>
                  </div>
                );
              })}
            </div>
            
            {/* Phân trang */}
            {totalPages > 1 && (
              <div className="p-4 border-t flex justify-between items-center bg-gray-50" style={{ borderColor: "var(--border)" }}>
                <span className="text-sm text-gray-500 font-medium">Trang {page + 1} / {totalPages}</span>
                <div className="flex gap-2">
                  <button disabled={page === 0} onClick={() => setPage(page - 1)} className="p-2 rounded-lg border bg-white hover:bg-gray-50 disabled:opacity-50 transition-colors shadow-sm">
                    <ChevronLeft className="w-4 h-4 text-gray-700" />
                  </button>
                  <button disabled={page >= totalPages - 1} onClick={() => setPage(page + 1)} className="p-2 rounded-lg border bg-white hover:bg-gray-50 disabled:opacity-50 transition-colors shadow-sm">
                    <ChevronRight className="w-4 h-4 text-gray-700" />
                  </button>
                </div>
              </div>
            )}
          </>
        )}
      </div>

      {/* Modal Ban Lesson */}
      {showBanModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-gray-900/40 backdrop-blur-sm" onClick={() => setShowBanModal(null)}>
          <div className="bg-white rounded-2xl shadow-xl w-full max-w-md overflow-hidden animate-scale-in" onClick={e => e.stopPropagation()}>
            <div className="p-6 border-b border-gray-100 bg-red-50">
              <div className="flex items-center gap-3 text-red-600 mb-2">
                <ShieldAlert className="w-6 h-6" />
                <h3 className="text-xl font-bold">Gỡ bài học</h3>
              </div>
              <p className="text-sm text-red-700">Bài học này sẽ bị ẩn khỏi hệ thống và người dùng sẽ nhận được thông báo vi phạm. Người dùng không thể tự mở lại.</p>
            </div>
            <form onSubmit={handleBanLesson} className="p-6">
              <label className="block text-sm font-bold text-gray-700 mb-2">Lý do gỡ (sẽ gửi cho người dùng):</label>
              <textarea 
                required value={banReason} onChange={(e) => setBanReason(e.target.value)}
                placeholder="Ví dụ: Vi phạm bản quyền, ngôn từ không phù hợp..."
                className="w-full p-3 rounded-xl border border-gray-200 focus:ring-2 focus:ring-red-500 min-h-[100px] text-sm"
              />
              <div className="flex gap-3 mt-6">
                <button type="button" onClick={() => setShowBanModal(null)} className="flex-1 py-2.5 rounded-xl font-bold text-gray-600 bg-gray-100 hover:bg-gray-200">
                  Hủy
                </button>
                <button type="submit" disabled={isBanning} className="flex-1 py-2.5 rounded-xl font-bold text-white bg-red-600 hover:bg-red-700 disabled:opacity-50">
                  {isBanning ? "Đang xử lý..." : "Xác nhận Gỡ"}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Modal Comments */}
      {showCommentsModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-gray-900/40 backdrop-blur-sm" onClick={() => setShowCommentsModal(null)}>
          <div className="bg-white rounded-2xl shadow-xl w-full max-w-2xl max-h-[80vh] flex flex-col overflow-hidden animate-scale-in" onClick={e => e.stopPropagation()}>
            <div className="p-5 border-b border-gray-100 flex justify-between items-center bg-gray-50">
              <div className="flex items-center gap-3">
                <MessageCircle className="w-5 h-5 text-indigo-600" />
                <h3 className="text-lg font-bold text-gray-900">Quản lý Bình luận</h3>
              </div>
              <button onClick={() => setShowCommentsModal(null)} className="text-gray-400 hover:text-gray-600 font-bold text-xl">&times;</button>
            </div>
            
            <div className="p-5 overflow-y-auto flex-1 bg-white">
              {loadingComments ? (
                <div className="text-center text-gray-500 py-10">Đang tải bình luận...</div>
              ) : comments.length === 0 ? (
                <div className="text-center text-gray-500 py-10">Chưa có bình luận nào cho bài học này.</div>
              ) : (
                <div className="space-y-4">
                  {comments.map(c => (
                    <div key={c.id} className={`p-4 rounded-xl border ${c.is_deleted ? 'bg-gray-50 border-gray-100' : 'bg-white border-gray-100 shadow-sm'} flex gap-4`}>
                      <div className="w-10 h-10 rounded-full bg-indigo-100 text-indigo-600 flex items-center justify-center font-bold text-sm flex-shrink-0 overflow-hidden">
                        {c.profiles?.avatar_url ? <img src={c.profiles.avatar_url} alt="" className="w-full h-full object-cover"/> : (c.profiles?.full_name || c.profiles?.username || "U").charAt(0).toUpperCase()}
                      </div>
                      <div className="flex-1">
                        <div className="flex justify-between items-start mb-1">
                          <div>
                            <span className="font-bold text-sm text-gray-900">{c.profiles?.full_name || c.profiles?.username}</span>
                            <span className="text-xs text-gray-400 ml-2">{formatDateTime(c.created_at)}</span>
                          </div>
                          {!c.is_deleted && (
                            <button onClick={() => handleDeleteComment(c.id)} className="text-gray-400 hover:text-red-500 transition-colors p-1" title="Gỡ bình luận">
                              <Trash2 className="w-4 h-4" />
                            </button>
                          )}
                        </div>
                        {c.is_deleted ? (
                          <p className="text-sm text-red-500 italic flex items-center gap-1.5 mt-1 font-medium">
                            <ShieldAlert className="w-3.5 h-3.5" /> Bình luận đã bị quản trị viên gỡ bỏ.
                          </p>
                        ) : (
                          <p className="text-sm text-gray-700 whitespace-pre-wrap">{c.content}</p>
                        )}
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
            <div className="p-4 border-t border-gray-100 bg-gray-50 text-right">
              <button onClick={() => setShowCommentsModal(null)} className="px-5 py-2 rounded-xl font-bold text-gray-600 bg-white border border-gray-200 hover:bg-gray-50 shadow-sm">
                Đóng
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
