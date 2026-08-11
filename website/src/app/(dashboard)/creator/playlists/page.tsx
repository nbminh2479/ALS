"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { ListMusic, Plus, Trash2, Edit3, Globe, Lock, Eye, EyeOff } from "lucide-react";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang quản lý playlist — Creator tạo, sửa tên, ẩn/hiện và xóa playlist
 */
export default function PlaylistsPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [playlists, setPlaylists] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [showModal, setShowModal] = useState(false);
  const [editingPlaylist, setEditingPlaylist] = useState<any | null>(null);

  const fetchPlaylists = useCallback(async () => {
    setLoading(true);
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return;
    const { data } = await supabase
      .from("playlists")
      .select("*, playlist_items(count)")
      .eq("owner_id", user.id)
      .order("created_at", { ascending: false });
    setPlaylists(data || []);
    setLoading(false);
  }, []);

  useEffect(() => { fetchPlaylists(); }, [fetchPlaylists]);

  async function createPlaylist(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const fd = new FormData(e.currentTarget);
    const { data: { user } } = await supabase.auth.getUser();
    const { error } = await supabase.from("playlists").insert({
      owner_id: user!.id,
      name: (fd.get("name") as string).trim(),
      description: (fd.get("description") as string)?.trim() || null,
      is_public: fd.get("is_public") === "on",
    });
    if (error) showToast("error", error.message);
    else { showToast("success", "Đã tạo playlist thành công"); setShowModal(false); fetchPlaylists(); }
  }

  async function handleUpdatePlaylist(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (!editingPlaylist) return;
    const fd = new FormData(e.currentTarget);
    const name = (fd.get("name") as string).trim();
    if (!name) {
      showToast("warning", "Tên playlist không được để trống");
      return;
    }
    const description = (fd.get("description") as string)?.trim() || null;
    const is_public = fd.get("is_public") === "on";

    const { error } = await supabase
      .from("playlists")
      .update({ name, description, is_public })
      .eq("id", editingPlaylist.id);

    if (error) {
      showToast("error", error.message);
    } else {
      showToast("success", "Đã cập nhật playlist thành công");
      setEditingPlaylist(null);
      fetchPlaylists();
    }
  }

  async function toggleVisibility(id: string, isPublic: boolean, isDefault: boolean) {
    if (isDefault) return;
    const { error } = await supabase
      .from("playlists")
      .update({ is_public: !isPublic })
      .eq("id", id);

    if (error) showToast("error", error.message);
    else {
      showToast("success", !isPublic ? "Đã chuyển sang Công khai" : "Đã chuyển sang Riêng tư (Đã ẩn)");
      fetchPlaylists();
    }
  }

  async function deletePlaylist(id: string, isDefault: boolean) {
    if (isDefault) { showToast("warning", "Không thể xóa playlist mặc định"); return; }
    if (!confirm("Bạn có chắc chắn muốn xóa playlist này? Các bài học bên trong sẽ không bị xóa.")) return;
    const { error } = await supabase.from("playlists").delete().eq("id", id);
    if (error) showToast("error", error.message);
    else { showToast("success", "Đã xóa playlist thành công"); fetchPlaylists(); }
  }

  return (
    <div>
      <div className="flex items-center justify-between mb-6">
        <div>
          <h1 className="text-2xl font-bold text-gray-900">Danh sách phát (Playlist)</h1>
          <p className="text-sm text-gray-500 mt-1">Tạo, đổi tên, ẩn/hiện và quản lý danh sách phát của bạn</p>
        </div>
        <button onClick={() => setShowModal(true)}
          className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl text-white text-sm font-semibold cursor-pointer shadow-sm hover:opacity-90 transition-all"
          style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>
          <Plus className="w-4 h-4" /> Tạo playlist mới
        </button>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
        {loading ? Array.from({ length: 3 }).map((_, i) => (
          <div key={i} className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
            <div className="skeleton h-5 w-32 mb-2" /><div className="skeleton h-4 w-20" />
          </div>
        )) : playlists.length === 0 ? (
          <div className="col-span-full py-16 text-center bg-white rounded-2xl border border-gray-100">
            <ListMusic className="w-12 h-12 text-gray-300 mx-auto mb-3" />
            <p className="text-gray-500 font-medium">Bạn chưa có danh sách phát nào</p>
          </div>
        ) : playlists.map((p) => (
          <div key={p.id} className="p-5 rounded-2xl border bg-white hover:shadow-md transition-all flex flex-col justify-between" style={{ borderColor: "var(--border)" }}>
            <div>
              <div className="flex items-start justify-between mb-3">
                <div className="w-11 h-11 rounded-xl flex items-center justify-center shadow-2xs"
                  style={{ background: p.is_default_favorite ? "var(--danger-light)" : "var(--primary-50)" }}>
                  <ListMusic className="w-6 h-6" style={{ color: p.is_default_favorite ? "var(--danger)" : "var(--primary)" }} />
                </div>
                <div className="flex items-center gap-1">
                  {!p.is_default_favorite && (
                    <>
                      <button 
                        onClick={() => toggleVisibility(p.id, p.is_public, p.is_default_favorite)}
                        title={p.is_public ? "Nhấn để ẩn (chuyển sang Riêng tư)" : "Nhấn để hiện (chuyển sang Công khai)"}
                        className="p-1.5 rounded-lg hover:bg-gray-100 text-gray-500 transition-colors"
                      >
                        {p.is_public ? <Eye className="w-4 h-4 text-emerald-600" /> : <EyeOff className="w-4 h-4 text-gray-400" />}
                      </button>
                      <button 
                        onClick={() => setEditingPlaylist(p)}
                        title="Chỉnh sửa tên và mô tả playlist"
                        className="p-1.5 rounded-lg hover:bg-indigo-50 text-indigo-600 transition-colors"
                      >
                        <Edit3 className="w-4 h-4" />
                      </button>
                      <button 
                        onClick={() => deletePlaylist(p.id, p.is_default_favorite)}
                        title="Xóa playlist này"
                        className="p-1.5 rounded-lg hover:bg-red-50 text-red-400 hover:text-red-600 transition-colors"
                      >
                        <Trash2 className="w-4 h-4" />
                      </button>
                    </>
                  )}
                </div>
              </div>
              <p className="text-base font-bold text-gray-900 line-clamp-1">{p.name}</p>
              <p className="text-xs text-gray-500 mt-1 line-clamp-2 min-h-[1.5rem]">{p.description || "Không có mô tả"}</p>
            </div>

            <div className="flex items-center justify-between pt-3 mt-3 border-t border-gray-50">
              <span className="text-xs text-gray-500 font-medium">{p.playlist_items?.[0]?.count || 0} bài học</span>
              <button 
                onClick={() => toggleVisibility(p.id, p.is_public, p.is_default_favorite)}
                className={`inline-flex items-center gap-1 text-[11px] font-bold px-2 py-0.5 rounded-full border transition-all ${
                  p.is_public 
                    ? "bg-emerald-50 text-emerald-700 border-emerald-200 hover:bg-emerald-100" 
                    : "bg-gray-100 text-gray-600 border-gray-200 hover:bg-gray-200"
                }`}
                title="Nhấn để đổi chế độ hiển thị"
              >
                {p.is_public ? <Globe className="w-3 h-3" /> : <Lock className="w-3 h-3" />}
                {p.is_public ? "Công khai" : "Riêng tư (Ẩn)"}
              </button>
            </div>
          </div>
        ))}
      </div>

      {/* Modal tạo playlist mới */}
      {showModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 animate-fade-in" onClick={() => setShowModal(false)}>
          <div className="absolute inset-0 bg-black/40 backdrop-blur-xs" />
          <div className="relative bg-white rounded-3xl p-6 w-full max-w-md shadow-2xl"
            onClick={(e) => e.stopPropagation()}>
            <h3 className="text-lg font-bold text-gray-900 mb-4">Tạo Danh sách phát mới</h3>
            <form onSubmit={createPlaylist} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-gray-800 mb-1">Tên playlist <span className="text-red-500">*</span></label>
                <input name="name" required placeholder="VD: Luyện nghe tiếng Anh giao tiếp..."
                  className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              </div>
              <div>
                <label className="block text-xs font-bold text-gray-800 mb-1">Mô tả (tuỳ chọn)</label>
                <textarea name="description" placeholder="Mô tả nội dung danh sách phát..." rows={2}
                  className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              </div>
              <label className="flex items-center gap-2 text-sm text-gray-700 cursor-pointer">
                <input type="checkbox" name="is_public" defaultChecked className="rounded text-indigo-600 focus:ring-indigo-500 w-4 h-4" /> 
                <span className="font-semibold">Công khai danh sách phát cho mọi người cùng nghe</span>
              </label>
              <div className="flex gap-3 pt-2">
                <button type="button" onClick={() => setShowModal(false)}
                  className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl border hover:bg-gray-50 cursor-pointer" style={{ borderColor: "var(--border)" }}>Hủy</button>
                <button type="submit" className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl text-white cursor-pointer shadow-md"
                  style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>Tạo Playlist</button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Modal chỉnh sửa playlist (Đổi tên, mô tả, ẩn/hiện) */}
      {editingPlaylist && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 animate-fade-in" onClick={() => setEditingPlaylist(null)}>
          <div className="absolute inset-0 bg-black/40 backdrop-blur-xs" />
          <div className="relative bg-white rounded-3xl p-6 w-full max-w-md shadow-2xl"
            onClick={(e) => e.stopPropagation()}>
            <h3 className="text-lg font-bold text-gray-900 mb-4 flex items-center gap-2">
              <Edit3 className="w-5 h-5 text-indigo-600" /> Chỉnh sửa Danh sách phát
            </h3>
            <form onSubmit={handleUpdatePlaylist} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-gray-800 mb-1">Tên playlist <span className="text-red-500">*</span></label>
                <input 
                  name="name" 
                  required 
                  defaultValue={editingPlaylist.name}
                  placeholder="Tên danh sách phát..."
                  className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" 
                  style={{ borderColor: "var(--border)" }} 
                />
              </div>
              <div>
                <label className="block text-xs font-bold text-gray-800 mb-1">Mô tả</label>
                <textarea 
                  name="description" 
                  defaultValue={editingPlaylist.description || ""}
                  placeholder="Mô tả nội dung danh sách phát..." 
                  rows={3}
                  className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" 
                  style={{ borderColor: "var(--border)" }} 
                />
              </div>
              <label className="flex items-center gap-2 text-sm text-gray-700 cursor-pointer">
                <input 
                  type="checkbox" 
                  name="is_public" 
                  defaultChecked={editingPlaylist.is_public}
                  className="rounded text-indigo-600 focus:ring-indigo-500 w-4 h-4" 
                /> 
                <span className="font-semibold">Công khai (Mọi người có thể tìm kiếm và nghe)</span>
              </label>
              <div className="flex gap-3 pt-2">
                <button 
                  type="button" 
                  onClick={() => setEditingPlaylist(null)}
                  className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl border hover:bg-gray-50 cursor-pointer" 
                  style={{ borderColor: "var(--border)" }}
                >
                  Hủy
                </button>
                <button 
                  type="submit" 
                  className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl text-white cursor-pointer shadow-md"
                  style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}
                >
                  Lưu thay đổi
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
