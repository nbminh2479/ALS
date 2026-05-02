"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { useToast } from "@/components/ui/Toast";
import { ListMusic, Plus, ArrowLeft, Trash2, Edit3, Globe, Lock } from "lucide-react";
import { formatDateTime } from "@/lib/utils/format";
import PlaylistDetailManager from "./PlaylistDetailManager";

export default function PlaylistsManager() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [playlists, setPlaylists] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  
  const [selectedPlaylist, setSelectedPlaylist] = useState<any | null>(null);
  const [showCreateForm, setShowCreateForm] = useState(false);
  const [newPlaylist, setNewPlaylist] = useState({ name: "", description: "", is_public: true });

  const fetchPlaylists = useCallback(async () => {
    setLoading(true);
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return;
    
    // Fetch playlists and item count (approximate via select)
    const { data, error } = await supabase
      .from("playlists")
      .select("*, playlist_items(count)")
      .eq("owner_id", user.id)
      .order("created_at", { ascending: false });
      
    if (error) {
      showToast("error", error.message);
    } else {
      setPlaylists(data || []);
    }
    setLoading(false);
  }, []);

  useEffect(() => {
    fetchPlaylists();
  }, [fetchPlaylists]);

  async function handleCreatePlaylist(e: React.FormEvent) {
    e.preventDefault();
    if (!newPlaylist.name.trim()) return showToast("error", "Tên danh sách phát không được để trống");

    const { data: { user } } = await supabase.auth.getUser();
    const { error } = await supabase.from("playlists").insert({
      owner_id: user!.id,
      name: newPlaylist.name,
      description: newPlaylist.description,
      is_public: newPlaylist.is_public,
      is_default_favorite: false
    });

    if (error) {
      showToast("error", error.message);
    } else {
      showToast("success", "Đã tạo danh sách phát");
      setShowCreateForm(false);
      setNewPlaylist({ name: "", description: "", is_public: true });
      fetchPlaylists();
    }
  }

  async function deletePlaylist(id: string, e: React.MouseEvent) {
    e.stopPropagation();
    if (!confirm("Xóa danh sách phát này? Các bài học bên trong sẽ không bị xóa.")) return;
    
    const { error } = await supabase.from("playlists").delete().eq("id", id);
    if (error) showToast("error", error.message);
    else { showToast("success", "Đã xóa"); fetchPlaylists(); }
  }

  async function toggleVisibility(id: string, isPublic: boolean, e: React.MouseEvent) {
    e.stopPropagation();
    const { error } = await supabase.from("playlists").update({ is_public: !isPublic }).eq("id", id);
    if (error) showToast("error", error.message);
    else {
      showToast("success", !isPublic ? "Đã chuyển sang Công khai" : "Đã chuyển sang Riêng tư");
      fetchPlaylists();
    }
  }

  if (selectedPlaylist) {
    return (
      <PlaylistDetailManager 
        playlist={selectedPlaylist} 
        onBack={() => setSelectedPlaylist(null)}
        onUpdate={fetchPlaylists}
      />
    );
  }

  return (
    <div className="animate-fade-in">
      <div className="flex items-center justify-between mb-6">
        <h2 className="text-xl font-bold text-gray-900 flex items-center gap-2">
          <ListMusic className="w-6 h-6 text-indigo-500" /> Quản lý Danh sách phát
        </h2>
        <button 
          onClick={() => setShowCreateForm(true)}
          className="flex items-center gap-2 px-4 py-2 bg-indigo-600 text-white font-bold rounded-xl text-sm hover:bg-indigo-700 transition-colors shadow-sm"
        >
          <Plus className="w-4 h-4" /> Danh sách phát mới
        </button>
      </div>

      {showCreateForm && (
        <div className="mb-6 bg-white/80 backdrop-blur-md p-6 rounded-2xl border border-gray-200/60 shadow-sm">
          <h3 className="font-bold text-gray-900 mb-4">Tạo Danh sách phát mới</h3>
          <form onSubmit={handleCreatePlaylist} className="space-y-4 max-w-xl">
            <div>
              <label className="block text-sm font-semibold text-gray-800 mb-1">Tiêu đề</label>
              <input type="text" required value={newPlaylist.name} onChange={e => setNewPlaylist({...newPlaylist, name: e.target.value})} className="w-full px-4 py-2 rounded-xl border border-gray-200 focus:ring-2 focus:ring-indigo-500 bg-white" placeholder="VD: Luyện nghe tiếng Anh cơ bản..." />
            </div>
            <div>
              <label className="block text-sm font-semibold text-gray-800 mb-1">Mô tả (tuỳ chọn)</label>
              <textarea rows={2} value={newPlaylist.description} onChange={e => setNewPlaylist({...newPlaylist, description: e.target.value})} className="w-full px-4 py-2 rounded-xl border border-gray-200 focus:ring-2 focus:ring-indigo-500 bg-white" />
            </div>
            <div>
              <label className="block text-sm font-semibold text-gray-800 mb-1">Quyền riêng tư</label>
              <select value={newPlaylist.is_public ? "public" : "private"} onChange={e => setNewPlaylist({...newPlaylist, is_public: e.target.value === "public"})} className="w-full px-4 py-2 rounded-xl border border-gray-200 focus:ring-2 focus:ring-indigo-500 bg-white">
                <option value="public">Công khai (Mọi người có thể tìm thấy)</option>
                <option value="private">Riêng tư (Chỉ mình tôi)</option>
              </select>
            </div>
            <div className="flex gap-3 pt-2">
              <button type="button" onClick={() => setShowCreateForm(false)} className="px-4 py-2 text-gray-600 font-bold hover:bg-gray-100 rounded-xl transition-colors">Hủy</button>
              <button type="submit" className="px-6 py-2 bg-indigo-600 text-white font-bold rounded-xl hover:bg-indigo-700 transition-colors shadow-sm">Tạo</button>
            </div>
          </form>
        </div>
      )}

      <div className="bg-white/60 backdrop-blur-md rounded-2xl border border-white/40 shadow-sm overflow-hidden">
        <table className="w-full text-left border-collapse min-w-[800px]">
          <thead>
            <tr className="border-b border-gray-200/60 bg-gray-50/50">
              <th className="p-4 text-xs font-semibold text-gray-500 uppercase tracking-wider">Danh sách phát</th>
              <th className="p-4 text-xs font-semibold text-gray-500 uppercase tracking-wider whitespace-nowrap">Chế độ hiển thị</th>
              <th className="p-4 text-xs font-semibold text-gray-500 uppercase tracking-wider whitespace-nowrap">Ngày cập nhật</th>
              <th className="p-4 text-xs font-semibold text-gray-500 uppercase tracking-wider text-right whitespace-nowrap">Số Audio</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-gray-100/60">
            {loading ? (
               <tr><td colSpan={4} className="p-8 text-center text-gray-500">Đang tải...</td></tr>
            ) : playlists.length === 0 ? (
              <tr>
                <td colSpan={4} className="py-16 text-center">
                  <ListMusic className="w-12 h-12 text-indigo-200 mx-auto mb-3" />
                  <p className="text-gray-500 font-medium">Bạn chưa tạo danh sách phát nào</p>
                </td>
              </tr>
            ) : (
              playlists.map((pl) => (
                <tr key={pl.id} 
                  className="group hover:bg-gray-50/50 transition-colors cursor-pointer"
                  onClick={() => setSelectedPlaylist(pl)}
                >
                  <td className="p-4">
                    <div className="flex gap-4 items-center">
                      <div className="w-24 h-16 bg-gray-200 rounded-lg flex items-center justify-center flex-shrink-0 relative overflow-hidden group-hover:bg-indigo-100 transition-colors">
                        <ListMusic className="w-6 h-6 text-gray-400 group-hover:text-indigo-500 relative z-10" />
                      </div>
                      <div className="min-w-0">
                        <p className="font-bold text-gray-900 line-clamp-1">{pl.name}</p>
                        <p className="text-xs text-gray-500 line-clamp-1 mt-0.5">{pl.description || "Không có mô tả"}</p>
                        <div className="flex items-center gap-4 mt-2 opacity-0 group-hover:opacity-100 transition-opacity">
                          <button onClick={(e) => deletePlaylist(pl.id, e)} className="text-[11px] font-bold text-gray-500 hover:text-red-600 flex items-center gap-1 uppercase tracking-wider">
                            <Trash2 className="w-3.5 h-3.5" /> Xóa
                          </button>
                        </div>
                      </div>
                    </div>
                  </td>
                  <td className="p-4 whitespace-nowrap align-top pt-6">
                    <button 
                      onClick={(e) => toggleVisibility(pl.id, pl.is_public, e)}
                      className="flex items-center gap-1.5 text-[11px] font-bold uppercase tracking-wider px-2 py-1 rounded hover:bg-gray-100 transition-colors"
                      title="Nhấn để đổi chế độ hiển thị"
                    >
                      {pl.is_public ? (
                        <><Globe className="w-3.5 h-3.5 text-emerald-600"/> <span className="text-emerald-700">Công khai</span></>
                      ) : (
                        <><Lock className="w-3.5 h-3.5 text-gray-500"/> <span className="text-gray-700">Riêng tư</span></>
                      )}
                    </button>
                  </td>
                  <td className="p-4 text-sm text-gray-600 whitespace-nowrap align-top pt-6">
                    {formatDateTime(pl.updated_at).split(" ")[0]}
                  </td>
                  <td className="p-4 text-sm font-medium text-gray-900 text-right align-top pt-6">
                    {pl.playlist_items?.[0]?.count || 0} bài
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
