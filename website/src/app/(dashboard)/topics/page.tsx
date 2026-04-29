"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { Plus, Edit2, Trash2, FolderTree } from "lucide-react";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang quản lý chủ đề (Admin only)
 */
export default function TopicsPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [topics, setTopics] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [showModal, setShowModal] = useState(false);
  const [editTopic, setEditTopic] = useState<any>(null);

  const fetchTopics = useCallback(async () => {
    setLoading(true);
    const { data } = await supabase.from("topics").select("*").order("created_at", { ascending: false });
    setTopics(data || []);
    setLoading(false);
  }, []);

  useEffect(() => { fetchTopics(); }, [fetchTopics]);

  async function handleSave(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const fd = new FormData(e.currentTarget);
    const payload = {
      name: fd.get("name") as string,
      description: fd.get("description") as string || null,
      parent_topic_id: (fd.get("parent_topic_id") as string) || null,
    };

    if (editTopic) {
      const { error } = await supabase.from("topics").update(payload).eq("id", editTopic.id);
      if (error) { showToast("error", error.message); return; }
      showToast("success", "Đã cập nhật chủ đề");
    } else {
      const { error } = await supabase.from("topics").insert(payload);
      if (error) { showToast("error", error.message); return; }
      showToast("success", "Đã tạo chủ đề mới");
    }
    setShowModal(false);
    setEditTopic(null);
    fetchTopics();
  }

  async function handleDelete(id: string) {
    if (!confirm("Xóa chủ đề này?")) return;
    const { error } = await supabase.from("topics").delete().eq("id", id);
    if (error) { showToast("error", error.message); return; }
    showToast("success", "Đã xóa chủ đề");
    fetchTopics();
  }

  // Tổ chức topics theo tree
  const rootTopics = topics.filter((t) => !t.parent_topic_id);
  const getChildren = (parentId: string) => topics.filter((t) => t.parent_topic_id === parentId);

  return (
    <div>
      <div className="flex items-center justify-between mb-6">
        <div>
          <h1 className="text-2xl font-bold text-gray-900">Quản lý chủ đề</h1>
          <p className="text-sm text-gray-500 mt-1">{topics.length} chủ đề</p>
        </div>
        <button onClick={() => { setEditTopic(null); setShowModal(true); }}
          className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl text-white text-sm font-semibold"
          style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>
          <Plus className="w-4 h-4" /> Thêm chủ đề
        </button>
      </div>

      {/* Topics tree */}
      <div className="space-y-3">
        {loading ? Array.from({ length: 4 }).map((_, i) => (
          <div key={i} className="p-4 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
            <div className="skeleton h-5 w-40" />
          </div>
        )) : rootTopics.map((topic) => (
          <div key={topic.id} className="rounded-xl border bg-white overflow-hidden" style={{ borderColor: "var(--border)" }}>
            {/* Parent topic */}
            <div className="flex items-center justify-between p-4 hover:bg-gray-50 transition-colors">
              <div className="flex items-center gap-3">
                <div className="w-9 h-9 rounded-lg flex items-center justify-center" style={{ background: "var(--primary-50)" }}>
                  <FolderTree className="w-4 h-4" style={{ color: "var(--primary)" }} />
                </div>
                <div>
                  <p className="text-sm font-semibold text-gray-900">{topic.name}</p>
                  {topic.description && <p className="text-xs text-gray-400">{topic.description}</p>}
                </div>
              </div>
              <div className="flex items-center gap-1">
                <button onClick={() => { setEditTopic(topic); setShowModal(true); }}
                  className="p-2 rounded-lg hover:bg-gray-100 transition-colors">
                  <Edit2 className="w-4 h-4 text-gray-400" />
                </button>
                <button onClick={() => handleDelete(topic.id)}
                  className="p-2 rounded-lg hover:bg-red-50 transition-colors">
                  <Trash2 className="w-4 h-4 text-red-400" />
                </button>
              </div>
            </div>
            {/* Children */}
            {getChildren(topic.id).map((child) => (
              <div key={child.id} className="flex items-center justify-between pl-12 pr-4 py-3 border-t hover:bg-gray-50 transition-colors"
                style={{ borderColor: "var(--border-light)" }}>
                <div>
                  <p className="text-sm text-gray-700">{child.name}</p>
                  {child.description && <p className="text-xs text-gray-400">{child.description}</p>}
                </div>
                <div className="flex items-center gap-1">
                  <button onClick={() => { setEditTopic(child); setShowModal(true); }}
                    className="p-1.5 rounded-lg hover:bg-gray-100"><Edit2 className="w-3.5 h-3.5 text-gray-400" /></button>
                  <button onClick={() => handleDelete(child.id)}
                    className="p-1.5 rounded-lg hover:bg-red-50"><Trash2 className="w-3.5 h-3.5 text-red-400" /></button>
                </div>
              </div>
            ))}
          </div>
        ))}
      </div>

      {/* Modal tạo/sửa */}
      {showModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4" onClick={() => setShowModal(false)}>
          <div className="absolute inset-0 bg-black/40" />
          <div className="relative bg-white rounded-2xl p-6 w-full max-w-md animate-scale-in" style={{ boxShadow: "var(--shadow-xl)" }}
            onClick={(e) => e.stopPropagation()}>
            <h3 className="text-lg font-bold text-gray-900 mb-4">{editTopic ? "Sửa chủ đề" : "Thêm chủ đề"}</h3>
            <form onSubmit={handleSave} className="space-y-3">
              <input name="name" required defaultValue={editTopic?.name || ""} placeholder="Tên chủ đề"
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              <textarea name="description" defaultValue={editTopic?.description || ""} placeholder="Mô tả" rows={2}
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              <select name="parent_topic_id" defaultValue={editTopic?.parent_topic_id || ""}
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }}>
                <option value="">— Không có chủ đề cha —</option>
                {rootTopics.filter((t) => t.id !== editTopic?.id).map((t) => (
                  <option key={t.id} value={t.id}>{t.name}</option>
                ))}
              </select>
              <div className="flex gap-3 pt-2">
                <button type="button" onClick={() => setShowModal(false)}
                  className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl border hover:bg-gray-50" style={{ borderColor: "var(--border)" }}>Hủy</button>
                <button type="submit" className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl text-white"
                  style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>Lưu</button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
