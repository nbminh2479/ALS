"use client";

import { useState, useEffect } from "react";
import { createClient } from "@/lib/supabase/client";
import { FolderTree, Plus, Sparkles, AlertTriangle, CheckCircle, HelpCircle, X } from "lucide-react";
import { useToast } from "@/components/ui/Toast";

interface TopicSelectorProps {
  value: string;
  onChange: (topicId: string) => void;
  lessonTitle?: string;
  lessonDescription?: string;
  className?: string;
  required?: boolean;
}

/**
 * Helper giải quyết Topic ID: Nếu topicId là Đề xuất Tạm thời (proposed__...),
 * hệ thống mới chính thức gọi AI duyệt và tạo Topic trong CSDL khi Đăng Bài.
 */
export async function resolveTopicIdIfNeeded(
  topicId: string,
  lessonTitle: string = "",
  lessonDescription: string = ""
): Promise<string> {
  if (!topicId || !topicId.startsWith("proposed__")) {
    return topicId;
  }

  const parts = topicId.split("__");
  const topicName = decodeURIComponent(parts[1] || "");
  const parentTopicId = !parts[2] || parts[2] === "root" ? null : parts[2];

  const res = await fetch("/api/topics/suggest", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      name: topicName,
      parent_topic_id: parentTopicId,
      lesson_title: lessonTitle,
      lesson_description: lessonDescription,
    }),
  });

  const data = await res.json();
  if (data.topic?.id) {
    return data.topic.id;
  }
  if (data.exists && data.topic?.id) {
    return data.topic.id;
  }

  throw new Error(data.error || "Không thể khởi tạo Chủ đề đề xuất");
}

export default function TopicSelector({
  value,
  onChange,
  lessonTitle = "",
  lessonDescription = "",
  className = "",
  required = true,
}: TopicSelectorProps) {
  const supabase = createClient();
  const { showToast } = useToast();

  const [topics, setTopics] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);

  // Proposal Modal state
  const [showModal, setShowModal] = useState(false);
  const [newTopicName, setNewTopicName] = useState("");
  const [parentTopicId, setParentTopicId] = useState<string>("");
  const [duplicateWarning, setDuplicateWarning] = useState<any | null>(null);
  const [submitting, setSubmitting] = useState(false);

  const fetchTopics = async () => {
    setLoading(true);
    try {
      // Ưu tiên gọi API Route từ Server để bảo đảm nạp 100% Topic sẵn có
      const res = await fetch("/api/topics/list");
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json.topics) && json.topics.length > 0) {
          setTopics(json.topics);
          setLoading(false);
          return;
        }
      }

      // Dự phòng với Supabase Client
      const { data } = await supabase
        .from("topics")
        .select("id, name, parent_topic_id")
        .order("name");

      setTopics(data || []);
    } catch (err) {
      console.error("[TopicSelector] fetchTopics error:", err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchTopics();
  }, []);

  // Lọc bỏ topic hệ thống "NoTopic" để không hiển thị trong dropdown của Creator
  const availableTopics = topics.filter((t) => t.name !== "NoTopic");
  const rootTopics = availableTopics.filter((t) => !t.parent_topic_id);
  const getChildren = (parentId: string | number) =>
    availableTopics.filter((t) => String(t.parent_topic_id) === String(parentId));

  const handleSelectChange = (e: React.ChangeEvent<HTMLSelectElement>) => {
    const val = e.target.value;
    if (val === "__SUGGEST_NEW__") {
      setNewTopicName("");
      setParentTopicId("");
      setDuplicateWarning(null);
      fetchTopics();
      setShowModal(true);
    } else {
      onChange(val);
    }
  };

  const handleSuggestSubmit = async (e?: React.FormEvent) => {
    if (e) e.preventDefault();
    const cleanName = newTopicName.trim();
    if (!cleanName) {
      showToast("warning", "Vui lòng nhập tên Chủ đề muốn đề xuất");
      return;
    }

    // 1. Kiểm tra trùng tên với danh sách Topic sẵn có (Hỗ trợ so sánh cả không dấu & viết hoa/thường)
    const normalizeStr = (str: string) =>
      str
        .toLowerCase()
        .normalize("NFD")
        .replace(/[\u0300-\u066f]/g, "")
        .replace(/đ/g, "d")
        .replace(/\s+/g, " ")
        .trim();

    const matched = topics.find(
      (t) =>
        t.name.toLowerCase() === cleanName.toLowerCase() ||
        normalizeStr(t.name) === normalizeStr(cleanName)
    );

    if (matched) {
      setDuplicateWarning(matched);
      showToast("warning", `⚠️ Chủ đề "${matched.name}" đã tồn tại trong hệ thống!`);
      return;
    }

    // 2. Tạo ID tạm thời dạng proposed__<encoded_name>__<parent_id>
    const tempId = `proposed__${encodeURIComponent(cleanName)}__${parentTopicId || "root"}`;
    const proposedTopicItem = {
      id: tempId,
      name: `✨ [Đề xuất] ${cleanName}`,
      parent_topic_id: parentTopicId || null,
      isProposed: true,
    };

    // Bổ sung vào danh sách hiển thị local
    setTopics((prev) => [proposedTopicItem, ...prev]);
    onChange(tempId);
    setShowModal(false);
    showToast(
      "info",
      `💡 Đã chọn đề xuất Topic: "${cleanName}". Topic sẽ được AI kiểm duyệt và gửi lên CSDL đồng thời khi bạn bấm Đăng Bài!`
    );
  };

  return (
    <div>
      <select
        value={value}
        onChange={handleSelectChange}
        required={required}
        className={`w-full px-3.5 py-2.5 rounded-xl bg-slate-800 border border-slate-700 text-white font-medium text-xs focus:ring-2 focus:ring-purple-500 transition-all ${className}`}
      >
        <option value="">-- Chọn Chủ Đề (Topic) --</option>

        {rootTopics.map((root) => {
          const children = getChildren(root.id);
          return (
            <optgroup key={root.id} label={`📁 ${root.name}`}>
              <option value={root.id}>📁 {root.name} (Topic Cha)</option>
              {children.map((child) => (
                <option key={child.id} value={child.id}>
                  &nbsp;&nbsp;└── 📄 {child.name}
                </option>
              ))}
            </optgroup>
          );
        })}

        {/* Các Topic con mồ côi (nếu có) */}
        {topics
          .filter((t) => t.parent_topic_id && !topics.some((p) => p.id === t.parent_topic_id))
          .map((orphan) => (
            <option key={orphan.id} value={orphan.id}>
              📄 {orphan.name}
            </option>
          ))}

        <option value="__SUGGEST_NEW__" className="font-bold text-amber-400">
          ➕ Đề xuất Chủ đề (Topic) Mới...
        </option>
      </select>

      {/* MODAL ĐỀ XUẤT TOPIC MỚI */}
      {showModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-slate-950/80 backdrop-blur-md animate-fade-in">
          <div className="w-full max-w-md p-6 rounded-3xl bg-slate-900 border border-slate-800 text-white shadow-2xl space-y-5 animate-scale-up">
            <div className="flex items-center justify-between border-b border-slate-800 pb-3">
              <h4 className="font-extrabold text-base flex items-center gap-2 text-amber-400">
                <Sparkles className="w-5 h-5 text-amber-400" />
                Đề Xuất Chủ Đề (Topic) Mới
              </h4>
              <button
                onClick={() => setShowModal(false)}
                className="w-8 h-8 rounded-full bg-slate-800 text-slate-400 hover:text-white flex items-center justify-center font-bold"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            <div className="space-y-4 text-xs font-medium">
              <div>
                <label className="block text-slate-300 font-bold mb-1">Tên Chủ Đề Mới Muốn Đề Xuất *</label>
                <input
                  type="text"
                  value={newTopicName}
                  onChange={(e) => {
                    setNewTopicName(e.target.value);
                    setDuplicateWarning(null);
                  }}
                  onKeyDown={(e) => {
                    if (e.key === "Enter") {
                      e.preventDefault();
                      handleSuggestSubmit();
                    }
                  }}
                  placeholder="VD: Lập trình Rust, Tiếng Anh Giao Tiếp..."
                  required
                  className="w-full px-3.5 py-2.5 rounded-xl bg-slate-800 border border-slate-700 text-white font-bold text-sm"
                />
              </div>

              <div>
                <label className="block text-slate-300 font-bold mb-1">Cấp Bậc Chủ Đề (Phân cấp Cha - Con)</label>
                <select
                  value={parentTopicId}
                  onChange={(e) => setParentTopicId(e.target.value)}
                  className="w-full px-3.5 py-2.5 rounded-xl bg-slate-800 border border-slate-700 text-white font-medium text-xs focus:ring-2 focus:ring-purple-500"
                >
                  <option value="">-- Đề xuất làm Topic Cha Mới (Root Topic) --</option>
                  {topics
                    .filter((t) => !t.isProposed)
                    .map((t) => (
                      <option key={t.id} value={t.id}>
                        📁 Làm Topic Con thuộc Topic: {t.name} {!t.parent_topic_id ? "(Topic Cha)" : ""}
                      </option>
                    ))}
                </select>
              </div>

              {/* CẢNH BÁO NẾU TRÙNG TÊN */}
              {duplicateWarning && (
                <div className="p-3.5 rounded-2xl bg-amber-500/10 border border-amber-500/30 text-amber-300 space-y-2">
                  <div className="flex items-start gap-2">
                    <AlertTriangle className="w-5 h-5 text-amber-400 flex-shrink-0 mt-0.5" />
                    <div>
                      <p className="font-bold text-xs">Phát hiện Chủ đề đã tồn tại!</p>
                      <p className="text-[11px] text-slate-300 mt-0.5">
                        Hệ thống đã tìm thấy Chủ đề <strong className="text-amber-400">"{duplicateWarning.name}"</strong> sẵn có. Bạn có muốn dùng luôn Chủ đề này không?
                      </p>
                    </div>
                  </div>

                  <div className="flex justify-end gap-2 pt-1">
                    <button
                      type="button"
                      onClick={() => {
                        onChange(duplicateWarning.id);
                        setShowModal(false);
                        showToast("success", `Đã chọn Chủ đề sẵn có: "${duplicateWarning.name}"`);
                      }}
                      className="px-3 py-1.5 rounded-lg bg-amber-400 text-slate-950 font-black text-[11px]"
                    >
                      Dùng luôn "{duplicateWarning.name}"
                    </button>
                  </div>
                </div>
              )}

              <div className="flex justify-end gap-3 pt-3 border-t border-slate-800">
                <button
                  type="button"
                  onClick={() => setShowModal(false)}
                  className="px-4 py-2 rounded-xl bg-slate-800 text-slate-300 font-bold hover:bg-slate-700 transition-colors"
                >
                  Hủy
                </button>
                <button
                  type="button"
                  onClick={() => handleSuggestSubmit()}
                  disabled={submitting}
                  className="px-5 py-2 rounded-xl bg-amber-500 hover:bg-amber-400 text-slate-950 font-black shadow-md cursor-pointer disabled:opacity-50 transition-all"
                >
                  Xác Nhận Đề Xuất Topic
                </button>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
