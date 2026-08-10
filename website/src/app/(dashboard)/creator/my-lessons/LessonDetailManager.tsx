"use client";

import { useState, useEffect, useCallback } from "react";
import { ArrowLeft, Edit3, Settings, MessageSquare, FileText, ListMusic, Plus, Trash2, Globe, Lock } from "lucide-react";
import { formatDateTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";
import { createClient } from "@/lib/supabase/client";

export default function LessonDetailManager({ 
  lesson, 
  onBack, 
  onUpdate 
}: { 
  lesson: any; 
  onBack: () => void;
  onUpdate: () => void;
}) {
  const supabase = createClient();
  const { showToast } = useToast();
  const [activeTab, setActiveTab] = useState<"details" | "comments" | "quizzes" | "playlists">("details");

  const [playlists, setPlaylists] = useState<any[]>([]);
  const [lessonPlaylists, setLessonPlaylists] = useState<any[]>([]);
  const [showAddPlaylistModal, setShowAddPlaylistModal] = useState(false);
  const [loadingPlaylists, setLoadingPlaylists] = useState(false);
  
  const [newPlaylistName, setNewPlaylistName] = useState("");
  const [newPlaylistIsPublic, setNewPlaylistIsPublic] = useState(true);

  // States quản lý chỉnh sửa Cài đặt chung (Tiêu đề, Chủ đề, Mô tả, Hiển thị)
  const [topics, setTopics] = useState<any[]>([]);
  const [title, setTitle] = useState(lesson.title || "");
  const [description, setDescription] = useState(lesson.description || "");
  const [topicId, setTopicId] = useState(lesson.topic_id || "");
  const [isHidden, setIsHidden] = useState(lesson.is_hidden || false);
  const [savingDetails, setSavingDetails] = useState(false);

  useEffect(() => {
    async function loadTopics() {
      const { data } = await supabase.from("topics").select("id, name").order("name");
      const filtered = (data || []).filter((t: any) => t.name && t.name.trim().toLowerCase() !== "notopic");
      setTopics(filtered);
    }
    loadTopics();
  }, []);

  async function handleSaveDetails(e: React.FormEvent) {
    e.preventDefault();
    if (!title.trim()) {
      showToast("warning", "Tiêu đề bài học không được để trống.");
      return;
    }

    setSavingDetails(true);
    try {
      const { error } = await supabase
        .from("lessons")
        .update({
          title: title.trim(),
          description: description.trim(),
          topic_id: topicId || null,
          is_hidden: isHidden,
        })
        .eq("id", lesson.id);

      if (error) throw error;

      showToast("success", "🎉 Đã cập nhật chủ đề và thông tin bài học thành công!");
      if (onUpdate) onUpdate();
    } catch (err: any) {
      showToast("error", "Lỗi cập nhật: " + (err.message || String(err)));
    }
    setSavingDetails(false);
  }

  const fetchPlaylistsData = useCallback(async () => {
    if (activeTab !== "playlists") return;
    setLoadingPlaylists(true);
    const { data: { user } } = await supabase.auth.getUser();
    
    // Get all user playlists
    const { data: allPlaylists } = await supabase
      .from("playlists")
      .select("id, name, is_public")
      .eq("owner_id", user!.id);
      
    // Get playlist items for this lesson
    const { data: items } = await supabase
      .from("playlist_items")
      .select("id, playlist_id, playlists(name, is_public)")
      .eq("lesson_id", lesson.id);
      
    setPlaylists(allPlaylists || []);
    setLessonPlaylists(items || []);
    setLoadingPlaylists(false);
  }, [activeTab, lesson.id]);

  useEffect(() => {
    fetchPlaylistsData();
  }, [fetchPlaylistsData]);

  async function removeFromPlaylist(itemId: string) {
    const { error } = await supabase.from("playlist_items").delete().eq("id", itemId);
    if (!error) {
      showToast("success", "Đã xóa khỏi danh sách phát");
      fetchPlaylistsData();
    }
  }

  async function addToPlaylist(playlistId: string) {
    const { data: existingItems } = await supabase
      .from("playlist_items")
      .select("order_index")
      .eq("playlist_id", playlistId)
      .order("order_index", { ascending: false })
      .limit(1);
      
    const nextOrder = existingItems && existingItems.length > 0 ? existingItems[0].order_index + 1 : 0;
    
    const { error } = await supabase.from("playlist_items").insert({
      playlist_id: playlistId,
      lesson_id: lesson.id,
      order_index: nextOrder
    });
    
    if (!error) {
      showToast("success", "Đã thêm vào danh sách phát");
      fetchPlaylistsData();
    }
  }

  async function createAndAddToPlaylist() {
    if (!newPlaylistName.trim()) return showToast("error", "Vui lòng nhập tên danh sách phát");
    const { data: { user } } = await supabase.auth.getUser();
    
    const { data: newPl, error: createErr } = await supabase.from("playlists").insert({
      owner_id: user!.id,
      name: newPlaylistName,
      is_public: newPlaylistIsPublic,
      is_default_favorite: false
    }).select("id").single();
    
    if (createErr) {
      return showToast("error", createErr.message);
    }
    
    await addToPlaylist(newPl.id);
    setNewPlaylistName("");
  }

  return (
    <div className="animate-fade-in">
      {/* Header Back Button */}
      <div className="flex items-center gap-4 mb-6">
        <button 
          onClick={onBack}
          className="p-2 rounded-full hover:bg-gray-100 transition-colors"
        >
          <ArrowLeft className="w-5 h-5 text-gray-700" />
        </button>
        <div>
          <h2 className="text-xl font-bold text-gray-900">Chi tiết bài học</h2>
          <p className="text-sm text-gray-500">{lesson.title}</p>
        </div>
      </div>

      {/* Main Content Layout */}
      <div className="flex flex-col lg:flex-row gap-6">
        {/* Left Sidebar Menu (YouTube Studio Style) */}
        <div className="w-full lg:w-64 flex-shrink-0">
          <div className="bg-white/60 backdrop-blur-md border border-gray-200/60 rounded-2xl p-2 sticky top-24">
            <div className="aspect-video bg-gray-100 rounded-xl mb-4 overflow-hidden relative">
              {/* Fake thumbnail */}
              <div className="absolute inset-0 bg-indigo-500/10"></div>
              <div className="absolute inset-0 flex items-center justify-center font-bold text-indigo-300 text-sm">AUDIO</div>
            </div>
            
            <div className="px-2 mb-4">
              <p className="font-bold text-sm text-gray-900 truncate" title={lesson.title}>{lesson.title}</p>
              <p className="text-xs text-gray-500 mt-1">{formatDateTime(lesson.created_at)}</p>
            </div>

            <nav className="space-y-1">
              <button 
                onClick={() => setActiveTab("details")}
                className={`w-full flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium transition-all ${activeTab === "details" ? "bg-indigo-50 text-indigo-700" : "text-gray-700 hover:bg-gray-100"}`}
              >
                <Edit3 className="w-4 h-4" /> Chi tiết
              </button>
              <button 
                onClick={() => setActiveTab("quizzes")}
                className={`w-full flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium transition-all ${activeTab === "quizzes" ? "bg-indigo-50 text-indigo-700" : "text-gray-700 hover:bg-gray-100"}`}
              >
                <FileText className="w-4 h-4" /> Bài kiểm tra (Quiz)
              </button>
              <button 
                onClick={() => setActiveTab("comments")}
                className={`w-full flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium transition-all ${activeTab === "comments" ? "bg-indigo-50 text-indigo-700" : "text-gray-700 hover:bg-gray-100"}`}
              >
                <MessageSquare className="w-4 h-4" /> Bình luận
              </button>
              <button 
                onClick={() => setActiveTab("playlists")}
                className={`w-full flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium transition-all ${activeTab === "playlists" ? "bg-indigo-50 text-indigo-700" : "text-gray-700 hover:bg-gray-100"}`}
              >
                <ListMusic className="w-4 h-4" /> Danh sách phát
              </button>
            </nav>
          </div>
        </div>

        {/* Right Content Area */}
        <div className="flex-1 min-w-0">
          <div className="bg-white/60 backdrop-blur-md border border-gray-200/60 rounded-2xl p-6 min-h-[500px]">
            {activeTab === "details" && (
              <div className="animate-fade-in">
                <h3 className="text-lg font-bold text-gray-900 mb-6 flex items-center gap-2">
                  <Settings className="w-5 h-5 text-indigo-600" /> Cài đặt chung
                </h3>
                {/* Form chỉnh sửa thông tin bài học & Chủ đề */}
                <form onSubmit={handleSaveDetails} className="space-y-4 max-w-2xl">
                  <div>
                    <label className="block text-sm font-semibold text-gray-800 mb-1.5">Tiêu đề (bắt buộc)</label>
                    <input 
                      type="text" 
                      value={title} 
                      onChange={(e) => setTitle(e.target.value)}
                      placeholder="Nhập tiêu đề bài học..."
                      className="w-full px-4 py-3 rounded-xl border border-gray-200 focus:ring-2 focus:ring-indigo-500 bg-white text-sm" 
                    />
                  </div>

                  <div>
                    <label className="block text-sm font-semibold text-gray-800 mb-1.5">Chủ đề / Thể loại</label>
                    <select
                      value={topicId}
                      onChange={(e) => setTopicId(e.target.value)}
                      className="w-full px-4 py-3 rounded-xl border border-gray-200 focus:ring-2 focus:ring-indigo-500 bg-white text-sm font-medium"
                    >
                      <option value="">-- Chưa phân loại --</option>
                      {topics.map((t) => (
                        <option key={t.id} value={t.id}>
                          {t.name}
                        </option>
                      ))}
                    </select>
                  </div>

                  <div>
                    <label className="block text-sm font-semibold text-gray-800 mb-1.5">Mô tả bài học</label>
                    <textarea 
                      rows={4} 
                      value={description} 
                      onChange={(e) => setDescription(e.target.value)}
                      placeholder="Mô tả nội dung bài học..."
                      className="w-full px-4 py-3 rounded-xl border border-gray-200 focus:ring-2 focus:ring-indigo-500 bg-white text-sm" 
                    />
                  </div>

                  <div className="flex items-center justify-between p-4 bg-gray-50 rounded-xl border border-gray-100">
                    <div>
                      <p className="font-bold text-sm text-gray-900">Trạng thái hiển thị</p>
                      <p className="text-xs text-gray-500">Mọi người có thể thấy bài học này trên trang chủ</p>
                    </div>
                    <select 
                      value={isHidden ? "hidden" : "public"} 
                      onChange={(e) => setIsHidden(e.target.value === "hidden")}
                      disabled={!lesson.is_approved}
                      className="px-3 py-2 border border-gray-200 rounded-lg text-sm bg-white font-medium disabled:opacity-60 cursor-pointer"
                    >
                      <option value="public">Công khai</option>
                      <option value="hidden">Riêng tư (Ẩn)</option>
                    </select>
                  </div>

                  <div className="pt-4">
                    <button 
                      type="submit"
                      disabled={savingDetails}
                      className="px-6 py-2.5 bg-indigo-600 text-white font-bold rounded-xl text-sm hover:bg-indigo-700 transition-all shadow-sm cursor-pointer disabled:opacity-60"
                    >
                      {savingDetails ? "Đang lưu..." : "Lưu thay đổi"}
                    </button>
                  </div>
                </form>
              </div>
            )}

            {activeTab === "comments" && (
              <div className="animate-fade-in flex flex-col items-center justify-center h-[400px] text-center">
                <MessageSquare className="w-12 h-12 text-gray-300 mb-4" />
                <h3 className="text-lg font-bold text-gray-900 mb-2">Bình luận của bài học</h3>
                <p className="text-sm text-gray-500 max-w-md">Tính năng tải và quản lý bình luận riêng cho bài học này sẽ được tích hợp tại đây.</p>
              </div>
            )}

            {activeTab === "quizzes" && (
              <div className="animate-fade-in flex flex-col items-center justify-center h-[400px] text-center">
                <FileText className="w-12 h-12 text-gray-300 mb-4" />
                <h3 className="text-lg font-bold text-gray-900 mb-2">Bài kiểm tra (Quiz)</h3>
                <p className="text-sm text-gray-500 max-w-md">Thêm và chỉnh sửa các câu hỏi trắc nghiệm đính kèm theo bài học audio này.</p>
                <button className="mt-4 px-4 py-2 bg-indigo-50 text-indigo-700 font-bold text-sm rounded-lg hover:bg-indigo-100 transition-colors">
                  + Thêm câu hỏi đầu tiên
                </button>
              </div>
            )}

            {activeTab === "playlists" && (
              <div className="animate-fade-in">
                <div className="flex justify-between items-center mb-6">
                  <h3 className="text-lg font-bold text-gray-900 flex items-center gap-2">
                    <ListMusic className="w-5 h-5 text-indigo-600" /> Các Danh sách phát chứa Audio này
                  </h3>
                  <button 
                    onClick={() => setShowAddPlaylistModal(true)}
                    className="px-4 py-2 bg-indigo-50 text-indigo-700 font-bold rounded-xl text-sm hover:bg-indigo-100 transition-colors flex items-center gap-1.5"
                  >
                    <Plus className="w-4 h-4" /> Thêm vào danh sách phát
                  </button>
                </div>

                {loadingPlaylists ? (
                  <p className="text-center text-gray-500 py-8">Đang tải...</p>
                ) : lessonPlaylists.length === 0 ? (
                  <div className="text-center py-12 border-2 border-dashed border-gray-200 rounded-xl">
                    <ListMusic className="w-12 h-12 text-gray-300 mx-auto mb-3" />
                    <p className="text-gray-500 font-medium mb-3">Audio này chưa nằm trong danh sách phát nào.</p>
                    <button onClick={() => setShowAddPlaylistModal(true)} className="text-indigo-600 font-bold hover:underline">Thêm ngay</button>
                  </div>
                ) : (
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                    {lessonPlaylists.map(item => (
                      <div key={item.id} className="flex items-center justify-between p-4 bg-white border border-gray-100 rounded-xl hover:shadow-md transition-shadow group">
                        <div className="flex items-center gap-3 min-w-0">
                          <div className="w-10 h-10 bg-indigo-50 rounded-lg flex items-center justify-center text-indigo-400 flex-shrink-0">
                            <ListMusic className="w-5 h-5" />
                          </div>
                          <div className="min-w-0">
                            <p className="font-bold text-gray-900 truncate">{item.playlists?.name}</p>
                            <p className="text-[11px] text-gray-500 flex items-center gap-1 mt-0.5">
                              {item.playlists?.is_public ? <><Globe className="w-3 h-3 text-emerald-600"/> Công khai</> : <><Lock className="w-3 h-3 text-gray-400"/> Riêng tư</>}
                            </p>
                          </div>
                        </div>
                        <button 
                          onClick={() => removeFromPlaylist(item.id)}
                          className="p-2 text-gray-400 hover:text-red-500 opacity-0 group-hover:opacity-100 transition-opacity"
                          title="Xóa khỏi danh sách này"
                        >
                          <Trash2 className="w-4 h-4" />
                        </button>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            )}
          </div>
        </div>
      </div>

      {/* Add to Playlist Modal */}
      {showAddPlaylistModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-gray-900/40 backdrop-blur-sm animate-fade-in">
          <div className="bg-white rounded-2xl shadow-xl w-full max-w-lg overflow-hidden flex flex-col max-h-[80vh]">
            <div className="p-6 border-b border-gray-100">
              <h3 className="text-xl font-bold text-gray-900">Thêm vào danh sách phát</h3>
              <p className="text-sm text-gray-500 mt-1">Chọn danh sách phát có sẵn hoặc tạo mới.</p>
            </div>
            
            <div className="p-4 overflow-y-auto max-h-[40vh]">
              {playlists.filter(pl => !lessonPlaylists.some(lp => lp.playlist_id === pl.id)).length === 0 ? (
                <p className="text-center text-gray-500 py-4 text-sm">Không có danh sách phát nào khả dụng để thêm.</p>
              ) : (
                <div className="space-y-2">
                  {playlists.filter(pl => !lessonPlaylists.some(lp => lp.playlist_id === pl.id)).map(pl => (
                    <button 
                      key={pl.id}
                      onClick={() => addToPlaylist(pl.id)}
                      className="w-full text-left p-3 hover:bg-gray-50 rounded-xl flex items-center gap-3 group transition-colors border border-transparent hover:border-gray-200"
                    >
                      <div className="w-8 h-8 bg-indigo-50 rounded flex items-center justify-center flex-shrink-0">
                        <Plus className="w-4 h-4 text-indigo-500 group-hover:scale-125 transition-transform" />
                      </div>
                      <div className="min-w-0 flex-1">
                        <p className="font-bold text-gray-900 text-sm truncate">{pl.name}</p>
                      </div>
                    </button>
                  ))}
                </div>
              )}
            </div>

            <div className="p-4 bg-gray-50 border-t border-gray-100">
              <p className="text-sm font-bold text-gray-800 mb-3">Hoặc tạo danh sách phát mới</p>
              <div className="space-y-3">
                <input 
                  type="text" 
                  placeholder="Tên danh sách phát..." 
                  value={newPlaylistName}
                  onChange={(e) => setNewPlaylistName(e.target.value)}
                  className="w-full px-3 py-2 text-sm rounded-lg border border-gray-200 focus:ring-2 focus:ring-indigo-500 bg-white" 
                />
                <div className="flex gap-2">
                  <select 
                    value={newPlaylistIsPublic ? "public" : "private"}
                    onChange={(e) => setNewPlaylistIsPublic(e.target.value === "public")}
                    className="flex-1 px-3 py-2 text-sm rounded-lg border border-gray-200 focus:ring-2 focus:ring-indigo-500 bg-white"
                  >
                    <option value="public">Công khai</option>
                    <option value="private">Riêng tư</option>
                  </select>
                  <button 
                    onClick={createAndAddToPlaylist}
                    disabled={!newPlaylistName.trim()}
                    className="px-4 py-2 bg-indigo-600 text-white font-bold rounded-lg text-sm hover:bg-indigo-700 disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
                  >
                    Tạo & Thêm
                  </button>
                </div>
              </div>
            </div>

            <div className="p-4 border-t border-gray-100 flex justify-end bg-white">
              <button 
                onClick={() => setShowAddPlaylistModal(false)}
                className="px-5 py-2 font-bold text-gray-600 hover:bg-gray-100 rounded-xl transition-colors"
              >
                Đóng
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
