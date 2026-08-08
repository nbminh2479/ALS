"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import {
  HelpCircle,
  Search,
  Trash2,
  Edit3,
  BookOpen,
  Filter,
  CheckCircle2,
  Clock,
  Plus,
  Loader2,
  Check,
  X,
} from "lucide-react";
import { useToast } from "@/components/ui/Toast";

interface QuizQuestionItem {
  id: string;
  lesson_id: string;
  question_text: string;
  options: string[];
  correct_option_index: number;
  explanation?: string;
  timestamp_seconds?: number;
  order_index?: number;
  lessons?: {
    title: string;
  };
}

export default function AllQuizzesManager() {
  const supabase = createClient();
  const { showToast } = useToast();

  const [quizzes, setQuizzes] = useState<QuizQuestionItem[]>([]);
  const [lessons, setLessons] = useState<{ id: string; title: string }[]>([]);
  const [loading, setLoading] = useState(true);

  const [search, setSearch] = useState("");
  const [selectedLessonId, setSelectedLessonId] = useState<string>("all");

  // State cho Modal Sửa / Thêm câu hỏi
  const [editingQuiz, setEditingQuiz] = useState<QuizQuestionItem | null>(null);
  const [editQuestionText, setEditQuestionText] = useState("");
  const [editAns1, setEditAns1] = useState("");
  const [editAns2, setEditAns2] = useState("");
  const [editAns3, setEditAns3] = useState("");
  const [editAns4, setEditAns4] = useState("");
  const [editCorrectIdx, setEditCorrectIdx] = useState(0);
  const [editTimeSec, setEditTimeSec] = useState<number | "">(30);
  const [isSaving, setIsSaving] = useState(false);

  const fetchQuizzes = useCallback(async () => {
    setLoading(true);
    const {
      data: { user },
    } = await supabase.auth.getUser();
    if (!user) {
      setLoading(false);
      return;
    }

    // 1. Lấy danh sách bài học của Creator
    const { data: myLessons } = await supabase
      .from("lessons")
      .select("id, title")
      .eq("creator_id", user.id);

    const lessonList = myLessons || [];
    setLessons(lessonList);

    const lessonIds = lessonList.map((l: any) => l.id);
    if (lessonIds.length === 0) {
      setQuizzes([]);
      setLoading(false);
      return;
    }

    // 2. Lấy danh sách toàn bộ câu hỏi Quiz thuộc các bài học của Creator
    let query = supabase
      .from("quiz_questions")
      .select("*, lessons!quiz_questions_lesson_id_fkey(title)")
      .in("lesson_id", lessonIds)
      .order("created_at", { ascending: false });

    const { data, error } = await query;
    if (error) {
      console.error("Lỗi tải danh sách Quiz:", error);
    } else {
      setQuizzes(data || []);
    }
    setLoading(false);
  }, [supabase]);

  useEffect(() => {
    fetchQuizzes();
  }, [fetchQuizzes]);

  // Xóa câu hỏi
  const handleDeleteQuiz = async (id: string) => {
    if (!confirm("Bạn có chắc chắn muốn xóa câu hỏi trắc nghiệm này?")) return;

    const { error } = await supabase.from("quiz_questions").delete().eq("id", id);
    if (error) {
      showToast("error", "Không thể xóa câu hỏi: " + error.message);
    } else {
      showToast("success", "🗑️ Đã xóa câu hỏi trắc nghiệm!");
      fetchQuizzes();
    }
  };

  // Mở modal sửa câu hỏi
  const handleOpenEditModal = (q: QuizQuestionItem) => {
    setEditingQuiz(q);
    setEditQuestionText(q.question_text || "");
    const opts = q.options || ["", "", "", ""];
    setEditAns1(opts[0] || "");
    setEditAns2(opts[1] || "");
    setEditAns3(opts[2] || "");
    setEditAns4(opts[3] || "");
    setEditCorrectIdx(q.correct_option_index || 0);
    setEditTimeSec(q.timestamp_seconds || 30);
  };

  // Lưu chỉnh sửa câu hỏi
  const handleSaveQuiz = async () => {
    if (!editingQuiz) return;
    if (!editQuestionText.trim() || !editAns1.trim() || !editAns2.trim()) {
      showToast("warning", "Vui lòng điền nội dung câu hỏi và ít nhất 2 đáp án!");
      return;
    }

    setIsSaving(true);
    try {
      const optionsArray = [editAns1.trim(), editAns2.trim()];
      if (editAns3.trim()) optionsArray.push(editAns3.trim());
      if (editAns4.trim()) optionsArray.push(editAns4.trim());

      const { error } = await supabase
        .from("quiz_questions")
        .update({
          question_text: editQuestionText.trim(),
          options: optionsArray,
          correct_option_index: Math.min(editCorrectIdx, optionsArray.length - 1),
          timestamp_seconds: editTimeSec,
        })
        .eq("id", editingQuiz.id);

      if (error) throw error;

      showToast("success", "🎉 Đã cập nhật câu hỏi trắc nghiệm!");
      setEditingQuiz(null);
      fetchQuizzes();
    } catch (err: any) {
      showToast("error", err.message || "Lỗi cập nhật câu hỏi");
    } finally {
      setIsSaving(false);
    }
  };

  // Lọc danh sách Quiz theo từ khóa tìm kiếm và bài học
  const filteredQuizzes = quizzes.filter((q) => {
    const matchLesson = selectedLessonId === "all" || q.lesson_id === selectedLessonId;
    const matchSearch =
      !search.trim() ||
      q.question_text?.toLowerCase().includes(search.toLowerCase()) ||
      q.lessons?.title?.toLowerCase().includes(search.toLowerCase());
    return matchLesson && matchSearch;
  });

  const formatSec = (sec?: number) => {
    if (typeof sec !== "number" || sec < 0) return "00:00";
    const m = Math.floor(sec / 60);
    const s = Math.floor(sec % 60);
    return `${m.toString().padStart(2, "0")}:${s.toString().padStart(2, "0")}`;
  };

  // Thống kê nhanh
  const totalQuestions = quizzes.length;
  const uniqueLessonsWithQuiz = new Set(quizzes.map((q) => q.lesson_id)).size;

  return (
    <div className="space-y-6 animate-fade-in">
      {/* 3 Thẻ Thông Số Thống Kê Tổng Quan */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <div className="p-4 rounded-2xl bg-white border border-indigo-100 shadow-sm flex items-center gap-3">
          <div className="w-12 h-12 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center font-bold">
            <HelpCircle className="w-6 h-6" />
          </div>
          <div>
            <p className="text-xs font-bold text-gray-500 uppercase tracking-wider">Tổng Số Câu Hỏi</p>
            <p className="text-xl font-extrabold text-indigo-950">{totalQuestions} câu trắc nghiệm</p>
          </div>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-emerald-100 shadow-sm flex items-center gap-3">
          <div className="w-12 h-12 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center font-bold">
            <BookOpen className="w-6 h-6" />
          </div>
          <div>
            <p className="text-xs font-bold text-gray-500 uppercase tracking-wider">Bài Audio Có Quiz</p>
            <p className="text-xl font-extrabold text-emerald-950">{uniqueLessonsWithQuiz} bài học</p>
          </div>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-purple-100 shadow-sm flex items-center gap-3">
          <div className="w-12 h-12 rounded-xl bg-purple-50 text-purple-600 flex items-center justify-center font-bold">
            <Clock className="w-6 h-6" />
          </div>
          <div>
            <p className="text-xs font-bold text-gray-500 uppercase tracking-wider">Trải Nghiệm Độc Giả</p>
            <p className="text-xl font-extrabold text-purple-950">Tự động bật mốc</p>
          </div>
        </div>
      </div>

      {/* Thanh Tìm Kiếm & Bộ Lọc Bài Học */}
      <div className="p-4 rounded-2xl bg-white border border-gray-100 shadow-sm flex flex-col sm:flex-row items-center justify-between gap-3">
        <div className="relative w-full sm:w-80">
          <Search className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" />
          <input
            type="text"
            placeholder="Tìm kiếm nội dung câu hỏi..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2 text-xs rounded-xl border border-gray-200 bg-gray-50 focus:bg-white focus:border-indigo-500 outline-none transition-all"
          />
        </div>

        <div className="flex items-center gap-2 w-full sm:w-auto">
          <Filter className="w-4 h-4 text-gray-500" />
          <select
            value={selectedLessonId}
            onChange={(e) => setSelectedLessonId(e.target.value)}
            className="w-full sm:w-64 p-2 text-xs rounded-xl border border-gray-200 bg-gray-50 focus:bg-white focus:border-indigo-500 outline-none transition-all font-semibold text-gray-700"
          >
            <option value="all">📚 Tất cả các bài học Audio ({lessons.length})</option>
            {lessons.map((l) => (
              <option key={l.id} value={l.id}>
                {l.title}
              </option>
            ))}
          </select>
        </div>
      </div>

      {/* Danh Sách Câu Hỏi Trắc Nghiệm Tổng Hợp */}
      {loading ? (
        <div className="p-12 text-center bg-white rounded-2xl border border-gray-100 shadow-sm space-y-2">
          <Loader2 className="w-8 h-8 text-indigo-600 animate-spin mx-auto" />
          <p className="text-xs font-bold text-gray-600">Đang tải danh sách Quiz tổng hợp...</p>
        </div>
      ) : filteredQuizzes.length === 0 ? (
        <div className="p-12 text-center bg-white rounded-2xl border border-gray-100 shadow-sm space-y-2">
          <HelpCircle className="w-10 h-10 text-gray-300 mx-auto" />
          <p className="text-sm font-bold text-gray-700">Chưa tìm thấy câu hỏi trắc nghiệm nào</p>
          <p className="text-xs text-gray-400">
            Bạn hãy mở trang bài học audio chi tiết để thêm các mốc trắc nghiệm cho học viên.
          </p>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          {filteredQuizzes.map((q, idx) => (
            <div
              key={q.id}
              className="p-5 rounded-3xl bg-white border border-gray-100 hover:border-indigo-200 shadow-sm space-y-3.5 transition-all"
            >
              <div className="flex items-start justify-between gap-2 border-b border-gray-100 pb-3">
                <div className="space-y-1">
                  <div className="flex items-center gap-2">
                    <span className="text-[10px] font-extrabold px-2 py-0.5 rounded-md bg-indigo-100 text-indigo-800">
                      Câu #{idx + 1}
                    </span>
                    <span className="text-[10px] font-extrabold px-2 py-0.5 rounded-md bg-emerald-100 text-emerald-800 flex items-center gap-1">
                      <Clock className="w-3 h-3" /> Mốc: {formatSec(q.timestamp_seconds)}
                    </span>
                  </div>
                  <h4 className="text-xs font-extrabold text-indigo-950 flex items-center gap-1.5 pt-1">
                    <BookOpen className="w-3.5 h-3.5 text-indigo-600 flex-shrink-0" />
                    <span className="truncate max-w-[240px] sm:max-w-[300px]">
                      {q.lessons?.title || "Bài học Audio"}
                    </span>
                  </h4>
                </div>

                <div className="flex items-center gap-1">
                  <button
                    type="button"
                    onClick={() => handleOpenEditModal(q)}
                    className="p-1.5 rounded-lg text-gray-400 hover:text-indigo-600 hover:bg-indigo-50 transition-all"
                    title="Chỉnh sửa câu hỏi"
                  >
                    <Edit3 className="w-4 h-4" />
                  </button>
                  <button
                    type="button"
                    onClick={() => handleDeleteQuiz(q.id)}
                    className="p-1.5 rounded-lg text-gray-400 hover:text-red-600 hover:bg-red-50 transition-all"
                    title="Xóa câu hỏi"
                  >
                    <Trash2 className="w-4 h-4" />
                  </button>
                </div>
              </div>

              <p className="text-xs font-bold text-gray-900 leading-snug">{q.question_text}</p>

              {/* Danh sách 4 lựa chọn */}
              <div className="space-y-1.5">
                {q.options?.map((opt, oIdx) => {
                  const isCorrect = oIdx === q.correct_option_index;
                  return (
                    <div
                      key={oIdx}
                      className={`p-2.5 rounded-xl text-xs flex items-center justify-between font-medium border transition-all ${
                        isCorrect
                          ? "bg-emerald-50/80 border-emerald-200 text-emerald-950 font-bold"
                          : "bg-gray-50 border-gray-100 text-gray-600"
                      }`}
                    >
                      <span className="leading-tight">
                        {String.fromCharCode(65 + oIdx)}. {opt}
                      </span>
                      {isCorrect && (
                        <span className="text-[10px] bg-emerald-600 text-white font-extrabold px-2 py-0.5 rounded-md flex items-center gap-1">
                          <CheckCircle2 className="w-3 h-3" /> Đáp án đúng
                        </span>
                      )}
                    </div>
                  );
                })}
              </div>
            </div>
          ))}
        </div>
      )}

      {/* MODAL SỬA CÂU HỎI TRẮC NGHIỆM */}
      {editingQuiz && (
        <div className="fixed inset-0 z-50 bg-slate-950/60 backdrop-blur-xs flex items-center justify-center p-4 animate-fade-in">
          <div className="bg-white rounded-3xl p-6 max-w-lg w-full space-y-4 shadow-2xl border border-gray-100">
            <div className="flex items-center justify-between border-b border-gray-100 pb-3">
              <h3 className="text-sm font-extrabold text-gray-900 flex items-center gap-2">
                <Edit3 className="w-4 h-4 text-indigo-600" /> Chỉnh Sửa Câu Hỏi Trắc Nghiệm
              </h3>
              <button
                type="button"
                onClick={() => setEditingQuiz(null)}
                className="p-1 text-gray-400 hover:text-gray-600 rounded-lg"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="space-y-3">
              <div>
                <label className="block text-xs font-bold text-gray-700 mb-1">Nội dung câu hỏi:</label>
                <textarea
                  value={editQuestionText}
                  onChange={(e) => setEditQuestionText(e.target.value)}
                  rows={2}
                  className="w-full p-3 rounded-xl border border-gray-200 text-xs focus:border-indigo-500 outline-none"
                />
              </div>

              <div className="grid grid-cols-2 gap-2">
                <div>
                  <label className="block text-[11px] font-bold text-gray-600 mb-1">Đáp án A:</label>
                  <input
                    type="text"
                    value={editAns1}
                    onChange={(e) => setEditAns1(e.target.value)}
                    className="w-full p-2 text-xs rounded-xl border border-gray-200 outline-none"
                  />
                </div>
                <div>
                  <label className="block text-[11px] font-bold text-gray-600 mb-1">Đáp án B:</label>
                  <input
                    type="text"
                    value={editAns2}
                    onChange={(e) => setEditAns2(e.target.value)}
                    className="w-full p-2 text-xs rounded-xl border border-gray-200 outline-none"
                  />
                </div>
                <div>
                  <label className="block text-[11px] font-bold text-gray-600 mb-1">Đáp án C:</label>
                  <input
                    type="text"
                    value={editAns3}
                    onChange={(e) => setEditAns3(e.target.value)}
                    className="w-full p-2 text-xs rounded-xl border border-gray-200 outline-none"
                  />
                </div>
                <div>
                  <label className="block text-[11px] font-bold text-gray-600 mb-1">Đáp án D:</label>
                  <input
                    type="text"
                    value={editAns4}
                    onChange={(e) => setEditAns4(e.target.value)}
                    className="w-full p-2 text-xs rounded-xl border border-gray-200 outline-none"
                  />
                </div>
              </div>

              <div className="grid grid-cols-2 gap-3 pt-1">
                <div>
                  <label className="block text-[11px] font-bold text-gray-600 mb-1">Đáp án đúng:</label>
                  <select
                    value={editCorrectIdx}
                    onChange={(e) => setEditCorrectIdx(Number(e.target.value))}
                    className="w-full p-2 text-xs rounded-xl border border-gray-200 font-bold text-emerald-700 bg-emerald-50 outline-none"
                  >
                    <option value={0}>Đáp án A</option>
                    <option value={1}>Đáp án B</option>
                    <option value={2}>Đáp án C</option>
                    <option value={3}>Đáp án D</option>
                  </select>
                </div>

                <div>
                  <label className="block text-[11px] font-bold text-gray-600 mb-1">Mốc hiển thị (giây):</label>
                  <input
                    type="number"
                    value={editTimeSec}
                    onChange={(e) => {
                      const val = e.target.value;
                      setEditTimeSec(val === "" ? "" : Number(val));
                    }}
                    className="w-full p-2 text-xs rounded-xl border border-gray-200 font-mono font-bold text-indigo-700 outline-none"
                  />
                </div>
              </div>
            </div>

            <div className="flex gap-2 pt-2">
              <button
                type="button"
                onClick={() => setEditingQuiz(null)}
                className="flex-1 py-2.5 text-xs font-bold rounded-xl border border-gray-200 text-gray-600 hover:bg-gray-50"
              >
                Hủy
              </button>
              <button
                type="button"
                onClick={handleSaveQuiz}
                disabled={isSaving}
                className="flex-1 py-2.5 text-xs font-bold rounded-xl text-white bg-indigo-600 hover:bg-indigo-700 shadow-md shadow-indigo-600/20 disabled:opacity-50 flex items-center justify-center gap-1.5"
              >
                {isSaving ? <Loader2 className="w-4 h-4 animate-spin" /> : <Check className="w-4 h-4" />}
                Lưu Thay Đổi
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
