"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import { FileText, Plus, Trash2, Edit2 } from "lucide-react";
import { useToast } from "@/components/ui/Toast";
import { useAnime } from "@/hooks/useAnime";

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

  const { containerRef } = useAnime<HTMLDivElement>({ type: "stagger-fade-up", staggerDelay: 50 });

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
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-6">
        <div>
          <h1 className="text-3xl font-bold text-gray-900 drop-shadow-sm">Quản lý Quiz</h1>
          <p className="text-sm text-gray-500 mt-2">Tạo câu hỏi kiểm tra cho bài học</p>
        </div>
        <button onClick={() => { setEditQ(null); setShowModal(true); }} disabled={!selectedLesson}
          className="inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-xl text-white text-sm font-semibold disabled:opacity-50 hover:scale-105 active:scale-95 transition-all"
          style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)", boxShadow: "0 4px 14px rgba(99, 102, 241, 0.4)" }}>
          <Plus className="w-5 h-5" /> Thêm câu hỏi
        </button>
      </div>

      {/* Chọn bài học */}
      <div className="relative max-w-lg mb-8 animate-fade-in">
        <label className="block text-sm font-semibold text-gray-800 mb-2">Chọn bài học để xem câu hỏi</label>
        <select value={selectedLesson} onChange={(e) => setSelectedLesson(e.target.value)}
          className="w-full px-4 py-3 text-sm rounded-xl border border-white/40 glass focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all cursor-pointer">
          <option value="">— Chọn bài học —</option>
          {lessons.map((l) => <option key={l.id} value={l.id}>{l.title}</option>)}
        </select>
      </div>

      {/* Danh sách câu hỏi */}
      <div ref={containerRef} className="space-y-4">
        {questions.length === 0 ? (
          <div className="text-center py-16 glass rounded-2xl border border-white/40">
            <FileText className="w-16 h-16 text-indigo-200 mx-auto mb-4" />
            <p className="text-gray-600 font-medium">{selectedLesson ? "Bài học này chưa có câu hỏi nào" : "Vui lòng chọn bài học ở trên"}</p>
          </div>
        ) : questions.map((q, idx) => (
          <div key={q.id} className="p-6 rounded-2xl glass border border-white/40 hover:shadow-lg transition-all group">
            <div className="flex items-start justify-between gap-4 mb-4">
              <p className="text-base font-semibold text-gray-900 leading-relaxed">
                <span className="inline-flex items-center justify-center w-7 h-7 rounded-full bg-indigo-100 text-indigo-700 text-sm mr-3">
                  {idx + 1}
                </span>
                {q.question_text}
              </p>
              <div className="flex gap-2 flex-shrink-0 opacity-0 group-hover:opacity-100 transition-opacity">
                <button onClick={() => { setEditQ(q); setShowModal(true); }} className="p-2 rounded-xl bg-white/50 hover:bg-white text-gray-600 hover:text-indigo-600 transition-colors shadow-sm border border-white/20">
                  <Edit2 className="w-4 h-4" />
                </button>
                <button onClick={() => handleDelete(q.id)} className="p-2 rounded-xl bg-white/50 hover:bg-white text-gray-600 hover:text-red-600 transition-colors shadow-sm border border-white/20">
                  <Trash2 className="w-4 h-4" />
                </button>
              </div>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 pl-10">
              {(q.options as string[]).map((opt: string, i: number) => (
                <div key={i} className={`px-4 py-3 text-sm rounded-xl border transition-all ${
                  i === q.correct_option_index 
                    ? "bg-emerald-50/80 border-emerald-200 text-emerald-800 font-semibold shadow-sm" 
                    : "bg-white/40 text-gray-700 border-white/20 hover:bg-white/60"
                }`}>
                  <span className={`font-bold mr-3 ${i === q.correct_option_index ? "text-emerald-600" : "text-indigo-400"}`}>{labels[i]}.</span>
                  {opt}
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
