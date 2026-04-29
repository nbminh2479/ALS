"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { ListMusic, Plus, Trash2, GripVertical } from "lucide-react";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang quản lý playlist — Creator tạo playlist công khai
 */
export default function PlaylistsPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [playlists, setPlaylists] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [showModal, setShowModal] = useState(false);

  const fetchPlaylists = useCallback(async () => {
    setLoading(true);
    const { data: { user } } = await supabase.auth.getUser();
    const { data } = await supabase
      .from("playlists")
      .select("*, playlist_items(count)")
      .eq("owner_id", user!.id)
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
      name: fd.get("name") as string,
      description: fd.get("description") as string || null,
      is_public: fd.get("is_public") === "on",
    });
    if (error) showToast("error", error.message);
    else { showToast("success", "Đã tạo playlist"); setShowModal(false); fetchPlaylists(); }
  }

  async function deletePlaylist(id: string, isDefault: boolean) {
    if (isDefault) { showToast("warning", "Không thể xóa playlist mặc định"); return; }
    if (!confirm("Xóa playlist này?")) return;
    const { error } = await supabase.from("playlists").delete().eq("id", id);
    if (error) showToast("error", error.message);
    else { showToast("success", "Đã xóa playlist"); fetchPlaylists(); }
  }

  return (
    <div>
      <div className="flex items-center justify-between mb-6">
        <div>
          <h1 className="text-2xl font-bold text-gray-900">Playlist</h1>
          <p className="text-sm text-gray-500 mt-1">Tạo và quản lý playlist công khai</p>
        </div>
        <button onClick={() => setShowModal(true)}
          className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl text-white text-sm font-semibold"
          style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>
          <Plus className="w-4 h-4" /> Tạo playlist
        </button>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
        {loading ? Array.from({ length: 3 }).map((_, i) => (
          <div key={i} className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
            <div className="skeleton h-5 w-32 mb-2" /><div className="skeleton h-4 w-20" />
          </div>
        )) : playlists.map((p) => (
          <div key={p.id} className="p-5 rounded-xl border bg-white hover:shadow-sm transition-all" style={{ borderColor: "var(--border)" }}>
            <div className="flex items-start justify-between mb-3">
              <div className="w-10 h-10 rounded-lg flex items-center justify-center"
                style={{ background: p.is_default_favorite ? "var(--danger-light)" : "var(--primary-50)" }}>
                <ListMusic className="w-5 h-5" style={{ color: p.is_default_favorite ? "var(--danger)" : "var(--primary)" }} />
              </div>
              {!p.is_default_favorite && (
                <button onClick={() => deletePlaylist(p.id, p.is_default_favorite)}
                  className="p-1.5 rounded-lg hover:bg-red-50"><Trash2 className="w-4 h-4 text-red-400" /></button>
              )}
            </div>
            <p className="text-sm font-semibold text-gray-900">{p.name}</p>
            {p.description && <p className="text-xs text-gray-400 mt-1">{p.description}</p>}
            <div className="flex items-center gap-2 mt-3">
              <span className="text-xs text-gray-400">{p.playlist_items?.[0]?.count || 0} bài</span>
              <span className={`text-[10px] font-semibold px-1.5 py-0.5 rounded-full ${p.is_public ? "bg-green-100 text-green-700" : "bg-gray-100 text-gray-600"}`}>
                {p.is_public ? "Công khai" : "Riêng tư"}
              </span>
            </div>
          </div>
        ))}
      </div>

      {/* Modal tạo playlist */}
      {showModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4" onClick={() => setShowModal(false)}>
          <div className="absolute inset-0 bg-black/40" />
          <div className="relative bg-white rounded-2xl p-6 w-full max-w-md animate-scale-in" style={{ boxShadow: "var(--shadow-xl)" }}
            onClick={(e) => e.stopPropagation()}>
            <h3 className="text-lg font-bold text-gray-900 mb-4">Tạo playlist mới</h3>
            <form onSubmit={createPlaylist} className="space-y-3">
              <input name="name" required placeholder="Tên playlist"
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              <textarea name="description" placeholder="Mô tả" rows={2}
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              <label className="flex items-center gap-2 text-sm text-gray-700">
                <input type="checkbox" name="is_public" className="rounded" /> Playlist công khai
              </label>
              <div className="flex gap-3 pt-2">
                <button type="button" onClick={() => setShowModal(false)}
                  className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl border hover:bg-gray-50" style={{ borderColor: "var(--border)" }}>Hủy</button>
                <button type="submit" className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl text-white"
                  style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>Tạo</button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
