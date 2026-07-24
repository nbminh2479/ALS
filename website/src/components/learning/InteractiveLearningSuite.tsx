"use client";

import { useState, useEffect, useRef } from "react";
import { createClient } from "@/lib/supabase/client";
import {
  BookOpen,
  Bot,
  Bookmark,
  Send,
  Sparkles,
  HelpCircle,
  Clock,
  Trash2,
  Plus,
  Target,
  CheckCircle2,
  XCircle,
  Loader2,
  FileSpreadsheet,
  SlidersHorizontal,
  FolderPlus,
  Play,
  Layers,
  Database,
  Edit3,
  ChevronRight,
  Award,
  RefreshCw,
} from "lucide-react";
import * as XLSX from "xlsx";
import { useToast } from "@/components/ui/Toast";

interface TranscriptLine {
  time: number;
  text: string;
}

interface QuizQuestion {
  id: string;
  question_text: string;
  options: string[];
  correct_option_index: number;
  timestamp_seconds?: number;
}

interface NoteItem {
  id: string;
  time: number;
  timeStr: string;
  text: string;
  createdAt: string;
}

interface AudioSegmentSlot {
  id: string;
  title: string;
  startTime: number;
  endTime: number;
}

interface InteractiveLearningSuiteProps {
  lessonId: string;
  lessonTitle: string;
  lessonDescription: string;
  currentTime: number;
  duration: number;
  audioRef: React.RefObject<HTMLAudioElement | null>;
  onSeek: (seconds: number) => void;
  quizQuestions: QuizQuestion[];
}

export default function InteractiveLearningSuite({
  lessonId,
  lessonTitle,
  lessonDescription,
  currentTime,
  duration,
  audioRef,
  onSeek,
  quizQuestions: initialQuizQuestions,
}: InteractiveLearningSuiteProps) {
  const supabase = createClient();
  const { showToast } = useToast();
  const fileInputRef = useRef<HTMLInputElement | null>(null);

  const [activeTab, setActiveTab] = useState<"transcript" | "notes" | "aitutor" | "quiz">("transcript");

  // --- 1. STATE BÀI ĐỌC PHỤ ĐỀ TRANSCRIPT ---
  const [transcriptLines, setTranscriptLines] = useState<TranscriptLine[]>([]);

  useEffect(() => {
    if (lessonDescription) {
      const sentences = lessonDescription
        .split(/(?<=[.?!])\s+/)
        .filter((s) => s.trim().length > 0);

      const calculatedDuration = duration > 0 ? duration : 180;
      const step = calculatedDuration / Math.max(sentences.length, 1);

      const generated = sentences.map((sent, idx) => ({
        time: Math.floor(idx * step),
        text: sent,
      }));
      setTranscriptLines(generated);
    }
  }, [lessonDescription, duration]);

  // --- 2. STATE GHI CHÚ TIMESTAMP ---
  const [notes, setNotes] = useState<NoteItem[]>([]);
  const [newNoteText, setNewNoteText] = useState("");

  useEffect(() => {
    try {
      const saved = localStorage.getItem(`als_notes_${lessonId}`);
      if (saved) setNotes(JSON.parse(saved));
    } catch (e) {
      console.error(e);
    }
  }, [lessonId]);

  const saveNote = () => {
    if (!newNoteText.trim()) return;
    const timeStr = formatSec(currentTime);

    const newNote: NoteItem = {
      id: Date.now().toString(),
      time: Math.floor(currentTime),
      timeStr,
      text: newNoteText.trim(),
      createdAt: new Date().toLocaleDateString("vi-VN"),
    };

    const updated = [newNote, ...notes];
    setNotes(updated);
    localStorage.setItem(`als_notes_${lessonId}`, JSON.stringify(updated));
    setNewNoteText("");
    showToast("success", `Đã lưu ghi chú tại mốc ${timeStr}`);
  };

  const deleteNote = (id: string) => {
    const updated = notes.filter((n) => n.id !== id);
    setNotes(updated);
    localStorage.setItem(`als_notes_${lessonId}`, JSON.stringify(updated));
  };

  // --- 3. STATE AI TUTOR ---
  const [chatMessages, setChatMessages] = useState<{ role: "user" | "ai"; content: string }[]>([
    {
      role: "ai",
      content: `Xin chào Tác giả! Tôi là Trợ lý AI. Bạn có cần tóm tắt hoặc kiểm tra lại nội dung bài học **"${lessonTitle}"** không?`,
    },
  ]);
  const [chatInput, setChatInput] = useState("");
  const [isAiReplying, setIsAiReplying] = useState(false);

  const handleSendAiMessage = async (textToSend?: string) => {
    const query = textToSend || chatInput;
    if (!query.trim() || isAiReplying) return;

    const newMessages = [...chatMessages, { role: "user" as const, content: query }];
    setChatMessages(newMessages);
    if (!textToSend) setChatInput("");
    setIsAiReplying(true);

    const timeStr = formatSec(currentTime);

    try {
      const res = await fetch("/api/lessons/ai-tutor", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          lesson_title: lessonTitle,
          lesson_description: lessonDescription,
          current_timestamp: timeStr,
          user_question: query,
          chat_history: newMessages.slice(-4),
        }),
      });

      const data = await res.json();
      if (data.reply) {
        setChatMessages((prev) => [...prev, { role: "ai", content: data.reply }]);
      } else {
        setChatMessages((prev) => [
          ...prev,
          { role: "ai", content: "Rất tiếc, Trợ lý AI gặp gián đoạn tạm thời. Bạn vui lòng thử lại nhé." },
        ]);
      }
    } catch (err) {
      setChatMessages((prev) => [
        ...prev,
        { role: "ai", content: "Không thể kết nối đến Trợ lý AI. Vui lòng kiểm tra mạng." },
      ]);
    } finally {
      setIsAiReplying(false);
    }
  };

  // --- 4. CSDL SUPABASE & QUY TRÌNH PHÂN BỔ MỐC CÂU HỎI LƯU TRỮ VĨNH VIỄN ---
  const [quizQuestions, setQuizQuestions] = useState<QuizQuestion[]>(initialQuizQuestions || []);

  const totalAudioSec = duration > 0 ? Math.floor(duration) : 180;
  const [rangeStart, setRangeStart] = useState<number>(0);
  const [rangeEnd, setRangeEnd] = useState<number>(totalAudioSec);

  // Danh sách các phân đoạn mốc thời gian đã cắt
  const [segments, setSegments] = useState<AudioSegmentSlot[]>([]);
  const [activeTargetSegment, setActiveTargetSegment] = useState<AudioSegmentSlot | null>(null);

  useEffect(() => {
    if (duration > 0 && rangeEnd === 180) {
      setRangeEnd(Math.floor(duration));
    }
  }, [duration]);

  useEffect(() => {
    setQuizQuestions(initialQuizQuestions || []);
  }, [initialQuizQuestions]);

  // Load danh sách mốc phân đoạn từ localStorage khi khởi tạo
  useEffect(() => {
    try {
      const storedKey = `als_segments_${lessonId}`;
      const saved = localStorage.getItem(storedKey);
      if (saved) {
        setSegments(JSON.parse(saved));
      }
    } catch (e) {}
  }, [lessonId]);

  // TỰ ĐỘNG PHỤC HỒI PHÂN ĐOẠN TỪ CSDL SUPABASE CHO CÁC CÂU HỎI MỒ CÔI (CHƯA THUỘC MỐC NÀO)
  useEffect(() => {
    if (!quizQuestions || quizQuestions.length === 0) return;

    // Chỉ lọc các câu hỏi chưa thuộc bất kỳ mốc phân đoạn nào đã được tạo
    const orphanQuestions = quizQuestions.filter((q) => {
      if (typeof q.timestamp_seconds !== "number" || q.timestamp_seconds < 0) return false;
      const t = q.timestamp_seconds;
      const isAlreadyCovered = segments.some((s) => t >= s.startTime && t <= s.endTime);
      return !isAlreadyCovered;
    });

    if (orphanQuestions.length === 0) return;

    const sorted = [...orphanQuestions].sort((a, b) => a.timestamp_seconds! - b.timestamp_seconds!);
    const dbSegments: AudioSegmentSlot[] = [];

    let segStart = sorted[0].timestamp_seconds!;
    let segEnd = sorted[0].timestamp_seconds!;

    for (let i = 1; i < sorted.length; i++) {
      const t = sorted[i].timestamp_seconds!;
      if (t - segEnd <= 120) {
        segEnd = t;
      } else {
        dbSegments.push({
          id: `seg_${segStart}_${segEnd}`,
          title: `Phân đoạn (${formatSec(segStart)} - ${formatSec(segEnd)})`,
          startTime: segStart,
          endTime: segEnd,
        });
        segStart = t;
        segEnd = t;
      }
    }

    dbSegments.push({
      id: `seg_${segStart}_${segEnd}`,
      title: `Phân đoạn (${formatSec(segStart)} - ${formatSec(segEnd)})`,
      startTime: segStart,
      endTime: segEnd,
    });

    setSegments((prev) => {
      const existingMap = new Set(prev.map((s) => `${s.startTime}_${s.endTime}`));
      const newFromDb = dbSegments.filter((s) => !existingMap.has(`${s.startTime}_${s.endTime}`));
      if (newFromDb.length === 0) return prev;

      const merged = [...prev, ...newFromDb];
      try {
        localStorage.setItem(`als_segments_${lessonId}`, JSON.stringify(merged));
      } catch (e) {}
      return merged;
    });
  }, [quizQuestions, lessonId, segments.length]);

  // Modal Soạn / Chỉnh sửa câu hỏi đơn lẻ
  const [showAddQuestionModal, setShowAddQuestionModal] = useState(false);
  const [editingQuestion, setEditingQuestion] = useState<QuizQuestion | null>(null);
  const [newQuestionText, setNewQuestionText] = useState("");
  const [newAns1, setNewAns1] = useState("");
  const [newAns2, setNewAns2] = useState("");
  const [newAns3, setNewAns3] = useState("");
  const [newAns4, setNewAns4] = useState("");
  const [newCorrectIdx, setNewCorrectIdx] = useState(0);
  const [isSavingQuestion, setIsSavingQuestion] = useState(false);

  // State Trải nghiệm Quiz Nối Tiếp Trong Phân Đoạn
  const [activeSegPractice, setActiveSegPractice] = useState<{
    segment: AudioSegmentSlot;
    questions: QuizQuestion[];
    currentIndex: number;
    selectedOption: number | null;
    isSubmitted: boolean;
    score: number;
  } | null>(null);

  // File Excel import state
  const [isImportingExcel, setIsImportingExcel] = useState(false);

  const formatSec = (sec: number) => {
    if (isNaN(sec) || sec < 0) return "00:00";
    const m = Math.floor(sec / 60);
    const s = Math.floor(sec % 60);
    return `${m.toString().padStart(2, "0")}:${s.toString().padStart(2, "0")}`;
  };

  const isValidUUID = (str: string) =>
    /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/.test(str);

  // BƯỚC 1 & 2: Tạo Phân Đoạn & Lưu Trữ Vĩnh Viễn
  const handleAddSegmentSlot = () => {
    if (rangeEnd <= rangeStart) {
      showToast("warning", "Mốc kết thúc phải lớn hơn mốc bắt đầu!");
      return;
    }

    const newSeg: AudioSegmentSlot = {
      id: Date.now().toString(),
      title: `Phân đoạn (${formatSec(rangeStart)} - ${formatSec(rangeEnd)})`,
      startTime: rangeStart,
      endTime: rangeEnd,
    };

    setSegments((prev) => {
      if (prev.some((s) => s.startTime === rangeStart && s.endTime === rangeEnd)) return prev;
      const updated = [...prev, newSeg];
      try {
        localStorage.setItem(`als_segments_${lessonId}`, JSON.stringify(updated));
      } catch (e) {}
      return updated;
    });

    setActiveTargetSegment(newSeg);
    showToast("success", `🎉 Đã tạo & lưu vĩnh viễn phân đoạn từ ${formatSec(rangeStart)} đến ${formatSec(rangeEnd)}!`);
  };

  // XÓA PHÂN ĐOẠN MỐC VÀ TỰ ĐỘNG XÓA TẤT CẢ CÂU HỎI THUỘC MỐC NÀY
  const handleDeleteSegment = async (segId: string) => {
    const targetSeg = segments.find((s) => s.id === segId);
    if (!targetSeg) return;

    if (
      !confirm(
        `Bạn có chắc chắn muốn xóa Phân đoạn (${formatSec(targetSeg.startTime)} - ${formatSec(targetSeg.endTime)}) cùng tất cả các câu hỏi thuộc mốc này?`
      )
    )
      return;

    const questionsInSeg = quizQuestions.filter(
      (q) =>
        typeof q.timestamp_seconds === "number" &&
        q.timestamp_seconds >= targetSeg.startTime &&
        q.timestamp_seconds <= targetSeg.endTime
    );

    const questionIdsToDelete = questionsInSeg.map((q) => q.id);
    const validUuidsToDelete = questionIdsToDelete.filter((id) => isValidUUID(id));

    try {
      if (validUuidsToDelete.length > 0) {
        const { error } = await supabase.from("quiz_questions").delete().in("id", validUuidsToDelete);
        if (error) console.error("Lỗi xóa câu hỏi trong mốc từ Supabase:", error);
      }

      setQuizQuestions((prev) => prev.filter((q) => !questionIdsToDelete.includes(q.id)));

      setSegments((prev) => {
        const updated = prev.filter((s) => s.id !== segId);
        try {
          localStorage.setItem(`als_segments_${lessonId}`, JSON.stringify(updated));
        } catch (e) {}
        return updated;
      });

      if (activeTargetSegment?.id === segId) {
        setActiveTargetSegment(null);
      }

      showToast(
        "success",
        `🗑️ Đã xóa mốc (${formatSec(targetSeg.startTime)} - ${formatSec(targetSeg.endTime)}) cùng ${questionIdsToDelete.length} câu hỏi!`
      );
    } catch (err: any) {
      showToast("error", "Lỗi khi xóa phân đoạn: " + (err.message || ""));
    }
  };

  // BƯỚC 4: Chọn 1 mốc đã cắt để Nộp File Excel vào
  const triggerExcelUploadForSegment = (seg: AudioSegmentSlot) => {
    setActiveTargetSegment(seg);
    if (fileInputRef.current) {
      fileInputRef.current.value = "";
      fileInputRef.current.click();
    }
  };

  // Xử lý nạp File Excel vào phân đoạn được chọn
  const handleExcelFileUpload = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file || !activeTargetSegment) {
      if (fileInputRef.current) fileInputRef.current.value = "";
      return;
    }

    const seg = activeTargetSegment;
    setIsImportingExcel(true);
    const reader = new FileReader();

    reader.onload = async (evt) => {
      try {
        const buffer = evt.target?.result;
        if (!buffer) throw new Error("Không thể đọc tệp Excel.");

        const wb = XLSX.read(buffer, { type: "array" });
        const wsname = wb.SheetNames[0];
        const ws = wb.Sheets[wsname];
        const rows: any[] = XLSX.utils.sheet_to_json(ws, { defval: "" });

        if (!rows || rows.length === 0) {
          showToast("warning", "Tệp Excel rỗng hoặc không chứa dữ liệu.");
          setIsImportingExcel(false);
          return;
        }

        const getRowVal = (row: Record<string, any>, possibleKeys: string[]): string => {
          const keys = Object.keys(row);
          for (const key of keys) {
            const cleanKey = key.replace(/[^a-zA-Z0-9]/g, "").toLowerCase();
            for (const p of possibleKeys) {
              const cleanP = p.replace(/[^a-zA-Z0-9]/g, "").toLowerCase();
              if (cleanKey === cleanP || cleanKey.includes(cleanP)) {
                return String(row[key] ?? "").trim();
              }
            }
          }
          return "";
        };

        const parsedQuestions: any[] = [];
        const detectedKeys = Object.keys(rows[0] || {}).join(", ");

        for (const row of rows) {
          const question = getRowVal(row, ["question", "cauhoi", "noidung"]);
          const ans1 = getRowVal(row, ["answer1", "ans1", "dapan1", "dapana", "lựa chọn 1"]);
          const ans2 = getRowVal(row, ["answer2", "ans2", "dapan2", "dapanb", "lựa chọn 2"]);
          const ans3 = getRowVal(row, ["answer3", "ans3", "dapan3", "dapanc", "lựa chọn 3"]);
          const ans4 = getRowVal(row, ["answer4", "ans4", "dapan4", "dapand", "lựa chọn 4"]);
          const correctAns = getRowVal(row, ["correctanswer", "correct", "dapandung", "đáp án đúng"]);

          if (!question || !ans1 || !ans2) continue;

          const cleanCorrect = correctAns.toLowerCase();
          const cleanAns1 = ans1.toLowerCase();
          const cleanAns2 = ans2.toLowerCase();
          const cleanAns3 = (ans3 || "").toLowerCase();
          const cleanAns4 = (ans4 || "").toLowerCase();

          let correctIdx = 0;
          if (cleanCorrect === cleanAns1 || cleanCorrect === "1" || cleanCorrect === "a" || cleanCorrect === "answer1" || cleanCorrect === "answer 1") {
            correctIdx = 0;
          } else if (cleanCorrect === cleanAns2 || cleanCorrect === "2" || cleanCorrect === "b" || cleanCorrect === "answer2" || cleanCorrect === "answer 2") {
            correctIdx = 1;
          } else if (cleanAns3 && (cleanCorrect === cleanAns3 || cleanCorrect === "3" || cleanCorrect === "c" || cleanCorrect === "answer3" || cleanCorrect === "answer 3")) {
            correctIdx = 2;
          } else if (cleanAns4 && (cleanCorrect === cleanAns4 || cleanCorrect === "4" || cleanCorrect === "d" || cleanCorrect === "answer4" || cleanCorrect === "answer 4")) {
            correctIdx = 3;
          }

          parsedQuestions.push({
            question_text: question,
            options: [ans1, ans2, ans3 || "Không có", ans4 || "Không có"],
            correct_option_index: correctIdx,
          });
        }

        if (parsedQuestions.length === 0) {
          showToast(
            "error",
            `Không đọc được câu hỏi từ Excel. Cột đọc được: [${detectedKeys}]. Tiêu đề mẫu chuẩn: Question, Answer1, Answer2, Answer3, Answer4, CorrectAnswer.`
          );
          setIsImportingExcel(false);
          return;
        }

        const count = parsedQuestions.length;
        const step = count > 1 ? (seg.endTime - seg.startTime) / (count - 1) : 0;

        const payload = parsedQuestions.map((q, i) => {
          const targetSec = count > 1 ? Math.floor(seg.startTime + i * step) : Math.floor((seg.startTime + seg.endTime) / 2);
          return {
            id: `temp_${Date.now()}_${i}`,
            lesson_id: lessonId,
            question_text: q.question_text,
            options: q.options,
            correct_option_index: q.correct_option_index,
            timestamp_seconds: targetSec,
            order_index: quizQuestions.length + i + 1,
          };
        });

        let { data, error } = await supabase
          .from("quiz_questions")
          .insert(payload.map(({ id, ...rest }) => rest))
          .select();

        if (error && (error.message.includes("timestamp_seconds") || error.code === "PGRST204")) {
          console.warn("Cột timestamp_seconds chưa có trong CSDL Supabase, thực hiện fallback tự động...");
          const cleanPayload = payload.map(({ id, timestamp_seconds, ...rest }) => rest);
          const res = await supabase.from("quiz_questions").insert(cleanPayload).select();
          data = res.data;
          error = res.error;
        }

        if (error) {
          console.error("Lỗi Supabase insert quiz_questions:", error);
          showToast("warning", "Lỗi CSDL Supabase: " + error.message);
        }

        const finalQuestionsToDisplay = (data && data.length > 0)
          ? data.map((d: any, idx: number) => ({
              ...d,
              timestamp_seconds: payload[idx]?.timestamp_seconds ?? d.timestamp_seconds,
            }))
          : payload;

        setQuizQuestions((prev) => [...prev, ...finalQuestionsToDisplay]);

        showToast(
          "success",
          `🎉 Đã nạp thành công ${finalQuestionsToDisplay.length} câu hỏi vào mốc (${formatSec(seg.startTime)} - ${formatSec(seg.endTime)})!`
        );
      } catch (err: any) {
        showToast("error", "Lỗi nạp tệp Excel: " + (err.message || ""));
      } finally {
        setIsImportingExcel(false);
        if (fileInputRef.current) fileInputRef.current.value = "";
      }
    };

    reader.readAsArrayBuffer(file);
  };

  // Mở modal tạo hoặc sửa câu hỏi
  const openEditQuestionModal = (q: QuizQuestion) => {
    setEditingQuestion(q);
    setNewQuestionText(q.question_text);
    setNewAns1(q.options[0] || "");
    setNewAns2(q.options[1] || "");
    setNewAns3(q.options[2] || "");
    setNewAns4(q.options[3] || "");
    setNewCorrectIdx(q.correct_option_index || 0);
    setShowAddQuestionModal(true);
  };

  const openCreateQuestionModalForSegment = (seg: AudioSegmentSlot) => {
    setEditingQuestion(null);
    setActiveTargetSegment(seg);
    setNewQuestionText("");
    setNewAns1("");
    setNewAns2("");
    setNewAns3("");
    setNewAns4("");
    setNewCorrectIdx(0);
    setShowAddQuestionModal(true);
  };

  // Tạo hoặc Cập nhật câu hỏi đơn lẻ
  const handleSaveOrUpdateQuestion = async () => {
    if (!newQuestionText.trim() || !newAns1.trim() || !newAns2.trim()) {
      showToast("warning", "Vui lòng nhập đầy đủ nội dung câu hỏi và ít nhất 2 đáp án A, B!");
      return;
    }

    setIsSavingQuestion(true);

    try {
      if (editingQuestion) {
        // CẬP NHẬT CÂU HỎI ĐÃ CÓ
        if (isValidUUID(editingQuestion.id)) {
          const { error } = await supabase
            .from("quiz_questions")
            .update({
              question_text: newQuestionText.trim(),
              options: [newAns1.trim(), newAns2.trim(), newAns3.trim() || "Không có", newAns4.trim() || "Không có"],
              correct_option_index: newCorrectIdx,
            })
            .eq("id", editingQuestion.id);

          if (error) throw error;
        }

        setQuizQuestions((prev) =>
          prev.map((q) =>
            q.id === editingQuestion.id
              ? {
                  ...q,
                  question_text: newQuestionText.trim(),
                  options: [newAns1.trim(), newAns2.trim(), newAns3.trim() || "Không có", newAns4.trim() || "Không có"],
                  correct_option_index: newCorrectIdx,
                }
              : q
          )
        );

        showToast("success", "🎉 Đã cập nhật thành công nội dung câu hỏi!");
      } else {
        // TẠO CÂU HỎI MỚI
        const targetSec = activeTargetSegment
          ? Math.floor((activeTargetSegment.startTime + activeTargetSegment.endTime) / 2)
          : Math.floor(currentTime);

        let { data, error } = await supabase
          .from("quiz_questions")
          .insert({
            lesson_id: lessonId,
            question_text: newQuestionText.trim(),
            options: [newAns1.trim(), newAns2.trim(), newAns3.trim() || "Không có", newAns4.trim() || "Không có"],
            correct_option_index: newCorrectIdx,
            timestamp_seconds: targetSec,
            order_index: quizQuestions.length + 1,
          })
          .select()
          .single();

        if (error && (error.message.includes("timestamp_seconds") || error.code === "PGRST204")) {
          const res = await supabase
            .from("quiz_questions")
            .insert({
              lesson_id: lessonId,
              question_text: newQuestionText.trim(),
              options: [newAns1.trim(), newAns2.trim(), newAns3.trim() || "Không có", newAns4.trim() || "Không có"],
              correct_option_index: newCorrectIdx,
              order_index: quizQuestions.length + 1,
            })
            .select()
            .single();
          data = res.data;
          error = res.error;
        }

        if (error) throw error;

        const newQ = { ...(data || {}), id: data?.id || `temp_${Date.now()}`, timestamp_seconds: targetSec };
        setQuizQuestions((prev) => [...prev, newQ]);
        showToast("success", `🎉 Đã lưu câu hỏi mới vào CSDL tại mốc ${formatSec(targetSec)}!`);
      }

      setShowAddQuestionModal(false);
      setEditingQuestion(null);
    } catch (err: any) {
      showToast("error", err.message || "Lỗi lưu thông tin câu hỏi");
    } finally {
      setIsSavingQuestion(false);
    }
  };

  // Đặt mốc thời gian đơn lẻ cho câu hỏi
  const handleAssignQuestionTimestamp = async (questionId: string, customSec?: number) => {
    const targetSec = customSec !== undefined ? customSec : Math.floor(currentTime);
    const timeStr = formatSec(targetSec);

    try {
      if (isValidUUID(questionId)) {
        const { error } = await supabase
          .from("quiz_questions")
          .update({ timestamp_seconds: targetSec })
          .eq("id", questionId);

        if (error && error.message.includes("timestamp_seconds")) {
          console.warn("Cột timestamp_seconds chưa có trong Supabase.");
        } else if (error) {
          throw error;
        }
      }

      setQuizQuestions((prev) =>
        prev.map((q) => (q.id === questionId ? { ...q, timestamp_seconds: targetSec } : q))
      );

      showToast("success", `📌 Đã lưu mốc thời gian ${timeStr}!`);
    } catch (err: any) {
      showToast("error", err.message || "Lỗi lưu mốc thời gian câu hỏi");
    }
  };

  // Xóa câu hỏi khỏi CSDL Supabase
  const handleDeleteQuestion = async (questionId: string) => {
    if (!confirm("Bạn có chắc chắn muốn xóa câu hỏi này?")) return;

    try {
      if (isValidUUID(questionId)) {
        const { error } = await supabase.from("quiz_questions").delete().eq("id", questionId);
        if (error) throw error;
      }

      setQuizQuestions((prev) => prev.filter((q) => q.id !== questionId));
      showToast("success", "Đã xóa câu hỏi.");
    } catch (err: any) {
      showToast("error", err.message || "Lỗi xóa câu hỏi: " + err.message);
    }
  };

  // Bắt đầu Luyện tập Quiz Nối Tiếp Trong Phân Đoạn
  const startSegmentPractice = (seg: AudioSegmentSlot) => {
    const questionsInSeg = quizQuestions.filter(
      (q) =>
        typeof q.timestamp_seconds === "number" &&
        q.timestamp_seconds >= seg.startTime &&
        q.timestamp_seconds <= seg.endTime
    );

    if (questionsInSeg.length === 0) {
      showToast("warning", "Phân đoạn này chưa có câu hỏi nào!");
      return;
    }

    onSeek(seg.startTime);
    setActiveSegPractice({
      segment: seg,
      questions: questionsInSeg,
      currentIndex: 0,
      selectedOption: null,
      isSubmitted: false,
      score: 0,
    });
  };

  const handleNextSegQuestion = () => {
    if (!activeSegPractice) return;

    if (activeSegPractice.currentIndex < activeSegPractice.questions.length - 1) {
      setActiveSegPractice((prev) =>
        prev
          ? {
              ...prev,
              currentIndex: prev.currentIndex + 1,
              selectedOption: null,
              isSubmitted: false,
            }
          : null
      );
    } else {
      showToast(
        "success",
        `🎉 Bạn đã hoàn thành xuất sắc tất cả ${activeSegPractice.questions.length} câu hỏi trong mốc này!`
      );
    }
  };

  const sortedQuestionsWithTimestamps = [...quizQuestions].sort(
    (a, b) => (a.timestamp_seconds || 0) - (b.timestamp_seconds || 0)
  );

  return (
    <div className="bg-white rounded-3xl border border-gray-100 shadow-sm overflow-hidden flex flex-col">
      {/* Tab Controls */}
      <div className="flex border-b border-gray-100 bg-gray-50/60 p-2 gap-1 overflow-x-auto scrollbar-none">
        <button
          onClick={() => setActiveTab("transcript")}
          className={`flex items-center gap-2 px-4 py-2.5 rounded-2xl text-xs font-bold transition-all whitespace-nowrap ${
            activeTab === "transcript"
              ? "bg-white text-indigo-600 shadow-sm border border-gray-100"
              : "text-gray-500 hover:text-gray-900"
          }`}
        >
          <BookOpen className="w-4 h-4 text-indigo-500" /> Phụ đề Tương tác
        </button>

        <button
          onClick={() => setActiveTab("notes")}
          className={`flex items-center gap-2 px-4 py-2.5 rounded-2xl text-xs font-bold transition-all whitespace-nowrap ${
            activeTab === "notes"
              ? "bg-white text-indigo-600 shadow-sm border border-gray-100"
              : "text-gray-500 hover:text-gray-900"
          }`}
        >
          <Bookmark className="w-4 h-4 text-indigo-500" /> Sổ tay Ghi chú ({notes.length})
        </button>

        <button
          onClick={() => setActiveTab("aitutor")}
          className={`flex items-center gap-2 px-4 py-2.5 rounded-2xl text-xs font-bold transition-all whitespace-nowrap ${
            activeTab === "aitutor"
              ? "bg-white text-indigo-600 shadow-sm border border-gray-100"
              : "text-gray-500 hover:text-gray-900"
          }`}
        >
          <Sparkles className="w-4 h-4 text-amber-500" /> Trợ lý AI Tutor
        </button>

        <button
          onClick={() => setActiveTab("quiz")}
          className={`flex items-center gap-2 px-4 py-2.5 rounded-2xl text-xs font-bold transition-all whitespace-nowrap ${
            activeTab === "quiz"
              ? "bg-white text-indigo-600 shadow-sm border border-gray-100"
              : "text-gray-500 hover:text-gray-900"
          }`}
        >
          <Target className="w-4 h-4 text-emerald-500" /> Quản Lý Phân Đoạn Mốc ({segments.length})
        </button>
      </div>

      {/* TAB 1: PHỤ ĐỀ TƯƠNG TÁC */}
      {activeTab === "transcript" && (
        <div className="p-6 space-y-4 max-h-[420px] overflow-y-auto scrollbar-thin">
          <div className="flex items-center justify-between">
            <p className="text-xs font-semibold text-gray-500 flex items-center gap-1.5">
              <Clock className="w-3.5 h-3.5 text-indigo-500" /> Click vào bất kỳ câu nào để chuyển nhanh audio tới đoạn đó
            </p>
          </div>

          {transcriptLines.length === 0 ? (
            <p className="text-xs text-gray-400 italic py-8 text-center">Chưa có bài văn bản phụ đề.</p>
          ) : (
            <div className="space-y-2.5">
              {transcriptLines.map((line, idx) => {
                const isActive =
                  currentTime >= line.time &&
                  (idx === transcriptLines.length - 1 || currentTime < transcriptLines[idx + 1].time);

                return (
                  <div
                    key={idx}
                    onClick={() => onSeek(line.time)}
                    className={`p-3.5 rounded-2xl cursor-pointer transition-all flex items-start gap-3 border ${
                      isActive
                        ? "bg-indigo-50 border-indigo-200 text-indigo-950 font-bold shadow-xs scale-[1.01]"
                        : "bg-white border-gray-100 hover:bg-gray-50 text-gray-700"
                    }`}
                  >
                    <span
                      className={`text-[11px] font-mono px-2 py-0.5 rounded-md flex-shrink-0 mt-0.5 ${
                        isActive ? "bg-indigo-600 text-white font-bold" : "bg-gray-100 text-gray-500"
                      }`}
                    >
                      {formatSec(line.time)}
                    </span>
                    <p className="text-xs leading-relaxed">{line.text}</p>
                  </div>
                );
              })}
            </div>
          )}
        </div>
      )}

      {/* TAB 2: SỔ TAY GHI CHÚ */}
      {activeTab === "notes" && (
        <div className="p-6 space-y-4 max-h-[420px] overflow-y-auto scrollbar-thin">
          <div className="flex gap-2 p-3 bg-indigo-50/50 rounded-2xl border border-indigo-100">
            <input
              type="text"
              value={newNoteText}
              onChange={(e) => setNewNoteText(e.target.value)}
              onKeyDown={(e) => e.key === "Enter" && saveNote()}
              placeholder={`Thêm ghi chú tại mốc ${formatSec(currentTime)}...`}
              className="flex-1 px-3.5 py-2 text-xs rounded-xl border border-gray-200 bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500"
            />
            <button
              onClick={saveNote}
              disabled={!newNoteText.trim()}
              className="px-4 py-2 bg-indigo-600 text-white rounded-xl text-xs font-bold hover:bg-indigo-700 disabled:opacity-50 transition-all flex items-center gap-1 shadow-xs"
            >
              <Plus className="w-4 h-4" /> 📌 Đánh dấu ({formatSec(currentTime)})
            </button>
          </div>

          {notes.length === 0 ? (
            <div className="text-center py-8 text-gray-400 text-xs">
              <Bookmark className="w-8 h-8 text-gray-200 mx-auto mb-2" />
              Chưa có ghi chú nào. Bấm "📌 Đánh dấu" để ghi lại thời điểm ý tưởng trong bài đọc.
            </div>
          ) : (
            <div className="space-y-3">
              {notes.map((n) => (
                <div
                  key={n.id}
                  className="p-3.5 rounded-2xl bg-white border border-gray-100 shadow-xs flex items-start justify-between gap-3 hover:border-indigo-100 transition-all"
                >
                  <div className="space-y-1">
                    <button
                      onClick={() => onSeek(n.time)}
                      className="text-xs font-bold text-indigo-600 bg-indigo-50 hover:bg-indigo-100 px-2 py-0.5 rounded-lg inline-flex items-center gap-1 transition-colors"
                    >
                      <Clock className="w-3 h-3" /> {n.timeStr}
                    </button>
                    <p className="text-xs text-gray-800 font-medium">{n.text}</p>
                    <p className="text-[10px] text-gray-400">{n.createdAt}</p>
                  </div>
                  <button
                    onClick={() => deleteNote(n.id)}
                    className="p-1.5 text-gray-400 hover:text-red-500 transition-colors"
                    title="Xóa ghi chú"
                  >
                    <Trash2 className="w-4 h-4" />
                  </button>
                </div>
              ))}
            </div>
          )}
        </div>
      )}

      {/* TAB 3: TRỢ LÝ HỌC TẬP GEMINI AI TUTOR */}
      {activeTab === "aitutor" && (
        <div className="p-6 flex flex-col h-[420px]">
          <div className="flex gap-2 mb-3 overflow-x-auto scrollbar-none pb-1">
            <button
              onClick={() => handleSendAiMessage("🤖 Tóm tắt 3 ý chính quan trọng nhất của bài nghe này")}
              className="px-3 py-1.5 bg-amber-50 text-amber-800 rounded-xl text-[11px] font-bold border border-amber-100 hover:bg-amber-100 transition-all whitespace-nowrap flex items-center gap-1"
            >
              <Sparkles className="w-3 h-3 text-amber-600" /> Tóm tắt bài nghe
            </button>
            <button
              onClick={() => handleSendAiMessage("💡 Giải thích các từ ngữ và khái niệm trong đoạn này")}
              className="px-3 py-1.5 bg-indigo-50 text-indigo-800 rounded-xl text-[11px] font-bold border border-indigo-100 hover:bg-indigo-100 transition-all whitespace-nowrap flex items-center gap-1"
            >
              <BookOpen className="w-3 h-3 text-indigo-600" /> Giải thích khái niệm
            </button>
          </div>

          <div className="flex-1 overflow-y-auto space-y-3 pr-1 scrollbar-thin">
            {chatMessages.map((m, idx) => (
              <div
                key={idx}
                className={`flex gap-2.5 ${m.role === "user" ? "justify-end" : "justify-start"}`}
              >
                {m.role === "ai" && (
                  <div className="w-7 h-7 rounded-xl bg-amber-100 text-amber-700 flex items-center justify-center flex-shrink-0 text-xs font-bold shadow-xs">
                    <Bot className="w-4 h-4" />
                  </div>
                )}
                <div
                  className={`p-3.5 rounded-2xl text-xs max-w-[85%] leading-relaxed whitespace-pre-wrap ${
                    m.role === "user"
                      ? "bg-indigo-600 text-white rounded-tr-none font-medium"
                      : "bg-gray-50 border border-gray-100 text-gray-800 rounded-tl-none"
                  }`}
                >
                  {m.content}
                </div>
              </div>
            ))}
            {isAiReplying && (
              <div className="flex items-center gap-2 text-xs text-amber-600 font-semibold animate-pulse">
                <Bot className="w-4 h-4" /> Trợ lý AI đang suy nghĩ...
              </div>
            )}
          </div>

          <div className="mt-3 flex gap-2 pt-2 border-t border-gray-100">
            <input
              type="text"
              value={chatInput}
              onChange={(e) => setChatInput(e.target.value)}
              onKeyDown={(e) => e.key === "Enter" && handleSendAiMessage()}
              placeholder="Đặt câu hỏi cho Trợ lý AI..."
              className="flex-1 px-3.5 py-2.5 text-xs rounded-xl border border-gray-200 bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500"
            />
            <button
              onClick={() => handleSendAiMessage()}
              disabled={!chatInput.trim() || isAiReplying}
              className="px-4 py-2.5 bg-indigo-600 text-white rounded-xl text-xs font-bold hover:bg-indigo-700 disabled:opacity-50 transition-all flex items-center gap-1 shadow-xs"
            >
              <Send className="w-3.5 h-3.5" /> Gửi
            </button>
          </div>
        </div>
      )}

      {/* TAB 4: QUY TRÌNH CHỌN 2 MỐC -> TẠO PHÂN ĐOẠN -> NỘP EXCEL / SOẠN / SỬA / XÓA CÂU HỎI */}
      {activeTab === "quiz" && (
        <div className="p-6 space-y-6 max-h-[560px] overflow-y-auto scrollbar-thin">
          <input
            type="file"
            ref={fileInputRef}
            onChange={handleExcelFileUpload}
            accept=".xlsx, .xls"
            className="hidden"
          />

          {/* BƯỚC 1 & 2: KHUNG CHỌN 2 MỐC THỜI GIAN & ẤN NÚT TẠO PHÂN ĐOẠN MỐC */}
          <div className="p-5 rounded-3xl bg-gradient-to-br from-indigo-900 via-indigo-800 to-slate-900 text-white space-y-4 shadow-xl">
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2 border-b border-white/10 pb-3">
              <div>
                <span className="text-[11px] font-bold text-amber-300 bg-amber-500/20 px-2.5 py-0.5 rounded-md border border-amber-400/30 inline-flex items-center gap-1 mb-1">
                  <Database className="w-3 h-3 text-amber-300" /> Phân Đoạn & CSDL Supabase
                </span>
                <h3 className="text-sm font-extrabold flex items-center gap-2 text-white">
                  <SlidersHorizontal className="w-4 h-4 text-indigo-400" /> Cắt Phân Đoạn Mốc Thời Gian Audio
                </h3>
              </div>
              <span className="text-xs bg-white/10 px-3 py-1 rounded-xl border border-white/15 font-mono">
                Tổng bài: <strong className="text-emerald-400">{formatSec(totalAudioSec)}</strong>
              </span>
            </div>

            {/* Slider Chọn 2 mốc */}
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
              <div className="bg-white/5 p-3.5 rounded-2xl border border-white/10 space-y-2">
                <div className="flex items-center justify-between text-xs font-semibold">
                  <span className="text-amber-300">📍 Mốc Đầu (T1): {formatSec(rangeStart)}</span>
                  <button
                    type="button"
                    onClick={() => setRangeStart(Math.floor(currentTime))}
                    className="text-[11px] bg-indigo-500/60 hover:bg-indigo-500 px-2 py-0.5 rounded text-white font-bold transition-all"
                  >
                    Lấy vị trí hiện tại ({formatSec(currentTime)})
                  </button>
                </div>
                <input
                  type="range"
                  min={0}
                  max={totalAudioSec}
                  value={rangeStart}
                  onChange={(e) => {
                    const val = Number(e.target.value);
                    setRangeStart(val);
                    if (val >= rangeEnd) setRangeEnd(Math.min(totalAudioSec, val + 5));
                  }}
                  className="w-full h-1.5 bg-white/20 rounded-lg appearance-none cursor-pointer accent-amber-400"
                />
              </div>

              <div className="bg-white/5 p-3.5 rounded-2xl border border-white/10 space-y-2">
                <div className="flex items-center justify-between text-xs font-semibold">
                  <span className="text-emerald-300">📍 Mốc Cuối (T2): {formatSec(rangeEnd)}</span>
                  <button
                    type="button"
                    onClick={() => setRangeEnd(Math.floor(currentTime))}
                    className="text-[11px] bg-indigo-500/60 hover:bg-indigo-500 px-2 py-0.5 rounded text-white font-bold transition-all"
                  >
                    Lấy vị trí hiện tại ({formatSec(currentTime)})
                  </button>
                </div>
                <input
                  type="range"
                  min={0}
                  max={totalAudioSec}
                  value={rangeEnd}
                  onChange={(e) => {
                    const val = Number(e.target.value);
                    setRangeEnd(val);
                    if (val <= rangeStart) setRangeStart(Math.max(0, val - 5));
                  }}
                  className="w-full h-1.5 bg-white/20 rounded-lg appearance-none cursor-pointer accent-emerald-400"
                />
              </div>
            </div>

            {/* NÚT THÊM VÀO GIAO DIỆN CHỨA ĐIỂM MỐC NÀY */}
            <div className="flex justify-end pt-1">
              <button
                type="button"
                onClick={handleAddSegmentSlot}
                className="px-5 py-2.5 bg-emerald-500 hover:bg-emerald-400 text-slate-950 font-extrabold rounded-2xl text-xs transition-all shadow-lg flex items-center gap-2"
              >
                <FolderPlus className="w-4 h-4" /> 📌 Tạo & Lưu Phân Đoạn Mốc ({formatSec(rangeStart)} - {formatSec(rangeEnd)})
              </button>
            </div>
          </div>

          {/* BƯỚC 3 & 3B: GIAO DIỆN CHỨA CÁC ĐIỂM MỐC ĐÃ CẮT (DANH SÁCH CÁC PHÂN ĐOẠN) */}
          <div className="space-y-4">
            <div className="flex items-center justify-between">
              <div>
                <span className="text-[11px] font-bold text-indigo-600 bg-indigo-50 px-2.5 py-0.5 rounded-md border border-indigo-100 inline-block mb-0.5">
                  Đã Lưu CSDL Supabase
                </span>
                <h4 className="text-xs font-extrabold text-gray-900 uppercase tracking-wider flex items-center gap-1.5">
                  <Layers className="w-4 h-4 text-indigo-600" /> Các mốc phân đoạn đã lưu ({segments.length} phân đoạn)
                </h4>
              </div>
            </div>

            {segments.length === 0 ? (
              <div className="text-center py-8 bg-gray-50 rounded-3xl border border-dashed border-gray-200 text-gray-400 text-xs space-y-1">
                <Layers className="w-8 h-8 text-indigo-300 mx-auto mb-1" />
                <p className="font-bold text-gray-600">Chưa có phân đoạn mốc nào được tạo</p>
                <p className="text-[11px] text-gray-400">
                  Chọn 2 mốc $T_1$ và $T_2$ ở khung trên rồi bấm <strong>"Tạo & Lưu Phân Đoạn Mốc"</strong>.
                </p>
              </div>
            ) : (
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                {segments.map((seg, idx) => {
                  const questionsInSeg = quizQuestions.filter(
                    (q) =>
                      typeof q.timestamp_seconds === "number" &&
                      q.timestamp_seconds >= seg.startTime &&
                      q.timestamp_seconds <= seg.endTime
                  );

                  const isTargeting = activeTargetSegment?.id === seg.id;

                  return (
                    <div
                      key={seg.id}
                      className={`p-4 rounded-3xl border transition-all space-y-3 relative ${
                        isTargeting
                          ? "bg-indigo-50/40 border-indigo-300 ring-2 ring-indigo-500/20 shadow-md"
                          : "bg-white border-gray-200 hover:border-indigo-200 shadow-xs"
                      }`}
                    >
                      <div className="flex items-start justify-between gap-2 border-b border-gray-100 pb-2.5">
                        <div>
                          <span className="text-[10px] font-bold px-2 py-0.5 bg-indigo-600 text-white rounded-md">
                            Mốc #{idx + 1}
                          </span>
                          <h5 className="text-xs font-extrabold text-gray-900 mt-1">
                            {formatSec(seg.startTime)} ➔ {formatSec(seg.endTime)}
                          </h5>
                          <p className="text-[11px] text-gray-500 mt-0.5">
                            Đã lưu CSDL: <strong className="text-indigo-600 font-bold">{questionsInSeg.length} câu hỏi</strong>
                          </p>
                        </div>

                        <div className="flex items-center gap-1">
                          <button
                            type="button"
                            onClick={() => startSegmentPractice(seg)}
                            disabled={questionsInSeg.length === 0}
                            className="p-1.5 bg-emerald-50 text-emerald-700 hover:bg-emerald-100 disabled:opacity-40 rounded-xl text-xs font-bold transition-colors flex items-center gap-1"
                            title="Luyện tập trắc nghiệm nối tiếp cho phân đoạn này"
                          >
                            <Play className="w-3.5 h-3.5 fill-emerald-600 text-emerald-600" />
                          </button>
                          <button
                            type="button"
                            onClick={() => handleDeleteSegment(seg.id)}
                            className="p-1.5 text-gray-400 hover:text-red-600 transition-colors"
                            title="Xóa mốc phân đoạn và tất cả câu hỏi thuộc mốc này"
                          >
                            <Trash2 className="w-4 h-4" />
                          </button>
                        </div>
                      </div>

                      {/* CHI TIẾT CÂU HỎI TRONG PHÂN ĐOẠN (HỖ TRỢ SỬA, THÊM, XÓA) */}
                      <div className="space-y-2 pt-1">
                        <div className="flex items-center justify-between">
                          <span className="text-[10px] font-bold text-gray-500 uppercase tracking-wider">
                            Quản lý câu hỏi mốc #{idx + 1}
                          </span>
                          <button
                            type="button"
                            onClick={() => openCreateQuestionModalForSegment(seg)}
                            className="text-[11px] font-bold text-indigo-600 hover:text-indigo-800 flex items-center gap-1 bg-indigo-50 px-2 py-0.5 rounded-lg"
                          >
                            <Plus className="w-3 h-3" /> Thêm câu
                          </button>
                        </div>

                        {questionsInSeg.length > 0 && (
                          <div className="space-y-1.5 max-h-36 overflow-y-auto pr-1 scrollbar-thin bg-gray-50/70 p-2 rounded-2xl border border-gray-100">
                            {questionsInSeg.map((q, qIdx) => (
                              <div
                                key={q.id}
                                className="p-2 rounded-xl bg-white border border-gray-100 shadow-xs flex items-center justify-between text-xs gap-2"
                              >
                                <span className="truncate font-semibold text-gray-800 flex-1">
                                  {qIdx + 1}. {q.question_text}
                                </span>
                                <div className="flex items-center gap-1 flex-shrink-0">
                                  <button
                                    type="button"
                                    onClick={() => openEditQuestionModal(q)}
                                    className="p-1 text-indigo-600 hover:bg-indigo-50 rounded-md transition-colors"
                                    title="Chỉnh sửa câu hỏi"
                                  >
                                    <Edit3 className="w-3.5 h-3.5" />
                                  </button>
                                  <button
                                    type="button"
                                    onClick={() => handleDeleteQuestion(q.id)}
                                    className="p-1 text-gray-400 hover:text-red-600 rounded-md transition-colors"
                                    title="Xóa câu hỏi này"
                                  >
                                    <Trash2 className="w-3.5 h-3.5" />
                                  </button>
                                </div>
                              </div>
                            ))}
                          </div>
                        )}

                        <div className="flex flex-col gap-2 pt-1">
                          <button
                            type="button"
                            onClick={() => triggerExcelUploadForSegment(seg)}
                            disabled={isImportingExcel}
                            className="w-full py-2 px-3 bg-emerald-600 hover:bg-emerald-700 text-white rounded-xl text-xs font-bold transition-all shadow-xs flex items-center justify-center gap-1.5"
                          >
                            {isImportingExcel && activeTargetSegment?.id === seg.id ? (
                              <Loader2 className="w-3.5 h-3.5 animate-spin" />
                            ) : (
                              <FileSpreadsheet className="w-3.5 h-3.5" />
                            )}
                            Nộp File Excel vào mốc ({formatSec(seg.startTime)} - {formatSec(seg.endTime)})
                          </button>
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </div>

          {/* DANH SÁCH CHI TIẾT TẤT CẢ CÂU HỎI CỦA BÀI HỌC TRONG CSDL */}
          {quizQuestions.length > 0 && (
            <div className="space-y-3 pt-4 border-t border-gray-100">
              <h4 className="text-xs font-extrabold text-gray-800 uppercase tracking-wider flex items-center gap-1.5">
                <Database className="w-4 h-4 text-emerald-600" /> Dữ liệu câu hỏi lưu trong CSDL Supabase ({quizQuestions.length} câu)
              </h4>

              <div className="space-y-3">
                {sortedQuestionsWithTimestamps.map((q, qIdx) => {
                  const hasTimestamp = typeof q.timestamp_seconds === "number" && q.timestamp_seconds >= 0;

                  return (
                    <div
                      key={q.id}
                      className="p-4 rounded-2xl bg-white border border-gray-200 shadow-xs space-y-3 hover:border-indigo-200 transition-all"
                    >
                      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2 border-b border-gray-100 pb-2">
                        <p className="text-xs font-extrabold text-gray-900 flex items-center gap-2">
                          <span className="w-5 h-5 rounded-full bg-indigo-100 text-indigo-700 text-[10px] flex items-center justify-center font-bold flex-shrink-0">
                            {qIdx + 1}
                          </span>
                          <span>{q.question_text}</span>
                        </p>

                        <div className="flex items-center gap-2">
                          {hasTimestamp ? (
                            <button
                              type="button"
                              onClick={() => onSeek(q.timestamp_seconds!)}
                              className="text-xs font-mono font-bold text-indigo-700 bg-indigo-50 hover:bg-indigo-100 px-2.5 py-1 rounded-xl border border-indigo-100 flex items-center gap-1 transition-all"
                              title="Click để tua audio phát tại mốc này"
                            >
                              <Clock className="w-3.5 h-3.5 text-indigo-600" /> Mốc: {formatSec(q.timestamp_seconds!)}
                            </button>
                          ) : (
                            <span className="text-[11px] font-medium text-gray-400 italic bg-gray-100 px-2 py-0.5 rounded-lg">
                              Chưa gán mốc
                            </span>
                          )}

                          <button
                            type="button"
                            onClick={() => openEditQuestionModal(q)}
                            className="p-1.5 text-indigo-600 hover:bg-indigo-50 rounded-xl transition-colors"
                            title="Sửa câu hỏi"
                          >
                            <Edit3 className="w-4 h-4" />
                          </button>

                          <button
                            type="button"
                            onClick={() => handleAssignQuestionTimestamp(q.id)}
                            className="px-2.5 py-1 bg-emerald-600 text-white rounded-xl text-xs font-bold hover:bg-emerald-700 transition-all flex items-center gap-1 shadow-xs"
                            title="Đổi sang mốc thời gian audio hiện tại"
                          >
                            <Target className="w-3.5 h-3.5" /> Gán {formatSec(currentTime)}
                          </button>

                          <button
                            type="button"
                            onClick={() => handleDeleteQuestion(q.id)}
                            className="p-1.5 text-gray-400 hover:text-red-600 transition-colors"
                            title="Xóa câu hỏi này khỏi CSDL"
                          >
                            <Trash2 className="w-4 h-4" />
                          </button>
                        </div>
                      </div>

                      <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                        {q.options.map((opt, oIdx) => (
                          <div
                            key={oIdx}
                            className={`p-2.5 rounded-xl text-xs border font-medium ${
                              oIdx === q.correct_option_index
                                ? "bg-emerald-50 border-emerald-200 text-emerald-800 font-bold"
                                : "bg-gray-50/50 border-gray-100 text-gray-700"
                            }`}
                          >
                            <span className="font-bold mr-1">{String.fromCharCode(65 + oIdx)}.</span> {opt}
                          </div>
                        ))}
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>
          )}
        </div>
      )}

      {/* MODAL TRẢI NGHIỆM TRẮC NGHIỆM NỐI TIẾP TRONG PHÂN ĐOẠN (PROGRESSIVE QUIZ) */}
      {activeSegPractice && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-gray-900/70 backdrop-blur-xs animate-fade-in"
          onClick={() => setActiveSegPractice(null)}
        >
          <div
            className="bg-white rounded-3xl shadow-2xl p-6 sm:p-8 w-full max-w-xl animate-scale-in space-y-6 border border-indigo-100 relative"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between border-b pb-3 border-gray-100">
              <div>
                <span className="text-[10px] font-bold bg-indigo-600 text-white px-2.5 py-0.5 rounded-md">
                  Luyện tập nối tiếp Phân đoạn ({formatSec(activeSegPractice.segment.startTime)} - {formatSec(activeSegPractice.segment.endTime)})
                </span>
                <h3 className="text-base font-extrabold text-gray-900 mt-1">
                  Câu hỏi {activeSegPractice.currentIndex + 1} / {activeSegPractice.questions.length}
                </h3>
              </div>
              <button
                type="button"
                onClick={() => setActiveSegPractice(null)}
                className="text-gray-400 hover:text-gray-600 p-1"
              >
                <XCircle className="w-6 h-6" />
              </button>
            </div>

            {/* Thẻ câu hỏi hiện tại */}
            {(() => {
              const q = activeSegPractice.questions[activeSegPractice.currentIndex];
              if (!q) return null;

              return (
                <div className="space-y-4">
                  <p className="text-sm font-extrabold text-gray-900 leading-relaxed bg-indigo-50/60 p-4 rounded-2xl border border-indigo-100">
                    {q.question_text}
                  </p>

                  <div className="space-y-2">
                    {q.options.map((opt, oIdx) => {
                      const isSelected = activeSegPractice.selectedOption === oIdx;
                      const isCorrect = oIdx === q.correct_option_index;

                      let btnStyle = "bg-gray-50 border-gray-200 text-gray-800 hover:bg-indigo-50/50 hover:border-indigo-200";
                      if (activeSegPractice.isSubmitted) {
                        if (isCorrect) btnStyle = "bg-emerald-500 text-white border-emerald-500 font-bold shadow-md";
                        else if (isSelected) btnStyle = "bg-red-500 text-white border-red-500 font-bold";
                        else btnStyle = "bg-gray-50 border-gray-100 text-gray-400 opacity-60";
                      } else if (isSelected) {
                        btnStyle = "bg-indigo-600 text-white border-indigo-600 font-bold shadow-md";
                      }

                      return (
                        <button
                          key={oIdx}
                          disabled={activeSegPractice.isSubmitted}
                          onClick={() => setActiveSegPractice((prev) => (prev ? { ...prev, selectedOption: oIdx } : null))}
                          className={`w-full p-3.5 rounded-2xl text-xs text-left transition-all border flex items-center justify-between ${btnStyle}`}
                        >
                          <span>
                            <strong className="mr-2">{String.fromCharCode(65 + oIdx)}.</strong> {opt}
                          </span>
                          {activeSegPractice.isSubmitted && isCorrect && <CheckCircle2 className="w-4 h-4 text-white" />}
                          {activeSegPractice.isSubmitted && isSelected && !isCorrect && <XCircle className="w-4 h-4 text-white" />}
                        </button>
                      );
                    })}
                  </div>

                  <div className="flex items-center justify-between pt-2 border-t border-gray-100">
                    {!activeSegPractice.isSubmitted ? (
                      <button
                        type="button"
                        disabled={activeSegPractice.selectedOption === null}
                        onClick={() =>
                          setActiveSegPractice((prev) =>
                            prev
                              ? {
                                  ...prev,
                                  isSubmitted: true,
                                  score: prev.selectedOption === q.correct_option_index ? prev.score + 1 : prev.score,
                                }
                              : null
                          )
                        }
                        className="w-full py-3 bg-indigo-600 hover:bg-indigo-700 text-white rounded-2xl text-xs font-bold transition-all shadow-md disabled:opacity-50"
                      >
                        Xác nhận Đáp án
                      </button>
                    ) : (
                      <button
                        type="button"
                        onClick={handleNextSegQuestion}
                        className="w-full py-3 bg-emerald-600 hover:bg-emerald-700 text-white rounded-2xl text-xs font-bold transition-all shadow-md flex items-center justify-center gap-2"
                      >
                        {activeSegPractice.currentIndex < activeSegPractice.questions.length - 1 ? (
                          <>
                            Câu Tiếp Theo <ChevronRight className="w-4 h-4" />
                          </>
                        ) : (
                          <>
                            🎉 Hoàn thành tất cả câu hỏi ({activeSegPractice.score + (activeSegPractice.selectedOption === q.correct_option_index ? 1 : 0)} / {activeSegPractice.questions.length})
                          </>
                        )}
                      </button>
                    )}
                  </div>
                </div>
              );
            })()}
          </div>
        </div>
      )}

      {/* MODAL SOẠN / SỬA CÂU HỎI TRẮC NGHIỆM */}
      {showAddQuestionModal && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-gray-900/60 backdrop-blur-xs animate-fade-in"
          onClick={() => {
            setShowAddQuestionModal(false);
            setEditingQuestion(null);
          }}
        >
          <div
            className="bg-white rounded-3xl shadow-2xl p-6 sm:p-8 w-full max-w-lg animate-scale-in space-y-4 border border-indigo-100"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between border-b pb-3 border-gray-100">
              <h3 className="text-base font-extrabold text-gray-900 flex items-center gap-2">
                {editingQuestion ? <Edit3 className="w-5 h-5 text-indigo-600" /> : <Plus className="w-5 h-5 text-indigo-600" />}
                {editingQuestion
                  ? "Chỉnh sửa câu hỏi"
                  : activeTargetSegment
                  ? `Thêm câu hỏi cho mốc (${formatSec(activeTargetSegment.startTime)} - ${formatSec(activeTargetSegment.endTime)})`
                  : `Thêm câu hỏi cho mốc ${formatSec(currentTime)}`}
              </h3>
              <button
                type="button"
                onClick={() => {
                  setShowAddQuestionModal(false);
                  setEditingQuestion(null);
                }}
                className="text-gray-400 hover:text-gray-600 p-1"
              >
                <XCircle className="w-5 h-5" />
              </button>
            </div>

            <div className="space-y-3">
              <div>
                <label className="block text-xs font-bold text-gray-700 mb-1">Nội dung câu hỏi *</label>
                <input
                  type="text"
                  value={newQuestionText}
                  onChange={(e) => setNewQuestionText(e.target.value)}
                  placeholder="Ví dụ: Nội dung chính được đề cập ở mốc này là gì?"
                  className="w-full px-3.5 py-2.5 text-xs rounded-xl border border-gray-200 bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500"
                />
              </div>

              <div className="grid grid-cols-2 gap-2">
                <div>
                  <label className="block text-xs font-bold text-gray-700 mb-1">Đáp án A *</label>
                  <input
                    type="text"
                    value={newAns1}
                    onChange={(e) => setNewAns1(e.target.value)}
                    placeholder="Lựa chọn A"
                    className="w-full px-3 py-2 text-xs rounded-xl border border-gray-200 bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500"
                  />
                </div>
                <div>
                  <label className="block text-xs font-bold text-gray-700 mb-1">Đáp án B *</label>
                  <input
                    type="text"
                    value={newAns2}
                    onChange={(e) => setNewAns2(e.target.value)}
                    placeholder="Lựa chọn B"
                    className="w-full px-3 py-2 text-xs rounded-xl border border-gray-200 bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500"
                  />
                </div>
                <div>
                  <label className="block text-xs font-bold text-gray-700 mb-1">Đáp án C</label>
                  <input
                    type="text"
                    value={newAns3}
                    onChange={(e) => setNewAns3(e.target.value)}
                    placeholder="Lựa chọn C"
                    className="w-full px-3 py-2 text-xs rounded-xl border border-gray-200 bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500"
                  />
                </div>
                <div>
                  <label className="block text-xs font-bold text-gray-700 mb-1">Đáp án D</label>
                  <input
                    type="text"
                    value={newAns4}
                    onChange={(e) => setNewAns4(e.target.value)}
                    placeholder="Lựa chọn D"
                    className="w-full px-3 py-2 text-xs rounded-xl border border-gray-200 bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500"
                  />
                </div>
              </div>

              <div>
                <label className="block text-xs font-bold text-gray-700 mb-1">Chọn Đáp án đúng *</label>
                <select
                  value={newCorrectIdx}
                  onChange={(e) => setNewCorrectIdx(Number(e.target.value))}
                  className="w-full px-3 py-2 text-xs rounded-xl border border-gray-200 bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500"
                >
                  <option value={0}>Đáp án A</option>
                  <option value={1}>Đáp án B</option>
                  <option value={2}>Đáp án C</option>
                  <option value={3}>Đáp án D</option>
                </select>
              </div>
            </div>

            <div className="flex gap-2 pt-3 border-t border-gray-100">
              <button
                type="button"
                onClick={() => {
                  setShowAddQuestionModal(false);
                  setEditingQuestion(null);
                }}
                className="flex-1 py-2.5 text-xs font-bold rounded-xl border border-gray-200 text-gray-600 hover:bg-gray-50"
              >
                Hủy
              </button>
              <button
                type="button"
                onClick={handleSaveOrUpdateQuestion}
                disabled={isSavingQuestion}
                className="flex-1 py-2.5 text-xs font-bold rounded-xl text-white bg-indigo-600 hover:bg-indigo-700 shadow-md shadow-indigo-600/20 disabled:opacity-50 flex items-center justify-center gap-1.5"
              >
                {isSavingQuestion ? <Loader2 className="w-4 h-4 animate-spin" /> : editingQuestion ? <Edit3 className="w-4 h-4" /> : <Plus className="w-4 h-4" />}
                {editingQuestion ? "Lưu chỉnh sửa" : "Lưu vào CSDL"}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
