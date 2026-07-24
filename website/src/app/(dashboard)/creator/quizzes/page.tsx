"use client";

import { useState, useEffect, useCallback, useRef } from "react";
import { createClient } from "@/lib/supabase/client";
import {
  FileText,
  Plus,
  Trash2,
  Edit2,
  FileSpreadsheet,
  Download,
  Upload,
  CheckCircle2,
  HelpCircle,
  X,
  Save,
} from "lucide-react";
import { useToast } from "@/components/ui/Toast";
import { useAnime } from "@/hooks/useAnime";
import * as XLSX from "xlsx";

interface QuizQuestionInput {
  id?: string;
  question_text: string;
  options: string[];
  correct_option_index: number;
}

/**
 * Trang quản lý quiz — Creator tạo, xem, chỉnh sửa & nhập câu hỏi từ Excel cho bài học
 */
export default function QuizzesPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [lessons, setLessons] = useState<any[]>([]);
  const [selectedLesson, setSelectedLesson] = useState("");
  const [questions, setQuestions] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);

  // Single question modal state
  const [showModal, setShowModal] = useState(false);
  const [editQ, setEditQ] = useState<any>(null);

  // Batch / Excel import preview modal state
  const [showImportModal, setShowImportModal] = useState(false);
  const [importedQuestions, setImportedQuestions] = useState<QuizQuestionInput[]>([]);
  const [isSavingBatch, setIsSavingBatch] = useState(false);

  const fileInputRef = useRef<HTMLInputElement>(null);

  const { containerRef } = useAnime<HTMLDivElement>({ type: "stagger-fade-up", staggerDelay: 50 });

  // Lấy danh sách bài học của creator
  useEffect(() => {
    (async () => {
      const {
        data: { user },
      } = await supabase.auth.getUser();
      if (!user) {
        setLoading(false);
        return;
      }
      const { data } = await supabase
        .from("lessons")
        .select("id, title")
        .eq("creator_id", user.id)
        .order("created_at", { ascending: false });
      setLessons(data || []);
      if (data && data.length > 0) setSelectedLesson(data[0].id);
      setLoading(false);
    })();
  }, []);

  // Lấy quiz theo bài học đã chọn
  const fetchQuestions = useCallback(async () => {
    if (!selectedLesson) {
      setQuestions([]);
      return;
    }
    const { data } = await supabase
      .from("quiz_questions")
      .select("*")
      .eq("lesson_id", selectedLesson)
      .order("order_index");
    setQuestions(data || []);
  }, [selectedLesson]);

  useEffect(() => {
    fetchQuestions();
  }, [fetchQuestions]);

  // 1. Tải tệp mẫu Excel (.xlsx) với đúng tên các cột quy định
  const downloadExcelTemplate = () => {
    try {
      const sampleData = [
        {
          Question: "Ai là ca sĩ hát bài này?",
          Answer1: "Jack",
          Answer2: "J97",
          Answer3: "Trịnh Trần Phương Tuấn",
          Answer4: "MeoMeo",
          CorrectAnswer: "Jack",
        },
        {
          Question: "Đáp án nào đúng về quy tắc ứng xử?",
          Answer1: "Lắng nghe tôn trọng",
          Answer2: "Ngắt lời người khác",
          Answer3: "Nói thật to",
          Answer4: "Không quan tâm",
          CorrectAnswer: "1",
        },
      ];

      const worksheet = XLSX.utils.json_to_sheet(sampleData);
      const workbook = XLSX.utils.book_new();
      XLSX.utils.book_append_sheet(workbook, worksheet, "DanhSachCauHoi");
      XLSX.writeFile(workbook, "mau_cau_hoi_quiz.xlsx");
      showToast("success", "Đã tải file mẫu Excel thành công!");
    } catch (err: any) {
      showToast("error", "Lỗi tạo file mẫu Excel: " + err.message);
    }
  };

  // 2. Xử lý Upload file Excel
  const handleFileUpload = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;

    if (!selectedLesson) {
      showToast("warning", "Vui lòng chọn bài học trước khi tải file Excel!");
      return;
    }

    const fileExt = file.name.split(".").pop()?.toLowerCase();
    if (fileExt === "xlsx" || fileExt === "xls") {
      const reader = new FileReader();
      reader.onload = (event) => {
        try {
          const data = new Uint8Array(event.target?.result as ArrayBuffer);
          const workbook = XLSX.read(data, { type: "array" });
          const firstSheetName = workbook.SheetNames[0];
          const worksheet = workbook.Sheets[firstSheetName];
          const parsedRows = XLSX.utils.sheet_to_json(worksheet);
          processParsedExcel(parsedRows);
        } catch (err) {
          showToast("error", "Lỗi đọc file Excel. Vui lòng kiểm tra lại cấu hình các cột.");
        }
      };
      reader.readAsArrayBuffer(file);
    } else {
      showToast("warning", "Hệ thống chỉ hỗ trợ tệp định dạng .xlsx hoặc .xls");
    }

    e.target.value = "";
  };

  // 3. Phân tích dữ liệu Excel thành cấu trúc Quiz
  const processParsedExcel = (rows: any[]) => {
    if (!rows || rows.length === 0) {
      showToast("warning", "Tệp Excel rỗng hoặc không chứa dữ liệu hợp lệ.");
      return;
    }

    const parsedQuestions: QuizQuestionInput[] = [];

    for (const row of rows) {
      const question = row.Question || row.question || "";
      const ans1 = row.Answer1 || row.answer1 || row.Ans1 || "";
      const ans2 = row.Answer2 || row.answer2 || row.Ans2 || "";
      const ans3 = row.Answer3 || row.answer3 || row.Ans3 || "";
      const ans4 = row.Answer4 || row.answer4 || row.Ans4 || "";
      const correctAns = row.CorrectAnswer || row.correctAnswer || row.Correct || "";

      if (!question || !ans1 || !ans2 || !ans3 || !ans4) {
        continue;
      }

      const cleanCorrect = String(correctAns).trim().toLowerCase();
      const cleanAns1 = String(ans1).trim().toLowerCase();
      const cleanAns2 = String(ans2).trim().toLowerCase();
      const cleanAns3 = String(ans3).trim().toLowerCase();
      const cleanAns4 = String(ans4).trim().toLowerCase();

      let correctIdx = 0;
      if (cleanCorrect === cleanAns1 || cleanCorrect === "1" || cleanCorrect === "answer1" || cleanCorrect === "a") {
        correctIdx = 0;
      } else if (cleanCorrect === cleanAns2 || cleanCorrect === "2" || cleanCorrect === "answer2" || cleanCorrect === "b") {
        correctIdx = 1;
      } else if (cleanCorrect === cleanAns3 || cleanCorrect === "3" || cleanCorrect === "answer3" || cleanCorrect === "c") {
        correctIdx = 2;
      } else if (cleanCorrect === cleanAns4 || cleanCorrect === "4" || cleanCorrect === "answer4" || cleanCorrect === "d") {
        correctIdx = 3;
      }

      parsedQuestions.push({
        question_text: String(question),
        options: [String(ans1), String(ans2), String(ans3), String(ans4)],
        correct_option_index: correctIdx,
      });
    }

    if (parsedQuestions.length === 0) {
      showToast("error", "Không tìm thấy câu hỏi đúng định dạng các cột (Question, Answer1..4, CorrectAnswer).");
      return;
    }

    setImportedQuestions(parsedQuestions);
    setShowImportModal(true);
    showToast("success", `Đã nhập thành công ${parsedQuestions.length} câu hỏi từ Excel. Bạn có thể kiểm tra và tùy chỉnh lại.`);
  };

  // 4. Lưu danh sách câu hỏi batch (từ Excel import modal)
  const saveBatchQuestions = async () => {
    if (!selectedLesson) {
      showToast("error", "Chưa chọn bài học!");
      return;
    }

    if (importedQuestions.length === 0) {
      showToast("warning", "Danh sách câu hỏi rỗng.");
      return;
    }

    setIsSavingBatch(true);
    try {
      const payload = importedQuestions.map((q, idx) => ({
        lesson_id: selectedLesson,
        question_text: q.question_text,
        options: q.options,
        correct_option_index: q.correct_option_index,
        order_index: questions.length + idx,
      }));

      const { error } = await supabase.from("quiz_questions").insert(payload);
      if (error) throw error;

      showToast("success", `Đã lưu thành công ${payload.length} câu hỏi vào bài học!`);
      setShowImportModal(false);
      setImportedQuestions([]);
      fetchQuestions();
    } catch (err: any) {
      showToast("error", "Lỗi lưu câu hỏi: " + err.message);
    } finally {
      setIsSavingBatch(false);
    }
  };

  // Quản lý xem/chỉnh sửa trực tiếp từng câu trong modal batch
  const updateBatchQuestionText = (index: number, val: string) => {
    setImportedQuestions((prev) => {
      const copy = [...prev];
      copy[index].question_text = val;
      return copy;
    });
  };

  const updateBatchOption = (qIdx: number, optIdx: number, val: string) => {
    setImportedQuestions((prev) => {
      const copy = [...prev];
      copy[qIdx].options[optIdx] = val;
      return copy;
    });
  };

  const updateBatchCorrect = (qIdx: number, correctIdx: number) => {
    setImportedQuestions((prev) => {
      const copy = [...prev];
      copy[qIdx].correct_option_index = correctIdx;
      return copy;
    });
  };

  const removeBatchQuestion = (index: number) => {
    setImportedQuestions((prev) => prev.filter((_, i) => i !== index));
  };

  const addEmptyBatchQuestion = () => {
    setImportedQuestions((prev) => [
      ...prev,
      {
        question_text: "",
        options: ["", "", "", ""],
        correct_option_index: 0,
      },
    ]);
  };

  // 5. Lưu đơn lẻ 1 câu hỏi
  async function handleSingleSave(e: React.FormEvent<HTMLFormElement>) {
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
      if (error) {
        showToast("error", error.message);
        return;
      }
      showToast("success", "Đã cập nhật câu hỏi");
    } else {
      const { error } = await supabase.from("quiz_questions").insert(payload);
      if (error) {
        showToast("error", error.message);
        return;
      }
      showToast("success", "Đã thêm câu hỏi");
    }
    setShowModal(false);
    setEditQ(null);
    fetchQuestions();
  }

  async function handleDelete(id: string) {
    if (!confirm("Xóa câu hỏi này?")) return;
    const { error } = await supabase.from("quiz_questions").delete().eq("id", id);
    if (error) showToast("error", error.message);
    else {
      showToast("success", "Đã xóa câu hỏi");
      fetchQuestions();
    }
  }

  const labels = ["A", "B", "C", "D"];

  return (
    <div className="animate-fade-in space-y-6 pb-12">
      {/* Input File ẩn phục vụ upload Excel */}
      <input
        type="file"
        ref={fileInputRef}
        onChange={handleFileUpload}
        accept=".xlsx, .xls"
        className="hidden"
      />

      {/* Header & Nút Thao Tác */}
      <div className="flex flex-col md:flex-row md:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl lg:text-3xl font-extrabold text-gray-900 drop-shadow-sm">
            Quản lý Quiz & Bộ Câu Hỏi
          </h1>
          <p className="text-sm text-gray-500 mt-1">
            Soạn thảo trực tiếp hoặc nhập câu hỏi trắc nghiệm tự động từ file Excel
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2.5">
          <button
            onClick={downloadExcelTemplate}
            className="inline-flex items-center gap-1.5 px-3.5 py-2.5 rounded-xl bg-white border border-gray-200 text-xs font-bold text-gray-700 hover:bg-gray-50 transition-all shadow-xs"
          >
            <Download className="w-4 h-4 text-emerald-600" /> Tải mẫu Excel (.xlsx)
          </button>

          <button
            onClick={() => fileInputRef.current?.click()}
            disabled={!selectedLesson}
            className="inline-flex items-center gap-1.5 px-4 py-2.5 rounded-xl bg-emerald-600 text-white text-xs font-bold hover:bg-emerald-700 disabled:opacity-50 transition-all shadow-md shadow-emerald-600/20"
          >
            <FileSpreadsheet className="w-4 h-4" /> Đẩy file Excel lên
          </button>

          <button
            onClick={() => {
              setEditQ(null);
              setShowModal(true);
            }}
            disabled={!selectedLesson}
            className="inline-flex items-center gap-1.5 px-4 py-2.5 rounded-xl bg-indigo-600 text-white text-xs font-bold hover:bg-indigo-700 disabled:opacity-50 transition-all shadow-md shadow-indigo-600/20"
          >
            <Plus className="w-4 h-4" /> Thêm thủ công
          </button>
        </div>
      </div>

      {/* Chọn bài học */}
      <div className="bg-white rounded-3xl p-6 border border-gray-100 shadow-sm max-w-xl">
        <label className="block text-sm font-bold text-gray-800 mb-2 flex items-center gap-2">
          <FileText className="w-4 h-4 text-indigo-600" /> Chọn bài học để quản lý câu hỏi
        </label>
        <select
          value={selectedLesson}
          onChange={(e) => setSelectedLesson(e.target.value)}
          className="w-full px-4 py-3 text-sm rounded-2xl border border-gray-200 bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500 font-semibold text-gray-800 transition-all cursor-pointer"
        >
          <option value="">— Chọn bài học —</option>
          {lessons.map((l) => (
            <option key={l.id} value={l.id}>
              {l.title}
            </option>
          ))}
        </select>
      </div>

      {/* Hướng dẫn cấu trúc Excel ngắn gọn */}
      <div className="p-4 rounded-2xl bg-indigo-50/60 border border-indigo-100 flex items-start gap-3">
        <HelpCircle className="w-5 h-5 text-indigo-600 flex-shrink-0 mt-0.5" />
        <div className="text-xs text-indigo-950 space-y-1">
          <p className="font-bold">Quy định cấu trúc tệp Excel chuẩn:</p>
          <p className="text-indigo-800">
            File Excel cần có các hàng tiêu đề: <code className="bg-indigo-100 px-1.5 py-0.5 rounded font-mono font-bold text-indigo-900">Question</code>,{" "}
            <code className="bg-indigo-100 px-1.5 py-0.5 rounded font-mono text-indigo-900">Answer1</code>,{" "}
            <code className="bg-indigo-100 px-1.5 py-0.5 rounded font-mono text-indigo-900">Answer2</code>,{" "}
            <code className="bg-indigo-100 px-1.5 py-0.5 rounded font-mono text-indigo-900">Answer3</code>,{" "}
            <code className="bg-indigo-100 px-1.5 py-0.5 rounded font-mono text-indigo-900">Answer4</code>, và{" "}
            <code className="bg-indigo-100 px-1.5 py-0.5 rounded font-mono text-indigo-900">CorrectAnswer</code> (chứa tên đáp án đúng hoặc số 1-4).
          </p>
        </div>
      </div>

      {/* Danh sách câu hỏi hiện tại trong DB */}
      <div ref={containerRef} className="space-y-4">
        <div className="flex items-center justify-between">
          <h2 className="text-lg font-bold text-gray-900">
            Danh sách câu hỏi bài học ({questions.length})
          </h2>
        </div>

        {questions.length === 0 ? (
          <div className="text-center py-16 bg-white rounded-3xl border border-gray-100 shadow-sm">
            <FileText className="w-14 h-14 text-indigo-200 mx-auto mb-3" />
            <p className="text-gray-600 font-bold text-base">
              {selectedLesson ? "Bài học này chưa có câu hỏi nào" : "Vui lòng chọn bài học ở trên"}
            </p>
            <p className="text-xs text-gray-400 mt-1 max-w-md mx-auto">
              Hãy nhấn nút "Đẩy file Excel lên" hoặc "Thêm thủ công" để bắt đầu soạn câu hỏi trắc nghiệm.
            </p>
          </div>
        ) : (
          questions.map((q, idx) => (
            <div
              key={q.id}
              className="p-6 rounded-3xl bg-white border border-gray-100 shadow-sm hover:shadow-md transition-all group"
            >
              <div className="flex items-start justify-between gap-4 mb-4">
                <p className="text-base font-bold text-gray-900 leading-relaxed flex items-start gap-2">
                  <span className="w-7 h-7 rounded-xl bg-indigo-50 text-indigo-600 text-xs font-extrabold flex items-center justify-center flex-shrink-0 mt-0.5">
                    {idx + 1}
                  </span>
                  <span>{q.question_text}</span>
                </p>
                <div className="flex gap-2 flex-shrink-0 opacity-80 group-hover:opacity-100 transition-opacity">
                  <button
                    onClick={() => {
                      setEditQ(q);
                      setShowModal(true);
                    }}
                    className="p-2 rounded-xl bg-gray-50 hover:bg-indigo-50 text-gray-600 hover:text-indigo-600 transition-colors border border-gray-200"
                    title="Chỉnh sửa"
                  >
                    <Edit2 className="w-4 h-4" />
                  </button>
                  <button
                    onClick={() => handleDelete(q.id)}
                    className="p-2 rounded-xl bg-gray-50 hover:bg-red-50 text-gray-600 hover:text-red-600 transition-colors border border-gray-200"
                    title="Xóa câu hỏi"
                  >
                    <Trash2 className="w-4 h-4" />
                  </button>
                </div>
              </div>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 pl-9">
                {(q.options as string[]).map((opt: string, i: number) => (
                  <div
                    key={i}
                    className={`px-4 py-3 text-xs rounded-2xl border transition-all ${
                      i === q.correct_option_index
                        ? "bg-emerald-50 border-emerald-200 text-emerald-900 font-bold shadow-xs flex items-center justify-between"
                        : "bg-gray-50/60 text-gray-700 border-gray-100"
                    }`}
                  >
                    <div className="flex items-center gap-2 min-w-0">
                      <span
                        className={`font-extrabold ${
                          i === q.correct_option_index ? "text-emerald-600" : "text-indigo-500"
                        }`}
                      >
                        {labels[i]}.
                      </span>
                      <span className="truncate">{opt}</span>
                    </div>
                    {i === q.correct_option_index && (
                      <CheckCircle2 className="w-4 h-4 text-emerald-600 flex-shrink-0 ml-2" />
                    )}
                  </div>
                ))}
              </div>
            </div>
          ))
        )}
      </div>

      {/* Modal 1: Preview & Tùy chỉnh danh sách Excel nhập vào */}
      {showImportModal && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-gray-900/60 backdrop-blur-xs animate-fade-in"
          onClick={() => setShowImportModal(false)}
        >
          <div
            className="bg-white rounded-3xl shadow-2xl w-full max-w-4xl max-h-[90vh] flex flex-col overflow-hidden animate-scale-in"
            onClick={(e) => e.stopPropagation()}
          >
            {/* Modal Header */}
            <div className="p-6 border-b border-gray-100 flex items-center justify-between bg-gray-50/50">
              <div>
                <h3 className="text-xl font-extrabold text-gray-900 flex items-center gap-2">
                  <FileSpreadsheet className="w-5 h-5 text-emerald-600" />
                  Xem trước & Tùy chỉnh Bộ câu hỏi Excel ({importedQuestions.length} câu)
                </h3>
                <p className="text-xs text-gray-500 mt-0.5">
                  Bạn có thể chỉnh sửa nội dung, lựa chọn đáp án đúng hoặc thêm/xóa câu hỏi trước khi lưu vào bài học
                </p>
              </div>
              <button
                onClick={() => setShowImportModal(false)}
                className="p-2 rounded-full hover:bg-gray-200/60 transition-colors text-gray-400 hover:text-gray-700"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            {/* Modal Body: Scrollable list of questions */}
            <div className="p-6 overflow-y-auto flex-1 space-y-6 bg-gray-50/30">
              {importedQuestions.map((q, qIdx) => (
                <div
                  key={qIdx}
                  className="p-5 rounded-2xl bg-white border border-gray-200 shadow-xs relative space-y-3"
                >
                  <div className="flex items-center justify-between gap-3">
                    <span className="text-xs font-bold text-indigo-600 bg-indigo-50 px-2.5 py-1 rounded-lg">
                      Câu hỏi #{qIdx + 1}
                    </span>
                    <button
                      onClick={() => removeBatchQuestion(qIdx)}
                      className="text-xs text-red-500 font-bold hover:text-red-700 hover:bg-red-50 px-2.5 py-1 rounded-lg transition-colors flex items-center gap-1"
                    >
                      <Trash2 className="w-3.5 h-3.5" /> Xóa
                    </button>
                  </div>

                  <div>
                    <label className="block text-xs font-bold text-gray-700 mb-1">Nội dung câu hỏi</label>
                    <textarea
                      rows={2}
                      value={q.question_text}
                      onChange={(e) => updateBatchQuestionText(qIdx, e.target.value)}
                      placeholder="Nhập nội dung câu hỏi..."
                      className="w-full px-3.5 py-2.5 text-xs rounded-xl border border-gray-200 focus:outline-none focus:ring-2 focus:ring-indigo-500 bg-white"
                    />
                  </div>

                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                    {q.options.map((opt, optIdx) => (
                      <div key={optIdx} className="flex flex-col gap-1">
                        <div className="flex items-center justify-between">
                          <label className="text-[11px] font-bold text-gray-600">
                            Đáp án {labels[optIdx]}
                          </label>
                          <label className="flex items-center gap-1 text-[11px] font-semibold text-emerald-700 cursor-pointer">
                            <input
                              type="radio"
                              name={`correct-${qIdx}`}
                              checked={q.correct_option_index === optIdx}
                              onChange={() => updateBatchCorrect(qIdx, optIdx)}
                              className="w-3.5 h-3.5 text-emerald-600 focus:ring-emerald-500"
                            />
                            Đúng
                          </label>
                        </div>
                        <input
                          type="text"
                          value={opt}
                          onChange={(e) => updateBatchOption(qIdx, optIdx, e.target.value)}
                          placeholder={`Lựa chọn ${labels[optIdx]}`}
                          className={`w-full px-3 py-2 text-xs rounded-xl border focus:outline-none focus:ring-2 focus:ring-indigo-500 ${
                            q.correct_option_index === optIdx
                              ? "border-emerald-400 bg-emerald-50/40 font-semibold"
                              : "border-gray-200 bg-white"
                          }`}
                        />
                      </div>
                    ))}
                  </div>
                </div>
              ))}

              <button
                onClick={addEmptyBatchQuestion}
                className="w-full py-3 rounded-2xl border-2 border-dashed border-indigo-200 bg-indigo-50/40 text-indigo-600 font-bold text-xs hover:bg-indigo-50 transition-colors flex items-center justify-center gap-2"
              >
                <Plus className="w-4 h-4" /> Soạn thêm câu hỏi mới
              </button>
            </div>

            {/* Modal Footer */}
            <div className="p-4 border-t border-gray-100 bg-white flex items-center justify-end gap-3">
              <button
                onClick={() => setShowImportModal(false)}
                className="px-5 py-2.5 text-xs font-bold rounded-xl border border-gray-200 text-gray-600 hover:bg-gray-50 transition-all"
              >
                Hủy bỏ
              </button>
              <button
                onClick={saveBatchQuestions}
                disabled={isSavingBatch || importedQuestions.length === 0}
                className="px-6 py-2.5 text-xs font-bold rounded-xl text-white bg-emerald-600 hover:bg-emerald-700 disabled:opacity-50 transition-all shadow-md shadow-emerald-600/20 flex items-center gap-2"
              >
                <Save className="w-4 h-4" /> Lưu tất cả vào Bài học
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal 2: Thêm/Sửa 1 câu hỏi đơn lẻ */}
      {showModal && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-gray-900/60 backdrop-blur-xs animate-fade-in"
          onClick={() => setShowModal(false)}
        >
          <div
            className="bg-white rounded-3xl shadow-2xl p-6 w-full max-w-lg animate-scale-in"
            onClick={(e) => e.stopPropagation()}
          >
            <h3 className="text-lg font-bold text-gray-900 mb-4">
              {editQ ? "Sửa câu hỏi" : "Thêm câu hỏi mới"}
            </h3>
            <form onSubmit={handleSingleSave} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-gray-700 mb-1">Nội dung câu hỏi</label>
                <textarea
                  name="question_text"
                  required
                  defaultValue={editQ?.question_text || ""}
                  placeholder="Nhập nội dung câu hỏi..."
                  rows={3}
                  className="w-full px-4 py-2.5 text-xs rounded-xl border border-gray-200 focus:outline-none focus:ring-2 focus:ring-indigo-500 bg-gray-50"
                />
              </div>

              <div className="space-y-2">
                <label className="block text-xs font-bold text-gray-700">4 Lựa chọn đáp án</label>
                {[0, 1, 2, 3].map((i) => (
                  <div key={i} className="flex items-center gap-2">
                    <span className="w-6 text-xs font-bold text-indigo-600 text-center">{labels[i]}.</span>
                    <input
                      name={`opt${i}`}
                      required
                      defaultValue={editQ?.options?.[i] || ""}
                      placeholder={`Lựa chọn ${labels[i]}`}
                      className="flex-1 px-3.5 py-2 text-xs rounded-xl border border-gray-200 focus:outline-none focus:ring-2 focus:ring-indigo-500 bg-gray-50"
                    />
                  </div>
                ))}
              </div>

              <div>
                <label className="block text-xs font-bold text-gray-700 mb-1">Đáp án đúng</label>
                <select
                  name="correct"
                  defaultValue={editQ?.correct_option_index ?? 0}
                  className="w-full px-4 py-2.5 text-xs font-bold rounded-xl border border-gray-200 bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500 text-emerald-800"
                >
                  {labels.map((l, i) => (
                    <option key={i} value={i}>
                      Đáp án đúng: {l}
                    </option>
                  ))}
                </select>
              </div>

              <div className="flex gap-3 pt-3 border-t border-gray-100">
                <button
                  type="button"
                  onClick={() => setShowModal(false)}
                  className="flex-1 px-4 py-2.5 text-xs font-bold rounded-xl border border-gray-200 text-gray-600 hover:bg-gray-50"
                >
                  Hủy
                </button>
                <button
                  type="submit"
                  className="flex-1 px-4 py-2.5 text-xs font-bold rounded-xl text-white bg-indigo-600 hover:bg-indigo-700 shadow-md shadow-indigo-600/20"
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
