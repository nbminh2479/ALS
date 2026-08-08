"use client";

import { useState, useEffect, useCallback } from "react";
import { ArrowLeft, Search, Plus, Trash2, GripVertical, Headphones, PlayCircle } from "lucide-react";
import { formatDateTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";
import { createClient } from "@/lib/supabase/client";

export default function PlaylistDetailManager({ 
  playlist, 
  onBack, 
  onUpdate 
}: { 
  playlist: any; 
  onBack: () => void;
  onUpdate: () => void;
}) {
  const supabase = createClient();
  const { showToast } = useToast();
  const [items, setItems] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  
  // States for adding new lesson
  const [showAddModal, setShowAddModal] = useState(false);
  const [availableLessons, setAvailableLessons] = useState<any[]>([]);
  const [searchLesson, setSearchLesson] = useState("");
  const [playingId, setPlayingId] = useState<string | null>(null);

  const fetchItems = useCallback(async () => {
    setLoading(true);
    const { data, error } = await supabase
      .from("playlist_items")
      .select("*, lessons(id, title, audio_url, created_at, is_hidden)")
      .eq("playlist_id", playlist.id)
      .order("order_index", { ascending: true });
      
    if (error) showToast("error", error.message);
    else setItems(data || []);
    setLoading(false);
  }, [playlist.id]);

  useEffect(() => {
    fetchItems();
  }, [fetchItems]);

  async function openAddModal() {
    setShowAddModal(true);
    const { data: { user } } = await supabase.auth.getUser();
    
    // Get all user lessons
    const { data, error } = await supabase
      .from("lessons")
      .select("id, title, created_at")
      .eq("creator_id", user!.id)
      .order("created_at", { ascending: false });
      
    if (!error && data) {
      // Filter out lessons already in the playlist
      const existingIds = items.map(i => i.lesson_id);
      setAvailableLessons(data.filter((l: any) => !existingIds.includes(l.id)));
    }
  }

  async function addLessonToPlaylist(lessonId: string) {
    const nextOrder = items.length > 0 ? Math.max(...items.map(i => i.order_index)) + 1 : 0;
    
    const { error } = await supabase.from("playlist_items").insert({
      playlist_id: playlist.id,
      lesson_id: lessonId,
      order_index: nextOrder
    });

    if (error) {
      showToast("error", error.message);
    } else {
      showToast("success", "Đã thêm vào danh sách phát");
      setShowAddModal(false);
      fetchItems();
      onUpdate(); // Update parent count
    }
  }

  async function removeLesson(itemId: string) {
    const { error } = await supabase.from("playlist_items").delete().eq("id", itemId);
    if (error) showToast("error", error.message);
    else {
      showToast("success", "Đã xóa khỏi danh sách");
      fetchItems();
      onUpdate();
    }
  }

  async function toggleVisibility() {
    const newStatus = !playlist.is_public;
    const { error } = await supabase.from("playlists").update({ is_public: newStatus }).eq("id", playlist.id);
    if (error) showToast("error", error.message);
    else {
      playlist.is_public = newStatus; // update local state mutably for immediate feedback
      showToast("success", newStatus ? "Đã đổi thành Công khai" : "Đã đổi thành Riêng tư");
      onUpdate(); // refresh parent
      // Force re-render of this component to show updated status
      setItems([...items]);
    }
  }

  const filteredLessons = availableLessons.filter(l => l.title.toLowerCase().includes(searchLesson.toLowerCase()));

  return (
    <div className="animate-fade-in">
      {/* Header Back Button */}
      <div className="flex items-center justify-between mb-6">
        <div className="flex items-center gap-4">
          <button 
            onClick={onBack}
            className="p-2 rounded-full hover:bg-gray-100 transition-colors"
          >
            <ArrowLeft className="w-5 h-5 text-gray-700" />
          </button>
          <div>
            <h2 className="text-xl font-bold text-gray-900">Chi tiết Danh sách phát</h2>
            <p className="text-sm text-gray-500">{playlist.name}</p>
          </div>
        </div>
      </div>

      <div className="flex flex-col lg:flex-row gap-6 mb-6">
        {/* Playlist Info & Settings */}
        <div className="w-full lg:w-1/3 bg-white/60 backdrop-blur-md rounded-2xl border border-white/40 shadow-sm p-6 self-start">
          <h3 className="text-lg font-bold text-gray-900 mb-4">Thông tin</h3>
          <div className="space-y-4">
            <div>
              <p className="text-sm font-semibold text-gray-800">Tiêu đề</p>
              <p className="text-gray-600 mt-1">{playlist.name}</p>
            </div>
            <div>
              <p className="text-sm font-semibold text-gray-800">Mô tả</p>
              <p className="text-gray-600 mt-1 text-sm">{playlist.description || "Không có mô tả"}</p>
            </div>
            <div className="pt-2 border-t border-gray-100">
              <p className="text-sm font-semibold text-gray-800 mb-2">Chế độ hiển thị</p>
              <button 
                onClick={toggleVisibility}
                className={`w-full py-2.5 px-4 rounded-xl text-sm font-bold flex justify-center items-center gap-2 transition-all border ${playlist.is_public ? "bg-emerald-50 text-emerald-700 border-emerald-200 hover:bg-emerald-100" : "bg-gray-100 text-gray-700 border-gray-200 hover:bg-gray-200"}`}
              >
                {playlist.is_public ? "Công khai (Nhấn để đổi)" : "Riêng tư (Nhấn để đổi)"}
              </button>
            </div>
          </div>
        </div>

        {/* Audio List */}
        <div className="w-full lg:w-2/3 bg-white/60 backdrop-blur-md rounded-2xl border border-white/40 shadow-sm p-6">
          <div className="flex justify-between items-center mb-6">
            <h3 className="text-lg font-bold text-gray-900">Video/Audio trong Danh sách</h3>
            <button 
              onClick={openAddModal}
              className="px-4 py-2 bg-indigo-50 text-indigo-700 font-bold rounded-xl text-sm hover:bg-indigo-100 transition-colors"
            >
              + Thêm bài học mới
            </button>
          </div>

          {loading ? (
            <p className="text-center text-gray-500 py-8">Đang tải danh sách...</p>
          ) : items.length === 0 ? (
            <div className="text-center py-12 border-2 border-dashed border-gray-200 rounded-xl">
              <p className="text-gray-500 font-medium mb-3">Danh sách phát này chưa có bài học nào</p>
              <button onClick={openAddModal} className="text-indigo-600 font-bold hover:underline">Tìm và thêm bài học ngay</button>
            </div>
          ) : (
            <div className="space-y-2">
              {items.map((item, index) => (
                <div key={item.id} className="flex items-center gap-4 p-3 bg-white border border-gray-100 rounded-xl group hover:shadow-md transition-shadow">
                  <GripVertical className="w-5 h-5 text-gray-300 cursor-grab" />
                  <span className="font-bold text-gray-400 w-6">{index + 1}</span>
                  <div className="w-16 h-12 bg-indigo-50 rounded-lg flex items-center justify-center text-indigo-400 flex-shrink-0">
                    <Headphones className="w-5 h-5" />
                  </div>
                  <div className="flex-1 min-w-0 flex flex-col justify-center">
                    <p className="font-bold text-gray-900 truncate">{item.lessons?.title}</p>
                    <p className="text-[11px] text-gray-500">{item.lessons?.is_hidden ? "Riêng tư" : "Công khai"} • Đăng ngày {formatDateTime(item.lessons?.created_at).split(" ")[0]}</p>
                    
                    {playingId === item.id ? (
                      <div className="mt-2 animate-fade-in" onClick={(e) => e.stopPropagation()}>
                        <audio 
                          controls 
                          autoPlay 
                          src={item.lessons?.audio_url || supabase.storage.from("audio-lessons").getPublicUrl(item.lessons?.file_path || "").data.publicUrl} 
                          className="h-8 w-full max-w-[250px]" 
                          onEnded={() => setPlayingId(null)}
                        />
                      </div>
                    ) : (
                      <div className="flex items-center gap-4 mt-2 opacity-0 group-hover:opacity-100 transition-opacity">
                        <button onClick={(e) => { e.stopPropagation(); setPlayingId(item.id); }} 
                          className="text-[11px] font-bold text-indigo-500 hover:text-indigo-700 flex items-center gap-1 uppercase tracking-wider">
                          <PlayCircle className="w-3.5 h-3.5"/> Nghe
                        </button>
                      </div>
                    )}
                  </div>
                  <button 
                    onClick={() => removeLesson(item.id)}
                    className="p-2 text-gray-400 hover:text-red-500 opacity-0 group-hover:opacity-100 transition-opacity self-start"
                    title="Xóa khỏi danh sách phát"
                  >
                    <Trash2 className="w-4 h-4" />
                  </button>
                </div>
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Add Lesson Modal */}
      {showAddModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-gray-900/40 backdrop-blur-sm animate-fade-in">
          <div className="bg-white rounded-2xl shadow-xl w-full max-w-lg overflow-hidden flex flex-col max-h-[80vh]">
            <div className="p-6 border-b border-gray-100">
              <h3 className="text-xl font-bold text-gray-900">Thêm bài học vào danh sách</h3>
              <p className="text-sm text-gray-500 mt-1">Chọn từ các bài học audio bạn đã xuất bản</p>
            </div>
            
            <div className="p-4 border-b border-gray-100">
              <div className="relative">
                <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" />
                <input 
                  type="text" 
                  placeholder="Tìm kiếm bài học..." 
                  value={searchLesson}
                  onChange={(e) => setSearchLesson(e.target.value)}
                  className="w-full pl-10 pr-4 py-2 text-sm rounded-lg border border-gray-200 focus:ring-2 focus:ring-indigo-500 bg-gray-50" 
                />
              </div>
            </div>

            <div className="p-2 overflow-y-auto flex-1">
              {filteredLessons.length === 0 ? (
                <p className="text-center text-gray-500 py-8 text-sm">Không tìm thấy bài học phù hợp</p>
              ) : (
                filteredLessons.map(l => (
                  <button 
                    key={l.id}
                    onClick={() => addLessonToPlaylist(l.id)}
                    className="w-full text-left p-3 hover:bg-gray-50 rounded-lg flex items-center gap-3 group transition-colors"
                  >
                    <div className="w-10 h-10 bg-indigo-50 rounded flex items-center justify-center flex-shrink-0">
                      <Plus className="w-4 h-4 text-indigo-500 group-hover:scale-125 transition-transform" />
                    </div>
                    <div className="min-w-0 flex-1">
                      <p className="font-bold text-gray-900 text-sm truncate">{l.title}</p>
                      <p className="text-[11px] text-gray-500 truncate">{formatDateTime(l.created_at)}</p>
                    </div>
                  </button>
                ))
              )}
            </div>

            <div className="p-4 border-t border-gray-100 flex justify-end">
              <button 
                onClick={() => setShowAddModal(false)}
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
