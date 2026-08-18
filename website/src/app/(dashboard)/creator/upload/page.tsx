"use client";

import { useState, useEffect, useRef } from "react";
import { createClient } from "@/lib/supabase/client";
import {
  Upload,
  Loader2,
  Music,
  Plus,
  Trash2,
  FileSpreadsheet,
  Download,
  HelpCircle,
  Clock,
  Sparkles,
  SlidersHorizontal,
  Layers,
  ChevronDown,
  ChevronUp,
  Search,
  CheckCircle2,
} from "lucide-react";
import { useRouter } from "next/navigation";
import { useToast } from "@/components/ui/Toast";
import { useAnime } from "@/hooks/useAnime";
import * as XLSX from "xlsx";

import TopicSelector, { resolveTopicIdIfNeeded } from "@/components/ui/TopicSelector";

interface QuizQuestionInput {
  question_text: string;
  options: string[];
  correct_option_index: number;
  timestamp_seconds?: number | null;
}

/**
 * Trang đăng bài mới — Giao diện Studio Tối ưu Khoảng trống Màn hình & Quản lý Mốc Trắc Nghiệm Chuyên Nghiệp
 */
export default function UploadLessonPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const router = useRouter();
  const [loading, setLoading] = useState(false);
  const [audioFile, setAudioFile] = useState<File | null>(null);
  const [audioDurationSec, setAudioDurationSec] = useState<number>(0);

  // States cho bài học & Topic
  const [titleInput, setTitleInput] = useState("");
  const [descInput, setDescInput] = useState("");
  const [selectedTopicId, setSelectedTopicId] = useState("");

  // States cho Lộ trình Cộng đồng
  const [roadmaps, setRoadmaps] = useState<any[]>([]);
  const [selectedRoadmapId, setSelectedRoadmapId] = useState("");
  const [addToCommunityMission, setAddToCommunityMission] = useState(false);

  // States cho bài kiểm tra trắc nghiệm & mốc thời gian
  const [hasQuiz, setHasQuiz] = useState(false);
  const [allowSkipQuiz, setAllowSkipQuiz] = useState(true);
  const [quizQuestions, setQuizQuestions] = useState<QuizQuestionInput[]>([]);
  const [expandedQuestionIdx, setExpandedQuestionIdx] = useState<number | null>(0);
  const [filterMode, setFilterMode] = useState<"all" | "assigned" | "unassigned">("all");
  const [searchQuery, setSearchQuery] = useState("");

  // Áp dụng animation
  const { containerRef } = useAnime<HTMLDivElement>({ type: "stagger-fade-up", staggerDelay: 80 });

  useEffect(() => {
    // Tải danh sách Lộ trình của Kênh nếu có
    fetch("/api/creator/community/roadmaps")
      .then((res) => res.json())
      .then((data) => {
        if (data.roadmaps) {
          setRoadmaps(data.roadmaps);
          if (data.roadmaps.length > 0) {
            setSelectedRoadmapId((prev) => prev || data.roadmaps[0].id);
          }
        }
      })
      .catch(() => { });
  }, []);

  // Xử lý chọn tệp audio và tự động tính thời lượng
  const handleAudioFileSelect = async (file: File | null) => {
    setAudioFile(file);
    if (file) {
      const dur = Math.round(await getAudioDuration(file));
      setAudioDurationSec(dur);

      if (dur > 0) {
        let hasExceeded = false;

        setQuizQuestions((prev) =>
          prev.map((q) => {
            if (typeof q.timestamp_seconds === "number" && q.timestamp_seconds > dur) {
              hasExceeded = true;
              return { ...q, timestamp_seconds: dur };
            }
            return q;
          })
        );

        setCreatedCheckpoints((prev) => {
          const adjusted = prev.map((sec) => (sec > dur ? dur : sec));
          return Array.from(new Set(adjusted)).sort((a, b) => a - b);
        });

        if (hasExceeded) {
          showToast(
            "warning",
            `⚠️ Bài audio dài ${formatSec(dur)}. Hệ thống đã tự động điều chỉnh các mốc thời gian lớn hơn ${formatSec(dur)} về mốc ${formatSec(dur)}!`
          );
        } else {
          showToast("info", `🎵 Đã nạp bài audio dài: ${formatSec(dur)} (${(file.size / 1048576).toFixed(1)} MB)`);
        }
      }
    } else {
      setAudioDurationSec(0);
    }
  };

  const formatSec = (sec?: number | null, forceHHMMSS: boolean = false) => {
    if (typeof sec !== "number" || isNaN(sec) || sec <= 0) return "00:00";
    const h = Math.floor(sec / 3600);
    const m = Math.floor((sec % 3600) / 60);
    const s = Math.floor(sec % 60);

    if (h > 0 || forceHHMMSS) {
      return `${h.toString().padStart(2, "0")}:${m.toString().padStart(2, "0")}:${s.toString().padStart(2, "0")}`;
    }
    return `${m.toString().padStart(2, "0")}:${s.toString().padStart(2, "0")}`;
  };

  const parseFormattedTime = (str: string): number | null => {
    if (!str || !str.trim()) return null;
    const clean = str.trim();

    if (clean.includes(":")) {
      const parts = clean.split(":").map((p) => p.trim());
      if (parts.some((p) => isNaN(Number(p)) || p === "")) return null;

      if (parts.length === 2) {
        const m = parseInt(parts[0], 10);
        const s = parseInt(parts[1], 10);
        if (isNaN(m) || isNaN(s) || m < 0 || s < 0) return null;
        return m * 60 + s;
      } else if (parts.length === 3) {
        const h = parseInt(parts[0], 10);
        const m = parseInt(parts[1], 10);
        const s = parseInt(parts[2], 10);
        if (isNaN(h) || isNaN(m) || isNaN(s) || h < 0 || m < 0 || s < 0) return null;
        return h * 3600 + m * 60 + s;
      }
    }

    const num = Number(clean);
    if (!isNaN(num) && num >= 0) {
      return Math.floor(num);
    }

    return null;
  };

  // State nhập mốc thời gian tách biệt Giờ - Phút - Giây (tối ưu cho bài đọc > 1 tiếng)
  const [inputHours, setInputHours] = useState<number>(0);
  const [inputMinutes, setInputMinutes] = useState<number>(1);
  const [inputSeconds, setInputSeconds] = useState<number>(15);

  // State lưu danh sách các mốc thời gian vừa khởi tạo
  const [createdCheckpoints, setCreatedCheckpoints] = useState<number[]>([]);

  const currentCalculatedSec = inputHours * 3600 + inputMinutes * 60 + inputSeconds;

  // Tạo Mốc mới (KHÔNG tự tạo câu hỏi trống)
  const handleCreateCheckpointSlot = () => {
    let sec = currentCalculatedSec;
    if (sec <= 0) {
      showToast("warning", "Vui lòng chọn mốc thời gian lớn hơn 00:00");
      return;
    }

    if (audioDurationSec > 0 && sec > audioDurationSec) {
      showToast(
        "warning",
        `⚠️ Mốc ${formatSec(sec)} vượt quá bài audio (${formatSec(audioDurationSec)}). Đã điều chỉnh về mốc ${formatSec(audioDurationSec)}!`
      );
      sec = audioDurationSec;
    }

    if (!createdCheckpoints.includes(sec)) {
      setCreatedCheckpoints((prev) => [...prev, sec].sort((a, b) => a - b));
    }

    // Nếu có câu hỏi chưa gán mốc, tự động gán câu đầu tiên vào mốc này
    const unassignedCount = quizQuestions.filter((q) => !q.timestamp_seconds || q.timestamp_seconds <= 0).length;

    if (unassignedCount > 0) {
      setQuizQuestions((prev) => {
        let assigned = false;
        return prev.map((q) => {
          if (!assigned && (!q.timestamp_seconds || q.timestamp_seconds <= 0)) {
            assigned = true;
            return { ...q, timestamp_seconds: sec };
          }
          return q;
        });
      });
      showToast("success", `🎉 Đã tạo mốc ${formatSec(sec)} và gán câu hỏi chưa có mốc vào đây!`);
    } else {
      showToast("success", `🎉 Đã tạo mốc thời gian ${formatSec(sec)}! Bạn có thể nộp file Excel hoặc bấm Thêm câu vào mốc này.`);
    }
  };

  // Xóa mốc thời gian và XÓA LUÔN TẤT CẢ CÂU HỎI THUỘC MỐC ĐÓ
  const handleDeleteCheckpointSlot = (sec: number) => {
    const questionsInCheckpoint = quizQuestions.filter((q) => q.timestamp_seconds === sec);

    if (
      confirm(
        `Bạn có chắc chắn muốn xóa mốc ${formatSec(sec)} cùng tất cả ${questionsInCheckpoint.length} câu hỏi thuộc mốc này?`
      )
    ) {
      setQuizQuestions((prev) => prev.filter((q) => q.timestamp_seconds !== sec));
      setCreatedCheckpoints((prev) => prev.filter((item) => item !== sec));
      showToast("success", `🗑️ Đã xóa mốc ${formatSec(sec)} cùng ${questionsInCheckpoint.length} câu hỏi!`);
    }
  };

  // State quản lý mốc đang chọn để nộp Excel
  const [activeUploadTargetSec, setActiveUploadTargetSec] = useState<number | null>(null);

  const handleExcelFileUploadForCheckpoint = (targetSec: number) => {
    setActiveUploadTargetSec(targetSec);
    const inputEl = document.getElementById("quiz-file-input-for-checkpoint") as HTMLInputElement;
    if (inputEl) {
      inputEl.value = "";
      inputEl.click();
    }
  };

  const handleFileUploadForCheckpointChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file || activeUploadTargetSec === null) return;

    const targetSec = activeUploadTargetSec;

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

          processParsedDataForCheckpoint(parsedRows, targetSec);
        } catch (err) {
          showToast("error", "Lỗi phân tích file Excel.");
        }
      };
      reader.readAsArrayBuffer(file);
    } else {
      showToast("warning", "Chỉ hỗ trợ file định dạng .xlsx hoặc .xls");
    }
    e.target.value = "";
  };

  const processParsedDataForCheckpoint = (rows: any[], targetSec: number) => {
    if (rows.length === 0) {
      showToast("warning", "File Excel trống hoặc không đúng định dạng.");
      return;
    }

    const importedQuestions: QuizQuestionInput[] = [];

    for (const row of rows) {
      const question = row.Question || row.question || "";
      const ans1 = row.Answer1 || row.answer1 || row.Ans1 || "";
      const ans2 = row.Answer2 || row.answer2 || row.Ans2 || "";
      const ans3 = row.Answer3 || row.answer3 || row.Ans3 || "";
      const ans4 = row.Answer4 || row.answer4 || row.Ans4 || "";
      const correctAns = row.CorrectAnswer || row.correctAnswer || row.Correct || "";

      if (!question || !ans1 || !ans2 || !ans3 || !ans4) continue;

      const cleanCorrect = String(correctAns).trim().toLowerCase();
      const cleanAns1 = String(ans1).trim().toLowerCase();
      const cleanAns2 = String(ans2).trim().toLowerCase();
      const cleanAns3 = String(ans3).trim().toLowerCase();
      const cleanAns4 = String(ans4).trim().toLowerCase();

      let correctIdx = 0;
      if (cleanCorrect === cleanAns1 || cleanCorrect === "1" || cleanCorrect === "answer1" || cleanCorrect === "a") correctIdx = 0;
      else if (cleanCorrect === cleanAns2 || cleanCorrect === "2" || cleanCorrect === "answer2" || cleanCorrect === "b") correctIdx = 1;
      else if (cleanCorrect === cleanAns3 || cleanCorrect === "3" || cleanCorrect === "answer3" || cleanCorrect === "c") correctIdx = 2;
      else if (cleanCorrect === cleanAns4 || cleanCorrect === "4" || cleanCorrect === "answer4" || cleanCorrect === "d") correctIdx = 3;

      importedQuestions.push({
        question_text: String(question),
        options: [String(ans1), String(ans2), String(ans3), String(ans4)],
        correct_option_index: correctIdx,
        timestamp_seconds: targetSec,
      });
    }

    if (importedQuestions.length > 0) {
      setQuizQuestions((prev) => [...prev, ...importedQuestions]);
      showToast("success", `🎉 Đã nạp thành công ${importedQuestions.length} câu hỏi từ file Excel vào mốc ${formatSec(targetSec)}!`);
    } else {
      showToast("warning", "Không tìm thấy câu hỏi hợp lệ trong file Excel.");
    }
  };

  // Thêm một câu hỏi thủ công trống
  const handleAddQuestion = () => {
    setQuizQuestions((prev) => [
      ...prev,
      {
        question_text: "",
        options: ["", "", "", ""],
        correct_option_index: 0,
        timestamp_seconds: null,
      },
    ]);
    setExpandedQuestionIdx(quizQuestions.length);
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

  // Cập nhật mốc thời gian hiển thị cho câu hỏi
  const handleTimestampChange = (questionIndex: number, secVal: number | null) => {
    if (questionIndex < 0 || questionIndex >= quizQuestions.length) return;

    let finalSec = secVal;
    if (finalSec !== null && finalSec > 0 && audioDurationSec > 0 && finalSec > audioDurationSec) {
      showToast(
        "warning",
        `⚠️ Mốc ${formatSec(finalSec)} vượt quá bài audio (${formatSec(audioDurationSec)}). Đã tự động điều chỉnh về mốc ${formatSec(audioDurationSec)} (cuối bài audio)!`
      );
      finalSec = audioDurationSec;
    }

    setQuizQuestions((prev) => {
      const copy = [...prev];
      if (copy[questionIndex]) {
        copy[questionIndex] = {
          ...copy[questionIndex],
          timestamp_seconds: finalSec !== null && finalSec > 0 ? finalSec : null,
        };
      }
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

      newQuestions.push({
        question_text: String(question),
        options: [String(ans1), String(ans2), String(ans3), String(ans4)],
        correct_option_index: correctIdx,
        timestamp_seconds: null,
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
    if (!selectedTopicId) { showToast("warning", "Vui lòng chọn hoặc đề xuất Chủ đề (Topic) cho bài học"); return; }

    const fd = new FormData(e.currentTarget);
    const title = titleInput.trim();
    const description = descInput.trim();
    const allowComments = fd.get("allow_comments") === "on";
    const isHidden = fd.get("is_hidden") === "on";
    // is_community_only removed
    const isCommunityOnly = false;
    const isSeekDisabled = fd.get("is_seek_disabled") === "on";

    if (!title) {
      showToast("warning", "Vui lòng nhập tiêu đề bài học");
      return;
    }

    if (addToCommunityMission && !selectedRoadmapId) {
      showToast("warning", "Vui lòng chọn 1 Lộ trình cho Chặng Cộng đồng");
      return;
    }

    let topicId = selectedTopicId;
    if (topicId && typeof topicId === "string" && topicId.startsWith("proposed__")) {
      try {
        topicId = await resolveTopicIdIfNeeded(selectedTopicId, title, description);
      } catch (tErr: any) {
        showToast("error", "Lỗi tạo Chủ đề đề xuất: " + tErr.message);
        return;
      }
    }

    if (hasQuiz) {
      if (quizQuestions.length === 0) {
        showToast("warning", "Bạn đã bật tùy chọn bài kiểm tra nhưng chưa thêm câu hỏi nào.");
        return;
      }
      const invalidQ = quizQuestions.some(q => !q.question_text.trim() || q.options.some(o => !o.trim()));
      if (invalidQ) {
        showToast("warning", "Vui lòng điền đầy đủ nội dung câu hỏi và cả 4 đáp án.");
        return;
      }

      // Kiểm định trực tiếp tại trình duyệt: mốc <= 0 hoặc null được coi là CHƯA CÀI ĐẶT
      const unassignedQuestions = quizQuestions.filter(q => !q.timestamp_seconds || q.timestamp_seconds <= 0);
      if (unassignedQuestions.length > 0) {
        showToast(
          "warning",
          `⚠️ Có ${unassignedQuestions.length} câu hỏi chưa cài mốc thời gian (đang ở mốc 00:00). Vui lòng bấm "Tạo Mốc" để gán mốc trước khi đăng bài!`
        );
        setFilterMode("unassigned");
        return;
      }
    }

    setLoading(true);

    try {
      const { data: { user } } = await supabase.auth.getUser();

      const fileExt = audioFile.name.split(".").pop();
      const filePath = `${user!.id}/${crypto.randomUUID()}.${fileExt}`;
      const { error: uploadError } = await supabase.storage
        .from("audio-lessons")
        .upload(filePath, audioFile);

      if (uploadError) { showToast("error", "Lỗi upload: " + uploadError.message); setLoading(false); return; }

      const { data: { publicUrl } } = supabase.storage.from("audio-lessons").getPublicUrl(filePath);
      const duration = audioDurationSec > 0 ? audioDurationSec : await getAudioDuration(audioFile);
      // cập nhật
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
          is_community_only: isCommunityOnly,
          is_seek_disabled: isSeekDisabled,
          auto_reply_config: {
            allow_skip_quiz: allowSkipQuiz,
            isAutoReplyEnabled: false,
          },
        })
        .select("id")
        .single();

      if (insertError || !newLesson) {
        showToast("error", insertError?.message || "Lỗi tạo bài học.");
        setLoading(false);
        return;
      }

      if (newLesson?.id) {
        try {
          localStorage.setItem(`als_skip_quiz_config_${newLesson.id}`, JSON.stringify(allowSkipQuiz));
        } catch (e) { }
      }

      // Tự động giao bài học vừa tạo làm Chặng Lộ trình cho Cộng đồng nếu được chọn
      if (addToCommunityMission && newLesson?.id) {
        try {
          await fetch("/api/creator/community/missions", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
              title: title,
              description: description || "Chặng Lộ trình học tập mới đăng từ Kênh",
              lesson_id: newLesson.id,
              roadmap_id: selectedRoadmapId || null,
            }),
          });
        } catch (eMission) { }
      }

      // 1. Lưu các câu hỏi trắc nghiệm đính kèm VỚI timestamp_seconds ĐÃ CẤU HÌNH trước
      if (hasQuiz && quizQuestions.length > 0) {
        console.log(`[Upload Lesson] ❓ Inserting ${quizQuestions.length} quiz questions with timestamps...`);
        try {
          const res = await fetch("/api/creator/quizzes", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
              action: "batch_insert",
              lesson_id: newLesson.id,
              questions: quizQuestions,
            }),
          });
          const resJson = await res.json();
          if (!res.ok || resJson.error) {
            console.error("[Upload Lesson] ❌ Lỗi lưu bài trắc nghiệm:", resJson.error);
            showToast("warning", "Bài học đã được đăng nhưng bài kiểm tra trắc nghiệm bị lỗi lưu trữ.");
          } else {
            console.log(`[Upload Lesson] ✅ Successfully saved ${quizQuestions.length} quiz questions via API!`);
          }
        } catch (qErr) {
          console.error("[Upload Lesson] ❌ Network error saving quiz:", qErr);
        }
      }

      // 2. Kích hoạt kiểm duyệt hệ thống Multimodal AI chạy ngầm không chặn luồng chuyển trang
      const unassignedCount = quizQuestions.filter((q) => !q.timestamp_seconds || q.timestamp_seconds <= 0).length;
      console.log(`[Upload Lesson] 🛡️ Triggering background AI Moderation API for lesson ${newLesson.id}...`);

      fetch("/api/creator/lessons/moderate", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          lesson_id: newLesson.id,
          file_path: filePath,
          title,
          description,
          topic_id: topicId,
          has_quiz: hasQuiz,
          unassigned_questions_count: unassignedCount,
        }),
      }).catch((aiErr) => {
        console.warn("[Upload Lesson] Background moderation trigger warning:", aiErr);
      });

      showToast(
        "success",
        addToCommunityMission
          ? "Đã đăng bài học audio thành công và gán vào Lộ Trình!"
          : "Đã đăng bài học audio thành công!"
      );
      router.push("/creator/my-lessons");
    } catch (err: any) {
      console.error("Upload error details:", err);
      showToast("error", "Có lỗi xảy ra: " + (err.message || String(err)));
    }
    setLoading(false);
  }

  // Lọc câu hỏi theo tìm kiếm & bộ lọc
  const filteredQuestions = quizQuestions
    .map((q, idx) => ({ ...q, originalIdx: idx }))
    .filter((q) => {
      const matchesSearch = q.question_text.toLowerCase().includes(searchQuery.toLowerCase());
      const isAssigned = typeof q.timestamp_seconds === "number" && q.timestamp_seconds > 0;
      if (filterMode === "assigned") return matchesSearch && isAssigned;
      if (filterMode === "unassigned") return matchesSearch && !isAssigned;
      return matchesSearch;
    });

  const assignedCount = quizQuestions.filter((q) => typeof q.timestamp_seconds === "number" && q.timestamp_seconds > 0).length;

  return (
    <div ref={containerRef} className="space-y-6 max-w-7xl mx-auto pb-16">
      {/* HEADER */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 glass p-6 rounded-3xl border border-white/60 shadow-lg">
        <div>
          <h1 className="text-xl sm:text-2xl font-extrabold text-gray-900 flex items-center gap-2.5">
            <Upload className="w-6 h-6 text-indigo-600" /> Đăng Bài Học Audio Mới
          </h1>
          <p className="text-xs text-gray-500 font-medium mt-1">
            Upload audio, thiết lập chủ đề phân cấp, tạo mốc kiểm tra trắc nghiệm và tùy chọn gán vào Lộ Trình Cộng Đồng
          </p>
        </div>
        <button
          onClick={() => router.back()}
          className="px-4 py-2 text-xs font-bold text-gray-600 hover:text-gray-900 bg-white/80 hover:bg-white rounded-xl border border-gray-200 transition-all cursor-pointer shadow-2xs"
        >
          ← Trở về
        </button>
      </div>

      <form noValidate onSubmit={handleSubmit}>
        {/* BỐ CỤC 2 CỘT FULL-WIDTH TỐI ƯU KHOẢNG TRỐNG MÀN HÌNH */}
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 items-start">

          {/* CỘT TRÁI (LG:COL-SPAN-5): THÔNG TIN BÀI ĐỌC & FILE AUDIO */}
          <div className="lg:col-span-5 space-y-6 glass p-6 sm:p-8 rounded-3xl shadow-lg border border-white/60">
            <h2 className="text-sm font-extrabold text-gray-900 uppercase tracking-wider border-b border-gray-100 pb-3 flex items-center gap-2">
              <Music className="w-4 h-4 text-indigo-600" /> Thông Tin Bài Đọc
            </h2>

            {/* Title */}
            <div>
              <label className="block text-xs font-bold text-gray-800 mb-1.5">Tiêu đề bài học <span className="text-red-500">*</span></label>
              <input
                type="text"
                value={titleInput}
                onChange={(e) => setTitleInput(e.target.value)}
                placeholder="Nhập tiêu đề bài học..."
                className="w-full px-3.5 py-2.5 text-xs font-bold rounded-xl border border-gray-200 bg-white/80 focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all"
              />
            </div>

            {/* Topic Selector Phân Cấp & Đề Xuất AI */}
            <div>
              <label className="block text-xs font-bold text-gray-800 mb-1.5">Chủ đề (Topic) <span className="text-red-500">*</span></label>
              <TopicSelector
                value={selectedTopicId}
                onChange={setSelectedTopicId}
                lessonTitle={titleInput}
                lessonDescription={descInput}
              />
            </div>

            {/* Description */}
            <div>
              <label className="block text-xs font-bold text-gray-800 mb-1.5">Mô tả</label>
              <textarea
                value={descInput}
                onChange={(e) => setDescInput(e.target.value)}
                rows={3}
                placeholder="Mô tả ngắn gọn nội dung bài học..."
                className="w-full px-3.5 py-2.5 text-xs rounded-xl border border-gray-200 bg-white/80 focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all font-medium"
              />
            </div>

            {/* Audio upload */}
            <div>
              <label className="block text-xs font-bold text-gray-800 mb-1.5">File audio <span className="text-red-500">*</span></label>
              <div className="border-2 border-dashed rounded-2xl p-6 text-center transition-all cursor-pointer group"
                style={{
                  borderColor: audioFile ? "var(--primary)" : "rgba(99, 102, 241, 0.3)",
                  background: audioFile ? "rgba(238, 242, 255, 0.7)" : "rgba(255, 255, 255, 0.5)"
                }}
                onClick={() => document.getElementById("audio-input")?.click()}>
                <input id="audio-input" type="file" accept="audio/*" className="hidden"
                  onChange={(e) => handleAudioFileSelect(e.target.files?.[0] || null)} />
                {audioFile ? (
                  <div className="flex items-center justify-center gap-3 animate-scale-in">
                    <div className="p-2.5 bg-indigo-100 rounded-full">
                      <Music className="w-6 h-6 text-indigo-600" />
                    </div>
                    <div className="text-left">
                      <p className="text-xs font-extrabold text-gray-900 truncate max-w-[200px]">{audioFile.name}</p>
                      <p className="text-[11px] text-indigo-600 font-bold">
                        {(audioFile.size / 1048576).toFixed(1)} MB • {formatSec(audioDurationSec)}
                      </p>
                    </div>
                  </div>
                ) : (
                  <div className="group-hover:scale-105 transition-transform duration-300">
                    <div className="w-12 h-12 bg-white/80 rounded-full flex items-center justify-center mx-auto mb-2 shadow-xs border border-white">
                      <Upload className="w-6 h-6 text-indigo-500" />
                    </div>
                    <p className="text-xs font-bold text-gray-800">Nhấn để chọn file audio</p>
                    <p className="text-[11px] text-gray-500 mt-0.5">MP3, WAV, OGG, AAC — Tối đa 50MB</p>
                  </div>
                )}
              </div>
            </div>

            {/* Tùy chỉnh (Settings) */}
            <div className="space-y-3 pt-3 border-t border-gray-100">
              <label className="flex items-center gap-3 p-3 bg-white/60 rounded-xl border border-gray-100 cursor-pointer hover:bg-white transition-colors">
                <input type="checkbox" name="allow_comments" defaultChecked className="w-4 h-4 text-indigo-600 rounded focus:ring-indigo-500 border-gray-300" />
                <div>
                  <p className="text-xs font-bold text-gray-800">Cho phép bình luận</p>
                  <p className="text-[11px] text-gray-500">Độc giả có thể bình luận dưới bài đọc</p>
                </div>
              </label>

              <label className="flex items-center gap-3 p-3 bg-white/60 rounded-xl border border-gray-100 cursor-pointer hover:bg-white transition-colors">
                <input type="checkbox" name="is_hidden" className="w-4 h-4 text-indigo-600 rounded focus:ring-indigo-500 border-gray-300" />
                <div>
                  <p className="text-xs font-bold text-gray-800">Ẩn bài học</p>
                  <p className="text-[11px] text-gray-500">Chỉ người có liên kết trực tiếp mới có thể nghe</p>
                </div>
              </label>

              <label className="flex items-center gap-3 p-3 bg-amber-50/60 rounded-xl border border-amber-100 cursor-pointer hover:bg-amber-100/50 transition-colors">
                <input type="checkbox" name="is_seek_disabled" className="w-4 h-4 text-amber-600 rounded focus:ring-amber-500 border-gray-300" />
                <div>
                  <p className="text-xs font-extrabold text-amber-900 flex items-center gap-1">
                    🚫 Không cho phép tua bài đọc (Disable Seeking)
                  </p>
                  <p className="text-[11px] text-amber-700">Khóa thanh kéo tiến trình và cấm tua tới để đảm bảo Hội viên nghe trọn vẹn</p>
                </div>
              </label>

              {/* TỰ ĐỘNG GÁN VÀO LỘ TRÌNH CỘNG ĐỒNG */}
              <div className="p-3 bg-indigo-50/60 rounded-xl border border-indigo-100 space-y-2">
                <label className="flex items-center gap-3 cursor-pointer">
                  <input
                    type="checkbox"
                    checked={addToCommunityMission}
                    onChange={(e) => setAddToCommunityMission(e.target.checked)}
                    className="w-4 h-4 text-indigo-600 rounded focus:ring-indigo-500 border-gray-300"
                  />
                  <div>
                    <p className="text-xs font-extrabold text-indigo-900 flex items-center gap-1">
                      🏆 Tự động giao làm Chặng Lộ Trình Cộng Đồng
                    </p>
                    <p className="text-[11px] text-indigo-700">Tự động gắn bài đọc vào sơ đồ Lộ trình thi đua của Kênh</p>
                  </div>
                </label>

                {addToCommunityMission && (
                  <div className="pt-2 border-t border-indigo-100">
                    <label className="block text-[11px] font-bold text-indigo-900 mb-1">Gán Vào Lộ Trình Nào? *</label>
                    <select
                      value={selectedRoadmapId}
                      onChange={(e) => setSelectedRoadmapId(e.target.value)}
                      className="w-full px-3 py-2 text-xs rounded-xl border border-indigo-200 bg-white font-bold text-gray-800 focus:ring-2 focus:ring-indigo-500"
                    >
                      <option value="" disabled>-- Chọn Lộ trình bắt buộc --</option>
                      {roadmaps.map((r) => (
                        <option key={r.id} value={r.id}>
                          🗺️ Lộ trình: {r.title}
                        </option>
                      ))}
                    </select>
                  </div>
                )}
              </div>
            </div>

            {/* Submit Button */}
            <button type="submit" disabled={loading}
              className="w-full flex items-center justify-center gap-2 px-4 py-3.5 rounded-2xl text-white font-extrabold text-xs transition-all disabled:opacity-60 hover:scale-[1.01] active:scale-[0.99] cursor-pointer shadow-lg"
              style={{ background: loading ? "#94a3b8" : "linear-gradient(135deg, #6366f1, #4f46e5)" }}>
              {loading ? <Loader2 className="w-4 h-4 animate-spin" /> : <Upload className="w-4 h-4" />}
              {loading ? "Đang đăng bài..." : "Đăng bài & Gửi duyệt"}
            </button>
          </div>

          {/* CỘT PHẢI (LG:COL-SPAN-7): QUẢN LÝ BÀI KIỂM TRA TRẮC NGHIỆM & MỐC THỜI GIAN STUDIO */}
          <div className="lg:col-span-7 space-y-6">
            <div className="p-6 rounded-3xl bg-white shadow-lg border border-indigo-100 space-y-5">
              <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 border-b border-gray-100 pb-4">
                <label className="flex items-center gap-3 cursor-pointer">
                  <input type="checkbox" checked={hasQuiz} onChange={(e) => setHasQuiz(e.target.checked)}
                    className="w-5 h-5 text-indigo-600 rounded focus:ring-indigo-500 border-gray-300" />
                  <div>
                    <h3 className="text-sm font-extrabold text-gray-900 flex items-center gap-2">
                      <HelpCircle className="w-4 h-4 text-indigo-600" /> Bài Kiểm Tra Trắc Nghiệm Đính Kèm
                    </h3>
                    <p className="text-[11px] text-gray-500">Học viên sẽ làm trắc nghiệm tại các mốc thời gian cài đặt</p>
                  </div>
                </label>

                {hasQuiz && (
                  <div className="flex items-center gap-2">
                    <button type="button" onClick={downloadExcelTemplate}
                      className="inline-flex items-center gap-1 px-3 py-1.5 text-xs font-bold text-indigo-600 bg-indigo-50 border border-indigo-100 rounded-xl hover:bg-indigo-100 transition-all">
                      <Download className="w-3.5 h-3.5" /> File Mẫu Excel
                    </button>
                    <button type="button" onClick={() => document.getElementById("quiz-file-input")?.click()}
                      className="inline-flex items-center gap-1 px-3 py-1.5 text-xs font-bold text-white bg-indigo-600 rounded-xl hover:bg-indigo-700 transition-all shadow-sm">
                      <Upload className="w-3.5 h-3.5" /> Nộp Excel (.xlsx)
                    </button>
                    <input id="quiz-file-input" type="file" accept=".xlsx,.xls" className="hidden" onChange={handleFileUpload} />
                  </div>
                )}
              </div>

              {hasQuiz && (
                <div className="space-y-4 animate-fade-in">
                  {/* TÙY CHỌN TỰ ĐỘNG CHUYỂN MỐC / BỎ QUA TRẮC NGHIỆM (TỐI ƯU KHIẾM THỊ) */}
                  <label className="flex items-center gap-3 p-3.5 bg-emerald-50/70 rounded-2xl border border-emerald-200/80 cursor-pointer hover:bg-emerald-100/60 transition-colors shadow-2xs">
                    <input
                      type="checkbox"
                      name="allow_skip_quiz"
                      checked={allowSkipQuiz}
                      onChange={(e) => setAllowSkipQuiz(e.target.checked)}
                      className="w-4 h-4 text-emerald-600 rounded focus:ring-emerald-500 border-gray-300 cursor-pointer"
                    />
                    <div>
                      <p className="text-xs font-extrabold text-emerald-950 flex items-center gap-1">
                        Cho phép bỏ qua trắc nghiệm
                      </p>
                      <p className="text-[11px] text-emerald-700">Nếu bỏ chọn: Bắt buộc học viên phải chọn đáp án mới cho phát tiếp</p>
                    </div>
                  </label>

                  {/* KHUNG TẠO MỐC THỜI GIAN & GÁN CỤM CÂU HỎI VÀO MỐC */}
                  <div className="p-5 rounded-2xl bg-gradient-to-br from-indigo-900 via-indigo-800 to-slate-900 text-white space-y-4 shadow-md">
                    <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2 border-b border-white/10 pb-3">
                      <div>
                        <h4 className="text-xs font-extrabold text-white flex items-center gap-2">
                          <Clock className="w-4 h-4 text-amber-300" /> Tạo Mốc Thời Gian Hiển Thị Câu Hỏi
                        </h4>
                        <p className="text-[11px] text-gray-300 mt-0.5">
                          Nhập mốc thời gian (VD: 01:15) để các câu hỏi xuất hiện khi học viên nghe đến thời điểm này
                        </p>
                      </div>
                      <span className="text-[11px] font-mono text-emerald-400 font-bold bg-white/10 px-2.5 py-0.5 rounded-lg border border-white/10">
                        {quizQuestions.length} câu hỏi • {assignedCount} đã có mốc
                      </span>
                    </div>

                    <div className="flex flex-col md:flex-row items-center justify-between gap-3 bg-white/10 p-3.5 rounded-xl border border-white/10">
                      {/* Bộ chọn Giờ - Phút - Giây trực quan */}
                      <div className="flex items-center gap-2 flex-wrap text-xs">
                        <span className="font-bold text-amber-300">Thời gian mốc:</span>

                        <div className="flex items-center gap-1.5 bg-white px-2.5 py-1.5 rounded-xl text-slate-900 shadow-2xs">
                          <div className="flex items-center gap-1">
                            <input
                              type="number"
                              min={0}
                              max={23}
                              value={inputHours}
                              onChange={(e) => setInputHours(Math.max(0, parseInt(e.target.value, 10) || 0))}
                              className="w-10 px-1 py-0.5 text-xs font-mono font-bold text-indigo-900 bg-indigo-50 rounded border border-indigo-200 text-center outline-none"
                            />
                            <span className="text-[11px] font-bold text-gray-600">Giờ</span>
                          </div>

                          <span className="font-extrabold text-gray-400">:</span>

                          <div className="flex items-center gap-1">
                            <input
                              type="number"
                              min={0}
                              max={59}
                              value={inputMinutes}
                              onChange={(e) => setInputMinutes(Math.max(0, Math.min(59, parseInt(e.target.value, 10) || 0)))}
                              className="w-10 px-1 py-0.5 text-xs font-mono font-bold text-indigo-900 bg-indigo-50 rounded border border-indigo-200 text-center outline-none"
                            />
                            <span className="text-[11px] font-bold text-gray-600">Phút</span>
                          </div>

                          <span className="font-extrabold text-gray-400">:</span>

                          <div className="flex items-center gap-1">
                            <input
                              type="number"
                              min={0}
                              max={59}
                              value={inputSeconds}
                              onChange={(e) => setInputSeconds(Math.max(0, Math.min(59, parseInt(e.target.value, 10) || 0)))}
                              className="w-10 px-1 py-0.5 text-xs font-mono font-bold text-indigo-900 bg-indigo-50 rounded border border-indigo-200 text-center outline-none"
                            />
                            <span className="text-[11px] font-bold text-gray-600">Giây</span>
                          </div>
                        </div>

                        <span className="text-xs text-emerald-300 font-mono font-bold">
                          (= {formatSec(currentCalculatedSec)})
                        </span>
                      </div>

                      <button
                        type="button"
                        onClick={handleCreateCheckpointSlot}
                        className="w-full md:w-auto px-4 py-2 bg-emerald-500 hover:bg-emerald-400 text-slate-950 text-xs font-extrabold rounded-xl transition-all shadow-md flex items-center justify-center gap-1.5 whitespace-nowrap cursor-pointer"
                      >
                        <Plus className="w-4 h-4" /> 📌 Tạo Mốc {formatSec(currentCalculatedSec)}
                      </button>
                    </div>

                    {/* Phím bấm chọn mốc thời gian nhanh */}
                    <div className="flex flex-wrap items-center gap-2 pt-1">
                      <span className="text-[11px] text-gray-300 font-bold">Gợi ý mốc nhanh:</span>
                      {[
                        { label: "+15s", h: 0, m: 0, s: 15 },
                        { label: "+30s", h: 0, m: 0, s: 30 },
                        { label: "+1 Phút", h: 0, m: 1, s: 0 },
                        { label: "+5 Phút", h: 0, m: 5, s: 0 },
                        { label: "+1 Giờ", h: 1, m: 0, s: 0 },
                      ].map((preset, pIdx) => (
                        <button
                          key={pIdx}
                          type="button"
                          onClick={() => {
                            setInputHours(preset.h);
                            setInputMinutes(preset.m);
                            setInputSeconds(preset.s);
                          }}
                          className="px-2.5 py-1 bg-white/10 hover:bg-white/20 text-gray-200 rounded-lg text-[11px] font-bold transition-all border border-white/10 cursor-pointer"
                        >
                          {preset.label}
                        </button>
                      ))}
                    </div>

                    {/* DANH SÁCH THẺ MỐC THỜI GIAN VỚI NÚT NỘP EXCEL TRỰC TIẾP VÀO MỐC */}
                    {(() => {
                      const checkpointsMap = new Map<number, QuizQuestionInput[]>();

                      // 1. Nạp tất cả các mốc đã tạo từ state createdCheckpoints
                      createdCheckpoints.forEach((sec) => {
                        if (!checkpointsMap.has(sec)) {
                          checkpointsMap.set(sec, []);
                        }
                      });

                      // 2. Gán các câu hỏi hiện có vào mốc tương ứng
                      quizQuestions.forEach((q) => {
                        if (typeof q.timestamp_seconds === "number" && q.timestamp_seconds > 0) {
                          const list = checkpointsMap.get(q.timestamp_seconds) || [];
                          list.push(q);
                          checkpointsMap.set(q.timestamp_seconds, list);
                        }
                      });

                      const uniqueCheckpoints = Array.from(checkpointsMap.entries()).sort((a, b) => a[0] - b[0]);

                      return (
                        <div className="pt-2 space-y-3 border-t border-white/10">
                          <div className="flex items-center justify-between">
                            <p className="text-[11px] font-extrabold text-amber-300 uppercase tracking-wider">
                              Mốc thời gian đã khởi tạo ({uniqueCheckpoints.length} mốc):
                            </p>
                          </div>

                          <input
                            id="quiz-file-input-for-checkpoint"
                            type="file"
                            accept=".xlsx,.xls"
                            className="hidden"
                            onChange={handleFileUploadForCheckpointChange}
                          />

                          {uniqueCheckpoints.length === 0 ? (
                            <p className="text-xs text-gray-400 italic">
                              Chưa có mốc thời gian nào. Chọn Giờ - Phút - Giây ở trên rồi bấm <strong>"Tạo Mốc"</strong>.
                            </p>
                          ) : (
                            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                              {uniqueCheckpoints.map(([sec, qList], cIdx) => (
                                <div
                                  key={sec}
                                  className="p-3.5 rounded-xl bg-white/10 border border-white/15 space-y-2.5 hover:bg-white/15 transition-all shadow-xs"
                                >
                                  <div className="flex items-center justify-between border-b border-white/10 pb-2">
                                    <span className="text-xs font-extrabold text-emerald-300 font-mono flex items-center gap-1.5">
                                      ⏱️ Mốc #{cIdx + 1}: <strong className="text-white text-sm">{formatSec(sec)}</strong>
                                    </span>
                                    <span className="text-[10px] font-bold bg-amber-400 text-slate-950 px-2 py-0.5 rounded-full">
                                      {qList.length} câu hỏi
                                    </span>
                                  </div>

                                  <div className="flex items-center gap-1.5 flex-wrap">
                                    <button
                                      type="button"
                                      onClick={() => handleExcelFileUploadForCheckpoint(sec)}
                                      className="px-2.5 py-1 bg-indigo-500 hover:bg-indigo-400 text-white rounded-lg text-[11px] font-bold transition-all flex items-center gap-1 shadow-xs cursor-pointer"
                                      title="Nộp tệp Excel chứa các câu hỏi trực tiếp vào mốc này"
                                    >
                                      <Upload className="w-3 h-3" /> 📥 Nộp Excel mốc {formatSec(sec)}
                                    </button>

                                    <button
                                      type="button"
                                      onClick={() => {
                                        setQuizQuestions((prev) => [
                                          ...prev,
                                          {
                                            question_text: "",
                                            options: ["", "", "", ""],
                                            correct_option_index: 0,
                                            timestamp_seconds: sec,
                                          },
                                        ]);
                                        setExpandedQuestionIdx(quizQuestions.length);
                                      }}
                                      className="px-2 py-1 bg-white/15 hover:bg-white/25 text-gray-200 rounded-lg text-[11px] font-bold transition-all flex items-center gap-1 cursor-pointer"
                                    >
                                      <Plus className="w-3 h-3" /> Thêm câu
                                    </button>

                                    <button
                                      type="button"
                                      onClick={() => handleDeleteCheckpointSlot(sec)}
                                      className="p-1 text-gray-400 hover:text-red-400 transition-colors ml-auto cursor-pointer"
                                      title="Xóa mốc và tất cả câu hỏi thuộc mốc này"
                                    >
                                      <Trash2 className="w-3.5 h-3.5" />
                                    </button>
                                  </div>
                                </div>
                              ))}
                            </div>
                          )}
                        </div>
                      );
                    })()}
                  </div>

                  {/* BỘ LỌC VÀ TÌM KIẾM CÂU HỎI */}
                  {quizQuestions.length > 0 && (
                    <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 bg-gray-50 p-3 rounded-2xl border border-gray-100">
                      <div className="flex items-center gap-1 bg-white p-1 rounded-xl border border-gray-200 text-xs">
                        <button
                          type="button"
                          onClick={() => setFilterMode("all")}
                          className={`px-3 py-1 rounded-lg font-bold transition-all ${filterMode === "all" ? "bg-indigo-600 text-white shadow-xs" : "text-gray-600 hover:text-gray-900"}`}
                        >
                          Tất cả ({quizQuestions.length})
                        </button>
                        <button
                          type="button"
                          onClick={() => setFilterMode("assigned")}
                          className={`px-3 py-1 rounded-lg font-bold transition-all ${filterMode === "assigned" ? "bg-emerald-600 text-white shadow-xs" : "text-gray-600 hover:text-gray-900"}`}
                        >
                          Đã gán mốc ({assignedCount})
                        </button>
                        <button
                          type="button"
                          onClick={() => setFilterMode("unassigned")}
                          className={`px-3 py-1 rounded-lg font-bold transition-all ${filterMode === "unassigned" ? "bg-amber-500 text-white shadow-xs" : "text-gray-600 hover:text-gray-900"}`}
                        >
                          Chưa gán ({quizQuestions.length - assignedCount})
                        </button>
                      </div>

                      <div className="relative flex-1 max-w-xs">
                        <Search className="w-3.5 h-3.5 text-gray-400 absolute left-3 top-1/2 -translate-y-1/2" />
                        <input
                          type="text"
                          value={searchQuery}
                          onChange={(e) => setSearchQuery(e.target.value)}
                          placeholder="Tìm câu hỏi..."
                          className="w-full pl-8 pr-3 py-1.5 text-xs bg-white rounded-xl border border-gray-200 outline-none focus:border-indigo-500"
                        />
                      </div>
                    </div>
                  )}

                  {/* DANH SÁCH CÂU HỎI THU GỌN (COMPACT SCROLLABLE LIST - KHÔNG KÉO DÀI GIAO DIỆN) */}
                  <div className="space-y-3 max-h-[520px] overflow-y-auto pr-1 scrollbar-thin">
                    {quizQuestions.length === 0 ? (
                      <div className="text-center py-12 bg-gray-50 rounded-3xl border border-dashed border-gray-200 text-gray-400 text-xs space-y-2">
                        <HelpCircle className="w-10 h-10 text-indigo-300 mx-auto" />
                        <p className="font-bold text-gray-700">Chưa có câu hỏi trắc nghiệm nào</p>
                        <p className="text-[11px] text-gray-400">
                          Nhấn <strong>"Thêm câu hỏi thủ công"</strong> hoặc <strong>"Nộp Excel"</strong> để bắt đầu.
                        </p>
                      </div>
                    ) : filteredQuestions.length === 0 ? (
                      <div className="text-center py-8 text-gray-400 text-xs font-bold">
                        Không tìm thấy câu hỏi nào phù hợp với bộ lọc.
                      </div>
                    ) : (
                      filteredQuestions.map((q: any) => {
                        const originalIdx = q.originalIdx;
                        const isExpanded = expandedQuestionIdx === originalIdx;
                        const isAssigned = typeof q.timestamp_seconds === "number" && q.timestamp_seconds > 0;

                        return (
                          <div
                            key={originalIdx}
                            className={`p-4 rounded-2xl border transition-all space-y-3 ${isExpanded
                              ? "bg-white border-indigo-200 shadow-md ring-2 ring-indigo-500/10"
                              : "bg-gray-50/70 border-gray-200 hover:border-indigo-200"
                              }`}
                          >
                            {/* Header Thu Gọn / Mở Rộng */}
                            <div className="flex items-center justify-between gap-2 border-b border-gray-100 pb-2">
                              <div
                                onClick={() => setExpandedQuestionIdx(isExpanded ? null : originalIdx)}
                                className="flex items-center gap-2 cursor-pointer flex-1 min-w-0"
                              >
                                <span className="w-6 h-6 rounded-full bg-indigo-100 text-indigo-700 text-xs font-extrabold flex items-center justify-center flex-shrink-0">
                                  {originalIdx + 1}
                                </span>
                                <span className="font-bold text-xs text-gray-900 truncate">
                                  {q.question_text || `Câu hỏi ${originalIdx + 1} (Chưa nhập nội dung)`}
                                </span>
                              </div>

                              {/* Ô Nhập Mốc Thời Gian Trực Tiếp (Định dạng 00:00:00 Giờ:Phút:Giây & Chọn mốc) */}
                              <div className="flex items-center gap-2 flex-shrink-0">
                                <QuestionTimeInput
                                  value={q.timestamp_seconds}
                                  onChange={(secVal) => handleTimestampChange(originalIdx, secVal)}
                                  audioDurationSec={audioDurationSec}
                                  createdCheckpoints={createdCheckpoints}
                                  formatSec={formatSec}
                                  showToast={showToast}
                                />

                                <button
                                  type="button"
                                  onClick={() => setExpandedQuestionIdx(isExpanded ? null : originalIdx)}
                                  className="p-1 text-gray-400 hover:text-gray-700 rounded-md transition-colors"
                                >
                                  {isExpanded ? <ChevronUp className="w-4 h-4" /> : <ChevronDown className="w-4 h-4" />}
                                </button>

                                <button
                                  type="button"
                                  onClick={() => handleRemoveQuestion(originalIdx)}
                                  className="p-1 text-gray-400 hover:text-red-600 rounded-md transition-colors"
                                  title="Xóa câu hỏi này"
                                >
                                  <Trash2 className="w-4 h-4" />
                                </button>
                              </div>
                            </div>

                            {/* Body Mở Rộng Chi Tiết Để Soạn Thảo */}
                            {isExpanded && (
                              <div className="space-y-3 pt-1 animate-fade-in">
                                <div>
                                  <label className="block text-[11px] font-bold text-gray-700 mb-1">Nội dung câu hỏi:</label>
                                  <input
                                    type="text"
                                    value={q.question_text}
                                    onChange={(e) => handleQuestionFieldChange(originalIdx, e.target.value)}
                                    placeholder="Nhập nội dung câu hỏi trắc nghiệm..."
                                    className="w-full px-3 py-2 text-xs rounded-xl border border-gray-200 focus:outline-none focus:ring-1 focus:ring-indigo-500 bg-white"
                                  />
                                </div>

                                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                                  {q.options.map((opt: string, optIdx: number) => (
                                    <div key={optIdx} className="flex items-center gap-1.5">
                                      <span className="text-xs font-bold text-gray-500 w-4">{String.fromCharCode(65 + optIdx)}</span>
                                      <input
                                        type="text"
                                        value={opt}
                                        onChange={(e) => handleOptionFieldChange(originalIdx, optIdx, e.target.value)}
                                        placeholder={`Lựa chọn ${optIdx + 1}...`}
                                        className="w-full px-3 py-1.5 text-xs rounded-xl border border-gray-200 focus:outline-none focus:ring-1 focus:ring-indigo-500 bg-white"
                                      />
                                    </div>
                                  ))}
                                </div>

                                <div className="flex items-center justify-between pt-1">
                                  <div className="flex items-center gap-3">
                                    <label className="text-xs font-bold text-gray-700">Đáp án đúng:</label>
                                    <div className="flex gap-2">
                                      {q.options.map((_: any, optIdx: number) => (
                                        <label key={optIdx} className="inline-flex items-center gap-1 cursor-pointer">
                                          <input
                                            type="radio"
                                            name={`correct_${originalIdx}`}
                                            checked={q.correct_option_index === optIdx}
                                            onChange={() => handleCorrectOptionChange(originalIdx, optIdx)}
                                            className="w-3.5 h-3.5 text-indigo-600 focus:ring-indigo-500"
                                          />
                                          <span className="text-xs font-bold text-gray-700">{String.fromCharCode(65 + optIdx)}</span>
                                        </label>
                                      ))}
                                    </div>
                                  </div>

                                  <span className={`text-[10px] font-bold px-2 py-0.5 rounded-md ${isAssigned ? "bg-emerald-100 text-emerald-700" : "bg-amber-100 text-amber-800"}`}>
                                    {isAssigned ? `✓ Mốc ${formatSec(q.timestamp_seconds)}` : "⚠️ Chưa gán mốc"}
                                  </span>
                                </div>
                              </div>
                            )}
                          </div>
                        );
                      })
                    )}
                  </div>

                  <button
                    type="button"
                    onClick={handleAddQuestion}
                    className="w-full flex items-center justify-center gap-1.5 py-3 bg-white border border-dashed border-indigo-300 text-indigo-600 font-extrabold text-xs rounded-2xl hover:bg-indigo-50/50 transition-all shadow-sm cursor-pointer"
                  >
                    <Plus className="w-4 h-4" /> Thêm câu hỏi thủ công mới
                  </button>
                </div>
              )}
            </div>
          </div>

        </div>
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

/** Component hỗ trợ nhập mốc thời gian dạng 00:00:00 (Giờ:Phút:Giây) chỉ nhập số, không cần bấm dấu : */
function QuestionTimeInput({
  value,
  onChange,
  audioDurationSec,
  createdCheckpoints,
  formatSec,
  showToast,
}: {
  value: number | null | undefined;
  onChange: (sec: number | null) => void;
  audioDurationSec: number;
  createdCheckpoints: number[];
  formatSec: (sec?: number | null, forceHHMMSS?: boolean) => string;
  showToast: (type: any, msg: string) => void;
}) {
  const getHMS = (secVal: number | null | undefined) => {
    if (typeof secVal !== "number" || isNaN(secVal) || secVal <= 0) {
      return { h: "00", m: "00", s: "00" };
    }
    const h = Math.floor(secVal / 3600);
    const m = Math.floor((secVal % 3600) / 60);
    const s = Math.floor(secVal % 60);
    return {
      h: h.toString().padStart(2, "0"),
      m: m.toString().padStart(2, "0"),
      s: s.toString().padStart(2, "0"),
    };
  };

  const initialHMS = getHMS(value);
  const [hoursStr, setHoursStr] = useState(initialHMS.h);
  const [minsStr, setMinsStr] = useState(initialHMS.m);
  const [secsStr, setSecsStr] = useState(initialHMS.s);

  useEffect(() => {
    const hms = getHMS(value);
    setHoursStr(hms.h);
    setMinsStr(hms.m);
    setSecsStr(hms.s);
  }, [value]);

  const hourRef = useRef<HTMLInputElement>(null);
  const minRef = useRef<HTMLInputElement>(null);
  const secRef = useRef<HTMLInputElement>(null);

  const commitTime = (hValStr: string, mValStr: string, sValStr: string) => {
    let h = parseInt(hValStr, 10) || 0;
    let m = parseInt(mValStr, 10) || 0;
    let s = parseInt(sValStr, 10) || 0;

    if (m > 59) m = 59;
    if (s > 59) s = 59;
    if (h < 0) h = 0;

    let totalSec = h * 3600 + m * 60 + s;

    if (totalSec > 0 && audioDurationSec > 0 && totalSec > audioDurationSec) {
      showToast(
        "warning",
        `⚠️ Mốc thời gian (${formatSec(totalSec, true)}) vượt quá độ dài bài audio (${formatSec(audioDurationSec, true)}). Đã tự động điều chỉnh về mốc ${formatSec(audioDurationSec, true)} (cuối bài audio)!`
      );
      totalSec = audioDurationSec;
    }

    if (totalSec > 0) {
      const clamped = getHMS(totalSec);
      setHoursStr(clamped.h);
      setMinsStr(clamped.m);
      setSecsStr(clamped.s);
      onChange(totalSec);
    } else {
      setHoursStr("00");
      setMinsStr("00");
      setSecsStr("00");
      onChange(null);
    }
  };

  const handleHoursChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const clean = e.target.value.replace(/[^0-9]/g, "").slice(0, 2);
    setHoursStr(clean);
    if (clean.length === 2) {
      minRef.current?.focus();
      minRef.current?.select();
    }
  };

  const handleMinsChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    let clean = e.target.value.replace(/[^0-9]/g, "").slice(0, 2);
    let num = parseInt(clean, 10) || 0;
    if (num > 59) clean = "59";
    setMinsStr(clean);
    if (clean.length === 2) {
      secRef.current?.focus();
      secRef.current?.select();
    }
  };

  const handleSecsChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    let clean = e.target.value.replace(/[^0-9]/g, "").slice(0, 2);
    let num = parseInt(clean, 10) || 0;
    if (num > 59) clean = "59";
    setSecsStr(clean);
  };

  return (
    <div className="flex items-center gap-2 flex-wrap">
      <div className="flex items-center gap-1 bg-indigo-50/90 px-2.5 py-1.5 rounded-xl border border-indigo-200 shadow-2xs focus-within:ring-2 focus-within:ring-indigo-500 transition-all">
        {/* Chỉ giữ biểu tượng đồng hồ (xóa chữ Mốc) */}
        <Clock className="w-4 h-4 text-indigo-600 flex-shrink-0" />

        {/* Định dạng 00:00:00 - Tăng kích thước chữ số thời gian (text-sm font-extrabold) */}
        <div className="flex items-center gap-0.5 font-mono text-sm font-extrabold text-indigo-950">
          <input
            ref={hourRef}
            type="text"
            inputMode="numeric"
            value={hoursStr}
            onChange={handleHoursChange}
            onBlur={() => commitTime(hoursStr, minsStr, secsStr)}
            onFocus={(e) => e.target.select()}
            placeholder="00"
            maxLength={2}
            className="w-7 text-center bg-white rounded border border-indigo-200 outline-none text-sm font-mono font-extrabold text-indigo-900 focus:border-indigo-600 focus:bg-indigo-100/50 py-0.5"
            title="Giờ (00-23)"
          />
          <span className="font-extrabold text-indigo-500 text-sm mx-0.5">:</span>

          <input
            ref={minRef}
            type="text"
            inputMode="numeric"
            value={minsStr}
            onChange={handleMinsChange}
            onBlur={() => commitTime(hoursStr, minsStr, secsStr)}
            onFocus={(e) => e.target.select()}
            onKeyDown={(e) => {
              if (e.key === "Backspace" && minsStr === "") {
                hourRef.current?.focus();
              }
            }}
            placeholder="00"
            maxLength={2}
            className="w-7 text-center bg-white rounded border border-indigo-200 outline-none text-sm font-mono font-extrabold text-indigo-900 focus:border-indigo-600 focus:bg-indigo-100/50 py-0.5"
            title="Phút (00-59)"
          />
          <span className="font-extrabold text-indigo-500 text-sm mx-0.5">:</span>

          <input
            ref={secRef}
            type="text"
            inputMode="numeric"
            value={secsStr}
            onChange={handleSecsChange}
            onBlur={() => commitTime(hoursStr, minsStr, secsStr)}
            onFocus={(e) => e.target.select()}
            onKeyDown={(e) => {
              if (e.key === "Backspace" && secsStr === "") {
                minRef.current?.focus();
              }
              if (e.key === "Enter") {
                e.preventDefault();
                commitTime(hoursStr, minsStr, secsStr);
              }
            }}
            placeholder="00"
            maxLength={2}
            className="w-7 text-center bg-white rounded border border-indigo-200 outline-none text-sm font-mono font-extrabold text-indigo-900 focus:border-indigo-600 focus:bg-indigo-100/50 py-0.5"
            title="Giây (00-59)"
          />
        </div>
      </div>

      {createdCheckpoints.length > 0 && (
        <select
          value={typeof value === "number" && createdCheckpoints.includes(value) ? value : ""}
          onChange={(e) => {
            const val = e.target.value ? Number(e.target.value) : null;
            if (val !== null) {
              const hms = getHMS(val);
              commitTime(hms.h, hms.m, hms.s);
            } else {
              commitTime("00", "00", "00");
            }
          }}
          className="px-2.5 py-1.5 text-xs font-bold text-gray-700 bg-white rounded-xl border border-gray-200 outline-none focus:ring-2 focus:ring-indigo-500 cursor-pointer"
        >
          <option value="">-- Chọn mốc có sẵn --</option>
          {createdCheckpoints.map((sec) => (
            <option key={sec} value={sec}>
              📍 Mốc {formatSec(sec, true)}
            </option>
          ))}
        </select>
      )}
    </div>
  );
}


