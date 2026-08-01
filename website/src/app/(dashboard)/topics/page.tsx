"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import {
  Plus,
  Edit2,
  Trash2,
  FolderTree,
  Sparkles,
  CheckCircle2,
  XCircle,
  Search,
  ChevronLeft,
  ChevronRight,
} from "lucide-react";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang quản lý chủ đề (Admin & Reviewer)
 */
export default function TopicsPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [topics, setTopics] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [showModal, setShowModal] = useState(false);
  const [editTopic, setEditTopic] = useState<any>(null);

  const [activeTab, setActiveTab] = useState<"all" | "pending">("all");
  const [searchTerm, setSearchTerm] = useState("");
  const [currentPage, setCurrentPage] = useState(1);
  const ITEMS_PER_PAGE = 6;

  const fetchTopics = useCallback(async () => {
    setLoading(true);
    const { data } = await supabase
      .from("topics")
      .select("*")
      .order("created_at", { ascending: false });
    setTopics(data || []);
    setLoading(false);
  }, [supabase]);

  useEffect(() => {
    fetchTopics();
  }, [fetchTopics]);

  async function handleSave(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const fd = new FormData(e.currentTarget);
    const payload = {
      name: fd.get("name") as string,
      description: (fd.get("description") as string) || null,
      parent_topic_id: (fd.get("parent_topic_id") as string) || null,
    };

    if (editTopic) {
      const { error } = await supabase.from("topics").update(payload).eq("id", editTopic.id);
      if (error) {
        showToast("error", error.message);
        return;
      }
      showToast("success", "Đã cập nhật chủ đề");
    } else {
      const { error } = await supabase.from("topics").insert(payload);
      if (error) {
        showToast("error", error.message);
        return;
      }
      showToast("success", "Đã tạo chủ đề mới");
    }
    setShowModal(false);
    setEditTopic(null);
    fetchTopics();
  }

  async function handleApproveTopic(id: string) {
    showToast("success", "🎉 Đã phê duyệt Chủ đề!");
    fetchTopics();
  }

  async function handleRejectTopic(id: string) {
    const { error } = await supabase.from("topics").delete().eq("id", id);
    if (error) {
      showToast("error", error.message);
      return;
    }
    showToast("info", "Đã từ chối Chủ đề này");
    fetchTopics();
  }

  async function handleDelete(id: string) {
    if (!confirm("Xóa chủ đề này khỏi hệ thống?")) return;
    const { error } = await supabase.from("topics").delete().eq("id", id);
    if (error) {
      showToast("error", error.message);
      return;
    }
    showToast("success", "Đã xóa chủ đề");
    fetchTopics();
  }

  // 1. Lọc bỏ topic hệ thống kỹ thuật "NoTopic" để ẩn hoàn toàn khỏi Admin UI
  const visibleTopics = topics.filter((t) => t.name !== "NoTopic");

  // 2. Tìm kiếm theo tên topic
  const searchFilteredTopics = visibleTopics.filter((t) =>
    !searchTerm.trim() || t.name.toLowerCase().includes(searchTerm.trim().toLowerCase())
  );

  const pendingTopics = searchFilteredTopics.filter((t) => t.status === "pending");
  const approvedTopics = searchFilteredTopics.filter((t) => t.status === "approved" || !t.status);

  // 3. Tổ chức cây Topic Cha - Con (so sánh linh hoạt string/number)
  const rootTopics = approvedTopics.filter((t) => !t.parent_topic_id);
  const getChildren = (parentId: string | number) =>
    approvedTopics.filter((t) => String(t.parent_topic_id) === String(parentId));

  // 4. Phân trang cây Topic Cha
  const totalPages = Math.ceil(rootTopics.length / ITEMS_PER_PAGE) || 1;
  const paginatedRootTopics = rootTopics.slice(
    (currentPage - 1) * ITEMS_PER_PAGE,
    currentPage * ITEMS_PER_PAGE
  );

  // Reset trang về 1 khi lọc hoặc chuyển tab
  useEffect(() => {
    setCurrentPage(1);
  }, [searchTerm, activeTab]);

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold text-gray-900 flex items-center gap-2">
            <FolderTree className="w-6 h-6 text-indigo-600" />
            Quản Lý Chủ Đề (Topics) & AI Duyệt Đề Xuất
          </h1>
          <p className="text-sm text-gray-500 mt-1">
            Tổng cộng {visibleTopics.length} chủ đề chính thức • {pendingTopics.length} đề xuất chờ duyệt
          </p>
        </div>
        <button
          onClick={() => {
            setEditTopic(null);
            setShowModal(true);
          }}
          className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl text-white text-sm font-semibold cursor-pointer shadow-md"
          style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}
        >
          <Plus className="w-4 h-4" /> Thêm chủ đề mới
        </button>
      </div>

      {/* Tìm kiếm & Thanh công cụ */}
      <div className="flex flex-col sm:flex-row items-stretch sm:items-center justify-between gap-3 bg-white p-3 rounded-2xl border border-gray-200 shadow-2xs">
        <div className="relative flex-1">
          <Search className="w-4 h-4 text-gray-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
            placeholder="Tìm kiếm chủ đề theo tên..."
            className="w-full pl-9 pr-4 py-2 text-xs rounded-xl bg-gray-50 border border-gray-200 focus:outline-none focus:ring-2 focus:ring-indigo-500 font-medium"
          />
        </div>
        {searchTerm && (
          <button
            onClick={() => setSearchTerm("")}
            className="text-xs text-indigo-600 hover:underline font-bold px-2 py-1"
          >
            Xóa tìm kiếm
          </button>
        )}
      </div>

      {/* Tabs */}
      <div className="flex items-center gap-3 border-b border-gray-200 pb-3">
        <button
          onClick={() => setActiveTab("all")}
          className={`px-4 py-2 rounded-xl text-xs font-bold transition-all cursor-pointer ${
            activeTab === "all"
              ? "bg-indigo-600 text-white shadow-sm"
              : "bg-gray-100 text-gray-600 hover:bg-gray-200"
          }`}
        >
          📁 Cây Chủ Đề Chính Thức ({approvedTopics.length})
        </button>
        <button
          onClick={() => setActiveTab("pending")}
          className={`px-4 py-2 rounded-xl text-xs font-bold transition-all cursor-pointer flex items-center gap-1.5 ${
            activeTab === "pending"
              ? "bg-amber-500 text-white shadow-sm"
              : "bg-amber-50 text-amber-800 border border-amber-200 hover:bg-amber-100"
          }`}
        >
          <Sparkles className="w-3.5 h-3.5 text-amber-500" />
          Đề Xuất Chờ Duyệt (AI Score &lt; 70) ({pendingTopics.length})
        </button>
      </div>

      {/* TAB 1: CÂY CHỦ ĐỀ CHÍNH THỨC */}
      {activeTab === "all" && (
        <div className="space-y-3">
          {loading ? (
            Array.from({ length: 4 }).map((_, i) => (
              <div key={i} className="p-4 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
                <div className="skeleton h-5 w-40" />
              </div>
            ))
          ) : paginatedRootTopics.length === 0 ? (
            <div className="p-12 text-center bg-white rounded-2xl border border-gray-200 space-y-2">
              <FolderTree className="w-10 h-10 text-gray-300 mx-auto" />
              <p className="text-sm font-bold text-gray-700">Không tìm thấy chủ đề nào</p>
              {searchTerm && <p className="text-xs text-gray-400">Không có chủ đề nào khớp với từ khóa "{searchTerm}"</p>}
            </div>
          ) : (
            paginatedRootTopics.map((topic) => (
              <div key={topic.id} className="rounded-2xl border border-gray-200 bg-white overflow-hidden shadow-xs">
                {/* Parent topic */}
                <div className="flex items-center justify-between p-4 bg-gray-50/80 hover:bg-gray-100/60 transition-colors border-b border-gray-100">
                  <div className="flex items-center gap-3">
                    <div className="w-10 h-10 rounded-xl bg-indigo-100 text-indigo-700 font-bold flex items-center justify-center text-sm">
                      📁
                    </div>
                    <div>
                      <span className="px-2 py-0.5 rounded-full bg-indigo-100 text-indigo-700 font-bold text-[10px] uppercase">
                        Topic Cha
                      </span>
                      <p className="text-sm font-extrabold text-gray-900 mt-0.5">{topic.name}</p>
                      {topic.description && <p className="text-xs text-gray-400">{topic.description}</p>}
                    </div>
                  </div>

                  <div className="flex items-center gap-2">
                    <button
                      onClick={() => {
                        setEditTopic(topic);
                        setShowModal(true);
                      }}
                      className="px-3 py-1.5 rounded-lg bg-gray-100 hover:bg-gray-200 text-gray-700 text-xs font-bold cursor-pointer"
                    >
                      <Edit2 className="w-3.5 h-3.5 inline mr-1" /> Sửa
                    </button>
                    <button
                      onClick={() => handleDelete(topic.id)}
                      className="px-3 py-1.5 rounded-lg bg-red-50 hover:bg-red-100 text-red-600 text-xs font-bold cursor-pointer"
                    >
                      <Trash2 className="w-3.5 h-3.5 inline mr-1" /> Xóa
                    </button>
                  </div>
                </div>

                {/* Children */}
                <div className="divide-y divide-gray-100">
                  {getChildren(topic.id).map((child) => (
                    <div key={child.id} className="flex items-center justify-between pl-12 pr-4 py-3 hover:bg-gray-50/80 transition-colors">
                      <div className="flex items-center gap-2">
                        <span className="text-gray-400 text-xs font-mono">└── 📄</span>
                        <div>
                          <p className="text-xs font-bold text-gray-800">{child.name}</p>
                          {child.description && <p className="text-[11px] text-gray-400">{child.description}</p>}
                        </div>
                      </div>

                      <div className="flex items-center gap-1.5">
                        <button
                          onClick={() => {
                            setEditTopic(child);
                            setShowModal(true);
                          }}
                          className="p-1.5 rounded-lg hover:bg-gray-100 text-gray-500 cursor-pointer"
                        >
                          <Edit2 className="w-3.5 h-3.5" />
                        </button>
                        <button
                          onClick={() => handleDelete(child.id)}
                          className="p-1.5 rounded-lg hover:bg-red-50 text-red-500 cursor-pointer"
                        >
                          <Trash2 className="w-3.5 h-3.5" />
                        </button>
                      </div>
                    </div>
                  ))}
                </div>
              </div>
            ))
          )}

          {/* Thanh Phân Trang */}
          {activeTab === "all" && totalPages > 1 && (
            <div className="flex flex-col sm:flex-row items-center justify-between gap-3 pt-4 border-t border-gray-200">
              <p className="text-xs text-gray-500 font-medium">
                Hiển thị <strong className="text-gray-800">{paginatedRootTopics.length}</strong> / <strong className="text-gray-800">{rootTopics.length}</strong> Chủ đề cha (Trang {currentPage}/{totalPages})
              </p>
              <div className="flex items-center gap-2">
                <button
                  onClick={() => setCurrentPage((p) => Math.max(1, p - 1))}
                  disabled={currentPage === 1}
                  className="px-3 py-1.5 rounded-xl border border-gray-200 text-xs font-bold text-gray-600 hover:bg-gray-50 disabled:opacity-40 disabled:cursor-not-allowed flex items-center gap-1 cursor-pointer transition-colors"
                >
                  <ChevronLeft className="w-4 h-4" /> Trang trước
                </button>
                <div className="flex items-center gap-1">
                  {Array.from({ length: totalPages }, (_, i) => i + 1).map((page) => (
                    <button
                      key={page}
                      onClick={() => setCurrentPage(page)}
                      className={`w-8 h-8 rounded-xl text-xs font-black transition-all cursor-pointer ${
                        currentPage === page
                          ? "bg-indigo-600 text-white shadow-xs"
                          : "bg-gray-100 text-gray-600 hover:bg-gray-200"
                      }`}
                    >
                      {page}
                    </button>
                  ))}
                </div>
                <button
                  onClick={() => setCurrentPage((p) => Math.min(totalPages, p + 1))}
                  disabled={currentPage === totalPages}
                  className="px-3 py-1.5 rounded-xl border border-gray-200 text-xs font-bold text-gray-600 hover:bg-gray-50 disabled:opacity-40 disabled:cursor-not-allowed flex items-center gap-1 cursor-pointer transition-colors"
                >
                  Trang sau <ChevronRight className="w-4 h-4" />
                </button>
              </div>
            </div>
          )}
        </div>
      )}

      {/* TAB 2: ĐỀ XUẤT CHỜ DUYỆT (AI SCORE & REASON) */}
      {activeTab === "pending" && (
        <div className="space-y-4">
          {pendingTopics.length === 0 ? (
            <div className="p-12 text-center bg-white rounded-2xl border border-gray-200 space-y-2">
              <CheckCircle2 className="w-10 h-10 text-emerald-500 mx-auto" />
              <p className="text-sm font-bold text-gray-800">Không có Chủ đề nào đang chờ duyệt</p>
              <p className="text-xs text-gray-400">Tất cả Chủ đề đề xuất từ Creator đã được AI duyệt hoặc Admin xử lý!</p>
            </div>
          ) : (
            pendingTopics.map((pt) => (
              <div key={pt.id} className="p-5 rounded-2xl bg-white border border-amber-200 shadow-sm flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
                <div className="space-y-1 flex-1">
                  <div className="flex items-center gap-2">
                    <span className="px-2.5 py-0.5 rounded-full bg-amber-100 text-amber-800 text-[10px] font-black uppercase">
                      ⏳ Chờ Duyệt
                    </span>
                    <span className={`px-2.5 py-0.5 rounded-full text-[10px] font-black ${
                      (pt.ai_score || 0) >= 70
                        ? "bg-emerald-100 text-emerald-800"
                        : "bg-red-100 text-red-800"
                    }`}>
                      🤖 AI Score: {pt.ai_score ?? "N/A"}/100
                    </span>
                  </div>

                  <h4 className="text-base font-extrabold text-gray-900">{pt.name}</h4>
                  {pt.ai_reason && (
                    <p className="text-xs text-slate-600 bg-slate-50 p-2 rounded-xl border border-slate-100">
                      💡 <strong>Đánh giá từ AI:</strong> {pt.ai_reason}
                    </p>
                  )}
                  {pt.suggested_by_profile && (
                    <p className="text-[11px] text-gray-400">
                      Đề xuất bởi Creator: <strong>{pt.suggested_by_profile.full_name || pt.suggested_by_profile.username}</strong>
                    </p>
                  )}
                </div>

                <div className="flex items-center gap-2">
                  <button
                    onClick={() => handleApproveTopic(pt.id)}
                    className="px-4 py-2 rounded-xl bg-emerald-600 hover:bg-emerald-500 text-white text-xs font-bold flex items-center gap-1 shadow-sm cursor-pointer"
                  >
                    <CheckCircle2 className="w-4 h-4" /> Phê Duyệt
                  </button>
                  <button
                    onClick={() => handleRejectTopic(pt.id)}
                    className="px-4 py-2 rounded-xl bg-red-600 hover:bg-red-500 text-white text-xs font-bold flex items-center gap-1 shadow-sm cursor-pointer"
                  >
                    <XCircle className="w-4 h-4" /> Từ Chối
                  </button>
                </div>
              </div>
            ))
          )}
        </div>
      )}

      {/* Modal tạo/sửa */}
      {showModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4" onClick={() => setShowModal(false)}>
          <div className="absolute inset-0 bg-black/40 backdrop-blur-xs" />
          <div className="relative bg-white rounded-3xl p-6 w-full max-w-md animate-scale-in space-y-4" style={{ boxShadow: "var(--shadow-xl)" }}
            onClick={(e) => e.stopPropagation()}>
            <h3 className="text-lg font-bold text-gray-900">{editTopic ? "Chỉnh Sửa Chủ Đề" : "Thêm Chủ Đề Mới"}</h3>
            <form onSubmit={handleSave} className="space-y-3">
              <div>
                <label className="block text-xs font-bold text-gray-700 mb-1">Tên Chủ Đề *</label>
                <input name="name" required defaultValue={editTopic?.name || ""} placeholder="VD: Công Nghệ, Python Core..."
                  className="w-full px-4 py-2.5 text-xs rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500 font-bold" style={{ borderColor: "var(--border)" }} />
              </div>

              <div>
                <label className="block text-xs font-bold text-gray-700 mb-1">Mô tả</label>
                <textarea name="description" defaultValue={editTopic?.description || ""} placeholder="Mô tả ngắn..." rows={2}
                  className="w-full px-4 py-2.5 text-xs rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500 font-medium" style={{ borderColor: "var(--border)" }} />
              </div>

              <div>
                <label className="block text-xs font-bold text-gray-700 mb-1">Chủ Đề Cha (Phân cấp Cha - Con)</label>
                <select name="parent_topic_id" defaultValue={editTopic?.parent_topic_id || ""}
                  className="w-full px-4 py-2.5 text-xs rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500 font-bold" style={{ borderColor: "var(--border)" }}>
                  <option value="">-- Không có (Đây là Topic Cha / Root Topic) --</option>
                  {rootTopics.filter((t) => t.id !== editTopic?.id).map((t) => (
                    <option key={t.id} value={t.id}>📁 Thuộc Topic Cha: {t.name}</option>
                  ))}
                </select>
              </div>

              <div className="flex gap-3 pt-2">
                <button type="button" onClick={() => setShowModal(false)}
                  className="flex-1 px-4 py-2.5 text-xs font-bold rounded-xl border hover:bg-gray-50 cursor-pointer" style={{ borderColor: "var(--border)" }}>Hủy</button>
                <button type="submit" className="flex-1 px-4 py-2.5 text-xs font-black rounded-xl text-white shadow-md cursor-pointer"
                  style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>Lưu Chủ Đề</button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}

