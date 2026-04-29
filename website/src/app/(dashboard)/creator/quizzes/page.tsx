"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { FileText, Plus, Trash2, Edit2 } from "lucide-react";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang quản lý quiz — Creator tạo câu hỏi kiểm tra cho bài học
 */
export default function QuizzesPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [lessons, setLessons] = useState<any[]>([]);
  const [selectedLesson, setSelectedLesson] = useState("");
  const [questions, setQuestions] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [showModal, setShowModal] = useState(false);
  const [editQ, setEditQ] = useState<any>(null);

  // Lấy danh sách bài học của creator
  useEffect(() => {
    (async () => {
      const { data: { user } } = await supabase.auth.getUser();
      const { data } = await supabase.from("lessons").select("id, title").eq("creator_id", user!.id).order("created_at", { ascending: false });
      setLessons(data || []);
      if (data && data.length > 0) setSelectedLesson(data[0].id);
      setLoading(false);
    })();
  }, []);

  // Lấy quiz theo bài học
  const fetchQuestions = useCallback(async () => {
    if (!selectedLesson) return;
    const { data } = await supabase.from("quiz_questions").select("*").eq("lesson_id", selectedLesson).order("order_index");
    setQuestions(data || []);
  }, [selectedLesson]);

  useEffect(() => { fetchQuestions(); }, [fetchQuestions]);

  async function handleSave(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const fd = new FormData(e.currentTarget);
    const payload = {
      lesson_id: selectedLesson,
      question_text: fd.get("question_text") as string,
      options: [fd.get("opt0"), fd.get("opt1"), fd.get("opt2"), fd.get("opt3")],
      correct_option_index: parseInt(fd.get("correct") as string),
      order_index: editQ ? editQ.order_index : questions.length,
    };

    if (editQ) {
      const { error } = await supabase.from("quiz_questions").update(payload).eq("id", editQ.id);
      if (error) { showToast("error", error.message); return; }
      showToast("success", "Đã cập nhật câu hỏi");
    } else {
      const { error } = await supabase.from("quiz_questions").insert(payload);
      if (error) { showToast("error", error.message); return; }
      showToast("success", "Đã thêm câu hỏi");
    }
    setShowModal(false); setEditQ(null); fetchQuestions();
  }

  async function handleDelete(id: string) {
    if (!confirm("Xóa câu hỏi này?")) return;
    const { error } = await supabase.from("quiz_questions").delete().eq("id", id);
    if (error) showToast("error", error.message);
    else { showToast("success", "Đã xóa"); fetchQuestions(); }
  }

  const labels = ["A", "B", "C", "D"];

  return (
    <div>
      <div className="flex items-center justify-between mb-6">
        <div>
          <h1 className="text-2xl font-bold text-gray-900">Quản lý Quiz</h1>
          <p className="text-sm text-gray-500 mt-1">Tạo câu hỏi kiểm tra cho bài học</p>
        </div>
        <button onClick={() => { setEditQ(null); setShowModal(true); }} disabled={!selectedLesson}
          className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl text-white text-sm font-semibold disabled:opacity-50"
          style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>
          <Plus className="w-4 h-4" /> Thêm câu hỏi
        </button>
      </div>

      {/* Chọn bài học */}
      <select value={selectedLesson} onChange={(e) => setSelectedLesson(e.target.value)}
        className="w-full max-w-md px-4 py-2.5 text-sm rounded-xl border bg-white mb-6 focus:outline-none focus:ring-2 focus:ring-indigo-500"
        style={{ borderColor: "var(--border)" }}>
        <option value="">— Chọn bài học —</option>
        {lessons.map((l) => <option key={l.id} value={l.id}>{l.title}</option>)}
      </select>

      {/* Danh sách câu hỏi */}
      <div className="space-y-3">
        {questions.length === 0 ? (
          <div className="text-center py-12">
            <FileText className="w-12 h-12 text-gray-300 mx-auto mb-3" />
            <p className="text-gray-500">{selectedLesson ? "Chưa có câu hỏi nào" : "Chọn bài học để xem quiz"}</p>
          </div>
        ) : questions.map((q, idx) => (
          <div key={q.id} className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
            <div className="flex items-start justify-between gap-3 mb-3">
              <p className="text-sm font-semibold text-gray-900">
                <span className="text-indigo-500 mr-2">Câu {idx + 1}.</span>{q.question_text}
              </p>
              <div className="flex gap-1 flex-shrink-0">
                <button onClick={() => { setEditQ(q); setShowModal(true); }} className="p-1.5 rounded-lg hover:bg-gray-100"><Edit2 className="w-4 h-4 text-gray-400" /></button>
                <button onClick={() => handleDelete(q.id)} className="p-1.5 rounded-lg hover:bg-red-50"><Trash2 className="w-4 h-4 text-red-400" /></button>
              </div>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
              {(q.options as string[]).map((opt: string, i: number) => (
                <div key={i} className={`px-3 py-2 text-sm rounded-lg border ${i === q.correct_option_index ? "bg-green-50 border-green-200 text-green-700 font-medium" : "bg-gray-50 text-gray-600"}`}
                  style={{ borderColor: i === q.correct_option_index ? undefined : "var(--border-light)" }}>
                  <span className="font-semibold mr-2">{labels[i]}.</span>{opt}
                </div>
              ))}
            </div>
          </div>
        ))}
      </div>

      {/* Modal thêm/sửa câu hỏi */}
      {showModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4" onClick={() => setShowModal(false)}>
          <div className="absolute inset-0 bg-black/40" />
          <div className="relative bg-white rounded-2xl p-6 w-full max-w-lg animate-scale-in" style={{ boxShadow: "var(--shadow-xl)" }}
            onClick={(e) => e.stopPropagation()}>
            <h3 className="text-lg font-bold text-gray-900 mb-4">{editQ ? "Sửa câu hỏi" : "Thêm câu hỏi"}</h3>
            <form onSubmit={handleSave} className="space-y-3">
              <textarea name="question_text" required defaultValue={editQ?.question_text || ""} placeholder="Nội dung câu hỏi" rows={2}
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              {[0, 1, 2, 3].map((i) => (
                <input key={i} name={`opt${i}`} required defaultValue={editQ?.options?.[i] || ""} placeholder={`Lựa chọn ${labels[i]}`}
                  className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              ))}
              <select name="correct" defaultValue={editQ?.correct_option_index ?? 0}
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }}>
                {labels.map((l, i) => <option key={i} value={i}>Đáp án đúng: {l}</option>)}
              </select>
              <div className="flex gap-3 pt-2">
                <button type="button" onClick={() => setShowModal(false)} className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl border hover:bg-gray-50" style={{ borderColor: "var(--border)" }}>Hủy</button>
                <button type="submit" className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl text-white" style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>Lưu</button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
