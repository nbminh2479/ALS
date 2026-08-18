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
  Mic,
  FileText,
  MessageSquare,
  Volume2,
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
  initialAllowSkipQuiz?: boolean;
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
  initialAllowSkipQuiz,
}: InteractiveLearningSuiteProps) {
  const supabase = createClient();
  const { showToast } = useToast();
  const fileInputRef = useRef<HTMLInputElement | null>(null);

  const [activeTab, setActiveTab] = useState<"aitutor" | "quiz">("aitutor");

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

  // --- 3. STATE AI CREATOR AGENT & TRẢ LỜI BÌNH LUẬN TỰ ĐỘNG ---
  const [audioStatsResult, setAudioStatsResult] = useState<any>(null);
  const [seoEnhancerResult, setSeoEnhancerResult] = useState<any>(null);
  const [runningAgentAction, setRunningAgentAction] = useState<string | null>(null);

  // Cấu hình Chế độ Trả Lời Bình Luận Tự Động (Bật/Tắt, Delay & Mẫu câu sẵn)
  const [isAutoReplyEnabled, setIsAutoReplyEnabled] = useState(false);
  const [delayMinutes, setDelayMinutes] = useState<number>(2);
  const [presetReplies, setPresetReplies] = useState<string[]>([
    "Cảm ơn bạn rất nhiều vì đã lắng nghe bài đọc! Chúc bạn học tập thật tốt và tràn đầy cảm hứng nhé! ❤️",
    "Cảm ơn ý kiến đóng góp tuyệt vời của bạn! Đừng quên theo dõi kênh để không bỏ lỡ các bài audio mới nhất nhé!",
    "Chào bạn, nếu có bất kỳ thắc mắc nào ở các mốc thời gian, hãy để lại bình luận để kênh hỗ trợ bạn ngay nhé!",
  ]);
  const [newPresetText, setNewPresetText] = useState("");

  // Tải cấu hình Trả lời tự động riêng của Bài Audio này từ Supabase DB
  useEffect(() => {
    async function loadConfig() {
      if (!lessonId) return;
      try {
        const { data: { user } } = await supabase.auth.getUser();
        const res = await fetch(`/api/creator/auto-reply-config?lesson_id=${lessonId}${user ? `&creator_id=${user.id}` : ""}`);
        const data = await res.json();
        if (data?.config) {
          setIsAutoReplyEnabled(Boolean(data.config.isAutoReplyEnabled));
          if (typeof data.config.delayMinutes === "number") setDelayMinutes(data.config.delayMinutes);
          if (Array.isArray(data.config.presetReplies) && data.config.presetReplies.length > 0) {
            setPresetReplies(data.config.presetReplies);
          }
        }
      } catch (e) {
        console.error("Lỗi tải cấu hình AutoReply của bài học từ DB:", e);
      }
    }
    loadConfig();
  }, [lessonId, supabase]);

  const saveAutoReplyConfigToDB = async (
    enabled: boolean,
    replies: string[],
    delay: number
  ) => {
    try {
      const { data: { user } } = await supabase.auth.getUser();
      await fetch("/api/creator/auto-reply-config", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          lesson_id: lessonId,
          creator_id: user?.id,
          isAutoReplyEnabled: enabled,
          autoReplyMode: "preset",
          presetReplies: replies,
          delayMinutes: delay,
        }),
      });
    } catch (e) {
      console.error("Lỗi đồng bộ cấu hình AutoReply của bài học sang DB:", e);
    }
  };

  const handleToggleAutoReply = (enabled: boolean) => {
    setIsAutoReplyEnabled(enabled);
    saveAutoReplyConfigToDB(enabled, presetReplies, delayMinutes);
    showToast(
      "success",
      enabled
        ? "🟢 Đã BẬT tính năng Trả Lời Bình Luận Tự Động!"
        : "⚪ Đã TẮT tính năng Trả Lời Bình Luận Tự Động."
    );
  };

  const handleChangeDelay = (delay: number) => {
    setDelayMinutes(delay);
    saveAutoReplyConfigToDB(isAutoReplyEnabled, presetReplies, delay);
    showToast("info", `⏱️ Đã chỉnh thời gian chờ phản hồi tự động thành ${delay} phút.`);
  };

  const handleAddPresetReply = () => {
    if (!newPresetText.trim()) return;
    const updated = [...presetReplies, newPresetText.trim()];
    setPresetReplies(updated);
    setNewPresetText("");
    saveAutoReplyConfigToDB(isAutoReplyEnabled, updated, delayMinutes);
    showToast("success", "➕ Đã thêm mẫu câu trả lời tự động mới!");
  };

  const handleDeletePresetReply = (idx: number) => {
    const updated = presetReplies.filter((_, i) => i !== idx);
    setPresetReplies(updated);
    saveAutoReplyConfigToDB(isAutoReplyEnabled, updated, delayMinutes);
    showToast("success", "🗑️ Đã xóa mẫu câu trả lời!");
  };

  // Load chỉ số METADATA thực tế 100% từ CSDL Supabase (Lượt nghe, Bình luận, Đánh giá)
  const [realMetadata, setRealMetadata] = useState<{
    views: number;
    commentsCount: number;
    rating: number;
    comments: string[];
  }>({
    views: 0,
    commentsCount: 0,
    rating: 0,
    comments: [],
  });

  useEffect(() => {
    const fetchRealMetadataFromDB = async () => {
      try {
        // 1. Lấy bình luận thực tế của bài học từ Supabase
        const { data: commentsData } = await supabase
          .from("comments")
          .select("content, created_at")
          .eq("lesson_id", lessonId)
          .order("created_at", { ascending: false });

        const realComments = commentsData ? commentsData.map((c: any) => c.content).filter(Boolean) : [];

        // 2. Lấy lượt nghe thực tế từ Supabase listening_history
        const { count: realViewsCount } = await supabase
          .from("listening_history")
          .select("id", { count: "exact", head: true })
          .eq("lesson_id", lessonId);

        // 3. Lấy lượt nghe & đánh giá trung bình từ bảng lessons
        const { data: lessonData } = await supabase
          .from("lessons")
          .select("listen_count, avg_rating")
          .eq("id", lessonId)
          .maybeSingle();

        const historyCount = typeof realViewsCount === "number" ? realViewsCount : 0;
        const columnListenCount = lessonData?.listen_count || 0;
        const finalViews = Math.max(historyCount, columnListenCount);
        const finalRating = lessonData?.avg_rating || 0;

        setRealMetadata({
          views: finalViews,
          commentsCount: realComments.length,
          rating: finalRating,
          comments: realComments,
        });
      } catch (e) {
        console.error("Lỗi tải Metadata thực tế:", e);
      }
    };

    if (lessonId) fetchRealMetadataFromDB();
  }, [lessonId, supabase]);

  const [activeCreatorSubTab, setActiveCreatorSubTab] = useState<"auto_reply_config" | "audio_stats_summary" | "seo_enhancer">("auto_reply_config");

  const handleRunCreatorAgent = async (agentAction: "audio_stats_summary" | "analyze_audience_quiz" | "seo_enhancer") => {
    setRunningAgentAction(agentAction);

    try {
      const res = await fetch("/api/lessons/ai-tutor", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          action: agentAction,
          lesson_title: lessonTitle,
          lesson_description: lessonDescription,
          duration: totalAudioSec,
          quiz_questions: quizQuestions,
          full_transcript: transcriptLines.map((l) => l.text).join(" ") || lessonDescription || "",
          metadata_payload: realMetadata,
        }),
      });

      const data = await res.json();
      if (data.error) throw new Error(data.error);

      if (data.agentResult) {
        const result = data.agentResult;
        if (agentAction === "audio_stats_summary") {
          setAudioStatsResult(result);
        } else if (agentAction === "seo_enhancer") {
          setSeoEnhancerResult(result);
        }

        showToast("success", "🎉 AI hỗ trợ đã xuất dữ liệu thành công!");
      }
    } catch (err: any) {
      showToast("error", err.message || "Lỗi xử lý yêu cầu với AI Creator Agent");
    } finally {
      setRunningAgentAction(null);
    }
  };

  // --- 4. CSDL SUPABASE & QUY TRÌNH PHÂN BỔ MỐC CÂU HỎI LƯU TRỮ VĨNH VIỄN ---
  const [quizQuestions, setQuizQuestions] = useState<QuizQuestion[]>(initialQuizQuestions || []);

  const totalAudioSec = duration > 0 ? Math.floor(duration) : 180;
  const [singleCheckpointSec, setSingleCheckpointSec] = useState<number>(30);

  // Cấu hình Bỏ qua câu hỏi (Allow Skip Quiz) & Mốc đã hoàn thành (Completed Checkpoints)
  const [allowSkipQuiz, setAllowSkipQuiz] = useState<boolean>(initialAllowSkipQuiz ?? true);
  const [completedCheckpoints, setCompletedCheckpoints] = useState<number[]>([]);
  const [skipCountdown, setSkipCountdown] = useState<number>(30);
  const lastTimeRef = useRef<number>(0);

  // State Trải nghiệm Quiz Nối Tiếp Trong Phân Đoạn
  const [activeSegPractice, setActiveSegPractice] = useState<{
    segment: AudioSegmentSlot;
    questions: QuizQuestion[];
    currentIndex: number;
    selectedOption: number | null;
    isSubmitted: boolean;
    score: number;
  } | null>(null);

  // Danh sách các mốc thời gian hiển thị câu hỏi trắc nghiệm đã tạo
  const [segments, setSegments] = useState<AudioSegmentSlot[]>([]);
  const [activeTargetSegment, setActiveTargetSegment] = useState<AudioSegmentSlot | null>(null);

  // Cấu hình Tự động phát Audio khi vào trang chi tiết (Autoplay on Open)
  const [isAutoplayOnOpen, setIsAutoplayOnOpen] = useState<boolean>(false);

  useEffect(() => {
    const fetchLessonSettings = async () => {
      if (!lessonId) return;
      try {
        const cached = localStorage.getItem(`als_skip_quiz_config_${lessonId}`);
        if (cached !== null) {
          setAllowSkipQuiz(JSON.parse(cached));
        } else if (typeof initialAllowSkipQuiz === "boolean") {
          setAllowSkipQuiz(initialAllowSkipQuiz);
          try {
            localStorage.setItem(`als_skip_quiz_config_${lessonId}`, JSON.stringify(initialAllowSkipQuiz));
          } catch (e) {}
        } else {
          const { data } = await supabase
            .from("lessons")
            .select("auto_reply_config")
            .eq("id", lessonId)
            .single();
          if (data?.auto_reply_config && typeof (data.auto_reply_config as any).allow_skip_quiz === "boolean") {
            const dbVal = (data.auto_reply_config as any).allow_skip_quiz;
            setAllowSkipQuiz(dbVal);
            try {
              localStorage.setItem(`als_skip_quiz_config_${lessonId}`, JSON.stringify(dbVal));
            } catch (e) {}
          }
        }
      } catch (e) { }
    };
    fetchLessonSettings();

    try {
      const savedCompleted = sessionStorage.getItem(`als_completed_checkpoints_${lessonId}`);
      if (savedCompleted) setCompletedCheckpoints(JSON.parse(savedCompleted));

      const savedAutoplay = localStorage.getItem(`als_autoplay_on_open`);
      if (savedAutoplay !== null) setIsAutoplayOnOpen(JSON.parse(savedAutoplay));
    } catch (e) {
      console.error(e);
    }
  }, [lessonId, initialAllowSkipQuiz]);

  const handleToggleAutoplayOnOpen = (enabled: boolean) => {
    setIsAutoplayOnOpen(enabled);
    try {
      localStorage.setItem("als_autoplay_on_open", JSON.stringify(enabled));
      showToast(
        "info",
        enabled
          ? "🔊 Đã BẬT Tự động phát Audio khi vào trang chi tiết."
          : "⚪ Đã TẮT Tự động phát (Vào trang bài học audio sẽ KHÔNG tự phát)."
      );
    } catch (e) { }
  };

  // ĐẾM NGƯỢC 30S TỰ ĐỘNG BỎ QUA - ĐẶC BIỆT TỐI ƯU HỖ TRỢ HỌC VIÊN KHIẾM THỊ
  useEffect(() => {
    if (!activeSegPractice || !allowSkipQuiz) {
      setSkipCountdown(30);
      return;
    }

    // Nếu học viên đã chọn đáp án hoặc đã gửi -> Dừng đếm ngược tự động
    if (activeSegPractice.selectedOption !== null || activeSegPractice.isSubmitted) {
      return;
    }

    setSkipCountdown(30);
    const interval = setInterval(() => {
      setSkipCountdown((prev) => {
        if (prev <= 1) {
          clearInterval(interval);
          // Tự động bỏ qua sau 30s & phát tiếp audio!
          setActiveSegPractice(null);
          if (audioRef.current && audioRef.current.paused) {
            audioRef.current.play();
          }
          setTimeout(() => {
            showToast("info", "⚡ Tự động bỏ qua câu hỏi sau 30s (Tối ưu cho người khiếm thị)");
          }, 0);
          return 0;
        }
        return prev - 1;
      });
    }, 1000);

    return () => clearInterval(interval);
  }, [activeSegPractice, allowSkipQuiz, audioRef, showToast]);

  const handleToggleAllowSkipQuiz = async (enabled: boolean) => {
    setAllowSkipQuiz(enabled);
    try {
      localStorage.setItem(`als_skip_quiz_config_${lessonId}`, JSON.stringify(enabled));
      showToast(
        "info",
        enabled
          ? "🟢 Đã BẬT: Cho phép người nghe bỏ qua câu hỏi."
          : "⚪ Đã TẮT: Bắt buộc người nghe phải trả lời câu hỏi khi tới mốc."
      );
    } catch (e) { }

    if (lessonId) {
      try {
        console.log(`[Client] Updating allow_skip_quiz=${enabled} for lesson ${lessonId}...`);
        const res = await fetch("/api/creator/auto-reply-config", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            lesson_id: lessonId,
            allow_skip_quiz: enabled,
          }),
        });
        const data = await res.json();
        console.log("[Client] Saved allow_skip_quiz successfully:", data);
      } catch (dbErr) {
        console.error("Lỗi cập nhật allow_skip_quiz:", dbErr);
      }
    }
  };

  // SMART SEEK & AUTOMATIC POPUP CHECKPOINT EFFECT
  useEffect(() => {
    if (segments.length === 0 || quizQuestions.length === 0) {
      lastTimeRef.current = currentTime;
      return;
    }

    const prevTime = lastTimeRef.current;
    lastTimeRef.current = currentTime;

    // 1. Tự động mở lại mốc checkpoint nếu người nghe tua ngược lại trước mốc (currentTime < targetSec - 1s)
    for (const seg of segments) {
      if (currentTime < seg.startTime - 1) {
        if (completedCheckpoints.includes(seg.startTime)) {
          setCompletedCheckpoints((prev) => prev.filter((t) => t !== seg.startTime));
        }
      }
    }

    // Nếu đang mở popup trắc nghiệm thì không can thiệp
    if (activeSegPractice !== null) {
      return;
    }

    // 2. Quét các mốc thời gian để tự động bật trắc nghiệm khi audio nghe tới mốc
    for (const seg of segments) {
      const targetSec = seg.startTime;
      const questionsInSeg = quizQuestions.filter(
        (q) => typeof q.timestamp_seconds === "number" && Math.abs(q.timestamp_seconds - targetSec) <= 1
      );

      if (questionsInSeg.length === 0) continue;

      // Đã chạm hoặc tua qua mốc targetSec
      const isReached =
        (prevTime < targetSec && currentTime >= targetSec) ||
        (Math.abs(currentTime - targetSec) <= 0.8 && prevTime < targetSec);

      if (isReached) {
        const isAlreadyDone = completedCheckpoints.includes(targetSec);

        if (isAlreadyDone) {
          break;
        } else {
          // Tạm dừng audio & Bật popup trắc nghiệm ngay lập tức!
          if (audioRef.current && !audioRef.current.paused) {
            audioRef.current.pause();
          }

          setActiveSegPractice({
            segment: seg,
            questions: questionsInSeg,
            currentIndex: 0,
            selectedOption: null,
            isSubmitted: false,
            score: 0,
          });
          break;
        }
      }
    }
  }, [currentTime, segments, quizQuestions, completedCheckpoints, lessonId, audioRef, activeSegPractice]);

  useEffect(() => {
    setQuizQuestions(initialQuizQuestions || []);
  }, [initialQuizQuestions]);

  // TỰ ĐỘNG ĐỒNG BỘ PHÂN ĐOẠN MỐC THỜI GIAN TỪ CSDL SUPABASE & DỌN DẸP MỐC CŨ MA
  useEffect(() => {
    // 1. Tìm tất cả các mốc thời gian hợp lệ (> 0) của danh sách câu hỏi thực tế từ CSDL
    const validTimestamps = new Set(
      (quizQuestions || [])
        .map((q) => q.timestamp_seconds)
        .filter((t): t is number => typeof t === "number" && t > 0)
    );

    setSegments((prev) => {
      // 2. Tạo Map các mốc chính thức dựa trên câu hỏi CSDL
      const dbMap = new Map<number, AudioSegmentSlot>();
      validTimestamps.forEach((t) => {
        dbMap.set(t, {
          id: `seg_${t}`,
          title: `Mốc thời gian (${formatSec(t)})`,
          startTime: t,
          endTime: t + 5,
        });
      });

      // 3. Lọc bỏ các mốc ma (stale segments) không còn chứa câu hỏi nào trong CSDL
      const validPrev = prev.filter((s) => validTimestamps.has(s.startTime));

      validTimestamps.forEach((t) => {
        if (!validPrev.some((s) => s.startTime === t)) {
          validPrev.push(dbMap.get(t)!);
        }
      });

      const result = validPrev.sort((a, b) => a.startTime - b.startTime);
      try {
        localStorage.setItem(`als_segments_${lessonId}`, JSON.stringify(result));
      } catch (e) { }
      return result;
    });
  }, [quizQuestions, lessonId]);

  // TỰ ĐỘNG PHÂN BỔ CÁC CÂU HỎI CHƯA GẮN MỐC THỜI GIAN THEO THỜI LƯỢNG AUDIO
  const handleAutoDistributeQuestions = async () => {
    const unassigned = quizQuestions.filter(
      (q) => typeof q.timestamp_seconds !== "number" || q.timestamp_seconds <= 0
    );

    if (unassigned.length === 0) {
      showToast("info", "Tất cả câu hỏi đã được gắn mốc thời gian!");
      return;
    }

    const audioLen = totalAudioSec > 0 ? totalAudioSec : 180;
    const count = unassigned.length;
    const step = Math.floor(audioLen / (count + 1));

    try {
      const updatedQuestions = [...quizQuestions];
      const newSegmentsMap = new Map<number, AudioSegmentSlot>();

      for (let i = 0; i < unassigned.length; i++) {
        const q = unassigned[i];
        const assignedSec = Math.max(5, (i + 1) * step);

        if (isValidUUID(q.id)) {
          await supabase
            .from("quiz_questions")
            .update({ timestamp_seconds: assignedSec })
            .eq("id", q.id);
        }

        const idx = updatedQuestions.findIndex((item) => item.id === q.id);
        if (idx !== -1) {
          updatedQuestions[idx] = { ...updatedQuestions[idx], timestamp_seconds: assignedSec };
        }

        if (!newSegmentsMap.has(assignedSec)) {
          newSegmentsMap.set(assignedSec, {
            id: `seg_${assignedSec}`,
            title: `Mốc thời gian (${formatSec(assignedSec)})`,
            startTime: assignedSec,
            endTime: assignedSec + 5,
          });
        }
      }

      setQuizQuestions(updatedQuestions);

      setSegments((prev) => {
        const existingTimes = new Set(prev.map((s) => s.startTime));
        const added = Array.from(newSegmentsMap.values()).filter((s) => !existingTimes.has(s.startTime));
        const merged = [...prev, ...added].sort((a, b) => a.startTime - b.startTime);
        try {
          localStorage.setItem(`als_segments_${lessonId}`, JSON.stringify(merged));
        } catch (e) { }
        return merged;
      });

      showToast(
        "success",
        `🎉 Đã tự động phân bổ đều ${unassigned.length} câu hỏi theo thời lượng audio (${formatSec(audioLen)})!`
      );
    } catch (err: any) {
      showToast("error", "Lỗi phân bổ mốc câu hỏi: " + (err.message || ""));
    }
  };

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

  // BƯỚC 1 & 2: Tạo Mốc thời gian đơn điểm & Lưu Trữ Vĩnh Viễn
  const handleAddSegmentSlot = () => {
    const targetSec = Math.max(0, Math.min(totalAudioSec, singleCheckpointSec));

    const newSeg: AudioSegmentSlot = {
      id: Date.now().toString(),
      title: `Mốc thời gian hiển thị câu hỏi (${formatSec(targetSec)})`,
      startTime: targetSec,
      endTime: targetSec + 5,
    };

    setSegments((prev) => {
      if (prev.some((s) => s.startTime === targetSec)) return prev;
      const updated = [...prev, newSeg];
      try {
        localStorage.setItem(`als_segments_${lessonId}`, JSON.stringify(updated));
      } catch (e) { }
      return updated;
    });

    setActiveTargetSegment(newSeg);
    showToast("success", `🎉 Đã tạo mốc thời gian hiển thị câu hỏi tại ${formatSec(targetSec)}!`);
  };

  // XÓA MỐC THỜI GIAN VÀ CẬP NHẬT GIAO DIỆN LẬP TỨC VỚI MODAL CAO CẤP
  const [segmentToDelete, setSegmentToDelete] = useState<AudioSegmentSlot | null>(null);
  const [isDeletingSegment, setIsDeletingSegment] = useState<boolean>(false);

  const confirmDeleteSegment = async () => {
    if (!segmentToDelete) return;
    setIsDeletingSegment(true);

    const targetSeg = segmentToDelete;
    const targetTime = targetSeg.startTime;

    try {
      // 1. Xóa vĩnh viễn tất cả câu hỏi thuộc mốc này khỏi Supabase
      const questionsInSeg = quizQuestions.filter((q) => q.timestamp_seconds === targetTime);
      const questionIdsToDelete = questionsInSeg.map((q) => q.id).filter(isValidUUID);

      if (questionIdsToDelete.length > 0) {
        await fetch("/api/creator/quizzes", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            action: "delete",
            ids: questionIdsToDelete,
          }),
        });
      }

      // 2. Cập nhật local state quizQuestions (xóa bỏ hoàn toàn các câu hỏi thuộc mốc này)
      setQuizQuestions((prev) =>
        prev.filter((q) => q.timestamp_seconds !== targetTime)
      );

      // 3. Xóa mốc khỏi state segments và localStorage lập tức!
      setSegments((prev) => {
        const updated = prev.filter((s) => s.id !== targetSeg.id && s.startTime !== targetTime);
        try {
          localStorage.setItem(`als_segments_${lessonId}`, JSON.stringify(updated));
        } catch (e) { }
        return updated;
      });

      if (activeTargetSegment?.id === targetSeg.id) {
        setActiveTargetSegment(null);
      }

      showToast(
        "success",
        `🗑️ Đã xóa mốc (${formatSec(targetTime)}) và ${questionIdsToDelete.length} câu hỏi thuộc mốc thành công!`
      );
    } catch (err: any) {
      showToast("error", "Lỗi khi xóa mốc thời gian: " + (err.message || ""));
    } finally {
      setIsDeletingSegment(false);
      setSegmentToDelete(null);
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

        const targetSec = seg.startTime;

        const payload = parsedQuestions.map((q, i) => ({
          question_text: q.question_text,
          options: q.options,
          correct_option_index: q.correct_option_index,
          timestamp_seconds: targetSec,
          order_index: quizQuestions.length + i + 1,
        }));

        const res = await fetch("/api/creator/quizzes", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            action: "batch_insert",
            lesson_id: lessonId,
            questions: payload,
            target_seconds: targetSec,
          }),
        });

        const resJson = await res.json();
        if (!res.ok || resJson.error) {
          throw new Error(resJson.error || "Lỗi lưu câu hỏi vào CSDL");
        }

        const finalQuestionsToDisplay = (resJson.data && resJson.data.length > 0)
          ? resJson.data
          : payload.map((p, idx) => ({ ...p, id: `temp_${Date.now()}_${idx}` }));

        setQuizQuestions((prev) => [...prev, ...finalQuestionsToDisplay]);

        showToast(
          "success",
          `🎉 Đã nạp thành công ${finalQuestionsToDisplay.length} câu hỏi vào mốc (${formatSec(seg.startTime)})!`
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
          const res = await fetch("/api/creator/quizzes", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
              action: "update",
              id: editingQuestion.id,
              question_text: newQuestionText.trim(),
              options: [newAns1.trim(), newAns2.trim(), newAns3.trim() || "Không có", newAns4.trim() || "Không có"],
              correct_option_index: newCorrectIdx,
            }),
          });
          const resJson = await res.json();
          if (!res.ok || resJson.error) throw new Error(resJson.error || "Lỗi cập nhật câu hỏi");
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
          ? activeTargetSegment.startTime
          : Math.floor(currentTime);

        const res = await fetch("/api/creator/quizzes", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            action: "create",
            lesson_id: lessonId,
            question_text: newQuestionText.trim(),
            options: [newAns1.trim(), newAns2.trim(), newAns3.trim() || "Không có", newAns4.trim() || "Không có"],
            correct_option_index: newCorrectIdx,
            timestamp_seconds: targetSec,
            order_index: quizQuestions.length + 1,
          }),
        });

        const resJson = await res.json();
        if (!res.ok || resJson.error) throw new Error(resJson.error || "Lỗi tạo câu hỏi");

        const newQ = resJson.data || {
          id: `temp_${Date.now()}`,
          question_text: newQuestionText.trim(),
          options: [newAns1.trim(), newAns2.trim(), newAns3.trim() || "Không có", newAns4.trim() || "Không có"],
          correct_option_index: newCorrectIdx,
          timestamp_seconds: targetSec,
          order_index: quizQuestions.length + 1,
        };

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
        const res = await fetch("/api/creator/quizzes", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            action: "assign_timestamp",
            id: questionId,
            timestamp_seconds: targetSec,
          }),
        });
        const resJson = await res.json();
        if (!res.ok || resJson.error) throw new Error(resJson.error || "Lỗi gán mốc");
      }

      setQuizQuestions((prev) =>
        prev.map((q) => (q.id === questionId ? { ...q, timestamp_seconds: targetSec } : q))
      );

      showToast("success", `📌 Đã lưu mốc thời gian ${timeStr}!`);
    } catch (err: any) {
      showToast("error", err.message || "Lỗi lưu mốc thời gian câu hỏi");
    }
  };

  // XÓA CÂU HỎI ĐƠN LẺ VỚI MODAL XÁC NHẬN CAO CẤP
  const [questionToDelete, setQuestionToDelete] = useState<QuizQuestion | null>(null);
  const [isDeletingQuestion, setIsDeletingQuestion] = useState<boolean>(false);

  const confirmDeleteQuestion = async () => {
    if (!questionToDelete) return;
    setIsDeletingQuestion(true);

    try {
      if (isValidUUID(questionToDelete.id)) {
        const res = await fetch("/api/creator/quizzes", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            action: "delete",
            id: questionToDelete.id,
          }),
        });
        const resJson = await res.json();
        if (!res.ok || resJson.error) throw new Error(resJson.error || "Lỗi xóa câu hỏi");
      }

      setQuizQuestions((prev) => prev.filter((q) => q.id !== questionToDelete.id));
      showToast("success", "🗑️ Đã xóa câu hỏi khỏi CSDL thành công!");
    } catch (err: any) {
      showToast("error", err.message || "Lỗi xóa câu hỏi: " + err.message);
    } finally {
      setIsDeletingQuestion(false);
      setQuestionToDelete(null);
    }
  };

  // Bắt đầu Luyện tập Quiz Nối Tiếp Trong Phân Đoạn
  const startSegmentPractice = (seg: AudioSegmentSlot) => {
    const questionsInSeg = quizQuestions.filter(
      (q) =>
        typeof q.timestamp_seconds === "number" &&
        Math.abs(q.timestamp_seconds - seg.startTime) <= 2
    );

    if (questionsInSeg.length === 0) {
      showToast("warning", "Mốc thời gian này chưa có câu hỏi nào!");
      return;
    }

    if (audioRef.current && !audioRef.current.paused) {
      audioRef.current.pause();
    }

    onSeek(seg.startTime);
    setCompletedCheckpoints((prev) => prev.filter((t) => t !== seg.startTime));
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
          onClick={() => setActiveTab("aitutor")}
          className={`flex items-center gap-2 px-4 py-2.5 rounded-2xl text-xs font-bold transition-all whitespace-nowrap cursor-pointer ${activeTab === "aitutor"
            ? "bg-white text-indigo-600 shadow-sm border border-gray-100"
            : "text-gray-500 hover:text-gray-900"
            }`}
        >
          <Sparkles className="w-4 h-4 text-amber-500" /> Thiết lập và hỗ trợ
        </button>

        <button
          onClick={() => setActiveTab("quiz")}
          className={`flex items-center gap-2 px-4 py-2.5 rounded-2xl text-xs font-bold transition-all whitespace-nowrap cursor-pointer ${activeTab === "quiz"
            ? "bg-white text-indigo-600 shadow-sm border border-gray-100"
            : "text-gray-500 hover:text-gray-900"
            }`}
        >
          <Target className="w-4 h-4 text-emerald-500" /> Quản Lý Phân Đoạn Mốc ({segments.length})
        </button>
      </div>

      {/* TAB 3: TRỢ LÝ AI CREATOR AGENT CO-PILOT (STUDIO TÁC GIẢ) */}
      {activeTab === "aitutor" && (
        <div className="p-6 space-y-5 max-h-[500px] overflow-y-auto scrollbar-thin">
          <div className="p-4 rounded-2xl bg-gradient-to-r from-amber-500/10 via-indigo-500/10 to-purple-500/10 border border-amber-200/50 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-3">
            <div>
              <span className="text-[10px] font-extrabold px-2.5 py-0.5 rounded-md bg-amber-500 text-white uppercase tracking-wider">
                JSON Agent Engine Active
              </span>
              <h3 className="text-sm font-extrabold text-gray-900 mt-1 flex items-center gap-1.5">
                <Bot className="w-4 h-4 text-amber-600" /> AI hỗ trợ thống kê và tối ưu kênh
              </h3>
            </div>
          </div>

          {/* 3 SUB-TABS THỜI TRANG - BẤM SUB-TAB NÀO CHỈ HIỂN THỊ GIAO DIỆN SUB-TAB ĐÓ */}
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <button
              onClick={() => setActiveCreatorSubTab("auto_reply_config")}
              className={`p-3.5 rounded-2xl text-left transition-all space-y-1.5 cursor-pointer ${activeCreatorSubTab === "auto_reply_config"
                ? "bg-indigo-600 text-white shadow-lg ring-2 ring-indigo-500 scale-[1.02]"
                : "bg-indigo-50/70 hover:bg-indigo-100/70 text-indigo-950 border border-indigo-100"
                }`}
            >
              <div className="flex items-center justify-between">
                <SlidersHorizontal className={`w-4 h-4 ${activeCreatorSubTab === "auto_reply_config" ? "text-amber-300" : "text-indigo-600"}`} />
                <span className={`text-[10px] font-mono px-1.5 py-0.5 rounded font-bold ${activeCreatorSubTab === "auto_reply_config" ? "bg-white/20 text-white" : "bg-indigo-200/60 text-indigo-900"
                  }`}>
                  Auto-Reply
                </span>
              </div>
              <p className="text-xs font-extrabold">⚙️ Thiết Lập Trả Lời Tự Động</p>
              <p className="text-[11px] opacity-80 leading-tight">Thanh gạt ngang Bật/tắt & Quản lý mẫu câu phản hồi sẵn</p>
            </button>

            <button
              onClick={() => {
                setActiveCreatorSubTab("audio_stats_summary");
                if (!audioStatsResult && runningAgentAction !== "audio_stats_summary") {
                  handleRunCreatorAgent("audio_stats_summary");
                }
              }}
              className={`p-3.5 rounded-2xl text-left transition-all space-y-1.5 cursor-pointer ${activeCreatorSubTab === "audio_stats_summary"
                ? "bg-emerald-600 text-white shadow-lg ring-2 ring-emerald-500 scale-[1.02]"
                : "bg-emerald-50/70 hover:bg-emerald-100/70 text-emerald-950 border border-emerald-100"
                }`}
            >
              <div className="flex items-center justify-between">
                <Sparkles className={`w-4 h-4 ${activeCreatorSubTab === "audio_stats_summary" ? "text-emerald-200" : "text-emerald-600"}`} />
                <span className={`text-[10px] font-mono px-1.5 py-0.5 rounded font-bold ${activeCreatorSubTab === "audio_stats_summary" ? "bg-white/20 text-white" : "bg-emerald-200/60 text-emerald-900"
                  }`}>
                  Metadata Stats
                </span>
              </div>
              <p className="text-xs font-extrabold">Thống Kê Audio </p>
              <p className="text-[11px] opacity-80 leading-tight">Xem Lượt nghe, Bình luận nổi bật & Đóng góp phát triển</p>
            </button>

            <button
              onClick={() => {
                setActiveCreatorSubTab("seo_enhancer");
                if (!seoEnhancerResult && runningAgentAction !== "seo_enhancer") {
                  handleRunCreatorAgent("seo_enhancer");
                }
              }}
              className={`p-3.5 rounded-2xl text-left transition-all space-y-1.5 cursor-pointer ${activeCreatorSubTab === "seo_enhancer"
                ? "bg-purple-600 text-white shadow-lg ring-2 ring-purple-500 scale-[1.02]"
                : "bg-purple-50/70 hover:bg-purple-100/70 text-purple-950 border border-purple-100"
                }`}
            >
              <div className="flex items-center justify-between">
                <Award className={`w-4 h-4 ${activeCreatorSubTab === "seo_enhancer" ? "text-purple-200" : "text-purple-600"}`} />
                <span className={`text-[10px] font-mono px-1.5 py-0.5 rounded font-bold ${activeCreatorSubTab === "seo_enhancer" ? "bg-white/20 text-white" : "bg-purple-200/60 text-purple-900"
                  }`}>
                  SEO AI
                </span>
              </div>
              <p className="text-xs font-extrabold">🏷️ Tối Ưu SEO & Tiêu Đề</p>
              <p className="text-[11px] opacity-80 leading-tight">Gợi ý 3 tiêu đề Viral & bộ Hashtag lên xu hướng</p>
            </button>
          </div>

          {/* HIỂN THỊ NỘI DUNG TƯƠNG ỨNG CỦA SUB-TAB ĐƯỢC CHỌN (CHỈ HIỆN 1 GIAO DIỆN) */}

          {/* 1. GIAO DIỆN SUB-TAB 1: THIẾT LẬP TRẢ LỜI TỰ ĐỘNG */}
          {activeCreatorSubTab === "auto_reply_config" && (
            <div className="p-4 rounded-2xl bg-white border border-indigo-100 shadow-sm space-y-4 animate-fade-in">
              <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 border-b border-gray-100 pb-3">
                <div className="flex items-center gap-2">
                  <MessageSquare className="w-5 h-5 text-indigo-600" />
                  <div>
                    <h4 className="text-xs font-extrabold text-gray-900 uppercase tracking-wider">
                      Trả Lời Bình Luận Tự Động
                    </h4>
                    <p className="text-[11px] text-gray-500">
                      Khi người nghe gửi bình luận mới, hệ thống tự động trả lời theo thiết lập của bạn.
                    </p>
                  </div>
                </div>

                {/* THANH GẠT NGANG (SLIDER TOGGLE SWITCH) BẬT / TẮT TRẢ LỜI TỰ ĐỘNG */}
                <div className="flex items-center gap-2.5 bg-gray-50 px-3 py-1.5 rounded-xl border border-gray-200">
                  <span className="text-xs font-bold text-gray-700">
                    {isAutoReplyEnabled ? "🟢 Bật Tự Động Trả Lời" : "⚪ Đã Tắt Tự Động Trả Lời"}
                  </span>
                  <button
                    type="button"
                    onClick={() => handleToggleAutoReply(!isAutoReplyEnabled)}
                    className={`relative inline-flex h-6 w-11 flex-shrink-0 cursor-pointer rounded-full border-2 border-transparent transition-colors duration-200 ease-in-out focus:outline-none ${isAutoReplyEnabled ? "bg-emerald-500" : "bg-gray-300"
                      }`}
                    role="switch"
                    aria-checked={isAutoReplyEnabled}
                  >
                    <span
                      aria-hidden="true"
                      className={`pointer-events-none inline-block h-5 w-5 transform rounded-full bg-white shadow ring-0 transition duration-200 ease-in-out ${isAutoReplyEnabled ? "translate-x-5" : "translate-x-0"
                        }`}
                    />
                  </button>
                </div>
              </div>

              {/* Chọn Thời gian trễ Delay (Facebook / TikTok Style) */}
              <div className="space-y-2 pt-1">
                <label className="block text-[11px] font-extrabold text-gray-700 uppercase tracking-wider flex items-center justify-between">
                  <span>⏱️ Thời gian trễ trước khi tự động rep:</span>
                  <span className="text-indigo-600 font-bold lowercase">({delayMinutes} phút)</span>
                </label>
                <div className="flex flex-wrap gap-2">
                  {[
                    { label: "Lập tức (0 phút)", val: 0 },
                    { label: "1 phút", val: 1 },
                    { label: "2 phút", val: 2 },
                    { label: "5 phút", val: 5 },
                  ].map((opt) => (
                    <button
                      key={opt.val}
                      type="button"
                      onClick={() => handleChangeDelay(opt.val)}
                      className={`px-3 py-1.5 rounded-lg border text-xs font-bold transition-all cursor-pointer ${delayMinutes === opt.val
                        ? "bg-emerald-50 border-emerald-300 text-emerald-900 ring-2 ring-emerald-500/20"
                        : "bg-gray-50 border-gray-200 text-gray-600 hover:bg-gray-100"
                        }`}
                    >
                      {opt.label}
                    </button>
                  ))}
                </div>
              </div>

              {/* Quản lý Danh sách Mẫu câu trả lời sẵn */}
              <div className="space-y-3 pt-2">
                <label className="block text-[11px] font-extrabold text-gray-700 uppercase tracking-wider">
                  Danh sách câu trả lời sẵn (Sẽ ngẫu nhiên chọn 1 mẫu để phản hồi học viên):
                </label>

                <div className="flex gap-2">
                  <input
                    type="text"
                    value={newPresetText}
                    onChange={(e) => setNewPresetText(e.target.value)}
                    onKeyDown={(e) => e.key === "Enter" && handleAddPresetReply()}
                    placeholder="Nhập câu trả lời sẵn mới của bạn tại đây..."
                    className="flex-1 p-2.5 rounded-xl text-xs bg-gray-50 border border-gray-200 focus:bg-white focus:border-indigo-500 outline-none"
                  />
                  <button
                    type="button"
                    onClick={handleAddPresetReply}
                    className="px-3.5 py-2.5 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white text-xs font-extrabold transition-all whitespace-nowrap cursor-pointer"
                  >
                    + Thêm Mẫu
                  </button>
                </div>

                <div className="space-y-2 max-h-[160px] overflow-y-auto pr-1">
                  {presetReplies.map((reply, rIdx) => (
                    <div
                      key={rIdx}
                      className="p-2.5 rounded-xl bg-gray-50 border border-gray-200 text-xs flex items-center justify-between gap-2 hover:border-indigo-200 transition-all"
                    >
                      <span className="text-gray-800 font-medium leading-tight">
                        {rIdx + 1}. {reply}
                      </span>
                      <button
                        type="button"
                        onClick={() => handleDeletePresetReply(rIdx)}
                        className="p-1 text-gray-400 hover:text-red-600 transition-colors flex-shrink-0 cursor-pointer"
                        title="Xóa mẫu câu này"
                      >
                        <Trash2 className="w-3.5 h-3.5" />
                      </button>
                    </div>
                  ))}
                </div>
              </div>
            </div>
          )}

          {/* 2. GIAO DIỆN SUB-TAB 2: THỐNG KÊ METADATA AUDIO & BÌNH LUẬN NỔI BẬT */}
          {activeCreatorSubTab === "audio_stats_summary" && (
            <div>
              {runningAgentAction === "audio_stats_summary" ? (
                <div className="p-8 text-center bg-gray-50 rounded-3xl border border-dashed border-gray-200 space-y-2">
                  <Loader2 className="w-8 h-8 text-emerald-500 animate-spin mx-auto" />
                  <p className="text-xs font-bold text-gray-700">AI hỗ trợ đang phân tích thống kê...</p>
                  <p className="text-[11px] text-gray-400">Đang tổng hợp số liệu Metadata (lượt nghe, bình luận, đánh giá thực tế)</p>
                </div>
              ) : audioStatsResult?.metadata_summary ? (
                <div className="p-4 rounded-2xl bg-white border border-emerald-100 shadow-sm space-y-4 animate-fade-in">
                  <div className="flex items-center justify-between border-b border-gray-100 pb-2.5">
                    <h4 className="text-xs font-extrabold text-emerald-950 flex items-center gap-1.5">
                      <Sparkles className="w-4 h-4 text-emerald-600" /> Báo Cáo Thống Kê Metadata Audio Hiện Tại
                    </h4>
                    <div className="flex items-center gap-2">
                      <button
                        type="button"
                        onClick={() => handleRunCreatorAgent("audio_stats_summary")}
                        className="text-[10px] font-bold text-emerald-700 bg-emerald-50 hover:bg-emerald-100 px-2.5 py-1 rounded-lg border border-emerald-200 flex items-center gap-1 transition-colors cursor-pointer"
                      >
                        <RefreshCw className="w-3 h-3" /> Cập nhật
                      </button>
                      <span className="text-[10px] font-extrabold bg-emerald-100 text-emerald-800 px-2.5 py-1 rounded-lg">
                        Chỉ số thực tế bài đọc
                      </span>
                    </div>
                  </div>

                  {/* 3 Thẻ Chỉ số Metadata cốt lõi (Lượt nghe, Bình luận, Đánh giá) */}
                  <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                    <div className="p-3.5 rounded-2xl bg-indigo-50/70 border border-indigo-100 space-y-1">
                      <p className="text-[10px] font-extrabold text-indigo-600 uppercase tracking-wider">🎧 Lượt Nghe / Xem</p>
                      <p className="text-lg font-black text-indigo-950">{audioStatsResult.metadata_summary.total_views}</p>
                      <p className="text-[10px] text-indigo-600/80 font-medium">Tổng lượt học viên đã nghe</p>
                    </div>

                    <div className="p-3.5 rounded-2xl bg-purple-50/70 border border-purple-100 space-y-1">
                      <p className="text-[10px] font-extrabold text-purple-600 uppercase tracking-wider">💬 Tổng Bình Luận</p>
                      <p className="text-lg font-black text-purple-950">{audioStatsResult.metadata_summary.total_comments}</p>
                      <p className="text-[10px] text-purple-600/80 font-medium">Mật độ tương tác cao</p>
                    </div>

                    <div className="p-3.5 rounded-2xl bg-amber-50/70 border border-amber-100 space-y-1">
                      <p className="text-[10px] font-extrabold text-amber-700 uppercase tracking-wider">⭐ Đánh Giá Trung Bình</p>
                      <p className="text-lg font-black text-amber-950">{audioStatsResult.metadata_summary.avg_rating}</p>
                      <p className="text-[10px] text-amber-700/80 font-medium">Độc giả hài lòng xuất sắc</p>
                    </div>
                  </div>

                  {/* Danh sách Bình Luận Nổi Bật Tiêu Biểu */}
                  {audioStatsResult.metadata_summary.highlight_comments && (
                    <div className="space-y-2 pt-1">
                      <p className="text-[11px] font-extrabold text-gray-800 flex items-center gap-1.5">
                        💬 Bình Luận Nổi Bật Tiêu Biểu Từ Học Viên:
                      </p>
                      <div className="space-y-2">
                        {audioStatsResult.metadata_summary.highlight_comments.map((comment: string, idx: number) => (
                          <div key={idx} className="p-3 bg-gray-50 rounded-xl text-xs flex items-start gap-2 border border-gray-100">
                            <span className="text-[11px] text-amber-500 font-extrabold mt-0.5">💬</span>
                            <p className="text-xs text-gray-800 font-medium italic">"{comment}"</p>
                          </div>
                        ))}
                      </div>
                    </div>
                  )}

                  {/* 3 Gợi ý Chiến Lược Phát Triển Kênh Từ AI */}
                  {audioStatsResult.actionable_insights && (
                    <div className="pt-2 space-y-2 border-t border-gray-100">
                      <p className="text-[11px] font-extrabold text-emerald-900 flex items-center gap-1.5">
                        💡 Gợi Ý AI Định Hướng Phát Triển Kênh:
                      </p>
                      <div className="space-y-1.5">
                        {audioStatsResult.actionable_insights.map((insight: string, iIdx: number) => (
                          <div key={iIdx} className="p-2.5 rounded-xl bg-emerald-50/60 border border-emerald-100 text-xs flex items-start gap-2">
                            <span className="text-emerald-600 font-bold text-xs mt-0.5">✓</span>
                            <span className="text-emerald-950 font-medium leading-relaxed">{insight}</span>
                          </div>
                        ))}
                      </div>
                    </div>
                  )}
                </div>
              ) : (
                <div className="p-6 text-center bg-gray-50 rounded-2xl border border-dashed border-gray-200 space-y-3">
                  <Sparkles className="w-8 h-8 text-emerald-600 mx-auto opacity-70" />
                  <p className="text-xs font-bold text-gray-700">Chưa tải dữ liệu thống kê Metadata</p>
                  <button
                    type="button"
                    onClick={() => handleRunCreatorAgent("audio_stats_summary")}
                    className="px-4 py-2 bg-emerald-600 hover:bg-emerald-700 text-white rounded-xl text-xs font-extrabold transition-all cursor-pointer shadow-sm"
                  >
                    📊 Bắt đầu Phân Tích Thống Kê
                  </button>
                </div>
              )}
            </div>
          )}

          {/* 3. GIAO DIỆN SUB-TAB 3: TỐI ƯU SEO & TIÊU ĐỀ VIRAL */}
          {activeCreatorSubTab === "seo_enhancer" && (
            <div>
              {runningAgentAction === "seo_enhancer" ? (
                <div className="p-8 text-center bg-gray-50 rounded-3xl border border-dashed border-gray-200 space-y-2">
                  <Loader2 className="w-8 h-8 text-purple-500 animate-spin mx-auto" />
                  <p className="text-xs font-bold text-gray-700">AI Agent đang tối ưu SEO & Tiêu đề...</p>
                  <p className="text-[11px] text-gray-400">Đang gợi ý 3 tiêu đề Viral thu hút và bộ hashtag thịnh hành</p>
                </div>
              ) : seoEnhancerResult?.viral_titles ? (
                <div className="p-4 rounded-2xl bg-white border border-purple-100 shadow-sm space-y-4 animate-fade-in">
                  <div className="flex items-center justify-between border-b border-purple-100 pb-2">
                    <h4 className="text-xs font-extrabold text-purple-950 flex items-center gap-1.5">
                      <Award className="w-4 h-4 text-purple-600" /> Tiêu Đề & Mô Tả Gợi Ý Từ AI Agent
                    </h4>
                    <button
                      type="button"
                      onClick={() => handleRunCreatorAgent("seo_enhancer")}
                      className="text-[10px] font-bold text-purple-700 bg-purple-50 hover:bg-purple-100 px-2.5 py-1 rounded-lg border border-purple-200 flex items-center gap-1 transition-colors cursor-pointer"
                    >
                      <RefreshCw className="w-3 h-3" /> Gợi ý mới
                    </button>
                  </div>

                  <div className="space-y-2">
                    <p className="text-[11px] font-bold text-gray-500 uppercase tracking-wider">
                      Click vào tiêu đề để tự động sao chép:
                    </p>
                    {seoEnhancerResult.viral_titles.map((title: string, tIdx: number) => (
                      <div
                        key={tIdx}
                        onClick={() => {
                          navigator.clipboard.writeText(title);
                          showToast("success", "Đã sao chép tiêu đề!");
                        }}
                        className="p-3 bg-purple-50/60 hover:bg-purple-100/60 rounded-xl border border-purple-100 text-xs font-bold text-purple-950 cursor-pointer transition-all flex items-center justify-between"
                      >
                        <span>{tIdx + 1}. {title}</span>
                        <span className="text-[10px] text-purple-600 bg-white px-2 py-0.5 rounded shadow-xs">Sao chép</span>
                      </div>
                    ))}
                  </div>

                  {seoEnhancerResult.hashtags && (
                    <div className="flex flex-wrap gap-1.5 pt-2">
                      {seoEnhancerResult.hashtags.map((tag: string, hIdx: number) => (
                        <span key={hIdx} className="text-[11px] font-bold text-indigo-600 bg-indigo-50 px-2.5 py-1 rounded-lg">
                          {tag}
                        </span>
                      ))}
                    </div>
                  )}
                </div>
              ) : (
                <div className="p-6 text-center bg-gray-50 rounded-2xl border border-dashed border-gray-200 space-y-3">
                  <Award className="w-8 h-8 text-purple-600 mx-auto opacity-70" />
                  <p className="text-xs font-bold text-gray-700">Chưa có gợi ý tối ưu SEO & Tiêu đề</p>
                  <button
                    type="button"
                    onClick={() => handleRunCreatorAgent("seo_enhancer")}
                    className="px-4 py-2 bg-purple-600 hover:bg-purple-700 text-white rounded-xl text-xs font-extrabold transition-all cursor-pointer shadow-sm"
                  >
                    🏷️ Tạo Gợi Ý Tiêu Đề & Hashtag SEO
                  </button>
                </div>
              )}
            </div>
          )}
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

          {/* BƯỚC 1 & 2: KHUNG ĐẶT 1 MỐC THỜI GIAN ĐƠN ĐIỂM (HIỂN THỊ CÂU HỎI KHI NGHE ĐẾN MỐC NÀY) */}
          <div className="p-5 rounded-3xl bg-gradient-to-br from-indigo-900 via-indigo-800 to-slate-900 text-white space-y-4 shadow-xl">
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2 border-b border-white/10 pb-3">
              <div>
                <span className="text-[11px] font-bold text-amber-300 bg-amber-500/20 px-2.5 py-0.5 rounded-md border border-amber-400/30 inline-flex items-center gap-1 mb-1">
                  <Database className="w-3 h-3 text-amber-300" /> CSDL Supabase
                </span>
                <h3 className="text-sm font-extrabold flex items-center gap-2 text-white">
                  <SlidersHorizontal className="w-4 h-4 text-indigo-400" /> Thiết Lập Mốc Thời Gian Bật Câu Hỏi Trắc Nghiệm
                </h3>
                <p className="text-[11px] text-gray-300 mt-0.5">
                  Khi học viên nghe đến đúng mốc thời gian này, câu hỏi trắc nghiệm sẽ tự động bật lên.
                </p>
              </div>
              <span className="text-xs bg-white/10 px-3 py-1 rounded-xl border border-white/15 font-mono">
                Tổng thời lượng: <strong className="text-emerald-400">{formatSec(totalAudioSec)}</strong>
              </span>
            </div>

            {/* Slider Chọn 1 mốc duy nhất */}
            <div className="bg-white/5 p-4 rounded-2xl border border-white/10 space-y-3">
              <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2 text-xs font-semibold">
                <span className="text-amber-300 font-extrabold text-sm flex items-center gap-1.5">
                  📌 Mốc hiển thị câu hỏi: <strong className="text-emerald-400 font-mono text-base">{formatSec(singleCheckpointSec)}</strong>
                </span>
                <button
                  type="button"
                  onClick={() => setSingleCheckpointSec(Math.floor(currentTime))}
                  className="text-xs bg-indigo-500/70 hover:bg-indigo-500 px-3 py-1.5 rounded-xl text-white font-extrabold transition-all shadow-xs self-start sm:self-auto"
                >
                  📍 Lấy vị trí audio đang phát ({formatSec(currentTime)})
                </button>
              </div>
              <input
                type="range"
                min={0}
                max={totalAudioSec}
                value={singleCheckpointSec}
                onChange={(e) => setSingleCheckpointSec(Number(e.target.value))}
                className="w-full h-2 bg-white/20 rounded-lg appearance-none cursor-pointer accent-emerald-400"
              />
            </div>

            {/* THANH GẠT CHO PHÉP BỎ QUA CÂU HỎI & TỰ ĐỘNG BỎ QUA SAU 3S DÀNH CHO NGƯỜI KHIẾM THỊ */}
            <div className="flex items-center justify-between p-3.5 bg-white/10 rounded-2xl border border-white/10">
              <div>
                <p className="text-xs font-extrabold text-white">Nút "Bỏ qua câu hỏi"</p>
                <p className="text-[11px] text-amber-200">Cho phép người nghe bỏ qua câu hỏi</p>
              </div>
              <div className="flex items-center gap-2">
                <span className="text-xs font-bold text-amber-300">
                  {allowSkipQuiz ? "🟢 Bật" : "⚪ Tắt"}
                </span>
                <button
                  type="button"
                  onClick={() => handleToggleAllowSkipQuiz(!allowSkipQuiz)}
                  className={`relative inline-flex h-6 w-11 flex-shrink-0 cursor-pointer rounded-full border-2 border-transparent transition-colors duration-200 ease-in-out focus:outline-none ${allowSkipQuiz ? "bg-emerald-500" : "bg-gray-400"
                    }`}
                  role="switch"
                  aria-checked={allowSkipQuiz}
                >
                  <span
                    aria-hidden="true"
                    className={`pointer-events-none inline-block h-5 w-5 transform rounded-full bg-white shadow ring-0 transition duration-200 ease-in-out ${allowSkipQuiz ? "translate-x-5" : "translate-x-0"
                      }`}
                  />
                </button>
              </div>
            </div>

            {/* NÚT THÊM MỐC THỜI GIAN ĐƠN ĐIỂM */}
            <div className="flex justify-end pt-1">
              <button
                type="button"
                onClick={handleAddSegmentSlot}
                className="px-5 py-2.5 bg-emerald-500 hover:bg-emerald-400 text-slate-950 font-extrabold rounded-2xl text-xs transition-all shadow-lg flex items-center gap-2 cursor-pointer"
              >
                <FolderPlus className="w-4 h-4" />Lưu Mốc Thời Gian {formatSec(singleCheckpointSec)}
              </button>
            </div>
          </div>

          {/* HỘP CÂU HỎI CHƯA GẮN MỐC THỜI GIAN & NÚT PHÂN BỔ TỰ ĐỘNG */}
          {(() => {
            const unassigned = quizQuestions.filter(
              (q) => typeof q.timestamp_seconds !== "number" || q.timestamp_seconds <= 0
            );

            if (unassigned.length === 0) return null;

            return (
              <div className="p-4 rounded-2xl bg-amber-500/10 border border-amber-500/20 space-y-3">
                <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2">
                  <div className="flex items-center gap-2">
                    <HelpCircle className="w-5 h-5 text-amber-500 flex-shrink-0" />
                    <div>
                      <h4 className="text-xs font-extrabold text-amber-900 uppercase tracking-wider">
                        Có {unassigned.length} câu hỏi chưa gán mốc thời gian
                      </h4>
                      <p className="text-[11px] text-amber-800/80">
                        Các câu hỏi này chưa hiển thị trên thanh audio. Hãy gán mốc thời gian để học viên làm trắc nghiệm khi nghe.
                      </p>
                    </div>
                  </div>

                  <button
                    type="button"
                    onClick={handleAutoDistributeQuestions}
                    className="px-4 py-2 bg-amber-500 hover:bg-amber-400 text-slate-950 text-xs font-extrabold rounded-xl transition-all shadow-md flex items-center gap-1.5 whitespace-nowrap self-start sm:self-auto cursor-pointer"
                  >
                    <Sparkles className="w-4 h-4" /> 🪄 AI Auto Phân Bổ Mốc Tự Động
                  </button>
                </div>

                <div className="space-y-2 max-h-40 overflow-y-auto pr-1">
                  {unassigned.map((q, idx) => (
                    <div
                      key={q.id}
                      className="p-2.5 rounded-xl bg-white border border-amber-200/60 shadow-xs flex items-center justify-between text-xs gap-2"
                    >
                      <span className="truncate font-semibold text-gray-800 flex-1">
                        {idx + 1}. {q.question_text}
                      </span>
                      <button
                        type="button"
                        onClick={() => handleAssignQuestionTimestamp(q.id, Math.floor(currentTime))}
                        className="px-2.5 py-1 bg-emerald-600 hover:bg-emerald-700 text-white text-[11px] font-extrabold rounded-lg transition-all flex items-center gap-1 whitespace-nowrap"
                      >
                        📍 Gán mốc {formatSec(currentTime)}
                      </button>
                    </div>
                  ))}
                </div>
              </div>
            );
          })()}

          {/* BƯỚC 3 & 3B: GIAO DIỆN CHỨA CÁC ĐIỂM MỐC ĐÃ CẮT (DANH SÁCH CÁC PHÂN ĐOẠN) */}
          <div className="space-y-4">
            <div className="flex items-center justify-between">
              <div>
                <span className="text-[11px] font-bold text-indigo-600 bg-indigo-50 px-2.5 py-0.5 rounded-md border border-indigo-100 inline-block mb-0.5">
                  Đã Lưu CSDL Supabase
                </span>
                <h4 className="text-xs font-extrabold text-gray-900 uppercase tracking-wider flex items-center gap-1.5">
                  <Layers className="w-4 h-4 text-indigo-600" /> Các mốc thời gian đã lưu ({segments.length} mốc)
                </h4>
              </div>
            </div>

            {segments.length === 0 ? (
              <div className="text-center py-8 bg-gray-50 rounded-3xl border border-dashed border-gray-200 text-gray-400 text-xs space-y-1">
                <Layers className="w-8 h-8 text-indigo-300 mx-auto mb-1" />
                <p className="font-bold text-gray-600">Chưa có mốc thời gian hiển thị câu hỏi nào</p>
                <p className="text-[11px] text-gray-400">
                  Chọn 1 mốc thời gian ở khung trên rồi bấm <strong>"Lưu Mốc Thời Gian"</strong>.
                </p>
              </div>
            ) : (
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                {segments.map((seg, idx) => {
                  const questionsInSeg = quizQuestions.filter(
                    (q) =>
                      typeof q.timestamp_seconds === "number" &&
                      q.timestamp_seconds === seg.startTime
                  );

                  const isTargeting = activeTargetSegment?.id === seg.id;

                  return (
                    <div
                      key={seg.id}
                      className={`p-4 rounded-3xl border transition-all space-y-3 relative ${isTargeting
                        ? "bg-indigo-50/40 border-indigo-300 ring-2 ring-indigo-500/20 shadow-md"
                        : "bg-white border-gray-200 hover:border-indigo-200 shadow-xs"
                        }`}
                    >
                      <div className="flex items-start justify-between gap-2 border-b border-gray-100 pb-2.5">
                        <div>
                          <div className="flex items-center gap-2">
                            <span className="text-[10px] font-bold px-2 py-0.5 bg-indigo-600 text-white rounded-md">
                              Mốc #{idx + 1}
                            </span>
                            {totalAudioSec > 0 && seg.startTime > totalAudioSec && (
                              <span className="text-[10px] font-bold px-2 py-0.5 bg-red-100 text-red-700 rounded-md border border-red-200">
                                ⚠️ Vượt quá thời lượng bài audio ({formatSec(seg.startTime)} &gt; {formatSec(totalAudioSec)})
                              </span>
                            )}
                          </div>
                          <h5 className="text-xs font-extrabold text-gray-900 mt-1 flex items-center gap-2">
                            ⏱️ Hiển thị tại mốc: {formatSec(seg.startTime)}
                            {totalAudioSec > 0 && seg.startTime > totalAudioSec && (
                              <button
                                type="button"
                                onClick={() => handleAssignQuestionTimestamp(questionsInSeg[0]?.id || "", totalAudioSec)}
                                className="text-[10px] bg-red-600 hover:bg-red-700 text-white font-bold px-2 py-0.5 rounded-lg transition-all"
                                title="Bấm để điều chỉnh mốc thời gian bằng đúng thời lượng bài audio"
                              >
                                📍 Chỉnh về {formatSec(totalAudioSec)}
                              </button>
                            )}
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
                            onClick={() => setSegmentToDelete(seg)}
                            className="p-1.5 text-gray-400 hover:text-red-600 transition-colors cursor-pointer"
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
                                    onClick={() => setQuestionToDelete(q)}
                                    className="p-1 text-gray-400 hover:text-red-600 rounded-md transition-colors cursor-pointer"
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
                            Nộp File Excel vào mốc ({formatSec(seg.startTime)})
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
                <Database className="w-4 h-4 text-emerald-600" />Chi tiết các câu hỏi ({quizQuestions.length} câu)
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
                            onClick={() => setQuestionToDelete(q)}
                            className="p-1.5 text-gray-400 hover:text-red-600 transition-colors cursor-pointer"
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
                            className={`p-2.5 rounded-xl text-xs border font-medium ${oIdx === q.correct_option_index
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
          onClick={() => {
            if (allowSkipQuiz) {
              setActiveSegPractice(null);
            } else {
              showToast("warning", "⚠️ Bài học này bắt buộc bạn phải trả lời câu hỏi mới có thể tiếp tục nghe!");
            }
          }}
        >
          <div
            className="bg-white rounded-3xl shadow-2xl p-6 sm:p-8 w-full max-w-xl animate-scale-in space-y-6 border border-indigo-100 relative"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between border-b pb-3 border-gray-100">
              <div>
                <span className="text-[10px] font-bold bg-indigo-600 text-white px-2.5 py-0.5 rounded-md">
                  Luyện tập trắc nghiệm Mốc thời gian ({formatSec(activeSegPractice.segment.startTime)})
                </span>
                <h3 className="text-base font-extrabold text-gray-900 mt-1">
                  Câu hỏi {activeSegPractice.currentIndex + 1} / {activeSegPractice.questions.length}
                </h3>
              </div>
              {allowSkipQuiz ? (
                <button
                  type="button"
                  onClick={() => setActiveSegPractice(null)}
                  className="text-gray-400 hover:text-gray-600 p-1 cursor-pointer transition-colors"
                  title="Bỏ qua câu hỏi"
                >
                  <XCircle className="w-6 h-6" />
                </button>
              ) : (
                <span className="text-[11px] font-bold text-rose-700 bg-rose-50 border border-rose-200 px-2.5 py-1 rounded-xl shadow-2xs">
                  🔒 Bắt buộc trả lời
                </span>
              )}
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

                  <div className="flex items-center gap-2 pt-2 border-t border-gray-100">
                    {allowSkipQuiz && (
                      <button
                        type="button"
                        onClick={() => {
                          if (activeSegPractice) {
                            const targetSec = activeSegPractice.segment.startTime;
                            const updatedCompleted = Array.from(new Set([...completedCheckpoints, targetSec]));
                            setCompletedCheckpoints(updatedCompleted);
                            try {
                              sessionStorage.setItem(`als_completed_checkpoints_${lessonId}`, JSON.stringify(updatedCompleted));
                            } catch (e) { }
                          }
                          setActiveSegPractice(null);
                          if (audioRef.current && audioRef.current.paused) {
                            audioRef.current.play();
                          }
                          showToast("info", "⏩ Đã bỏ qua câu hỏi mốc thời gian này!");
                        }}
                        className="px-4 py-3 bg-amber-50 hover:bg-amber-100 border border-amber-200 text-amber-900 rounded-2xl text-xs font-extrabold transition-all whitespace-nowrap flex items-center gap-1.5 cursor-pointer"
                        title="Bỏ qua câu hỏi mốc này"
                      >
                        <span className="animate-pulse">⚡</span> ⏩ Bỏ qua ({skipCountdown}s)
                      </button>
                    )}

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
                        className="flex-1 py-3 bg-indigo-600 hover:bg-indigo-700 text-white rounded-2xl text-xs font-bold transition-all shadow-md disabled:opacity-50 cursor-pointer"
                      >
                        Xác nhận Đáp án
                      </button>
                    ) : (
                      <button
                        type="button"
                        onClick={() => {
                          if (activeSegPractice.currentIndex < activeSegPractice.questions.length - 1) {
                            handleNextSegQuestion();
                          } else {
                            if (activeSegPractice) {
                              const targetSec = activeSegPractice.segment.startTime;
                              const updatedCompleted = Array.from(new Set([...completedCheckpoints, targetSec]));
                              setCompletedCheckpoints(updatedCompleted);
                              try {
                                sessionStorage.setItem(`als_completed_checkpoints_${lessonId}`, JSON.stringify(updatedCompleted));
                              } catch (e) { }
                            }
                            setActiveSegPractice(null);
                            if (audioRef.current && audioRef.current.paused) {
                              audioRef.current.play();
                            }
                            showToast(
                              "success",
                              `🎉 Bạn đã hoàn thành câu hỏi mốc thời gian này!`
                            );
                          }
                        }}
                        className="flex-1 py-3 bg-emerald-600 hover:bg-emerald-700 text-white rounded-2xl text-xs font-bold transition-all shadow-md flex items-center justify-center gap-2 cursor-pointer"
                      >
                        {activeSegPractice.currentIndex < activeSegPractice.questions.length - 1 ? (
                          <>
                            Câu Tiếp Theo <ChevronRight className="w-4 h-4" />
                          </>
                        ) : (
                          <>
                            🎉 Hoàn thành ({activeSegPractice.score + (activeSegPractice.selectedOption === q.correct_option_index ? 1 : 0)} / {activeSegPractice.questions.length})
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

      {/* MODAL XÁC NHẬN XÓA MỐC THỜI GIAN THEO DẠNG GLASSMORPHISM CAO CẤP */}
      {segmentToDelete && (
        <div className="fixed inset-0 z-50 bg-slate-900/60 backdrop-blur-sm flex items-center justify-center p-4 animate-fade-in">
          <div className="bg-white rounded-3xl p-6 max-w-md w-full shadow-2xl border border-red-100 space-y-4 text-left transform transition-all scale-100">
            <div className="flex items-start gap-3.5">
              <div className="p-3 bg-red-100 text-red-600 rounded-2xl flex-shrink-0 mt-0.5">
                <Trash2 className="w-6 h-6 text-red-600" />
              </div>
              <div>
                <h4 className="text-sm font-extrabold text-gray-900">
                  Xác nhận xóa mốc thời gian ({formatSec(segmentToDelete.startTime)})
                </h4>
                <p className="text-xs text-gray-500 mt-0.5">
                  Thao tác này sẽ dọn dẹp mốc khỏi danh sách hiển thị.
                </p>
              </div>
            </div>

            <div className="p-3.5 bg-red-50/70 border border-red-100 rounded-2xl text-xs text-red-900 leading-relaxed font-medium">
              ⚠️ Mốc thời gian <strong>{formatSec(segmentToDelete.startTime)}</strong> và tất cả <strong>{quizQuestions.filter((q) => q.timestamp_seconds === segmentToDelete.startTime).length} câu hỏi</strong> thuộc mốc này sẽ bị <strong>xóa vĩnh viễn khỏi CSDL</strong>.
            </div>

            <div className="flex items-center justify-end gap-2.5 pt-2 border-t border-gray-100">
              <button
                type="button"
                onClick={() => setSegmentToDelete(null)}
                disabled={isDeletingSegment}
                className="px-4 py-2.5 bg-gray-100 hover:bg-gray-200 text-gray-700 text-xs font-bold rounded-xl transition-all cursor-pointer"
              >
                Hủy bỏ
              </button>

              <button
                type="button"
                onClick={confirmDeleteSegment}
                disabled={isDeletingSegment}
                className="px-4 py-2.5 bg-red-600 hover:bg-red-700 text-white text-xs font-extrabold rounded-xl shadow-md shadow-red-600/20 transition-all flex items-center gap-1.5 cursor-pointer disabled:opacity-50"
              >
                {isDeletingSegment ? (
                  <>
                    <Loader2 className="w-4 h-4 animate-spin" /> Đang xóa...
                  </>
                ) : (
                  <>
                    <Trash2 className="w-4 h-4" /> Đồng ý xóa mốc
                  </>
                )}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* MODAL XÁC NHẬN XÓA CÂU HỎI ĐƠN LẺ DẠNG GLASSMORPHISM CAO CẤP */}
      {questionToDelete && (
        <div className="fixed inset-0 z-50 bg-slate-900/60 backdrop-blur-sm flex items-center justify-center p-4 animate-fade-in">
          <div className="bg-white rounded-3xl p-6 max-w-md w-full shadow-2xl border border-red-100 space-y-4 text-left transform transition-all scale-100">
            <div className="flex items-start gap-3.5">
              <div className="p-3 bg-red-100 text-red-600 rounded-2xl flex-shrink-0 mt-0.5">
                <Trash2 className="w-6 h-6 text-red-600" />
              </div>
              <div>
                <h4 className="text-sm font-extrabold text-gray-900">
                  Xác nhận xóa câu hỏi trắc nghiệm
                </h4>
                <p className="text-xs text-gray-500 mt-0.5">
                  Thao tác này sẽ xóa câu hỏi vĩnh viễn khỏi CSDL bài học.
                </p>
              </div>
            </div>

            <div className="p-3.5 bg-gray-50 border border-gray-200/80 rounded-2xl space-y-1.5">
              <p className="text-[10px] font-bold text-gray-400 uppercase tracking-wider">Nội dung câu hỏi:</p>
              <p className="text-xs font-bold text-gray-900 leading-snug">
                "{questionToDelete.question_text}"
              </p>
              {typeof questionToDelete.timestamp_seconds === "number" && questionToDelete.timestamp_seconds > 0 && (
                <span className="inline-block text-[10px] font-bold text-indigo-600 bg-indigo-50 px-2 py-0.5 rounded-md mt-1">
                  ⏱️ Mốc thời gian: {formatSec(questionToDelete.timestamp_seconds)}
                </span>
              )}
            </div>

            <div className="flex items-center justify-end gap-2.5 pt-2 border-t border-gray-100">
              <button
                type="button"
                onClick={() => setQuestionToDelete(null)}
                disabled={isDeletingQuestion}
                className="px-4 py-2.5 bg-gray-100 hover:bg-gray-200 text-gray-700 text-xs font-bold rounded-xl transition-all cursor-pointer"
              >
                Hủy bỏ
              </button>

              <button
                type="button"
                onClick={confirmDeleteQuestion}
                disabled={isDeletingQuestion}
                className="px-4 py-2.5 bg-red-600 hover:bg-red-700 text-white text-xs font-extrabold rounded-xl shadow-md shadow-red-600/20 transition-all flex items-center gap-1.5 cursor-pointer disabled:opacity-50"
              >
                {isDeletingQuestion ? (
                  <>
                    <Loader2 className="w-4 h-4 animate-spin" /> Đang xóa...
                  </>
                ) : (
                  <>
                    <Trash2 className="w-4 h-4" /> Đồng ý xóa câu hỏi
                  </>
                )}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
