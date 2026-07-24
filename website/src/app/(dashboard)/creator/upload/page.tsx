"use client";

import { useState, useEffect } from "react";
import { createClient } from "@/lib/supabase/client";
import { Upload, Loader2, Music, Plus, Trash2, FileSpreadsheet, Download, HelpCircle, FileText } from "lucide-react";
import { useRouter } from "next/navigation";
import { useToast } from "@/components/ui/Toast";
import { useAnime } from "@/hooks/useAnime";
import * as XLSX from "xlsx";

interface QuizQuestionInput {
  question_text: string;
  options: string[];
  correct_option_index: number;
}

/**
 * Trang đăng bài mới — Creator upload audio + chọn topic + quiz đính kèm
 */
export default function UploadLessonPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const router = useRouter();
  const [topics, setTopics] = useState<any[]>([]);
  const [loading, setLoading] = useState(false);
  const [audioFile, setAudioFile] = useState<File | null>(null);

  // States cho bài kiểm tra
  const [hasQuiz, setHasQuiz] = useState(false);
  const [quizQuestions, setQuizQuestions] = useState<QuizQuestionInput[]>([]);

  // Áp dụng animation
  const { containerRef } = useAnime<HTMLDivElement>({ type: "stagger-fade-up", staggerDelay: 80 });

  useEffect(() => {
    supabase.from("topics").select("id, name").order("name").then(({ data }) => setTopics(data || []));
  }, []);

  // Thêm một câu hỏi thủ công trống
  const handleAddQuestion = () => {
    setQuizQuestions((prev) => [
      ...prev,
      {
        question_text: "",
        options: ["", "", "", ""],
        correct_option_index: 0,
      },
    ]);
  };

  // Xóa câu hỏi khỏi danh sách
  const handleRemoveQuestion = (index: number) => {
    setQuizQuestions((prev) => prev.filter((_, i) => i !== index));
  };

  // Cập nhật trường câu hỏi
  const handleQuestionFieldChange = (index: number, val: string) => {
    setQuizQuestions((prev) => {
      const copy = [...prev];
      copy[index].question_text = val;
      return copy;
    });
  };

  // Cập nhật đáp án
  const handleOptionFieldChange = (questionIndex: number, optionIndex: number, val: string) => {
    setQuizQuestions((prev) => {
      const copy = [...prev];
      copy[questionIndex].options[optionIndex] = val;
      return copy;
    });
  };

  // Cập nhật chỉ số đáp án đúng
  const handleCorrectOptionChange = (questionIndex: number, val: number) => {
    setQuizQuestions((prev) => {
      const copy = [...prev];
      copy[questionIndex].correct_option_index = val;
      return copy;
    });
  };

  // Tải file mẫu Excel (.xlsx) xuống
  const downloadExcelTemplate = () => {
    try {
      const data = [
        {
          Question: "Ai là ca sĩ hát bài này",
          Answer1: "Jack",
          Answer2: "J97",
          Answer3: "Trịnh Trần Phương Tuấn",
          Answer4: "MeoMeo",
          CorrectAnswer: "Jack"
        },
        {
          Question: "Khi gặp người khiếm thị qua đường bạn nên làm gì?",
          Answer1: "Kéo tay họ đi thật nhanh",
          Answer2: "Hỏi xem họ cần trợ giúp không rồi dắt họ đi từ từ",
          Answer3: "Bỏ qua không quan tâm",
          Answer4: "Gọi người khác giúp",
          CorrectAnswer: "Hỏi xem họ cần trợ giúp không rồi dắt họ đi từ từ"
        }
      ];
      
      const worksheet = XLSX.utils.json_to_sheet(data);
      const workbook = XLSX.utils.book_new();
      XLSX.utils.book_append_sheet(workbook, worksheet, "DanhSachCauHoi");
      XLSX.writeFile(workbook, "mau_cau_hoi_trac_nghiem.xlsx");
      showToast("success", "Đã tải file mẫu Excel thành công!");
    } catch (err) {
      showToast("error", "Lỗi tạo file mẫu Excel.");
    }
  };

  // Xử lý upload file Excel (.xlsx hoặc .xls)
  const handleFileUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;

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
          processParsedData(parsedRows);
        } catch (err) {
          showToast("error", "Lỗi phân tích file Excel. Vui lòng kiểm tra lại định dạng.");
        }
      };
      reader.readAsArrayBuffer(file);
    } else {
      showToast("warning", "Hệ thống chỉ hỗ trợ tệp định dạng .xlsx hoặc .xls");
    }
    
    // Reset để có thể upload lại cùng một tệp
    e.target.value = "";
  };

  // Chuyển đổi dữ liệu sau khi parse sang cấu trúc Quiz câu hỏi của hệ thống
  const processParsedData = (rows: any[]) => {
    if (rows.length === 0) {
      showToast("warning", "Tệp tin trống hoặc không đúng cấu trúc cột quy định.");
      return;
    }

    const newQuestions: QuizQuestionInput[] = [];
    
    for (const row of rows) {
      // Lấy các trường dựa trên tiêu đề cột
      const question = row.Question || row.question || "";
      const ans1 = row.Answer1 || row.answer1 || row.Ans1 || "";
      const ans2 = row.Answer2 || row.answer2 || row.Ans2 || "";
      const ans3 = row.Answer3 || row.answer3 || row.Ans3 || "";
      const ans4 = row.Answer4 || row.answer4 || row.Ans4 || "";
      const correctAns = row.CorrectAnswer || row.correctAnswer || row.Correct || "";

      if (!question || !ans1 || !ans2 || !ans3 || !ans4) {
        continue; // Bỏ qua dòng thiếu thông tin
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

      newQuestions.push({
        question_text: String(question),
        options: [String(ans1), String(ans2), String(ans3), String(ans4)],
        correct_option_index: correctIdx,
      });
    }

    if (newQuestions.length > 0) {
      setQuizQuestions(newQuestions);
      showToast("success", `Tải thành công ${newQuestions.length} câu hỏi trắc nghiệm!`);
    } else {
      showToast("warning", "Không tìm thấy dữ liệu câu hỏi hợp lệ trong tệp.");
    }
  };

  async function handleSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (!audioFile) { showToast("warning", "Vui lòng chọn file audio"); return; }

    // Rút trích dữ liệu từ form ngay lập tức (trước khi gọi await)
    const fd = new FormData(e.currentTarget);
    const title = fd.get("title") as string;
    const description = fd.get("description") as string;
    const topicId = fd.get("topic_id") as string;
    const allowComments = fd.get("allow_comments") === "on";
    const isHidden = fd.get("is_hidden") === "on";

    // Kiểm định dữ liệu Quiz nếu được bật
    if (hasQuiz) {
      if (quizQuestions.length === 0) {
        showToast("warning", "Bạn đã bật tùy chọn bài kiểm tra nhưng chưa thêm câu hỏi nào.");
        return;
      }
      // Kiểm tra xem có câu hỏi nào bị bỏ trống nội dung không
      const invalidQ = quizQuestions.some(q => !q.question_text.trim() || q.options.some(o => !o.trim()));
      if (invalidQ) {
        showToast("warning", "Vui lòng điền đầy đủ nội dung câu hỏi và cả 4 đáp án.");
        return;
      }
    }

    setLoading(true);

    try {
      const { data: { user } } = await supabase.auth.getUser();

      // Upload audio lên Supabase Storage
      const fileExt = audioFile.name.split(".").pop();
      const filePath = `${user!.id}/${crypto.randomUUID()}.${fileExt}`;
      const { error: uploadError } = await supabase.storage
        .from("audio-lessons")
        .upload(filePath, audioFile);

      if (uploadError) { showToast("error", "Lỗi upload: " + uploadError.message); setLoading(false); return; }

      // Lấy public URL
      const { data: { publicUrl } } = supabase.storage.from("audio-lessons").getPublicUrl(filePath);

      // Tính duration (ước lượng)
      const duration = await getAudioDuration(audioFile);

      // Tạo bài học lập tức (Tốc độ phản hồi tức thì, không cần chờ AI)
      const { data: newLesson, error: insertError } = await supabase
        .from("lessons")
        .insert({
          title,
          description: description || null,
          audio_url: publicUrl,
          duration_seconds: Math.round(duration),
          topic_id: topicId,
          creator_id: user!.id,
          is_approved: false,
          rejection_reason: null,
          allow_comments: allowComments,
          is_hidden: isHidden,
        })
        .select("id")
        .single();

      if (insertError || !newLesson) { 
        showToast("error", insertError?.message || "Lỗi tạo bài học."); 
        setLoading(false); 
        return; 
      }

      // Kích hoạt kiểm duyệt hệ thống chạy ngầm bất đồng bộ (Non-blocking async)
      fetch("/api/creator/lessons/moderate", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          lesson_id: newLesson.id,
          title,
          description,
          topic_id: topicId,
        }),
      }).catch((aiErr) => {
        console.warn("Background moderation trigger error:", aiErr);
      });

      // Xử lý lưu các câu hỏi trắc nghiệm đính kèm nếu có
      if (hasQuiz && quizQuestions.length > 0) {
        const quizPayload = quizQuestions.map((q, idx) => ({
          lesson_id: newLesson.id,
          question_text: q.question_text,
          options: q.options,
          correct_option_index: q.correct_option_index,
          order_index: idx,
        }));

        const { error: quizInsertError } = await supabase.from("quiz_questions").insert(quizPayload);
        if (quizInsertError) {
          console.error("Lỗi lưu bài trắc nghiệm:", quizInsertError);
          showToast("warning", "Bài học đã được đăng nhưng bài kiểm tra trắc nghiệm bị lỗi lưu trữ.");
        }
      }

      showToast("success", "Đã đăng bài thành công! Bài học của bạn đang trong quá trình xét duyệt.");
      router.push("/creator/my-lessons");
    } catch (err: any) {
      console.error("Upload error details:", err);
      showToast("error", "Có lỗi xảy ra: " + (err.message || String(err)));
    }
    setLoading(false);
  }

  return (
    <div className="max-w-2xl mx-auto" ref={containerRef}>
      <div className="mb-6">
        <h1 className="text-3xl font-bold text-gray-900 drop-shadow-sm">Đăng bài học mới</h1>
        <p className="text-sm text-gray-500 mt-2">Upload audio và điền thông tin bài học</p>
      </div>

      <form onSubmit={handleSubmit} className="space-y-6 glass p-8 rounded-2xl shadow-xl border border-white/40">
        {/* Title */}
        <div>
          <label className="block text-sm font-semibold text-gray-800 mb-2">Tiêu đề bài học <span className="text-red-500">*</span></label>
          <input name="title" required placeholder="Nhập tiêu đề bài học"
            className="w-full px-4 py-3 text-sm rounded-xl border border-gray-200 bg-white/70 backdrop-blur-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all hover:bg-white/90" />
        </div>

        {/* Topic */}
        <div>
          <label className="block text-sm font-semibold text-gray-800 mb-2">Chủ đề <span className="text-red-500">*</span></label>
          <select name="topic_id" required
            className="w-full px-4 py-3 text-sm rounded-xl border border-gray-200 bg-white/70 backdrop-blur-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all hover:bg-white/90">
            <option value="">— Chọn chủ đề —</option>
            {topics.map((t) => <option key={t.id} value={t.id}>{t.name}</option>)}
          </select>
        </div>

        {/* Description */}
        <div>
          <label className="block text-sm font-semibold text-gray-800 mb-2">Mô tả</label>
          <textarea name="description" rows={3} placeholder="Mô tả ngắn gọn nội dung bài học"
            className="w-full px-4 py-3 text-sm rounded-xl border border-gray-200 bg-white/70 backdrop-blur-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all hover:bg-white/90" />
        </div>

        {/* Audio upload */}
        <div>
          <label className="block text-sm font-semibold text-gray-800 mb-2">File audio <span className="text-red-500">*</span></label>
          <div className="border-2 border-dashed rounded-xl p-8 text-center transition-all cursor-pointer group"
            style={{ 
              borderColor: audioFile ? "var(--primary)" : "rgba(99, 102, 241, 0.3)", 
              background: audioFile ? "rgba(238, 242, 255, 0.7)" : "rgba(255, 255, 255, 0.4)" 
            }}
            onClick={() => document.getElementById("audio-input")?.click()}>
            <input id="audio-input" type="file" accept="audio/*" className="hidden"
              onChange={(e) => setAudioFile(e.target.files?.[0] || null)} />
            {audioFile ? (
              <div className="flex items-center justify-center gap-4 animate-scale-in">
                <div className="p-3 bg-indigo-100 rounded-full">
                  <Music className="w-8 h-8 text-indigo-600" />
                </div>
                <div className="text-left">
                  <p className="text-sm font-bold text-gray-900">{audioFile.name}</p>
                  <p className="text-xs text-indigo-600 font-medium">{(audioFile.size / 1048576).toFixed(1)} MB</p>
                </div>
              </div>
            ) : (
              <div className="group-hover:scale-105 transition-transform duration-300">
                <div className="w-16 h-16 bg-white/60 rounded-full flex items-center justify-center mx-auto mb-3 shadow-sm border border-white">
                  <Upload className="w-8 h-8 text-indigo-400" />
                </div>
                <p className="text-sm font-medium text-gray-700">Nhấn để chọn file audio</p>
                <p className="text-xs text-gray-500 mt-1">MP3, WAV, OGG, AAC — Tối đa 50MB</p>
              </div>
            )}
          </div>
        </div>

        {/* BẬT BÀI KIỂM TRA TRẮC NGHIỆM */}
        <div className="border-t border-white/50 pt-4">
          <label className="flex items-center gap-3 p-4 bg-white/50 backdrop-blur-sm rounded-xl border border-gray-100 cursor-pointer hover:bg-white/70 transition-colors">
            <input type="checkbox" checked={hasQuiz} onChange={(e) => setHasQuiz(e.target.checked)}
              className="w-5 h-5 text-indigo-600 rounded focus:ring-indigo-500 border-gray-300" />
            <div>
              <p className="text-sm font-semibold text-gray-800">Thêm bài kiểm tra trắc nghiệm sau bài học</p>
              <p className="text-xs text-gray-500 mt-1">Hệ thống sẽ hiển thị bài trắc nghiệm cho học viên làm bài sau khi nghe xong</p>
            </div>
          </label>
        </div>

        {/* NỘI DUNG BÀI KIỂM TRA */}
        {hasQuiz && (
          <div className="space-y-4 p-6 bg-white/50 backdrop-blur-sm rounded-2xl border border-white/60 shadow-inner animate-scale-in">
            <div className="flex items-center justify-between border-b border-gray-200 pb-3 flex-wrap gap-2">
              <h2 className="text-base font-bold text-gray-800">Cấu hình Bài kiểm tra</h2>
              <div className="flex gap-2">
                <button type="button" onClick={downloadExcelTemplate}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-bold text-indigo-600 bg-white border border-indigo-200 rounded-lg hover:bg-indigo-50 transition-all">
                  <Download className="w-3.5 h-3.5" /> Tải file mẫu Excel
                </button>
                <button type="button" onClick={() => document.getElementById("quiz-file-input")?.click()}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-bold text-white bg-indigo-600 rounded-lg hover:bg-indigo-700 transition-all shadow-sm">
                  <Upload className="w-3.5 h-3.5" /> Tải từ file Excel (.xlsx)
                </button>
                <input id="quiz-file-input" type="file" accept=".xlsx,.xls" className="hidden" onChange={handleFileUpload} />
              </div>
            </div>

            <div className="space-y-4">
              {quizQuestions.length === 0 ? (
                <div className="text-center py-6 bg-white/40 rounded-xl border border-white/50">
                  <HelpCircle className="w-8 h-8 text-gray-400 mx-auto mb-2" />
                  <p className="text-xs font-medium text-gray-500">Chưa có câu hỏi nào. Nhấp vào nút bên dưới để thêm mới hoặc tải lên file Excel.</p>
                </div>
              ) : (
                quizQuestions.map((q, idx) => (
                  <div key={idx} className="p-4 bg-white/70 rounded-xl border border-gray-100 space-y-3 relative group">
                    <button type="button" onClick={() => handleRemoveQuestion(idx)}
                      className="absolute top-3 right-3 text-gray-400 hover:text-red-500 p-1 rounded-lg hover:bg-red-50 transition-colors">
                      <Trash2 className="w-4 h-4" />
                    </button>

                    <div className="text-xs font-bold text-indigo-600">Câu hỏi {idx + 1}</div>

                    {/* Nhập câu hỏi */}
                    <div>
                      <input type="text" value={q.question_text} onChange={(e) => handleQuestionFieldChange(idx, e.target.value)}
                        placeholder="Nhập nội dung câu hỏi trắc nghiệm"
                        className="w-full px-3 py-2 text-xs rounded-lg border border-gray-200 focus:outline-none focus:ring-1 focus:ring-indigo-500" />
                    </div>

                    {/* 4 Đáp án */}
                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                      {q.options.map((opt, optIdx) => (
                        <div key={optIdx} className="flex items-center gap-1.5">
                          <span className="text-xs font-bold text-gray-500 w-4">{String.fromCharCode(65 + optIdx)}</span>
                          <input type="text" value={opt} onChange={(e) => handleOptionFieldChange(idx, optIdx, e.target.value)}
                            placeholder={`Nhập lựa chọn ${optIdx + 1}`}
                            className="w-full px-3 py-1.5 text-xs rounded-lg border border-gray-200 focus:outline-none focus:ring-1 focus:ring-indigo-500" />
                        </div>
                      ))}
                    </div>

                    {/* Đáp án đúng */}
                    <div className="flex items-center gap-3 pt-1">
                      <label className="text-xs font-bold text-gray-700">Đáp án đúng:</label>
                      <div className="flex gap-2">
                        {q.options.map((_, optIdx) => (
                          <label key={optIdx} className="inline-flex items-center gap-1 cursor-pointer">
                            <input type="radio" name={`correct_${idx}`} checked={q.correct_option_index === optIdx}
                              onChange={() => handleCorrectOptionChange(idx, optIdx)}
                              className="w-4 h-4 text-indigo-600 focus:ring-indigo-500" />
                            <span className="text-xs font-semibold text-gray-600">{String.fromCharCode(65 + optIdx)}</span>
                          </label>
                        ))}
                      </div>
                    </div>
                  </div>
                ))
              )}
              
              <button type="button" onClick={handleAddQuestion}
                className="w-full flex items-center justify-center gap-1.5 py-2.5 bg-white border border-dashed border-indigo-300 text-indigo-600 font-bold text-xs rounded-xl hover:bg-indigo-50/50 transition-all shadow-sm">
                <Plus className="w-4 h-4" /> Thêm câu hỏi thủ công
              </button>
            </div>
          </div>
        )}

        {/* Tùy chỉnh (Settings) */}
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 pt-4 border-t border-white/50">
          {/* Tùy chỉnh ẩn bài học */}
          <label className="flex items-start gap-3 p-4 bg-white/50 backdrop-blur-sm rounded-xl border border-gray-100 cursor-pointer hover:bg-white/70 transition-colors">
            <input type="checkbox" name="is_hidden" className="w-5 h-5 mt-0.5 text-indigo-600 rounded focus:ring-indigo-500 border-gray-300" />
            <div>
              <p className="text-sm font-semibold text-gray-800">Ẩn bài học</p>
              <p className="text-xs text-gray-500 mt-1">Chỉ những ai có link mới có thể nghe</p>
            </div>
          </label>

          {/* Cho phép bình luận */}
          <label className="flex items-start gap-3 p-4 bg-white/50 backdrop-blur-sm rounded-xl border border-gray-100 cursor-pointer hover:bg-white/70 transition-colors">
            <input type="checkbox" name="allow_comments" defaultChecked className="w-5 h-5 mt-0.5 text-indigo-600 rounded focus:ring-indigo-500 border-gray-300" />
            <div>
              <p className="text-sm font-semibold text-gray-800">Cho phép bình luận</p>
              <p className="text-xs text-gray-500 mt-1">Người dùng có thể thảo luận bên dưới</p>
            </div>
          </label>
        </div>

        {/* Submit */}
        <button type="submit" disabled={loading}
          className="w-full flex items-center justify-center gap-2 px-4 py-4 rounded-xl text-white font-bold text-sm transition-all disabled:opacity-60 hover:scale-[1.02] active:scale-[0.98]"
          style={{ background: loading ? "#94a3b8" : "linear-gradient(135deg, #6366f1, #4f46e5)", boxShadow: loading ? "none" : "0 8px 20px rgba(99, 102, 241, 0.3)" }}>
          {loading ? <Loader2 className="w-5 h-5 animate-spin" /> : <Upload className="w-5 h-5" />}
          {loading ? "Đang đăng bài..." : "Đăng bài & Gửi duyệt"}
        </button>
      </form>
    </div>
  );
}

/** Tính duration audio từ File */
function getAudioDuration(file: File): Promise<number> {
  return new Promise((resolve) => {
    const audio = new Audio();
    audio.addEventListener("loadedmetadata", () => resolve(audio.duration));
    audio.addEventListener("error", () => resolve(0));
    audio.src = URL.createObjectURL(file);
  });
}
