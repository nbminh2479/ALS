"use client";

import {
  useState, useEffect } from "react";
import {
  Users,
  Award,
  Plus,
  Trash2,
  Edit2,
  Save,
  CheckCircle,
  Clock,
  BookOpen,
  Trophy,
  Flame,
  UserCheck,
  Settings,
  Sparkles,
  MapPin,
  ChevronRight,
  Zap,
  Lock,
  Unlock,
  Layers,
  Upload,
  FileAudio,
  ShieldAlert,
  FolderTree,
  Compass,
  Route,
  GitBranch,
  Mail,
  Phone,
  MessageSquare,
  AlertTriangle,
  FileText,
  Send,
  ExternalLink,
  Copy,
  Check,
  HelpCircle,
  Info,
} from "lucide-react";
import { useToast } from "@/components/ui/Toast";
import { createClient } from "@/lib/supabase/client";
import TopicSelector, { resolveTopicIdIfNeeded } from "@/components/ui/TopicSelector";
import ConfirmModal from "@/components/ui/ConfirmModal";
import * as XLSX from "xlsx";

export default function CreatorCommunityPage() {
  const [loading, setLoading] = useState(true);
  const [community, setCommunity] = useState<any>(null);
  const [members, setMembers] = useState<any[]>([]);
  const [missions, setMissions] = useState<any[]>([]);
  const [roadmaps, setRoadmaps] = useState<any[]>([]);
  const [selectedRoadmapId, setSelectedRoadmapId] = useState<string | "all">("all");
  const [myLessons, setMyLessons] = useState<any[]>([]);
  const [topics, setTopics] = useState<any[]>([]);
  const [activeTab, setActiveTab] = useState<"roadmap" | "missions" | "members" | "seasons" | "settings">("roadmap");

  // Confirm Modal State
  const [confirmModal, setConfirmModal] = useState<{
    isOpen: boolean;
    title: string;
    message: string;
    confirmText?: string;
    variant?: "danger" | "warning" | "info";
    onConfirm: () => void;
  }>({
    isOpen: false,
    title: "",
    message: "",
    onConfirm: () => { },
  });

  const openConfirm = (
    title: string,
    message: string,
    onConfirm: () => void,
    variant: "danger" | "warning" | "info" = "danger",
    confirmText: string = "Xác Nhận"
  ) => {
    setConfirmModal({
      isOpen: true,
      title,
      message,
      variant,
      confirmText,
      onConfirm: () => {
        onConfirm();
        setConfirmModal((prev) => ({ ...prev, isOpen: false }));
      },
    });
  };

  // Community Settings Form State
    // Creator Seasons State
  const [creatorSeasons, setCreatorSeasons] = useState<any[]>([]);
  const [creatorLeaderboard, setCreatorLeaderboard] = useState<any[]>([]);
  const [activeSeasonInfo, setActiveSeasonInfo] = useState<any>(null);
  const [loadingSeasons, setLoadingSeasons] = useState(false);
  const [selectedSeasonForModal, setSelectedSeasonForModal] = useState<any>(null);

    const fetchCreatorSeasons = async () => {
    setLoadingSeasons(true);
    try {
      const res = await fetch("/api/admin/seasons");
      const data = await res.json();
      setActiveSeasonInfo(data.activeSeason || null);
      setCreatorSeasons(data.seasons || []);

      // Lấy chi tiết mùa active hoặc mùa đầu tiên để hiển thị BXH tổng
      const targetId = data.activeSeason?.id || data.seasons?.[0]?.id;
      if (targetId) {
        const detailRes = await fetch(`/api/admin/seasons?season_id=${targetId}`);
        const detailData = await detailRes.json();
        setCreatorLeaderboard(detailData.rankings || []);
      }
    } catch (e) {
      console.error("Lỗi tải lịch sử mùa giải:", e);
    } finally {
      setLoadingSeasons(false);
    }
  };

  const [name, setName] = useState("");
  const [description, setDescription] = useState("");
  const [bannerUrl, setBannerUrl] = useState("");
  const [logoUrl, setLogoUrl] = useState("");
  const [isRecruiting, setIsRecruiting] = useState(true);
  const [savingSettings, setSavingSettings] = useState(false);

  // New Roadmap Modal Form
  const [showRoadmapModal, setShowRoadmapModal] = useState(false);
  const [roadmapTitle, setRoadmapTitle] = useState("");
  const [roadmapDesc, setRoadmapDesc] = useState("");
  const [unlockType, setUnlockType] = useState<"parallel" | "sequential">("parallel");
  const [prerequisiteRoadmapId, setPrerequisiteRoadmapId] = useState("");
  const [addingRoadmap, setAddingRoadmap] = useState(false);

  // Visual Overview Path Graph Modal State
  const [showOverviewModal, setShowOverviewModal] = useState(false);

  // New Mission Modal Form (Có hỗ trợ Tải Audio Mới Trực Tiếp)
  const [showMissionModal, setShowMissionModal] = useState(false);
  const [audioMode, setAudioMode] = useState<"existing" | "upload">("existing");
  const [missionTitle, setMissionTitle] = useState("");
  const [missionDesc, setMissionDesc] = useState("");
  const [selectedLessonId, setSelectedLessonId] = useState("");
  const [targetRoadmapId, setTargetRoadmapId] = useState("");
  const [pointsReward, setPointsReward] = useState<number | "">(50);

  // Direct Upload Audio Modal States
  const [uploadFile, setUploadFile] = useState<File | null>(null);
  const [selectedTopicId, setSelectedTopicId] = useState("");
  const [isCommunityOnly, setIsCommunityOnly] = useState(true);
  const [isSeekDisabled, setIsSeekDisabled] = useState<boolean>(false);
  const [addingMission, setAddingMission] = useState(false);

  // Appeal & Contact Support Modals State for Frozen Community
  const [showAppealModal, setShowAppealModal] = useState(false);
  const [showContactModal, setShowContactModal] = useState(false);
  const [appealCategory, setAppealCategory] = useState("Cộng đồng bị báo cáo sai sự thật / công kích ác ý");
  const [appealReason, setAppealReason] = useState("");
  const [submittingAppeal, setSubmittingAppeal] = useState(false);
  const [existingAppeal, setExistingAppeal] = useState<any>(null);
  const [loadingAppeal, setLoadingAppeal] = useState(false);
  const [copiedEmail, setCopiedEmail] = useState(false);
  const [copiedHotline, setCopiedHotline] = useState(false);

  const fetchAppealStatus = async (communityId: string) => {
    try {
      setLoadingAppeal(true);
      const res = await fetch(`/api/creator/community/appeal?community_id=${communityId}`);
      const data = await res.json();
      if (data.appeal) {
        setExistingAppeal(data.appeal);
      } else {
        setExistingAppeal(null);
      }
    } catch (e) {
      console.error("Lỗi lấy trạng thái khiếu nại:", e);
    } finally {
      setLoadingAppeal(false);
    }
  };

  const handleSendAppeal = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!appealReason.trim()) {
      showToast("error", "Vui lòng nhập nội dung giải trình chi tiết!");
      return;
    }
    setSubmittingAppeal(true);
    try {
      const res = await fetch("/api/creator/community/appeal", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          community_id: community.id,
          reason_category: appealCategory,
          appeal_reason: appealReason.trim(),
        }),
      });
      const data = await res.json();
      if (res.ok && data.success) {
        showToast("success", data.message || "Đã gửi đơn khiếu nại thành công!");
        setShowAppealModal(false);
        setAppealReason("");
        await fetchAppealStatus(community.id);
      } else {
        showToast("error", data.error || "Không thể gửi đơn khiếu nại");
      }
    } catch (e: any) {
      showToast("error", e.message || "Lỗi gửi khiếu nại");
    } finally {
      setSubmittingAppeal(false);
    }
  };

  const handleCopyText = (text: string, type: "email" | "hotline") => {
    navigator.clipboard.writeText(text);
    if (type === "email") {
      setCopiedEmail(true);
      setTimeout(() => setCopiedEmail(false), 2000);
    } else {
      setCopiedHotline(true);
      setTimeout(() => setCopiedHotline(false), 2000);
    }
    showToast("success", `Đã sao chép ${type === "email" ? "Email" : "Số Hotline"} vào bộ nhớ tạm!`);
  };

  // States & Handlers cho Modal Chỉnh Sửa Lộ Trình
  const [showEditRoadmapModal, setShowEditRoadmapModal] = useState(false);
  const [editingRoadmap, setEditingRoadmap] = useState<any>(null);
  const [editRoadmapTitle, setEditRoadmapTitle] = useState("");
  const [editRoadmapDesc, setEditRoadmapDesc] = useState("");
  const [editUnlockType, setEditUnlockType] = useState<"parallel" | "sequential">("parallel");
  const [editPrerequisiteRoadmapId, setEditPrerequisiteRoadmapId] = useState("");
  const [updatingRoadmap, setUpdatingRoadmap] = useState(false);

  const openEditRoadmap = (rm: any) => {
    setEditingRoadmap(rm);
    setEditRoadmapTitle(rm.title || "");
    setEditRoadmapDesc(rm.description || "");
    setEditUnlockType(rm.unlock_type === "sequential" ? "sequential" : "parallel");
    setEditPrerequisiteRoadmapId(rm.prerequisite_roadmap_id || "");
    setShowEditRoadmapModal(true);
  };

  const handleUpdateRoadmap = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!editingRoadmap || !editRoadmapTitle.trim()) {
      showToast("error", "Vui lòng nhập tên Lộ trình");
      return;
    }
    setUpdatingRoadmap(true);
    try {
      const res = await fetch("/api/creator/community/roadmaps", {
        method: "PUT",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          id: editingRoadmap.id,
          title: editRoadmapTitle.trim(),
          description: editRoadmapDesc,
          unlock_type: editUnlockType,
          prerequisite_roadmap_id: editUnlockType === "sequential" ? editPrerequisiteRoadmapId || null : null,
        }),
      });
      const data = await res.json();
      if (res.ok && data.success) {
        showToast("success", "Đã cập nhật Lộ trình thành công!");
        setShowEditRoadmapModal(false);
        fetchCommunityData(true);
      } else {
        showToast("error", data.error || "Không thể cập nhật Lộ trình");
      }
    } catch (err: any) {
      showToast("error", err.message || "Lỗi cập nhật");
    } finally {
      setUpdatingRoadmap(false);
    }
  };

  // States & Handlers cho Modal Chỉnh Sửa Chặng Nhiệm Vụ
  const [showEditMissionModal, setShowEditMissionModal] = useState(false);
  const [editingMission, setEditingMission] = useState<any>(null);
  const [editMissionTitle, setEditMissionTitle] = useState("");
  const [editMissionDesc, setEditMissionDesc] = useState("");
  const [editMissionRoadmapId, setEditMissionRoadmapId] = useState("");
  const [editMissionLessonId, setEditMissionLessonId] = useState("");
  const [updatingMission, setUpdatingMission] = useState(false);

  const openEditMission = (m: any) => {
    setEditingMission(m);
    setEditMissionTitle(m.title || "");
    setEditMissionDesc(m.description || "");
    setEditMissionRoadmapId(m.roadmap_id || "");
    setEditMissionLessonId(m.lesson_id || "");
    setShowEditMissionModal(true);
  };

  const handleUpdateMission = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!editingMission || !editMissionTitle.trim()) {
      showToast("error", "Vui lòng nhập tiêu đề Chặng");
      return;
    }
    setUpdatingMission(true);
    try {
      const res = await fetch("/api/creator/community/missions", {
        method: "PUT",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          id: editingMission.id,
          title: editMissionTitle.trim(),
          description: editMissionDesc,
          roadmap_id: editMissionRoadmapId || null,
          lesson_id: editMissionLessonId || null,
        }),
      });
      const data = await res.json();
      if (res.ok && data.success) {
        showToast("success", "Đã cập nhật Chặng thành công!");
        setShowEditMissionModal(false);
        fetchCommunityData(true);
      } else {
        showToast("error", data.error || "Không thể cập nhật Chặng");
      }
    } catch (err: any) {
      showToast("error", err.message || "Lỗi cập nhật");
    } finally {
      setUpdatingMission(false);
    }
  };


  const [hasQuizDirect, setHasQuizDirect] = useState(false);
  const [quizQuestionsDirect, setQuizQuestionsDirect] = useState<any[]>([]);
  const [createdCheckpointsDirect, setCreatedCheckpointsDirect] = useState<number[]>([]);
  const [newCheckpointSecDirect, setNewCheckpointSecDirect] = useState<number>(0);
  const [activeUploadTargetSecDirect, setActiveUploadTargetSecDirect] = useState<number | null>(null);

  const formatSec = (s: number) => {
    const m = Math.floor(s / 60);
    const sec = s % 60;
    return `${m}:${sec.toString().padStart(2, "0")}`;
  };

  const handleAddCheckpointDirect = (sec: number) => {
    if (sec <= 0) {
      showToast("warning", "Vui lòng nhập số giây mốc thời gian lớn hơn 0");
      return;
    }
    if (createdCheckpointsDirect.includes(sec)) {
      showToast("info", `Mốc ${formatSec(sec)} đã tồn tại.`);
      return;
    }

    setCreatedCheckpointsDirect((prev) => [...prev, sec].sort((a, b) => a - b));

    const unassigned = quizQuestionsDirect.filter((q) => !q.timestamp_seconds || q.timestamp_seconds <= 0);
    if (unassigned.length > 0) {
      let assigned = false;
      setQuizQuestionsDirect((prev) => {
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
      showToast("success", `🎉 Đã tạo mốc thời gian ${formatSec(sec)}! Bấm "Thêm câu" hoặc "Nộp Excel" vào mốc này.`);
    }
  };

  const handleDeleteCheckpointSlotDirect = (sec: number) => {
    const questionsInCheckpoint = quizQuestionsDirect.filter((q) => q.timestamp_seconds === sec);
    if (confirm(`Bạn có chắc chắn muốn xóa mốc ${formatSec(sec)} cùng ${questionsInCheckpoint.length} câu hỏi thuộc mốc này?`)) {
      setQuizQuestionsDirect((prev) => prev.filter((q) => q.timestamp_seconds !== sec));
      setCreatedCheckpointsDirect((prev) => prev.filter((item) => item !== sec));
      showToast("success", `🗑️ Đã xóa mốc ${formatSec(sec)}!`);
    }
  };

  const handleAddQuestionDirect = (targetSec?: number) => {
    setQuizQuestionsDirect((prev) => [
      ...prev,
      {
        question_text: "",
        options: ["", "", "", ""],
        correct_option_index: 0,
        timestamp_seconds: targetSec || null,
      },
    ]);
  };

  const handleExcelFileUploadForCheckpointDirect = (targetSec: number) => {
    setActiveUploadTargetSecDirect(targetSec);
    const inputEl = document.getElementById("quiz-file-input-direct-checkpoint") as HTMLInputElement;
    if (inputEl) {
      inputEl.value = "";
      inputEl.click();
    }
  };

  const handleFileUploadForCheckpointChangeDirect = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file || activeUploadTargetSecDirect === null) return;
    const targetSec = activeUploadTargetSecDirect;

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

          const importedQuestions: any[] = [];
          for (const row of parsedRows as any[]) {
            const question = row.Question || row.question || "";
            const ans1 = row.Answer1 || row.answer1 || row.Ans1 || "";
            const ans2 = row.Answer2 || row.answer2 || row.Ans2 || "";
            const ans3 = row.Answer3 || row.answer3 || row.Ans3 || "";
            const ans4 = row.Answer4 || row.answer4 || row.Ans4 || "";
            const correctAns = row.CorrectAnswer || row.correctAnswer || row.Correct || "";

            if (!question || !ans1 || !ans2 || !ans3 || !ans4) continue;

            const cleanCorrect = String(correctAns).trim().toLowerCase();
            let correctIdx = 0;
            if (cleanCorrect === String(ans1).trim().toLowerCase() || cleanCorrect === "1" || cleanCorrect === "a") correctIdx = 0;
            else if (cleanCorrect === String(ans2).trim().toLowerCase() || cleanCorrect === "2" || cleanCorrect === "b") correctIdx = 1;
            else if (cleanCorrect === String(ans3).trim().toLowerCase() || cleanCorrect === "3" || cleanCorrect === "c") correctIdx = 2;
            else if (cleanCorrect === String(ans4).trim().toLowerCase() || cleanCorrect === "4" || cleanCorrect === "d") correctIdx = 3;

            importedQuestions.push({
              question_text: String(question),
              options: [String(ans1), String(ans2), String(ans3), String(ans4)],
              correct_option_index: correctIdx,
              timestamp_seconds: targetSec,
            });
          }

          if (importedQuestions.length > 0) {
            setQuizQuestionsDirect((prev) => [...prev, ...importedQuestions]);
            showToast("success", `🎉 Đã nạp ${importedQuestions.length} câu hỏi Excel vào mốc ${formatSec(targetSec)}!`);
          } else {
            showToast("warning", "Không tìm thấy câu hỏi hợp lệ trong file Excel.");
          }
        } catch (err) {
          showToast("error", "Lỗi phân tích file Excel.");
        }
      };
      reader.readAsArrayBuffer(file);
    }
    e.target.value = "";
  };

  const [memberSubTab, setMemberSubTab] = useState<"xp" | "streak">("xp");

  const getTierProgressInfo = (totalPoints: number = 0, currentTier: string = "Bronze") => {
    let rem = totalPoints;
    let tier = "Bronze";
    let tierLabel = "🥉 Hạng Đồng";

    // 🥉 Bronze -> Silver: Cần 100,000 XP
    if (rem >= 100000) {
      rem -= 100000;
      tier = "Silver";
      tierLabel = "🥈 Hạng Bạc";

      // 🥈 Silver -> Gold: Cần cày thêm 700,000 XP nữa
      if (rem >= 700000) {
        rem -= 700000;
        tier = "Gold";
        tierLabel = "🪙 Hạng Vàng";

        // 🪙 Gold -> Platinum: Cần cày thêm 2,500,000 XP nữa
        if (rem >= 2500000) {
          rem -= 2500000;
          tier = "Platinum";
          tierLabel = "⚪ Bạch Kim";

          // ⚪ Platinum -> Diamond: Cần cày thêm 10,000,000 XP nữa
          if (rem >= 10000000) {
            rem -= 10000000;
            tier = "Diamond";
            tierLabel = "💎 Kim Cương";
          }
        }
      }
    }

    let targetXP = 100000;
    let nextTierName = "🥈 Hạng Bạc (Cần 100k XP)";

    if (tier === "Silver") {
      targetXP = 700000;
      nextTierName = "🪙 Hạng Vàng (Cần thêm 700k XP)";
    } else if (tier === "Gold") {
      targetXP = 2500000;
      nextTierName = "⚪ Bạch Kim (Cần thêm 2.5tr XP)";
    } else if (tier === "Platinum") {
      targetXP = 10000000;
      nextTierName = "💎 Kim Cương (Cần thêm 10tr XP)";
    } else if (tier === "Diamond") {
      targetXP = 0;
      nextTierName = "";
    }

    const tierPoints = rem; // Điểm tích lũy ở cấp Rank hiện tại (Reset về 0 khi vừa thăng cấp!)
    const pct = targetXP > 0 ? Math.min(100, Math.floor((tierPoints / targetXP) * 100)) : 100;

    return {
      tier,
      tierLabel,
      tierPoints,
      targetXP,
      nextTierName,
      pct,
    };
  };

  const { showToast } = useToast();

  useEffect(() => {
    fetchCommunityData(false);
    fetchMyLessons();
    fetchRoadmaps();
    fetchTopics();
  }, []);

  // Polling tự động làm mới trạng thái duyệt ngầm nếu có bài audio đang ở trạng thái chờ duyệt
  useEffect(() => {
    const hasPending = missions.some((m) => m.lesson && m.lesson.is_approved === false);
    if (!hasPending) return;

    const interval = setInterval(() => {
      fetchCommunityData(true);
    }, 4000);

    return () => clearInterval(interval);
  }, [missions]);

  const fetchTopics = async () => {
    try {
      const supabase = createClient();
      const { data } = await supabase.from("topics").select("id, name").order("name");
      const filtered = (data || []).filter((t: any) => t.name && t.name.trim().toLowerCase() !== "notopic");
      setTopics(filtered);
      if (filtered && filtered.length > 0) {
        setSelectedTopicId((prev) => prev || filtered[0].id);
      }
    } catch (e) { }
  };

  const fetchRoadmaps = async () => {
    try {
      const res = await fetch("/api/creator/community/roadmaps");
      const data = await res.json();
      setRoadmaps(data.roadmaps || []);
    } catch (e) {
      console.error("Lỗi tải danh sách lộ trình:", e);
    }
  };

  const fetchCommunityData = async (keepTab = true) => {
    setLoading(true);
    try {
      const res = await fetch("/api/creator/community");
      const data = await res.json();
      if (data.community) {
        setCommunity(data.community);
        setName(data.community.name || "");
        setDescription(data.community.description || "");
        setBannerUrl(data.community.banner_url || "");
        setLogoUrl(data.community.logo_url || "");
        setIsRecruiting(data.community.is_recruiting ?? true);
        if (!keepTab) setActiveTab("roadmap");
        if (data.community.is_frozen) {
          fetchAppealStatus(data.community.id);
        }
      } else {
        setActiveTab("settings");
      }
      setMembers(data.members || []);
      setMissions(data.missions || []);
    } catch (e) {
      console.error("Lỗi tải dữ liệu cộng đồng:", e);
    } finally {
      setLoading(false);
    }
  };

  const fetchMyLessons = async () => {
    try {
      const supabase = createClient();
      const { data: { user } } = await supabase.auth.getUser();
      if (user) {
        const { data: lessons } = await supabase
          .from("lessons")
          .select("id, title")
          .eq("creator_id", user.id)
          .order("created_at", { ascending: false });
        setMyLessons(lessons || []);
      }
    } catch (e) { }
  };

  const handleCreateRoadmap = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!roadmapTitle.trim()) {
      showToast("error", "Vui lòng nhập tên Lộ trình");
      return;
    }
    setAddingRoadmap(true);
    try {
      const isFirstRoadmap = roadmaps.length === 0;
      const finalUnlockType = isFirstRoadmap ? "parallel" : unlockType;
      const finalPrerequisiteId = (!isFirstRoadmap && unlockType === "sequential") ? prerequisiteRoadmapId : null;

      const res = await fetch("/api/creator/community/roadmaps", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          title: roadmapTitle.trim(),
          description: roadmapDesc,
          unlock_type: finalUnlockType,
          prerequisite_roadmap_id: finalPrerequisiteId,
        }),
      });
      const data = await res.json();
      if (res.ok && data.success) {
        showToast("success", "Đã tạo Lộ Trình mới thành công!");
        setShowRoadmapModal(false);
        setRoadmapTitle("");
        setRoadmapDesc("");
        setUnlockType("parallel");
        setPrerequisiteRoadmapId("");
        await fetchRoadmaps();
        if (data.roadmap?.id) {
          setSelectedRoadmapId(data.roadmap.id);
        }
      } else {
        showToast("error", data.error || "Không thể tạo Lộ trình");
      }
    } catch (e: any) {
      showToast("error", e.message || "Lỗi tạo Lộ trình");
    } finally {
      setAddingRoadmap(false);
    }
  };

  const handleDeleteRoadmap = (roadmapId: string) => {
    openConfirm(
      "Xóa Lộ Trình Học",
      "Xóa Lộ Trình này sẽ xóa tất cả các Chặng học bên trong. Bạn có chắc chắn muốn xóa không?",
      async () => {
        try {
          const res = await fetch(`/api/creator/community/roadmaps?roadmap_id=${roadmapId}`, {
            method: "DELETE",
          });
          if (res.ok) {
            showToast("success", "Đã xóa Lộ trình");
            fetchRoadmaps();
            fetchCommunityData(true);
          } else {
            showToast("error", "Không thể xóa Lộ trình");
          }
        } catch (e: any) {
          showToast("error", e.message || "Lỗi xóa Lộ trình");
        }
      }
    );
  };

  const handleSaveSettings = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) {
      showToast("error", "Vui lòng nhập tên Cộng đồng");
      return;
    }
    setSavingSettings(true);
    try {
      const res = await fetch("/api/creator/community", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          name,
          description,
          banner_url: bannerUrl,
          logo_url: logoUrl,
          is_recruiting: isRecruiting,
        }),
      });
      const data = await res.json();
      if (res.ok && data.success) {
        showToast("success", "Đã lưu thông tin Cộng đồng thành công!");
        setCommunity(data.community);
        setActiveTab("roadmap");
      } else {
        showToast("error", data.error || "Không thể lưu cài đặt");
      }
    } catch (e: any) {
      showToast("error", e.message || "Lỗi lưu cài đặt");
    } finally {
      setSavingSettings(false);
    }
  };

  const resetMissionForm = () => {
    setMissionTitle("");
    setMissionDesc("");
    setSelectedLessonId("");
    setTargetRoadmapId("");
    setPointsReward(50);
    setUploadFile(null);
    setSelectedTopicId("");
    setIsCommunityOnly(true);
    setIsSeekDisabled(true);
    // Reset sạch dữ liệu bài kiểm tra & mốc thời gian cũ
    setHasQuizDirect(false);
    setQuizQuestionsDirect([]);
    setCreatedCheckpointsDirect([]);
    setNewCheckpointSecDirect(0);
    setActiveUploadTargetSecDirect(null);
  };

  const handleCreateMission = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!missionTitle.trim()) {
      showToast("error", "Vui lòng nhập tiêu đề bài đọc / chặng lộ trình");
      return;
    }
    setAddingMission(true);
    try {
      let finalLessonId = selectedLessonId || null;

      // XỬ LÝ UPLOAD AUDIO TRỰC TIẾP TRONG MODAL NẾU CHỌN CHẾ ĐỘ UPLOAD
      if (audioMode === "upload") {
        if (!selectedTopicId) {
          showToast("error", "⚠️ Vui lòng chọn Chủ Đề (Topic) cho bài đọc trước khi tải lên!");
          setAddingMission(false);
          return;
        }

        if (!uploadFile) {
          showToast("error", "Vui lòng chọn file audio để tải lên");
          setAddingMission(false);
          return;
        }

        const supabase = createClient();
        const { data: { user } } = await supabase.auth.getUser();

        if (!user) {
          showToast("error", "Chưa đăng nhập");
          setAddingMission(false);
          return;
        }

        // Upload file audio lên Supabase storage bucket 'audio-lessons'
        const fileExt = uploadFile.name.split(".").pop();
        const fileName = `${Date.now()}_${Math.random().toString(36).substring(7)}.${fileExt}`;
        const filePath = `${user.id}/${fileName}`;

        const { error: uploadErr } = await supabase.storage
          .from("audio-lessons")
          .upload(filePath, uploadFile);

        if (uploadErr) {
          showToast("error", "Lỗi tải file audio lên Storage: " + uploadErr.message);
          setAddingMission(false);
          return;
        }

        const { data: { publicUrl } } = supabase.storage.from("audio-lessons").getPublicUrl(filePath);

        // Giải quyết Topic ID nếu là Topic đề xuất mới
        let finalTopicId = selectedTopicId;
        if (selectedTopicId && typeof selectedTopicId === "string" && selectedTopicId.startsWith("proposed__")) {
          try {
            finalTopicId = await resolveTopicIdIfNeeded(selectedTopicId, missionTitle.trim(), missionDesc || "");
          } catch (tErr: any) {
            showToast("error", "Lỗi khởi tạo Chủ đề đề xuất: " + tErr.message);
            setAddingMission(false);
            return;
          }
        }

        // Tạo bản ghi bài học mới trong bảng lessons (đặt is_approved: false ban đầu để hiển thị chờ duyệt)
        const { data: newLesson, error: insertLessonErr } = await supabase
          .from("lessons")
          .insert({
            creator_id: user.id,
            topic_id: finalTopicId || null,
            title: missionTitle.trim(),
            description: missionDesc || "",
            audio_url: publicUrl,
            is_community_only: true, // Luôn luôn là true cho bài học thuộc Chặng Cộng đồng
            is_seek_disabled: true,
            is_approved: false,
            is_hidden: false,
          })
          .select()
          .single();

        if (insertLessonErr || !newLesson) {
          showToast("error", "Lỗi tạo bài học: " + (insertLessonErr?.message || ""));
          setAddingMission(false);
          return;
        }

        finalLessonId = newLesson.id;

        // Lưu bài trắc nghiệm đính mốc thời gian nếu có
        if (hasQuizDirect && quizQuestionsDirect.length > 0) {
          const quizPayload = quizQuestionsDirect.map((q, idx) => ({
            lesson_id: newLesson.id,
            question_text: q.question_text,
            options: q.options,
            correct_option_index: q.correct_option_index,
            timestamp_seconds: typeof q.timestamp_seconds === "number" && q.timestamp_seconds > 0 ? Math.round(q.timestamp_seconds) : null,
            order_index: idx + 1,
          }));

          const { error: quizErr } = await supabase.from("quiz_questions").insert(quizPayload);
          if (quizErr) {
            console.error("Lỗi lưu trắc nghiệm:", quizErr);
          }
        }

        // Kích hoạt kiểm duyệt hệ thống chạy ngầm bất đồng bộ Multimodal AI
        fetch("/api/creator/lessons/moderate", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            lesson_id: newLesson.id,
            file_path: filePath,
            title: missionTitle.trim(),
            description: missionDesc || "",
            topic_id: selectedTopicId || null,
            has_quiz: hasQuizDirect,
            unassigned_questions_count: quizQuestionsDirect.filter((q) => !q.timestamp_seconds || q.timestamp_seconds <= 0).length,
          }),
        }).catch((aiErr) => {
          console.warn("Background moderation trigger error:", aiErr);
        });

        fetchMyLessons();
      }

      // Tạo Nhiệm vụ / Chặng Lộ trình ngay lập tức
      const res = await fetch("/api/creator/community/missions", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          title: missionTitle,
          description: missionDesc,
          lesson_id: finalLessonId,
          roadmap_id: targetRoadmapId || null,
          points_reward: Number(pointsReward) || 50,
        }),
      });

      const contentType = res.headers.get("content-type");
      let data: any = {};
      if (contentType && contentType.includes("application/json")) {
        data = await res.json();
      } else {
        const text = await res.text();
        showToast("error", "Lỗi hệ thống: " + (text?.slice(0, 100) || "Không thể phản hồi"));
        return;
      }

      if (res.ok && data.success) {
        showToast("success", audioMode === "upload" ? "🚀 Đã tải lên Audio & thêm Chặng thành công!" : "Đã thêm Chặng thành công!");
        setShowMissionModal(false);
        resetMissionForm();
        await fetchCommunityData(true);
      } else {
        showToast("error", data.error || "Không thể giao nhiệm vụ");
      }
    } catch (e: any) {
      showToast("error", e.message || "Lỗi giao nhiệm vụ");
    } finally {
      setAddingMission(false);
    }
  };

  const handleDeleteMission = (missionId: string) => {
    openConfirm(
      "Xóa Chặng Lộ Trình",
      "Bạn có chắc chắn muốn xóa Chặng Lộ Trình này không?",
      async () => {
        try {
          const res = await fetch(`/api/creator/community/missions?mission_id=${missionId}`, {
            method: "DELETE",
          });
          if (res.ok) {
            showToast("success", "Đã xóa Chặng Lộ Trình");
            fetchCommunityData(true);
          } else {
            showToast("error", "Không thể xóa Chặng Lộ Trình");
          }
        } catch (e: any) {
          showToast("error", e.message || "Lỗi xóa");
        }
      }
    );
  };

  const handleAutoGenerateRoadmap = () => {
    if (myLessons.length === 0) {
      showToast("error", "Bạn chưa đăng bài audio nào để sinh Lộ Trình!");
      return;
    }

    openConfirm(
      "⚡ Tự Động Sinh Lộ Trình Học",
      "Tự động tạo các Chặng Lộ Trình Học từ danh sách các Bài đọc trên Kênh của bạn?",
      async () => {
        setAddingMission(true);
        try {
          const recentLessons = myLessons.slice(0, 5);
          for (let i = 0; i < recentLessons.length; i++) {
            const lesson = recentLessons[i];
            await fetch("/api/creator/community/missions", {
              method: "POST",
              headers: { "Content-Type": "application/json" },
              body: JSON.stringify({
                title: `Chặng ${i + 1}: ${lesson.title}`,
                description: `Hoàn thành bài đọc Chặng ${i + 1} để nâng cao kiến thức và nhận +50 XP thi đua cho Kênh!`,
                lesson_id: lesson.id,
                points_reward: 50,
              }),
            });
          }
          showToast("success", `🎉 Đã tạo thành công Lộ Trình ${recentLessons.length} Chặng từ bài đọc Kênh!`);
          fetchCommunityData(true);
        } catch (e: any) {
          showToast("error", e.message || "Lỗi sinh lộ trình");
        } finally {
          setAddingMission(false);
        }
      },
      "info",
      "Tạo Lộ Trình Ngay"
    );
  };

  const [dissolving, setDissolving] = useState(false);

  const handleDissolveCommunity = () => {
    openConfirm(
      "⚠️ CẢNH BÁO GIẢI TÁN CỘNG ĐỒNG",
      "Bạn có chắc chắn muốn giải tán Cộng đồng Kênh không?\n\nHành động này sẽ XÓA VĨNH VIỄN toàn bộ thông tin Cộng đồng, danh sách Hội viên, điểm thi đua và tất cả Nhiệm vụ đã giao!",
      async () => {
        setDissolving(true);
        try {
          const res = await fetch("/api/creator/community", { method: "DELETE" });
          const data = await res.json();
          if (res.ok && data.success) {
            showToast("success", data.message);
            setCommunity(null);
            setName("");
            setDescription("");
            setBannerUrl("");
            setLogoUrl("");
          } else {
            showToast("error", data.error || "Không thể giải tán");
          }
        } catch (e: any) {
          showToast("error", e.message || "Lỗi máy chủ");
        } finally {
          setDissolving(false);
        }
      },
      "danger",
      "Giải Tán Ngay"
    );
  };

  const getTierBadge = (tier: string) => {
    switch (tier) {
      case "Diamond":
        return <span className="px-3 py-1 rounded-full text-xs font-black bg-cyan-500/20 text-cyan-300 border border-cyan-500/30">💎 Kim Cương</span>;
      case "Platinum":
        return <span className="px-3 py-1 rounded-full text-xs font-black bg-slate-300/20 text-slate-200 border border-slate-300/30">⚪ Bạch Kim</span>;
      case "Gold":
        return <span className="px-3 py-1 rounded-full text-xs font-black bg-amber-500/20 text-amber-300 border border-amber-500/30">🪙 Hạng Vàng</span>;
      case "Silver":
        return <span className="px-3 py-1 rounded-full text-xs font-black bg-gray-300/20 text-gray-200 border border-gray-300/30">🥈 Hạng Bạc</span>;
      default:
        return <span className="px-3 py-1 rounded-full text-xs font-black bg-orange-500/20 text-orange-300 border border-orange-500/30">🥉 Hạng Đồng</span>;
    }
  };

  const handleOpenMissionModal = () => {
    resetMissionForm();
    if (roadmaps.length === 0) {
      showToast("error", "⚠️ Bạn cần tạo Lộ Trình Học trước khi thêm Chặng bài học!");
      setShowRoadmapModal(true);
      return;
    }

    if (selectedRoadmapId !== "all") {
      setTargetRoadmapId(selectedRoadmapId);
    } else if (roadmaps.length > 0) {
      setTargetRoadmapId(roadmaps[0].id);
    }
    setShowMissionModal(true);
  };

  const getEffectiveMissionXP = (m: any) => {
    const durSec = m.lesson?.duration_seconds;
    if (durSec != null && Number(durSec) > 0) {
      const sec = Number(durSec);
      if (sec < 15) return 0;
      if (sec < 60) return 10;
      return Math.round(sec * 1.9);
    }
    return m.points_reward > 0 ? m.points_reward : 50;
  };

  const filteredMissions = selectedRoadmapId === "all"
    ? missions
    : missions.filter((m) => m.roadmap_id === selectedRoadmapId);

  return (
    <div className="space-y-8 pb-16 text-slate-900 dark:text-slate-100">
      {/* Header Banner */}
      <div className="relative overflow-hidden rounded-3xl bg-gradient-to-r from-slate-900 via-indigo-950 to-purple-950 border border-slate-800 p-8 shadow-xl text-white">
        <div className="flex flex-col md:flex-row items-start md:items-center justify-between gap-6 relative z-10">
          <div className="flex items-center gap-5">
            <div className="w-20 h-20 rounded-2xl bg-white/20 border border-white/30 flex items-center justify-center text-4xl shadow-inner overflow-hidden flex-shrink-0">
              {community?.logo_url ? <img src={community.logo_url} alt="Logo" className="w-full h-full object-cover rounded-2xl" /> : "🏰"}
            </div>
            <div>
              <div className="flex items-center gap-3 mb-1">
                <h1 className="text-2xl md:text-3xl font-extrabold text-white">
                  {community?.name || "Chưa Khởi Tạo Cộng Đồng Kênh"}
                </h1>
                {community && (() => {
                  const t = getTierProgressInfo(community.total_points || 0, community.tier);
                  return (
                    <span className="px-3 py-1 rounded-full text-xs font-black bg-amber-400/20 text-amber-300 border border-amber-400/40">
                      {t.tierLabel}
                    </span>
                  );
                })()}
              </div>
              <p className="text-sm text-slate-300 max-w-xl font-medium">
                {community?.description || "Xây dựng cộng đồng học tập vững mạnh cho các Độc giả và Hội viên của Kênh bạn."}
              </p>
            </div>
          </div>

          {community && (() => {
            const t = getTierProgressInfo(community.total_points || 0, community.tier);

            return (
              <div className="space-y-3 w-full md:w-auto">
                <div className="flex items-center gap-6 bg-white/10 border border-white/10 p-4 rounded-2xl backdrop-blur-md">
                  <div className="text-center">
                    <p className="text-xs text-slate-300 font-medium">Tổng Điểm Tích Lũy</p>
                    <p className="text-xl font-black text-amber-400 flex items-center justify-center gap-1">
                      <Flame className="w-5 h-5 text-amber-400 fill-amber-400" />
                      {(community.total_points || 0).toLocaleString()} XP
                    </p>
                  </div>
                  <div className="w-px h-8 bg-white/20"></div>
                  <div className="text-center">
                    <p className="text-xs text-slate-300 font-medium">Số Hội Viên</p>
                    <p className="text-xl font-black text-cyan-300 flex items-center justify-center gap-1">
                      <Users className="w-5 h-5 text-cyan-300" />
                      {members.filter((m) => m.role !== 'owner' && m.user_id !== community?.creator_id).length}
                    </p>
                  </div>
                </div>

                {/* PROGRESS BAR TO NEXT RANK TIER */}
                {t.nextTierName && (
                  <div className="p-3 rounded-2xl bg-slate-950/70 border border-white/10 space-y-1.5 min-w-[270px]">
                    <div className="flex items-center justify-between text-[11px] font-bold text-slate-300">
                      <span>Nâng rank: <strong className="text-amber-300">{t.nextTierName}</strong></span>
                      <span className="text-amber-400 font-black">{t.pct}%</span>
                    </div>
                    <div className="w-full h-2 rounded-full bg-slate-800 overflow-hidden">
                      <div
                        className="h-full bg-gradient-to-r from-amber-500 to-yellow-300 rounded-full transition-all duration-500"
                        style={{ width: `${Math.max(3, t.pct)}%` }}
                      ></div>
                    </div>
                    <div className="flex items-center justify-between text-[10px] text-slate-400 font-medium">
                      <span className="text-emerald-400">⚡ Reset về 0 khi lên rank</span>
                      <span>{t.tierPoints.toLocaleString()} / {t.targetXP.toLocaleString()} XP</span>
                    </div>
                  </div>
                )}
              </div>
            );
          })()}
        </div>
      </div>

      {/* MÀN HÌNH KHÓA CỘNG ĐỒNG / CẢNH BÁO VÔ HIỆU HÓA */}
      {community?.is_frozen && (
        <div className="rounded-3xl bg-gradient-to-br from-rose-950/60 via-slate-900 to-slate-950 border-2 border-rose-500/40 p-6 md:p-8 text-white shadow-2xl space-y-6 relative overflow-hidden">
          <div className="absolute top-0 right-0 w-96 h-96 bg-rose-600/10 rounded-full blur-3xl pointer-events-none"></div>

          {/* Header Thông Báo Khóa */}
          <div className="flex flex-col md:flex-row items-start md:items-center justify-between gap-5 relative z-10">
            <div className="flex items-start gap-4">
              <div className="p-4 rounded-2xl bg-rose-600/20 text-rose-400 border border-rose-500/30 flex-shrink-0 shadow-inner">
                <Lock className="w-9 h-9 animate-pulse" />
              </div>
              <div className="space-y-1.5">
                <div className="flex flex-wrap items-center gap-2.5">
                  <h3 className="text-xl md:text-2xl font-black text-rose-400">
                    Cộng Đồng Đang Bị Tạm Khóa & Đóng Băng Hoạt Động
                  </h3>
                  <span className="px-3 py-1 rounded-full text-xs font-black bg-rose-600 text-white shadow-md shadow-rose-600/40 animate-pulse">
                    🔒 ĐÃ VÔ HIỆU HÓA
                  </span>
                </div>
                <p className="text-sm font-medium text-slate-300 max-w-2xl leading-relaxed">
                  Nhóm thi đua này hiện đang bị tạm dừng tính năng điểm danh nhận thưởng, tích lũy XP và đua top do nhận nhiều báo cáo vi phạm hoặc đang được Ban Quản Trị rà soát.
                </p>
              </div>
            </div>
          </div>

          {/* Hộp Lý do Khóa */}
          <div className="p-4 rounded-2xl bg-rose-500/10 border border-rose-500/20 space-y-1 relative z-10">
            <div className="flex items-center gap-2 text-rose-400 text-xs font-bold uppercase tracking-wider">
              <AlertTriangle className="w-4 h-4" />
              Lý do tạm khóa ghi nhận:
            </div>
            <p className="text-sm font-semibold text-rose-200 italic">
              &quot;{community.freeze_reason || "Cộng đồng nhận nhiều báo cáo vi phạm từ các thành viên hoặc vi phạm quy chế thi đua."}&quot;
            </p>
          </div>

          {/* Trạng thái đơn khiếu nại (nếu có) */}
          {existingAppeal && (
            <div className={`p-4 rounded-2xl border relative z-10 flex items-start gap-3.5 ${
              existingAppeal.status === 'pending'
                ? 'bg-amber-500/10 border-amber-500/30 text-amber-200'
                : existingAppeal.status === 'approved'
                ? 'bg-emerald-500/10 border-emerald-500/30 text-emerald-200'
                : 'bg-rose-500/10 border-rose-500/30 text-rose-200'
            }`}>
              <Clock className="w-5 h-5 flex-shrink-0 mt-0.5 text-amber-400" />
              <div className="space-y-1 text-xs md:text-sm">
                <div className="font-bold flex items-center gap-2">
                  <span>Trạng thái khiếu nại gần nhất:</span>
                  <span className={`px-2 py-0.5 rounded-full text-xs font-black ${
                    existingAppeal.status === 'pending'
                      ? 'bg-amber-400/20 text-amber-300 border border-amber-400/40'
                      : existingAppeal.status === 'approved'
                      ? 'bg-emerald-400/20 text-emerald-300 border border-emerald-400/40'
                      : 'bg-rose-400/20 text-rose-300 border border-rose-400/40'
                  }`}>
                    {existingAppeal.status === 'pending' ? '⏳ ĐANG CHỜ BAN QUẢN TRỊ XÉT DUYỆT' : existingAppeal.status === 'approved' ? '✓ ĐÃ DUYỆT' : '✕ ĐÃ TỪ CHỐI'}
                  </span>
                </div>
                <p className="text-slate-300 font-medium">
                  {existingAppeal.status === 'pending'
                    ? 'Bạn đã gửi đơn khiếu nại giải trình. Ban Quản Trị đang xử lý và sẽ phản hồi trong thời gian sớm nhất.'
                    : existingAppeal.admin_response || 'Đơn khiếu nại đã được xử lý.'}
                </p>
              </div>
            </div>
          )}

          {/* 2 Khối Hành Động Chính: Gửi Khiếu Nại & Liên Hệ Hỗ Trợ */}
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4 relative z-10 pt-2">
            {/* Card 1: Gửi Khiếu Nại */}
            <div className="p-5 rounded-2xl bg-slate-900/80 border border-rose-500/30 hover:border-rose-500/60 transition-all space-y-3 flex flex-col justify-between shadow-lg">
              <div className="space-y-2">
                <div className="flex items-center gap-3">
                  <div className="p-2.5 rounded-xl bg-rose-500/20 text-rose-400">
                    <FileText className="w-5 h-5" />
                  </div>
                  <h4 className="font-extrabold text-base text-white">
                    Gửi Đơn Khiếu Nại Mở Khóa
                  </h4>
                </div>
                <p className="text-xs text-slate-300 font-medium leading-relaxed">
                  Gửi bản giải trình các lý do bị hiểu lầm, cam kết tuân thủ quy chế thi đua hoặc xác nhận đã loại bỏ nội dung vi phạm để Ban Quản Trị xem xét mở khóa.
                </p>
              </div>

              <button
                onClick={() => setShowAppealModal(true)}
                className="w-full py-3 px-4 rounded-xl bg-gradient-to-r from-rose-600 to-rose-700 hover:from-rose-500 hover:to-rose-600 text-white font-extrabold text-xs shadow-lg shadow-rose-600/30 transition-all flex items-center justify-center gap-2 cursor-pointer"
              >
                <Send className="w-4 h-4" />
                {existingAppeal?.status === 'pending' ? 'Gửi Bổ Sung Khiếu Nại' : '📝 Gửi Đơn Khiếu Nại Mở Khóa'}
              </button>
            </div>

            {/* Card 2: Liên Hệ Ban Quản Trị */}
            <div className="p-5 rounded-2xl bg-slate-900/80 border border-indigo-500/30 hover:border-indigo-500/60 transition-all space-y-3 flex flex-col justify-between shadow-lg">
              <div className="space-y-2">
                <div className="flex items-center gap-3">
                  <div className="p-2.5 rounded-xl bg-indigo-500/20 text-indigo-400">
                    <Phone className="w-5 h-5" />
                  </div>
                  <h4 className="font-extrabold text-base text-white">
                    Liên Hệ Ban Quản Trị & Hỗ Trợ
                  </h4>
                </div>
                <p className="text-xs text-slate-300 font-medium leading-relaxed">
                  Cần hỗ trợ khẩn cấp hoặc trao đổi trực tiếp với đội ngũ Kiểm duyệt ALS? Liên hệ ngay qua Email chính thức hoặc Hotline hỗ trợ 24/7.
                </p>
              </div>

              <button
                onClick={() => setShowContactModal(true)}
                className="w-full py-3 px-4 rounded-xl bg-gradient-to-r from-indigo-600 to-purple-600 hover:from-indigo-500 hover:to-purple-500 text-white font-extrabold text-xs shadow-lg shadow-indigo-600/30 transition-all flex items-center justify-center gap-2 cursor-pointer"
              >
                <MessageSquare className="w-4 h-4" />
                📞 Thông Tin Liên Hệ Hỗ Trợ
              </button>
            </div>
          </div>
        </div>
      )}
      <div className="flex items-center gap-2 border-b border-slate-200 dark:border-slate-800 pb-3 overflow-x-auto">
        <button
          onClick={() => setActiveTab("roadmap")}
          className={`px-5 py-2.5 rounded-xl font-extrabold text-sm flex items-center gap-2 transition-all cursor-pointer ${activeTab === "roadmap"
            ? "bg-purple-600 text-white shadow-md shadow-purple-600/20"
            : "text-slate-600 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800"
            }`}
        >
          <MapPin className="w-4 h-4" />
          🗺️ Quản Lý Đa Lộ Trình ({roadmaps.length})
        </button>

        <button
          onClick={() => setActiveTab("missions")}
          className={`px-5 py-2.5 rounded-xl font-extrabold text-sm flex items-center gap-2 transition-all cursor-pointer ${activeTab === "missions"
            ? "bg-purple-600 text-white shadow-md shadow-purple-600/20"
            : "text-slate-600 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800"
            }`}
        >
          <BookOpen className="w-4 h-4" />
          📋 Nhiệm vụ Bắt buộc ({missions.length})
        </button>

        <button
          onClick={() => setActiveTab("members")}
          className={`px-5 py-2.5 rounded-xl font-extrabold text-sm flex items-center gap-2 transition-all cursor-pointer ${activeTab === "members"
            ? "bg-purple-600 text-white shadow-md shadow-purple-600/20"
            : "text-slate-600 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800"
            }`}
        >
          <Users className="w-4 h-4" />
          👥 Hội viên ({members.length})
        </button>

                <button
          onClick={() => {
            setActiveTab("seasons");
            fetchCreatorSeasons();
          }}
          className={`px-5 py-2.5 rounded-xl font-extrabold text-sm flex items-center gap-2 transition-all cursor-pointer ${activeTab === "seasons"
            ? "bg-purple-600 text-white shadow-md shadow-purple-600/20"
            : "text-slate-600 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800"
            }`}
        >
          <Trophy className="w-4 h-4 text-amber-400" />
          🏆 Lịch Sử Mùa Giải ({creatorSeasons.length || 4})
        </button>

        <button
          onClick={() => setActiveTab("settings")}
          className={`px-5 py-2.5 rounded-xl font-extrabold text-sm flex items-center gap-2 transition-all cursor-pointer ${activeTab === "settings"
            ? "bg-purple-600 text-white shadow-md shadow-purple-600/20"
            : "text-slate-600 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800"
            }`}
        >
          <Settings className="w-4 h-4" />
          ⚙️ Thiết lập Cộng đồng
        </button>
      </div>

      {/* TAB 1: LEARNING ROADMAP */}
            {/* TAB: SEASONS & LEADERBOARD HISTORY */}
      {activeTab === "seasons" && (
        <div className="space-y-8">
          <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
            <div>
              <h2 className="text-2xl font-black text-slate-900 dark:text-white flex items-center gap-2.5">
                <Trophy className="w-6 h-6 text-amber-500" />
                Lịch Sử Mùa Giải & Bảng Xếp Hạng Đua Top
              </h2>
              <p className="text-xs text-slate-500 dark:text-slate-400 font-medium mt-1">
                Theo dõi thứ hạng cạnh tranh của Kênh bạn so với các Cộng đồng khác qua từng mùa thi đua
              </p>
            </div>

            <button
              onClick={fetchCreatorSeasons}
              disabled={loadingSeasons}
              className="px-4 py-2.5 rounded-xl bg-slate-100 dark:bg-slate-800 hover:bg-slate-200 dark:hover:bg-slate-700 text-slate-700 dark:text-slate-300 font-bold text-xs flex items-center gap-2 transition-all cursor-pointer disabled:opacity-50"
            >
              🔄 {loadingSeasons ? "Đang tải..." : "Làm Mới Bảng Điểm"}
            </button>
          </div>

          {/* ACTIVE SEASON CARD */}
          {activeSeasonInfo && (
            <div className="p-6 rounded-3xl bg-gradient-to-r from-amber-500/10 via-purple-500/10 to-indigo-500/10 border border-amber-300/80 dark:border-amber-500/30 flex flex-col lg:flex-row items-start lg:items-center justify-between gap-6 shadow-sm">
              <div className="flex items-center gap-4">
                <div className="w-16 h-16 rounded-2xl bg-amber-400 text-slate-950 font-black text-3xl flex items-center justify-center shadow-md flex-shrink-0">
                  🔥
                </div>
                <div className="space-y-1.5">
                  <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 text-xs font-black uppercase tracking-wider border border-emerald-500/20">
                    <span className="w-2 h-2 rounded-full bg-emerald-500 animate-pulse"></span>
                    Mùa Giải Đang Diễn Ra Trực Tiếp
                  </div>
                  <h3 className="text-2xl font-black text-slate-900 dark:text-white">
                    {activeSeasonInfo.name}
                  </h3>
                  <p className="text-xs text-slate-600 dark:text-slate-300 font-medium flex items-center gap-2">
                    <Clock className="w-4 h-4 text-indigo-500" />
                    {activeSeasonInfo.end_date ? `Thời hạn kết thúc: ${new Date(activeSeasonInfo.end_date).toLocaleDateString("vi-VN")}` : "Chưa cấu hình thời hạn kết thúc"}
                  </p>
                </div>
              </div>

              <div className="flex flex-wrap items-center gap-3 w-full lg:w-auto">
                <div className="flex-1 lg:flex-initial p-4 px-6 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 text-center shadow-xs">
                  <p className="text-[10px] text-slate-400 font-bold uppercase tracking-wider">Điểm Mùa Của Kênh</p>
                  <p className="text-xl font-black text-amber-600 dark:text-amber-400 mt-0.5">
                    {(community?.season_points || 0).toLocaleString()} XP
                  </p>
                </div>

                <div className="flex-1 lg:flex-initial p-4 px-6 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 text-center shadow-xs">
                  <p className="text-[10px] text-slate-400 font-bold uppercase tracking-wider">Hạng Kênh Của Bạn</p>
                  <p className="text-base font-black text-indigo-600 dark:text-indigo-400 mt-0.5">
                    {community?.tier || "Bronze"}
                  </p>
                </div>
              </div>
            </div>
          )}

          {/* BẢNG XẾP HẠNG TỔNG CÁC CỘNG ĐỒNG KHÁC */}
          <div className="space-y-4">
            <div className="flex items-center justify-between">
              <h3 className="text-lg font-black text-slate-900 dark:text-white flex items-center gap-2">
                <Award className="w-5 h-5 text-amber-500" />
                Bảng Xếp Hạng Đua Top Toàn Bộ Các Cộng Đồng
              </h3>
              <span className="text-xs text-slate-500 font-bold">
                {creatorLeaderboard.length} Cộng đồng tham dự
              </span>
            </div>

            <div className="rounded-2xl border border-slate-200 dark:border-slate-800 bg-white dark:bg-slate-900 overflow-hidden shadow-sm">
              <table className="w-full text-left border-collapse">
                <thead>
                  <tr className="border-b border-slate-200 dark:border-slate-800 bg-slate-50 dark:bg-slate-800/60 text-slate-600 dark:text-slate-400 text-xs font-bold uppercase tracking-wider">
                    <th className="p-4 text-center">Hạng</th>
                    <th className="p-4">Cộng Đồng / Chủ Kênh</th>
                    <th className="p-4">Hạng Đấu</th>
                    <th className="p-4 text-center">Hội Viên</th>
                    <th className="p-4 text-center">Trạng Thái</th>
                    <th className="p-4 text-right">Tổng XP Mùa</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 dark:divide-slate-800 text-sm font-medium">
                  {creatorLeaderboard.length > 0 ? (
                    creatorLeaderboard.map((comm: any, idx: number) => {
                      const isMyCommunity = comm.id === community?.id;
                      return (
                        <tr
                          key={comm.id}
                          className={`transition-colors ${
                            isMyCommunity
                              ? "bg-purple-50/80 dark:bg-purple-950/40 font-bold border-l-4 border-l-purple-600"
                              : "hover:bg-slate-50 dark:hover:bg-slate-800/50"
                          }`}
                        >
                          <td className="p-4 text-center font-black">
                            {idx === 0 ? (
                              <span className="w-7 h-7 rounded-full bg-amber-400 text-slate-950 font-black inline-flex items-center justify-center text-xs shadow-xs">1</span>
                            ) : idx === 1 ? (
                              <span className="w-7 h-7 rounded-full bg-slate-300 text-slate-950 font-black inline-flex items-center justify-center text-xs shadow-xs">2</span>
                            ) : idx === 2 ? (
                              <span className="w-7 h-7 rounded-full bg-amber-700 text-white font-black inline-flex items-center justify-center text-xs shadow-xs">3</span>
                            ) : (
                              <span className="text-slate-400 font-bold">#{idx + 1}</span>
                            )}
                          </td>
                          <td className="p-4">
                            <div className="flex items-center gap-3">
                              <div className="w-10 h-10 rounded-2xl bg-purple-100 dark:bg-purple-950 border border-purple-200 dark:border-purple-800 flex items-center justify-center font-bold text-purple-700 dark:text-purple-300 text-sm flex-shrink-0 overflow-hidden shadow-xs">
                                {comm.logo_url ? <img src={comm.logo_url} alt="Logo" className="w-full h-full object-cover" /> : "🏰"}
                              </div>
                              <div>
                                <div className="flex items-center gap-2">
                                  <p className="font-extrabold text-slate-900 dark:text-white">{comm.name}</p>
                                  {isMyCommunity && (
                                    <span className="px-2 py-0.5 rounded-full bg-purple-600 text-white text-[10px] font-black shadow-xs">
                                      ⭐ Kênh Của Bạn
                                    </span>
                                  )}
                                </div>
                                <p className="text-xs text-slate-400 mt-0.5">
                                  Chủ kênh: {comm.creator?.full_name || comm.creator?.username || "Ẩn danh"}
                                </p>
                              </div>
                            </div>
                          </td>
                          <td className="p-4">
                            <span className="px-2.5 py-1 rounded-full bg-slate-100 dark:bg-slate-800 text-slate-700 dark:text-slate-300 text-xs font-bold border border-slate-200 dark:border-slate-700">
                              {comm.tier || "Bronze"}
                            </span>
                          </td>
                          <td className="p-4 text-center font-bold text-slate-700 dark:text-slate-300">
                            {comm.member_count || 0}
                          </td>
                          <td className="p-4 text-center font-bold">
                            {comm.is_frozen ? (
                              <span className="px-2.5 py-1 rounded-full bg-red-100 text-red-700 border border-red-200 text-xs font-black">
                                🛑 Đình Chỉ
                              </span>
                            ) : (
                              <span className="px-2.5 py-1 rounded-full bg-emerald-100 text-emerald-700 border border-emerald-200 text-xs font-black">
                                🔥 Đang Đua Top
                              </span>
                            )}
                          </td>
                          <td className="p-4 text-right font-black text-amber-600 dark:text-amber-400 text-base">
                            {(comm.display_points || comm.season_points || 0).toLocaleString()} XP
                          </td>
                        </tr>
                      );
                    })
                  ) : (
                    <tr>
                      <td colSpan={6} className="p-8 text-center text-slate-400 text-xs">
                        Đang tải bảng xếp hạng các cộng đồng...
                      </td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>
          </div>

          {/* HISTORICAL SEASONS CARDS */}
          <div className="space-y-4 pt-4">
            <h3 className="text-lg font-black text-slate-900 dark:text-white flex items-center gap-2">
              <Sparkles className="w-5 h-5 text-amber-500" />
              Lịch Sử Các Mùa Giải Trước
            </h3>

            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-5">
              {creatorSeasons.map((s, idx) => {
                const isCurActive = s.status === "active";
                const seasonNumber = s.calculated_season_number || s.season_number || (creatorSeasons.length - idx);

                return (
                  <div
                    key={s.id}
                    className="p-6 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-sm space-y-4 hover:border-purple-300 dark:hover:border-purple-600 transition-all flex flex-col justify-between"
                  >
                    <div className="space-y-3">
                      <div className="flex items-center justify-between">
                        <span className="px-3 py-1 rounded-full bg-slate-100 dark:bg-slate-800 text-slate-700 dark:text-slate-300 text-xs font-black">
                          Mùa {seasonNumber}
                        </span>

                        {isCurActive ? (
                          <span className="px-2.5 py-0.5 rounded-full bg-emerald-50 dark:bg-emerald-950/40 text-emerald-600 dark:text-emerald-400 text-[11px] font-black border border-emerald-200 dark:border-emerald-800">
                            🔥 Đang Diễn Ra
                          </span>
                        ) : (
                          <span className="px-2.5 py-0.5 rounded-full bg-slate-100 dark:bg-slate-800 text-slate-600 dark:text-slate-400 text-[11px] font-bold">
                            ✓ Đã Kết Thúc
                          </span>
                        )}
                      </div>

                      <div>
                        <h4 className="text-lg font-black text-slate-900 dark:text-white">
                          {s.name}
                        </h4>
                        <p className="text-xs text-slate-500 dark:text-slate-400 mt-0.5">
                          Bắt đầu: {new Date(s.start_date).toLocaleDateString("vi-VN")}
                        </p>
                      </div>

                      <div className="p-3.5 rounded-2xl bg-amber-50/70 dark:bg-amber-950/20 border border-amber-200/70 dark:border-amber-900/40">
                        <p className="text-[10px] font-bold text-amber-800 dark:text-amber-400 uppercase tracking-wider">
                          👑 Đội Quán Quân Mùa
                        </p>
                        <p className="text-sm font-black text-slate-900 dark:text-white mt-0.5">
                          {s.winner?.name || (isCurActive ? "🔥 Đang thi đua gay cấn" : "Cộng đồng của Ayase")}
                        </p>
                      </div>
                    </div>

                    <div className="pt-3 border-t border-slate-100 dark:border-slate-800 flex items-center justify-between">
                      <span className="text-xs font-bold text-slate-500">
                        Bảng Vàng Mùa {seasonNumber}
                      </span>
                      <button
                        onClick={async () => {
                          try {
                            const res = await fetch(`/api/admin/seasons?season_id=${s.id}`);
                            const data = await res.json();
                            setSelectedSeasonForModal(data);
                          } catch (e) {
                            showToast("error", "Không thể tải chi tiết mùa");
                          }
                        }}
                        className="px-4 py-2 rounded-xl bg-purple-50 dark:bg-purple-950/40 hover:bg-purple-100 text-purple-700 dark:text-purple-300 font-bold text-xs transition-all cursor-pointer"
                      >
                        👁️ Xem Bảng Vàng
                      </button>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        </div>
      )}

      {/* TAB 1: LEARNING ROADMAP */}
      {activeTab === "roadmap" && (
        <div className="space-y-6">
          <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
            <div>
              <h2 className="text-xl font-extrabold text-slate-900 dark:text-white flex items-center gap-2">
                <Layers className="w-5 h-5 text-purple-600 dark:text-purple-400" />
                Hệ Thống Đa Lộ Trình Học Tập Cộng Đồng
              </h2>
              <p className="text-xs text-slate-500 dark:text-slate-400 font-medium">
                Tạo các Lộ Trình Học mở khóa Song Song (tự do) hoặc Mở Tuần Tự (cần hoàn thành Lộ Trình trước)
              </p>
            </div>

            <div className="flex flex-wrap items-center gap-3">
              <button
                onClick={() => setShowOverviewModal(true)}
                className="px-4 py-2.5 rounded-xl bg-gradient-to-r from-indigo-600 to-purple-600 hover:from-indigo-500 hover:to-purple-500 text-white font-extrabold text-xs flex items-center gap-2 shadow-md cursor-pointer transition-all"
              >
                <Compass className="w-4 h-4 text-amber-300" />
                🗺️ Sơ Đồ Đường Đi
              </button>

              <button
                onClick={handleOpenMissionModal}
                className="px-4 py-2.5 rounded-xl bg-purple-600 hover:bg-purple-500 text-white font-extrabold text-xs flex items-center gap-2 shadow-md cursor-pointer"
              >
                <Plus className="w-4 h-4" />
                + Thêm Chặng Mới
              </button>

              <button
                onClick={() => setShowRoadmapModal(true)}
                className="px-4 py-2.5 rounded-xl bg-slate-800 hover:bg-slate-700 text-white font-extrabold text-xs flex items-center gap-2 shadow-md cursor-pointer"
              >
                <Plus className="w-4 h-4" />
                + Tạo Lộ Trình Mới
              </button>
            </div>
          </div>

          {/* KHUNG HƯỚNG DẪN & LƯU Ý TÍCH ĐIỂM XP DÀNH CHO CHỦ KÊNH */}
          <div className="p-6 rounded-3xl bg-gradient-to-r from-slate-900 via-indigo-950 to-purple-950 border border-slate-800 text-white shadow-xl space-y-4">
            <div className="flex items-center gap-3">
              <div className="w-10 h-10 rounded-2xl bg-amber-400/20 border border-amber-400/30 flex items-center justify-center text-amber-400 font-black text-lg flex-shrink-0">
                💡
              </div>
              <div>
                <h3 className="text-lg font-extrabold text-white flex items-center gap-2">
                  Cách Tích Điểm XP & Lưu Ý Dành Cho Chủ Kênh
                </h3>
                <p className="text-xs text-slate-300 font-medium">
                  Hiểu rõ quy chuẩn tích điểm XP của Độc giả để thiết kế bài học & phát triển Kênh hiệu quả nhất
                </p>
              </div>
            </div>

            <div className="grid grid-cols-1 md:grid-cols-3 gap-4 text-xs font-medium pt-1">
              <div className="p-4 rounded-2xl bg-white/5 border border-white/10 space-y-1.5">
                <p className="font-extrabold text-amber-400 text-sm flex items-center gap-1.5">
                  ⏱️ 1. Công Thức Quy Đổi XP
                </p>
                <div className="text-slate-300 leading-relaxed space-y-1">
                  <p>• <strong>Bài &lt; 15 giây:</strong> 0 XP (không tính điểm).</p>
                  <p>• <strong>Bài 15s – 59s:</strong> +10 XP.</p>
                  <p>• <strong>Bài ≥ 1 phút:</strong> Tổng số giây × 1.9 (VD: 1p39s = 99s × 1.9 = <strong>188 XP</strong>; 3p55s = 235s × 1.9 = <strong>447 XP</strong>).</p>
                  <p className="text-amber-300 italic pt-1">👉 Bài đọc càng dài & sâu sắc ➔ XP Kênh nhận càng nhiều!</p>
                </div>
              </div>

              <div className="p-4 rounded-2xl bg-white/5 border border-white/10 space-y-1.5">
                <p className="font-extrabold text-cyan-300 text-sm flex items-center gap-1.5">
                  🎧 2. Điều Kiện Nhận XP Của Độc Giả
                </p>
                <div className="text-slate-300 leading-relaxed space-y-1">
                  <p>• <strong>Cấm Tua Audio:</strong> Tự động bật 100%. Độc giả buộc phải nghe thực tế từ đầu tới cuối.</p>
                  <p>• <strong>Trần 15,000 XP/ngày:</strong> Mỗi Độc giả đóng góp tối đa 15,000 XP / ngày cho Kênh.</p>
                </div>
              </div>

              <div className="p-4 rounded-2xl bg-white/5 border border-white/10 space-y-1.5">
                <p className="font-extrabold text-purple-300 text-sm flex items-center gap-1.5">
                  🏆 3. Cộng Điểm Đua Top Mùa Giải
                </p>
                <div className="text-slate-300 leading-relaxed space-y-1">
                  <p>• <strong>Cộng dồn 100%:</strong> XP Độc giả kiếm được sẽ cộng thẳng vào Tổng Điểm Mùa Giải của Kênh.</p>
                  <p>• <strong>Thăng hạng Kênh:</strong> Tích lũy XP giúp Kênh nâng hạng Tier &amp; leo Rank Bảng Vàng!</p>
                </div>
              </div>
            </div>
          </div>

          {/* ROADMAP CARDS & SELECTOR TABS */}
          <div className="flex items-center gap-3 overflow-x-auto pb-2">
            <button
              onClick={() => setSelectedRoadmapId("all")}
              className={`px-4 py-2 rounded-xl text-xs font-extrabold transition-all cursor-pointer ${selectedRoadmapId === "all"
                ? "bg-slate-900 text-white dark:bg-white dark:text-slate-900 shadow-md"
                : "bg-white dark:bg-slate-900 text-slate-700 dark:text-slate-300 border border-slate-200 dark:border-slate-800"
                }`}
            >
              🏰 Tất cả Chặng ({missions.length})
            </button>

            {roadmaps.map((rm) => (
              <div
                key={rm.id}
                onClick={() => setSelectedRoadmapId(rm.id)}
                className={`px-4 py-2 rounded-xl text-xs font-extrabold transition-all cursor-pointer flex items-center gap-2 border ${selectedRoadmapId === rm.id
                  ? "bg-purple-600 text-white border-purple-600 shadow-md"
                  : "bg-white dark:bg-slate-900 text-slate-700 dark:text-slate-300 border-slate-200 dark:border-slate-800"
                  }`}
              >
                {rm.unlock_type === "sequential" ? (
                  <span className="px-1.5 py-0.5 rounded bg-amber-400/20 text-amber-500 text-[10px] font-black flex items-center gap-1">
                    <Lock className="w-3 h-3" /> Tuần Tự
                  </span>
                ) : (
                  <span className="px-1.5 py-0.5 rounded bg-emerald-400/20 text-emerald-500 text-[10px] font-black flex items-center gap-1">
                    <Unlock className="w-3 h-3" /> Song Song
                  </span>
                )}
                <span>{rm.title}</span>
                <button
                  type="button"
                  title="Chỉnh sửa Lộ Trình"
                  onClick={(e) => {
                    e.stopPropagation();
                    openEditRoadmap(rm);
                  }}
                  className="p-1 rounded-lg text-gray-400 hover:text-amber-300 hover:bg-white/10 transition-colors ml-1"
                >
                  <Edit2 className="w-3.5 h-3.5" />
                </button>
                <button
                  type="button"
                  title="Xóa Lộ Trình"
                  onClick={(e) => {
                    e.stopPropagation();
                    handleDeleteRoadmap(rm.id);
                  }}
                  className="p-1 rounded-lg text-gray-400 hover:text-red-400 hover:bg-white/10 transition-colors"
                >
                  <Trash2 className="w-3.5 h-3.5" />
                </button>
              </div>
            ))}
          </div>

          {/* MISSION / ROADMAP STEPS PATH */}
          {roadmaps.length === 0 ? (
            <div className="p-12 text-center rounded-3xl border-2 border-dashed border-purple-300 dark:border-purple-800 bg-purple-50/50 dark:bg-purple-950/20 space-y-4">
              <div className="w-16 h-16 rounded-2xl bg-purple-600 text-white flex items-center justify-center mx-auto text-2xl shadow-lg shadow-purple-600/30">
                🏰
              </div>
              <h3 className="text-xl font-black text-slate-900 dark:text-white">
                Chưa Có Lộ Trình Học Nào Được Khởi Tạo
              </h3>
              <p className="text-xs text-slate-600 dark:text-slate-400 max-w-md mx-auto font-medium">
                Bạn cần khởi tạo Lộ Trình Học đầu tiên (Song Song hoặc Tuần Tự) trước khi có thể giao các Chặng bài học Audio cho Hội viên!
              </p>
              <button
                onClick={() => setShowRoadmapModal(true)}
                className="px-6 py-3 rounded-2xl bg-purple-600 hover:bg-purple-500 text-white font-black text-xs inline-flex items-center gap-2 cursor-pointer shadow-lg shadow-purple-600/30 transition-all hover:scale-105"
              >
                <Plus className="w-4 h-4" />
                + Tạo Lộ Trình Học Đầu Tiên Ngay
              </button>
            </div>
          ) : filteredMissions.length === 0 ? (
            <div className="p-12 text-center rounded-3xl border-2 border-dashed border-slate-200 dark:border-slate-800 bg-white dark:bg-slate-900 space-y-4">
              <div className="w-16 h-16 rounded-2xl bg-purple-100 dark:bg-purple-950 text-purple-600 border border-purple-200 dark:border-purple-800 flex items-center justify-center mx-auto text-2xl">
                🗺️
              </div>
              <h3 className="text-lg font-bold text-slate-900 dark:text-white">Chưa có Chặng nào trong Lộ trình này</h3>
              <p className="text-xs text-slate-500 dark:text-slate-400 max-w-md mx-auto">
                Bấm "+ Thêm Chặng Mới" để gán hoặc tải lên bài đọc Audio cho Lộ Trình này!
              </p>
              <button
                onClick={handleOpenMissionModal}
                className="px-5 py-2.5 rounded-xl bg-purple-600 hover:bg-purple-500 text-white font-black text-xs inline-flex items-center gap-2 cursor-pointer"
              >
                + Thêm Chặng Bài Học Đầu Tiên
              </button>
            </div>
          ) : (
            <div className="relative pl-6 space-y-6 before:absolute before:left-[19px] before:top-4 before:bottom-4 before:w-0.5 before:bg-gradient-to-b before:from-purple-500 before:via-indigo-500 before:to-emerald-500">
              {filteredMissions.map((m, idx) => (
                <div key={m.id} className="relative flex items-start gap-5 p-5 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-sm hover:shadow-md transition-all">
                  {/* Step Node Circle */}
                  <div className="absolute -left-[27px] top-5 w-10 h-10 rounded-full bg-purple-600 text-white font-black text-sm flex items-center justify-center shadow-lg border-2 border-white dark:border-slate-900 z-10">
                    {idx + 1}
                  </div>

                  <div className="flex-1 pl-4 space-y-1.5">
                    <div className="flex items-center justify-between gap-3">
                      <span className="px-2.5 py-0.5 rounded-full bg-purple-100 dark:bg-purple-900/50 text-purple-700 dark:text-purple-300 font-extrabold text-[11px]">
                        Chặng #{idx + 1}
                      </span>
                      <span className="font-black text-amber-600 dark:text-amber-400 text-xs">
                        +{getEffectiveMissionXP(m)} XP
                      </span>
                    </div>

                    <h4 className="text-base font-extrabold text-slate-900 dark:text-white">
                      {m.title}
                    </h4>
                    {m.description && (
                      <p className="text-xs text-slate-600 dark:text-slate-400 font-medium">
                        {m.description}
                      </p>
                    )}

                    {m.lesson && (
                      <div className="flex flex-wrap items-center gap-2 pt-1">
                        <div className="inline-flex items-center gap-2 px-3 py-1.5 rounded-xl bg-slate-100 dark:bg-slate-800 text-xs font-bold text-slate-800 dark:text-slate-200">
                          <BookOpen className="w-3.5 h-3.5 text-purple-600" />
                          Audio: {m.lesson.title}
                        </div>

                        {/* TRẠNG THÁI AI KIỂM DUYỆT NGẦM TỰ ĐỘNG LÀM MỚI REALTIME */}
                        {m.lesson.is_approved === false ? (
                          <span className="px-2.5 py-1 rounded-full bg-amber-500/10 text-amber-600 dark:text-amber-400 border border-amber-500/30 text-xs font-black animate-pulse flex items-center gap-1.5">
                            <Clock className="w-3.5 h-3.5 animate-spin text-amber-500" />
                            ⏳ Đang chờ duyệt
                          </span>
                        ) : (
                          <span className="px-2.5 py-1 rounded-full bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 border border-emerald-500/30 text-xs font-black flex items-center gap-1.5">
                            <CheckCircle className="w-3.5 h-3.5 text-emerald-500" />
                            ✓ Đã duyệt & Lên sóng
                          </span>
                        )}
                      </div>
                    )}
                  </div>

                  <div className="flex items-center gap-1">
                    <button
                      type="button"
                      title="Chỉnh sửa Chặng"
                      onClick={() => openEditMission(m)}
                      className="p-2 rounded-xl text-slate-400 hover:text-purple-600 hover:bg-purple-50 dark:hover:bg-purple-950/40 transition-colors cursor-pointer"
                    >
                      <Edit2 className="w-4 h-4" />
                    </button>
                    <button
                      type="button"
                      title="Xóa Chặng"
                      onClick={() => handleDeleteMission(m.id)}
                      className="p-2 rounded-xl text-slate-400 hover:text-red-500 hover:bg-red-50 dark:hover:bg-red-950/40 transition-colors cursor-pointer"
                    >
                      <Trash2 className="w-4 h-4" />
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      )}

      {/* TAB 2: MANDATORY MISSIONS (NHIỆM VỤ BẮT BUỘC) */}
      {activeTab === "missions" && (
        <div className="space-y-6">
          <div className="flex items-center justify-between">
            <div>
              <h2 className="text-xl font-extrabold text-slate-900 dark:text-white flex items-center gap-2">
                <BookOpen className="w-5 h-5 text-purple-600 dark:text-purple-400" />
                Danh sách Nhiệm vụ Học tập Bắt buộc
              </h2>
              <p className="text-xs text-slate-500 dark:text-slate-400 font-medium">Các bài học / quiz Hội viên cần hoàn thành để đem điểm thi đua về cho Kênh</p>
            </div>
            <button
              onClick={handleOpenMissionModal}
              className="px-4 py-2.5 rounded-xl bg-purple-600 hover:bg-purple-500 text-white font-extrabold text-xs flex items-center gap-2 shadow-md cursor-pointer"
            >
              <Plus className="w-4 h-4" />
              Giao Nhiệm vụ mới
            </button>
          </div>

          {missions.length === 0 ? (
            <div className="p-12 text-center rounded-3xl border-2 border-dashed border-slate-200 dark:border-slate-800 bg-white dark:bg-slate-900 space-y-4">
              <BookOpen className="w-12 h-12 text-slate-400 mx-auto" />
              <h3 className="text-lg font-bold text-slate-900 dark:text-white">Chưa có nhiệm vụ bắt buộc nào</h3>
              <p className="text-xs text-slate-500 dark:text-slate-400 max-w-md mx-auto">
                Hãy giao bài học bắt buộc để các Hội viên thi đua tích điểm cho Cộng đồng!
              </p>
              <button
                onClick={handleOpenMissionModal}
                className="px-5 py-2.5 rounded-xl bg-purple-600 hover:bg-purple-500 text-white font-bold text-xs inline-flex items-center gap-2 cursor-pointer"
              >
                Giao nhiệm vụ đầu tiên
              </button>
            </div>
          ) : (
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
              {missions.map((m) => (
                <div key={m.id} className="p-5 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-sm space-y-3">
                  <div className="flex items-start justify-between gap-3">
                    <h3 className="font-extrabold text-slate-900 dark:text-white text-base">{m.title}</h3>
                    <span className="px-2.5 py-1 rounded-md bg-amber-100 dark:bg-amber-900/40 text-amber-800 dark:text-amber-300 font-black text-xs border border-amber-300 dark:border-amber-700 flex-shrink-0">
                      +{getEffectiveMissionXP(m)} XP
                    </span>
                  </div>

                  {m.description && <p className="text-xs text-slate-600 dark:text-slate-400 font-medium">{m.description}</p>}

                  {m.lesson && (
                    <div className="space-y-2">
                      <div className="p-2.5 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700/60 text-xs font-bold text-slate-800 dark:text-slate-200 flex items-center justify-between">
                        <span className="flex items-center gap-2">
                          <BookOpen className="w-4 h-4 text-purple-600" />
                          Yêu cầu nghe: {m.lesson.title}
                        </span>

                        {m.lesson.is_approved === false ? (
                          <span className="px-2 py-0.5 rounded-full bg-amber-500/10 text-amber-600 dark:text-amber-400 border border-amber-500/30 text-[10px] font-black animate-pulse flex items-center gap-1">
                            <Clock className="w-3 h-3 animate-spin text-amber-500" /> ⏳...
                          </span>
                        ) : (
                          <span className="px-2 py-0.5 rounded-full bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 border border-emerald-500/30 text-[10px] font-black flex items-center gap-1">
                            <CheckCircle className="w-3 h-3 text-emerald-500" /> ✓ Đã duyệt
                          </span>
                        )}
                      </div>
                    </div>
                  )}

                  <div className="flex items-center justify-between pt-2 border-t border-slate-100 dark:border-slate-800 text-xs text-slate-500 font-medium">
                    <span>Đăng ngày: {new Date(m.created_at).toLocaleDateString("vi-VN")}</span>
                    <button
                      onClick={() => handleDeleteMission(m.id)}
                      className="text-red-500 hover:underline font-bold cursor-pointer"
                    >
                      Xóa
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      )}

      {/* TAB 3: INTERNAL COMMUNITY LEADERBOARD & MEMBERS ROSTER */}
      {activeTab === "members" && (
        <div className="space-y-6">
          <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
            <div>
              <h2 className="text-xl font-extrabold text-slate-900 dark:text-white flex items-center gap-2">
                <Trophy className="w-5 h-5 text-amber-500" />
                Đua Top Nội Bộ Kênh & Danh Sách Hội Viên
              </h2>
              <p className="text-xs text-slate-500 dark:text-slate-400 font-medium">
                Vinh danh các Độc giả gánh đội xuất sắc nhất và bảng xếp hạng thành viên Kênh bạn
              </p>
            </div>

            <div className="flex items-center gap-2 p-1 rounded-2xl bg-slate-100 dark:bg-slate-800 border border-slate-200 dark:border-slate-700">
              <button
                onClick={() => setMemberSubTab("xp")}
                className={`px-3.5 py-1.5 rounded-xl text-xs font-black transition-all cursor-pointer ${memberSubTab === "xp"
                    ? "bg-purple-600 text-white shadow-sm"
                    : "text-slate-600 dark:text-slate-400"
                  }`}
              >
                🏆 Top Gánh Đội (+XP)
              </button>
              <button
                onClick={() => setMemberSubTab("streak")}
                className={`px-3.5 py-1.5 rounded-xl text-xs font-black transition-all cursor-pointer ${memberSubTab === "streak"
                    ? "bg-purple-600 text-white shadow-sm"
                    : "text-slate-600 dark:text-slate-400"
                  }`}
              >
                🔥 Thánh Chăm Chỉ
              </button>
            </div>
          </div>

          {(() => {
            const nonOwnerMembers = members.filter(
              (m) => m.role !== "owner" && m.user_id !== community?.creator_id
            );

            if (nonOwnerMembers.length === 0) {
              return (
                <div className="p-12 text-center rounded-3xl border-2 border-dashed border-purple-300 dark:border-purple-800 bg-purple-50/50 dark:bg-purple-950/20 space-y-3">
                  <div className="w-16 h-16 rounded-2xl bg-purple-600 text-white flex items-center justify-center mx-auto text-2xl shadow-lg shadow-purple-600/30">
                    👥
                  </div>
                  <h3 className="text-xl font-black text-slate-900 dark:text-white">
                    Chưa Có Hội Viên Đua Top Ngoài Bạn (Chủ Kênh)
                  </h3>
                  <p className="text-xs text-slate-600 dark:text-slate-400 max-w-md mx-auto font-medium">
                    Chủ Kênh đóng vai trò Quản Lý và không tham gia tính điểm đua top. Hãy kêu gọi các Độc giả &amp; Hội viên gia nhập Cộng đồng để bắt đầu đua top cày điểm gánh đội nhé!
                  </p>
                </div>
              );
            }

            const sortedMembers = [...nonOwnerMembers].sort((a, b) => {
              if (memberSubTab === "streak") {
                return (b.streak_count || 0) - (a.streak_count || 0);
              }
              return (b.points_contributed || 0) - (a.points_contributed || 0);
            });

            return (
              <div className="space-y-6">
                {/* TOP 3 INTERNAL MEMBER PODIUM */}
                <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
                  {/* TOP 1 MEMBER */}
                  {sortedMembers[0] && (
                    <div className="p-5 rounded-3xl bg-slate-900 border-2 border-amber-400 shadow-xl flex items-center gap-4 relative overflow-hidden text-white">
                      <span className="w-11 h-11 rounded-2xl bg-gradient-to-br from-amber-300 to-amber-500 text-slate-950 font-black text-xl flex items-center justify-center shadow-md flex-shrink-0 border border-amber-200">
                        🥇
                      </span>
                      <div className="flex-1 truncate">
                        <span className="px-2.5 py-0.5 rounded-full bg-amber-400 text-slate-950 font-black text-[10px] uppercase shadow-sm">
                          🥇 Đại Tướng Gánh Đội
                        </span>
                        <h4 className="font-extrabold text-white text-base truncate mt-1">
                          {sortedMembers[0].profile?.full_name || sortedMembers[0].profile?.username || "Độc giả #1"}
                        </h4>
                        <p className="text-xs text-amber-300 font-extrabold mt-0.5">
                          +{(sortedMembers[0].points_contributed || 0).toLocaleString()} XP • 🔥 {sortedMembers[0].streak_count || 0} ngày
                        </p>
                      </div>
                    </div>
                  )}

                  {/* TOP 2 MEMBER */}
                  {sortedMembers[1] && (
                    <div className="p-5 rounded-3xl bg-slate-900 border border-slate-700 shadow-md flex items-center gap-4 relative text-white">
                      <span className="w-11 h-11 rounded-2xl bg-gradient-to-br from-slate-200 to-slate-400 text-slate-950 font-black text-xl flex items-center justify-center shadow-md flex-shrink-0 border border-slate-100">
                        🥈
                      </span>
                      <div className="flex-1 truncate">
                        <span className="px-2.5 py-0.5 rounded-full bg-slate-300 text-slate-950 font-black text-[10px] uppercase shadow-sm">
                          🥈 Phó Tướng Gánh Đội
                        </span>
                        <h4 className="font-extrabold text-white text-base truncate mt-1">
                          {sortedMembers[1].profile?.full_name || sortedMembers[1].profile?.username || "Độc giả #2"}
                        </h4>
                        <p className="text-xs text-slate-300 font-extrabold mt-0.5">
                          +{(sortedMembers[1].points_contributed || 0).toLocaleString()} XP • 🔥 {sortedMembers[1].streak_count || 0} ngày
                        </p>
                      </div>
                    </div>
                  )}

                  {/* TOP 3 MEMBER */}
                  {sortedMembers[2] && (
                    <div className="p-5 rounded-3xl bg-slate-900 border border-amber-900/60 shadow-md flex items-center gap-4 relative text-white">
                      <span className="w-11 h-11 rounded-2xl bg-gradient-to-br from-amber-700 to-amber-900 text-white font-black text-xl flex items-center justify-center shadow-md flex-shrink-0 border border-amber-600">
                        🥉
                      </span>
                      <div className="flex-1 truncate">
                        <span className="px-2.5 py-0.5 rounded-full bg-amber-700 text-white font-black text-[10px] uppercase shadow-sm">
                          🥉 Tiên Phong Gánh Đội
                        </span>
                        <h4 className="font-extrabold text-white text-base truncate mt-1">
                          {sortedMembers[2].profile?.full_name || sortedMembers[2].profile?.username || "Độc giả #3"}
                        </h4>
                        <p className="text-xs text-amber-400 font-extrabold mt-0.5">
                          +{(sortedMembers[2].points_contributed || 0).toLocaleString()} XP • 🔥 {sortedMembers[2].streak_count || 0} ngày
                        </p>
                      </div>
                    </div>
                  )}
                </div>

                {/* TABLE MEMBERS WITH VIP BADGES */}
                <div className="rounded-2xl border border-slate-200 dark:border-slate-800 bg-white dark:bg-slate-900 overflow-hidden shadow-sm">
                  <table className="w-full text-left border-collapse">
                    <thead>
                      <tr className="border-b border-slate-200 dark:border-slate-800 bg-slate-100 dark:bg-slate-800/80 text-slate-700 dark:text-slate-300 text-xs font-bold uppercase tracking-wider">
                        <th className="p-4 text-center">Hạng</th>
                        <th className="p-4">Hội Viên</th>
                        <th className="p-4">Danh Hiệu Nội Bộ</th>
                        <th className="p-4 text-center">Chuỗi Streak</th>
                        <th className="p-4 text-right">Điểm Đóng Góp</th>
                        <th className="p-4 text-right">Quản Lý</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-slate-100 dark:divide-slate-800 text-sm">
                      {sortedMembers.map((m, idx) => (
                        <tr key={m.id} className="hover:bg-slate-50 dark:hover:bg-slate-800/50 transition-colors">
                          <td className="p-4 text-center font-black text-slate-700 dark:text-slate-300">
                            {idx === 0 ? "🥇 #1" : idx === 1 ? "🥈 #2" : idx === 2 ? "🥉 #3" : `#${idx + 1}`}
                          </td>
                          <td className="p-4">
                            <div className="flex items-center gap-3">
                              <div className="w-9 h-9 rounded-full bg-purple-100 dark:bg-purple-950 border border-purple-200 dark:border-purple-800 flex items-center justify-center font-bold text-purple-700 dark:text-purple-300 text-xs">
                                {m.profile?.full_name?.charAt(0) || "U"}
                              </div>
                              <div>
                                <p className="font-bold text-slate-900 dark:text-white">
                                  {m.profile?.full_name || m.profile?.username || "Độc giả Audify"}
                                </p>
                              </div>
                            </div>
                          </td>
                          <td className="p-4">
                            {idx === 0 ? (
                              <span className="px-2.5 py-1 rounded-md bg-amber-400/20 text-amber-600 dark:text-amber-400 border border-amber-400/40 text-xs font-black">🥇 Đại Tướng Gánh Đội</span>
                            ) : idx === 1 ? (
                              <span className="px-2.5 py-1 rounded-md bg-slate-300/20 text-slate-700 dark:text-slate-300 border border-slate-300/40 text-xs font-black">🥈 Phó Tướng Gánh Đội</span>
                            ) : idx === 2 ? (
                              <span className="px-2.5 py-1 rounded-md bg-amber-700/20 text-amber-700 dark:text-amber-300 border border-amber-700/40 text-xs font-black">🥉 Tiên Phong Gánh Đội</span>
                            ) : (m.streak_count || 0) >= 7 ? (
                              <span className="px-2.5 py-1 rounded-md bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 border border-emerald-500/30 text-xs font-bold">🔥 Thánh Chăm Chỉ</span>
                            ) : (
                              <span className="px-2.5 py-1 rounded-md bg-slate-100 text-slate-700 dark:bg-slate-800 dark:text-slate-300 border border-slate-200 dark:border-slate-700 text-xs font-bold">Hội viên</span>
                            )}
                          </td>
                          <td className="p-4 text-center font-bold text-amber-600 dark:text-amber-400">
                            🔥 {m.streak_count || 0} ngày
                          </td>
                          <td className="p-4 text-right font-black text-purple-600 dark:text-purple-400">
                            +{(m.points_contributed || 0).toLocaleString()} XP
                          </td>
                          <td className="p-4 text-right">
                            <button
                              onClick={() => {
                                const name = m.profile?.full_name || m.profile?.username || "Độc giả";
                                openConfirm(
                                  "Kick Hội Viên Khỏi Cộng Đồng",
                                  `Bạn có chắc chắn muốn XÓA hội viên "${name}" khỏi Cộng đồng Kênh không?`,
                                  async () => {
                                    try {
                                      const res = await fetch("/api/communities/join", {
                                        method: "POST",
                                        headers: { "Content-Type": "application/json" },
                                        body: JSON.stringify({
                                          community_id: community.id,
                                          action: "kick",
                                          target_user_id: m.user_id,
                                        }),
                                      });
                                      const data = await res.json();
                                      if (res.ok && data.success) {
                                        showToast("success", data.message);
                                        fetchCommunityData();
                                      } else {
                                        showToast("error", data.error || "Không thể kick hội viên");
                                      }
                                    } catch (e: any) {
                                      showToast("error", e.message || "Lỗi thao tác");
                                    }
                                  },
                                  "danger",
                                  "Kick Hội Viên"
                                );
                              }}
                              className="px-2.5 py-1 rounded-lg bg-red-500/10 hover:bg-red-500/20 text-red-600 dark:text-red-400 border border-red-500/30 text-xs font-bold transition-all cursor-pointer"
                            >
                              ❌ Kick
                            </button>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </div>
            );
          })()}
        </div>
      )}

      {/* TAB 4: COMMUNITY SETTINGS */}
      {activeTab === "settings" && (
        <form onSubmit={handleSaveSettings} className="p-6 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 space-y-5 max-w-2xl shadow-sm">
          <div className="flex items-center justify-between border-b border-slate-200 dark:border-slate-800 pb-4">
            <div>
              <h3 className="text-xl font-bold text-slate-900 dark:text-white">Thiết lập Thông tin Cộng đồng</h3>
              <p className="text-xs text-slate-500 dark:text-slate-400 font-medium">Tạo hoặc thay đổi thông tin nhận diện Cộng đồng của Kênh</p>
            </div>
            {!community && (
              <span className="px-3 py-1 rounded-full bg-purple-100 text-purple-700 dark:bg-purple-950 dark:text-purple-300 border border-purple-200 dark:border-purple-800 text-xs font-bold">Tạo mới</span>
            )}
          </div>

          <div>
            <label className="block text-sm font-bold text-slate-900 dark:text-slate-200 mb-1.5">Tên Cộng đồng / Hội viên *</label>
            <input
              type="text"
              value={name}
              onChange={(e) => setName(e.target.value)}
              placeholder="VD: Hội Những Người Yêu Sách Nói Audify"
              required
              className="w-full px-4 py-3 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-purple-500 font-medium"
            />
          </div>

          <div>
            <label className="block text-sm font-bold text-slate-900 dark:text-slate-200 mb-1.5">Mô tả Cộng đồng</label>
            <textarea
              rows={3}
              value={description}
              onChange={(e) => setDescription(e.target.value)}
              placeholder="Giới thiệu mục tiêu của Cộng đồng Kênh..."
              className="w-full px-4 py-3 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-purple-500 font-medium"
            />
          </div>

          <div>
            <label className="block text-sm font-bold text-slate-900 dark:text-slate-200 mb-1.5">Link Biểu Tượng (Logo URL)</label>
            <input
              type="text"
              value={logoUrl}
              onChange={(e) => setLogoUrl(e.target.value)}
              placeholder="https://..."
              className="w-full px-4 py-3 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-purple-500 text-sm font-medium"
            />
          </div>

          <div className="flex items-center justify-between p-4 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700">
            <div>
              <p className="font-bold text-slate-900 dark:text-white text-sm">Mở đăng ký Hội viên mới</p>
              <p className="text-xs text-slate-500 dark:text-slate-400 font-medium">Cho phép các Độc giả khác tìm thấy và tự do tham gia vào Cộng đồng này</p>
            </div>
            <input
              type="checkbox"
              checked={isRecruiting}
              onChange={(e) => setIsRecruiting(e.target.checked)}
              className="w-5 h-5 accent-purple-600 cursor-pointer"
            />
          </div>

          <button
            type="submit"
            disabled={savingSettings}
            className="w-full py-3.5 rounded-xl bg-purple-600 hover:bg-purple-500 text-white font-black text-sm flex items-center justify-center gap-2 shadow-lg shadow-purple-600/30 transition-all disabled:opacity-50 cursor-pointer"
          >
            <Save className="w-4 h-4" />
            {savingSettings ? "Đang lưu..." : community ? "Cập Nhật Thông Tin Cộng Đồng" : "KÍCH HOẠT VÀ TẠO CỘNG ĐỒNG KÊNH"}
          </button>

          {/* Vùng Nguy Hiểm: Giải Tán Cộng Đồng */}
          {community && (
            <div className="pt-6 border-t border-red-500/20 space-y-3">
              <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 p-4 rounded-2xl bg-red-500/10 border border-red-500/20">
                <div>
                  <p className="font-extrabold text-red-600 dark:text-red-400 text-sm">Vùng nguy hiểm: Giải tán Cộng đồng</p>
                  <p className="text-xs text-slate-500 dark:text-slate-400 font-medium">Xóa vĩnh viễn Cộng đồng Kênh, danh sách Hội viên và tất cả các Nhiệm vụ thi đua liên quan khỏi CSDL.</p>
                </div>
                <button
                  type="button"
                  onClick={handleDissolveCommunity}
                  disabled={dissolving}
                  className="px-4 py-2.5 rounded-xl bg-red-600 hover:bg-red-500 text-white font-extrabold text-xs shadow-md transition-all disabled:opacity-50 cursor-pointer flex-shrink-0"
                >
                  {dissolving ? "Đang giải tán..." : "🔥 Giải Tán Cộng Đồng"}
                </button>
              </div>
            </div>
          )}
        </form>
      )}

      {/* MODAL 1: CREATE ROADMAP MODAL */}
      {showRoadmapModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-slate-950/70 backdrop-blur-sm">
          <div className="w-full max-w-lg p-6 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-2xl space-y-5 animate-scale-up">
            <h3 className="text-xl font-extrabold text-slate-900 dark:text-white flex items-center gap-2">
              <Layers className="w-5 h-5 text-purple-600" />
              Tạo Lộ Trình Học Tập Mới
            </h3>

            <form onSubmit={handleCreateRoadmap} className="space-y-4">
              <div>
                <label className="block text-sm font-bold text-slate-900 dark:text-slate-200 mb-1">Tên Lộ Trình *</label>
                <input
                  type="text"
                  value={roadmapTitle}
                  onChange={(e) => setRoadmapTitle(e.target.value)}
                  placeholder="VD: Lộ Trình Chuyên Sâu 2026"
                  required
                  className="w-full px-4 py-2.5 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-purple-500 text-sm font-medium"
                />
              </div>

              <div>
                <label className="block text-sm font-bold text-slate-900 dark:text-slate-200 mb-1">Mô tả Lộ Trình</label>
                <textarea
                  rows={2}
                  value={roadmapDesc}
                  onChange={(e) => setRoadmapDesc(e.target.value)}
                  placeholder="Mục tiêu kiến thức của Lộ trình..."
                  className="w-full px-4 py-2.5 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-purple-500 text-sm font-medium"
                />
              </div>

              {/* CHẾ ĐỘ MỞ KHÓA: NẾU CHƯA CÓ LỘ TRÌNH NÀO THÌ MẶC ĐỊNH 1 NÚT TỰ DO */}
              <div className="space-y-2 pt-1">
                <label className="block text-sm font-bold text-slate-900 dark:text-slate-200">
                  Chế độ Mở Khóa Lộ Trình *
                </label>

                {roadmaps.length === 0 ? (
                  <div className="p-3.5 rounded-2xl bg-purple-50 dark:bg-purple-950/40 border-2 border-purple-500 flex items-start gap-3">
                    <input
                      type="radio"
                      checked={true}
                      readOnly
                      className="mt-1 accent-purple-600 cursor-not-allowed"
                    />
                    <div className="space-y-0.5">
                      <div className="flex items-center gap-2">
                        <p className="font-extrabold text-sm text-slate-900 dark:text-white flex items-center gap-1">
                          <Unlock className="w-3.5 h-3.5 text-emerald-500" /> Song Song (Tự Do)
                        </p>
                        <span className="px-2 py-0.5 rounded-full text-[10px] font-black bg-purple-600 text-white uppercase shadow-sm">
                          Lộ Trình Khởi Đầu
                        </span>
                      </div>
                      <p className="text-[11px] text-slate-500 dark:text-slate-400 font-medium">
                        Đây là Lộ trình đầu tiên của Cộng đồng, Hội viên có thể học ngay tự do mà không cần điều kiện tiên quyết.
                      </p>
                    </div>
                  </div>
                ) : (
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                    <label
                      onClick={() => setUnlockType("parallel")}
                      className={`p-3.5 rounded-2xl border cursor-pointer transition-all flex items-start gap-3 ${unlockType === "parallel"
                        ? "bg-purple-50 dark:bg-purple-950/40 border-purple-500"
                        : "bg-slate-50 dark:bg-slate-800 border-slate-200 dark:border-slate-700"
                        }`}
                    >
                      <input
                        type="radio"
                        name="unlockType"
                        checked={unlockType === "parallel"}
                        onChange={() => setUnlockType("parallel")}
                        className="mt-1 accent-purple-600"
                      />
                      <div>
                        <p className="font-extrabold text-sm text-slate-900 dark:text-white flex items-center gap-1">
                          <Unlock className="w-3.5 h-3.5 text-emerald-500" /> Song Song (Tự Do)
                        </p>
                        <p className="text-[11px] text-slate-500 dark:text-slate-400 font-medium">Hội viên có thể học ngay không cần điều kiện</p>
                      </div>
                    </label>

                    <label
                      onClick={() => setUnlockType("sequential")}
                      className={`p-3.5 rounded-2xl border cursor-pointer transition-all flex items-start gap-3 ${unlockType === "sequential"
                        ? "bg-purple-50 dark:bg-purple-950/40 border-purple-500"
                        : "bg-slate-50 dark:bg-slate-800 border-slate-200 dark:border-slate-700"
                        }`}
                    >
                      <input
                        type="radio"
                        name="unlockType"
                        checked={unlockType === "sequential"}
                        onChange={() => setUnlockType("sequential")}
                        className="mt-1 accent-purple-600"
                      />
                      <div>
                        <p className="font-extrabold text-sm text-slate-900 dark:text-white flex items-center gap-1">
                          <Lock className="w-3.5 h-3.5 text-amber-500" /> Tuần Tự (Nối Tiếp)
                        </p>
                        <p className="text-[11px] text-slate-500 dark:text-slate-400 font-medium">Yêu cầu xong Lộ trình trước mới mở</p>
                      </div>
                    </label>
                  </div>
                )}
              </div>

              {roadmaps.length > 0 && unlockType === "sequential" && (
                <div className="p-3.5 rounded-2xl bg-amber-50 dark:bg-amber-950/30 border border-amber-200 dark:border-amber-900/50 space-y-2">
                  <label className="block text-xs font-bold text-amber-900 dark:text-amber-300">Chọn Lộ Trình Tiên Quyết (Phải hoàn thành 100% trước):</label>
                  <select
                    value={prerequisiteRoadmapId}
                    onChange={(e) => setPrerequisiteRoadmapId(e.target.value)}
                    required
                    className="w-full px-3 py-2 rounded-xl bg-white dark:bg-slate-900 border border-amber-300 dark:border-amber-800 text-slate-900 dark:text-white text-xs font-bold focus:outline-none"
                  >
                    <option value="">-- Chọn Lộ trình bắt buộc hoàn thành trước --</option>
                    {roadmaps.map((r) => (
                      <option key={r.id} value={r.id}>🔒 {r.title}</option>
                    ))}
                  </select>
                </div>
              )}

              <div className="flex justify-end gap-3 pt-3">
                <button
                  type="button"
                  onClick={() => setShowRoadmapModal(false)}
                  className="px-4 py-2.5 rounded-xl bg-slate-100 dark:bg-slate-800 text-slate-700 dark:text-slate-300 font-bold text-sm cursor-pointer"
                >
                  Hủy
                </button>
                <button
                  type="submit"
                  disabled={addingRoadmap}
                  className="px-5 py-2.5 rounded-xl bg-purple-600 hover:bg-purple-500 text-white font-black text-sm shadow-lg shadow-purple-600/30 transition-all disabled:opacity-50 cursor-pointer"
                >
                  {addingRoadmap ? "Đang tạo..." : "Xác Nhận Tạo Lộ Trình"}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* MODAL 2: CREATE MISSION / CHẶNG MODAL (CÓ CHẾ ĐỘ CHỌN AUDIO CÓ SẴN HOẶC TẢI LÊN FILE MỚI TRỰC TIẾP) */}
      {showMissionModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-slate-950/80 backdrop-blur-md overflow-y-auto">
          <div className="w-full max-w-4xl lg:max-w-5xl p-6 sm:p-8 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-2xl space-y-6 animate-scale-up my-6 max-h-[90vh] overflow-y-auto">
            <div className="flex items-center justify-between border-b border-slate-200 dark:border-slate-800 pb-4">
              <h3 className="text-xl font-extrabold text-slate-900 dark:text-white flex items-center gap-2">
                <MapPin className="w-6 h-6 text-purple-600" />
                Thêm Chặng Lộ Trình / Nhiệm vụ mới
              </h3>
              <button
                type="button"
                onClick={() => {
                  setShowMissionModal(false);
                  resetMissionForm();
                }}
                className="w-8 h-8 rounded-full bg-slate-100 dark:bg-slate-800 text-slate-500 hover:text-slate-900 dark:hover:text-white flex items-center justify-center font-bold cursor-pointer"
              >
                ✕
              </button>
            </div>

            {/* TAB TOGGLE: CHỌN AUDIO CÓ SẴN VS TẢI FILE MỚI TRỰC TIẾP */}
            <div className="flex items-center gap-2 p-1.5 rounded-2xl bg-slate-100 dark:bg-slate-800 border border-slate-200 dark:border-slate-700">
              <button
                type="button"
                onClick={() => setAudioMode("existing")}
                className={`flex-1 py-2.5 rounded-xl text-xs font-extrabold flex items-center justify-center gap-2 transition-all cursor-pointer ${audioMode === "existing"
                  ? "bg-white dark:bg-slate-900 text-purple-600 shadow-sm"
                  : "text-slate-600 dark:text-slate-400"
                  }`}
              >
                <BookOpen className="w-4 h-4" />
                📁 Chọn Audio Có Sẵn
              </button>
              <button
                type="button"
                onClick={() => setAudioMode("upload")}
                className={`flex-1 py-2.5 rounded-xl text-xs font-extrabold flex items-center justify-center gap-2 transition-all cursor-pointer ${audioMode === "upload"
                  ? "bg-purple-600 text-white shadow-sm"
                  : "text-slate-600 dark:text-slate-400"
                  }`}
              >
                <Upload className="w-4 h-4" />
                📤 Tải Lên Audio Mới Direct (Kèm Mốc & Trắc Nghiệm / Excel)
              </button>
            </div>

            <form onSubmit={handleCreateMission} className="space-y-6">
              {/* BỐ CỤC 2 CỘT TỐI ƯU KHÔNG GIAN CHO KHÔNG GIAN STUDIO */}
              <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">

                {/* CỘT TRÁI (LG:COL-SPAN-5): THÔNG TIN CHẶNG & FILE AUDIO */}
                <div className="lg:col-span-5 space-y-4 p-5 rounded-2xl bg-slate-50 dark:bg-slate-800/60 border border-slate-200 dark:border-slate-700">
                  <h4 className="text-xs font-black text-purple-600 dark:text-purple-400 uppercase tracking-wider flex items-center gap-1.5 border-b border-slate-200 dark:border-slate-700 pb-2">
                    <BookOpen className="w-4 h-4" /> Thông tin Chặng & Audio
                  </h4>

                  <div>
                    <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1">Thuộc Lộ Trình Nào?</label>
                    <select
                      value={targetRoadmapId}
                      onChange={(e) => setTargetRoadmapId(e.target.value)}
                      className="w-full px-3.5 py-2 rounded-xl bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white text-xs font-bold"
                    >
                      <option value="">-- Lộ trình mặc định --</option>
                      {roadmaps.map((rm) => (
                        <option key={rm.id} value={rm.id}>🗺️ {rm.title}</option>
                      ))}
                    </select>
                  </div>

                  <div>
                    <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1">Tên Chặng Lộ Trình / Bài đọc *</label>
                    <input
                      type="text"
                      value={missionTitle}
                      onChange={(e) => setMissionTitle(e.target.value)}
                      placeholder="VD: Chặng 1: Học từ vựng cơ bản qua audio"
                      required
                      className="w-full px-3.5 py-2 rounded-xl bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white text-xs font-bold"
                    />
                  </div>

                  <div>
                    <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1">Mô tả Chặng học</label>
                    <textarea
                      rows={2}
                      value={missionDesc}
                      onChange={(e) => setMissionDesc(e.target.value)}
                      placeholder="Hướng dẫn chi tiết cho Hội viên..."
                      className="w-full px-3.5 py-2 rounded-xl bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white text-xs font-medium"
                    />
                  </div>

                  {audioMode === "existing" ? (
                    <div>
                      <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1">Gắn Bài Audio Có Sẵn Từ Kênh</label>
                      <select
                        value={selectedLessonId}
                        onChange={(e) => setSelectedLessonId(e.target.value)}
                        className="w-full px-3.5 py-2 rounded-xl bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white text-xs font-medium"
                      >
                        <option value="">-- Chọn bài audio có sẵn từ Kênh --</option>
                        {myLessons.map((l) => (
                          <option key={l.id} value={l.id}>{l.title}</option>
                        ))}
                      </select>
                    </div>
                  ) : (
                    <div className="space-y-4 pt-2 border-t border-slate-200 dark:border-slate-700">
                      <div>
                        <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1.5 flex items-center gap-1.5">
                          <FileAudio className="w-4 h-4 text-purple-600" /> File Audio (.mp3, .wav, .m4a) *
                        </label>
                        <input
                          type="file"
                          accept="audio/*"
                          required={audioMode === "upload"}
                          onChange={(e) => {
                            const file = e.target.files?.[0];
                            if (file) {
                              setUploadFile(file);
                              if (!missionTitle) {
                                const nameWithoutExt = file.name.replace(/\.[^/.]+$/, "");
                                setMissionTitle(nameWithoutExt);
                              }
                            }
                          }}
                          className="w-full text-xs text-slate-500 file:mr-3 file:py-1.5 file:px-3.5 file:rounded-xl file:border-0 file:text-xs file:font-bold file:bg-purple-600 file:text-white hover:file:bg-purple-500 cursor-pointer"
                        />
                      </div>

                      <div>
                        <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1 flex items-center gap-1">
                          <FolderTree className="w-3.5 h-3.5 text-purple-600" /> Chọn / Đề xuất Chủ Đề (Topic) *
                        </label>
                        <TopicSelector
                          value={selectedTopicId}
                          onChange={setSelectedTopicId}
                          lessonTitle={missionTitle}
                          lessonDescription={missionDesc}
                        />
                      </div>

                      <div className="space-y-2 pt-2 border-t border-slate-200 dark:border-slate-700">
                        <label className="flex items-center gap-2 cursor-not-allowed opacity-90">
                          <input
                            type="checkbox"
                            checked={true}
                            disabled
                            className="w-4 h-4 accent-purple-600 rounded cursor-not-allowed"
                          />
                          <span className="text-xs font-extrabold text-slate-900 dark:text-white flex items-center gap-1">
                            <Lock className="w-3.5 h-3.5 text-purple-500" /> Dành riêng cho Hội viên Cộng đồng
                          </span>
                        </label>

                        <div className="flex items-center gap-2 p-2.5 rounded-xl bg-red-500/10 border border-red-500/30 text-[11px] font-extrabold text-red-600 dark:text-red-400">
                          <ShieldAlert className="w-4 h-4 text-red-500 flex-shrink-0" />
                          <span>🔒 <strong>Cấm Tua Audio:</strong> Bắt buộc nghe trọn vẹn để tích điểm thi đua.</span>
                        </div>
                      </div>
                    </div>
                  )}
                </div>

                {/* CỘT PHẢI (LG:COL-SPAN-7): BỘ TẠO MỐC THỜI GIAN & QUẢN LÝ CÂU HỎI TRẮC NGHIỆM CHI TIẾT */}
                <div className="lg:col-span-7 space-y-4">
                  {audioMode === "upload" ? (
                    <div className="p-5 rounded-2xl bg-slate-50 dark:bg-slate-800/60 border border-slate-200 dark:border-slate-700 space-y-4">
                      <div className="flex items-center justify-between border-b border-slate-200 dark:border-slate-700 pb-2">
                        <label className="flex items-center gap-2 cursor-pointer">
                          <input
                            type="checkbox"
                            checked={hasQuizDirect}
                            onChange={(e) => setHasQuizDirect(e.target.checked)}
                            className="w-4 h-4 accent-purple-600 rounded cursor-pointer"
                          />
                          <span className="text-xs font-extrabold text-purple-600 dark:text-purple-400 flex items-center gap-1">
                            ✨ Tạo Mốc Thời Gian & Bài Kiểm Tra Trắc Nghiệm Đính Kèm (Hoặc nộp Excel)
                          </span>
                        </label>
                      </div>

                      {hasQuizDirect && (
                        <div className="space-y-4 text-xs">
                          {/* THANH TẠO MỐC THỜI GIAN GIÂY */}
                          <div className="p-3.5 rounded-2xl bg-purple-500/10 border border-purple-500/20 flex flex-wrap items-center justify-between gap-2">
                            <span className="font-extrabold text-slate-900 dark:text-white">Thêm Mốc Thời Gian (Số Giây):</span>
                            <div className="flex items-center gap-2">
                              <input
                                type="number"
                                min={1}
                                value={newCheckpointSecDirect || ""}
                                onChange={(e) => setNewCheckpointSecDirect(Number(e.target.value))}
                                placeholder="VD: 75 (= 1:15)"
                                className="w-28 px-3 py-1.5 rounded-xl bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white text-xs font-bold"
                              />
                              <button
                                type="button"
                                onClick={() => {
                                  handleAddCheckpointDirect(newCheckpointSecDirect);
                                  setNewCheckpointSecDirect(0);
                                }}
                                className="px-3.5 py-1.5 rounded-xl bg-purple-600 hover:bg-purple-500 text-white font-bold text-xs cursor-pointer shadow-xs"
                              >
                                + Tạo Mốc
                              </button>
                            </div>
                          </div>

                          {/* File input ẩn nạp Excel */}
                          <input
                            id="quiz-file-input-direct-checkpoint"
                            type="file"
                            accept=".xlsx, .xls"
                            className="hidden"
                            onChange={handleFileUploadForCheckpointChangeDirect}
                          />

                          {/* DANH SÁCH MỐC VÀ CÁC CÂU HỎI TRẮC NGHIỆM CHI TIẾT */}
                          {createdCheckpointsDirect.length === 0 ? (
                            <div className="p-8 text-center bg-white dark:bg-slate-900 rounded-2xl border border-dashed border-slate-300 dark:border-slate-700 text-slate-400">
                              <p className="font-bold">Chưa tạo mốc thời gian nào</p>
                              <p className="text-[11px] text-slate-400 mt-1">Nhập số giây ở trên và bấm "+ Tạo Mốc" để thêm mốc kiểm tra trắc nghiệm!</p>
                            </div>
                          ) : (
                            <div className="space-y-4 max-h-[420px] overflow-y-auto pr-1 scrollbar-thin">
                              {createdCheckpointsDirect.map((sec) => {
                                const questionsInSlot = quizQuestionsDirect.filter((q) => q.timestamp_seconds === sec);
                                return (
                                  <div key={sec} className="p-4 rounded-2xl bg-white dark:bg-slate-900 border border-purple-200 dark:border-purple-800/60 shadow-xs space-y-3">
                                    {/* Header Mốc */}
                                    <div className="flex flex-wrap items-center justify-between gap-2 border-b border-purple-100 dark:border-purple-900/40 pb-2.5">
                                      <div className="flex items-center gap-2">
                                        <span className="px-3 py-1 rounded-xl bg-purple-600 text-white font-black text-xs">
                                          ⏱️ Mốc {formatSec(sec)} ({sec}s)
                                        </span>
                                        <span className="text-xs font-bold text-purple-700 dark:text-purple-300">
                                          {questionsInSlot.length} câu hỏi
                                        </span>
                                      </div>
                                      <div className="flex items-center gap-1.5">
                                        <button
                                          type="button"
                                          onClick={() => handleAddQuestionDirect(sec)}
                                          className="px-2.5 py-1 rounded-lg bg-emerald-500/20 hover:bg-emerald-500/30 text-emerald-700 dark:text-emerald-300 font-extrabold text-xs cursor-pointer"
                                        >
                                          + Thêm câu hỏi
                                        </button>
                                        <button
                                          type="button"
                                          onClick={() => handleExcelFileUploadForCheckpointDirect(sec)}
                                          className="px-2.5 py-1 rounded-lg bg-indigo-500/20 hover:bg-indigo-500/30 text-indigo-700 dark:text-indigo-300 font-extrabold text-xs cursor-pointer"
                                        >
                                          📊 Nạp Excel
                                        </button>
                                        <button
                                          type="button"
                                          onClick={() => handleDeleteCheckpointSlotDirect(sec)}
                                          className="p-1.5 text-red-500 hover:bg-red-500/10 rounded-lg cursor-pointer"
                                        >
                                          <Trash2 className="w-4 h-4" />
                                        </button>
                                      </div>
                                    </div>

                                    {/* DANH SÁCH CÂU HỎI TRONG MỐC NÀY */}
                                    <div className="space-y-3 pt-1">
                                      {questionsInSlot.length === 0 ? (
                                        <p className="text-xs italic text-slate-400 py-1 text-center">
                                          Chưa có câu hỏi nào trong mốc {formatSec(sec)}. Bấm "+ Thêm câu hỏi" hoặc "Nạp Excel".
                                        </p>
                                      ) : (
                                        questionsInSlot.map((q, localIdx) => {
                                          const globalIdx = quizQuestionsDirect.indexOf(q);
                                          return (
                                            <div key={globalIdx} className="p-3.5 rounded-xl bg-slate-50 dark:bg-slate-800/80 border border-slate-200 dark:border-slate-700 space-y-2.5 text-xs">
                                              <div className="flex items-center justify-between">
                                                <span className="font-black text-purple-600 dark:text-purple-400">
                                                  Câu hỏi #{localIdx + 1}:
                                                </span>
                                                <button
                                                  type="button"
                                                  onClick={() => {
                                                    setQuizQuestionsDirect((prev) => prev.filter((_, i) => i !== globalIdx));
                                                  }}
                                                  className="text-red-500 hover:text-red-600 text-xs font-bold flex items-center gap-1 cursor-pointer"
                                                >
                                                  <Trash2 className="w-3.5 h-3.5" /> Xóa
                                                </button>
                                              </div>

                                              {/* Input Tên câu hỏi */}
                                              <input
                                                type="text"
                                                value={q.question_text}
                                                onChange={(e) => {
                                                  const val = e.target.value;
                                                  setQuizQuestionsDirect((prev) => {
                                                    const copy = [...prev];
                                                    copy[globalIdx].question_text = val;
                                                    return copy;
                                                  });
                                                }}
                                                placeholder="Nhập nội dung câu hỏi trắc nghiệm..."
                                                className="w-full px-3 py-2 rounded-xl bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white font-bold"
                                              />

                                              {/* 4 Đáp án A, B, C, D */}
                                              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 pt-1">
                                                {q.options.map((opt: string, optIdx: number) => (
                                                  <div key={optIdx} className="flex items-center gap-1.5">
                                                    <span className="font-bold text-slate-400 w-4 text-center">
                                                      {String.fromCharCode(65 + optIdx)}
                                                    </span>
                                                    <input
                                                      type="text"
                                                      value={opt}
                                                      onChange={(e) => {
                                                        const val = e.target.value;
                                                        setQuizQuestionsDirect((prev) => {
                                                          const copy = [...prev];
                                                          copy[globalIdx].options[optIdx] = val;
                                                          return copy;
                                                        });
                                                      }}
                                                      placeholder={`Đáp án ${String.fromCharCode(65 + optIdx)}...`}
                                                      className="w-full px-2.5 py-1.5 rounded-lg bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white font-medium text-[11px]"
                                                    />
                                                  </div>
                                                ))}
                                              </div>

                                              {/* Chọn Đáp án Đúng */}
                                              <div className="flex items-center gap-3 pt-1 border-t border-slate-200 dark:border-slate-700/60">
                                                <span className="font-bold text-slate-700 dark:text-slate-300 text-[11px]">
                                                  Đáp án đúng:
                                                </span>
                                                <div className="flex gap-3">
                                                  {q.options.map((_: any, optIdx: number) => (
                                                    <label key={optIdx} className="inline-flex items-center gap-1 cursor-pointer font-bold text-[11px]">
                                                      <input
                                                        type="radio"
                                                        name={`direct_correct_${globalIdx}`}
                                                        checked={q.correct_option_index === optIdx}
                                                        onChange={() => {
                                                          setQuizQuestionsDirect((prev) => {
                                                            const copy = [...prev];
                                                            copy[globalIdx].correct_option_index = optIdx;
                                                            return copy;
                                                          });
                                                        }}
                                                        className="accent-purple-600"
                                                      />
                                                      <span>{String.fromCharCode(65 + optIdx)}</span>
                                                    </label>
                                                  ))}
                                                </div>
                                              </div>
                                            </div>
                                          );
                                        })
                                      )}
                                    </div>
                                  </div>
                                );
                              })}
                            </div>
                          )}
                        </div>
                      )}
                    </div>
                  ) : (
                    /* CHẾ ĐỘ CHỌN AUDIO CÓ SẴN (SHOW QUY CHUẨN THI ĐUA) */
                    <div className="p-5 rounded-2xl bg-amber-500/10 border border-amber-500/30 space-y-3 text-xs">
                      <div className="flex items-center gap-2 text-amber-600 dark:text-amber-400 font-black text-sm">
                        <ShieldAlert className="w-5 h-5 text-amber-500" />
                        🏆 QUY CHUẨN THI ĐUA CÔNG BẰNG (FAIR PLAY)
                      </div>
                      <ul className="space-y-2 text-slate-700 dark:text-slate-300 font-medium pl-5 list-disc leading-relaxed">
                        <li><strong>Tự động tính XP theo tổng số giây:</strong> Thuật toán hệ thống quy đổi = Tổng số giây × 1.9 (VD: 1p39s = 99s = 188 XP; 3p55s = 235s = 447 XP). Bài audio càng chất lượng & dài ➔ XP Kênh nhận được càng cao!</li>
                        <li><strong>Tự động Cấm Tua Audio:</strong> Tất cả Chặng bài học thi đua bắt buộc Hội viên phải nghe thực sự từ đầu tới cuối để tích điểm.</li>
                        <li><strong>Giới hạn đóng góp:</strong> Tối đa 15,000 XP / ngày / Hội viên để đảm bảo môi trường thi đua công bằng giữa các Kênh.</li>
                      </ul>
                    </div>
                  )}
                </div>

              </div>

              <div className="flex items-center justify-between pt-4 border-t border-slate-200 dark:border-slate-800">
                <div className="text-xs text-slate-500">
                  {audioMode === "upload" && (
                    <span>💡 Tổng số câu hỏi trắc nghiệm đã tạo: <strong>{quizQuestionsDirect.length} câu</strong></span>
                  )}
                </div>
                <div className="flex items-center gap-3">
                  <button
                    type="button"
                    onClick={() => setShowMissionModal(false)}
                    className="px-4 py-2.5 rounded-xl bg-slate-100 dark:bg-slate-800 text-slate-700 dark:text-slate-300 font-bold text-xs cursor-pointer"
                  >
                    Hủy
                  </button>
                  <button
                    type="submit"
                    disabled={addingMission}
                    className="px-6 py-2.5 rounded-xl bg-purple-600 hover:bg-purple-500 text-white font-black text-xs shadow-lg shadow-purple-600/30 transition-all disabled:opacity-50 cursor-pointer flex items-center gap-2"
                  >
                    {addingMission ? "Đang xử lý & Upload..." : audioMode === "upload" ? "🚀 Tải Lên & Khởi Tạo Chặng" : "Xác Nhận Thêm Chặng"}
                  </button>
                </div>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* MODAL 3: VISUAL ROADMAP OVERVIEW MAP (SƠ ĐỒ ĐƯỜNG ĐI TỔNG QUAN HÀNH TRÌNH HỌC TẬP HỆ THỐNG CÂY NỐI TIẾP) */}
      {showOverviewModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-slate-950/80 backdrop-blur-md overflow-y-auto">
          <div className="w-full max-w-4xl p-6 md:p-8 rounded-3xl bg-slate-900 border border-slate-800 shadow-2xl space-y-6 text-white animate-scale-up my-8 max-h-[90vh] flex flex-col">
            <div className="flex items-center justify-between border-b border-slate-800 pb-4 flex-shrink-0">
              <div>
                <h3 className="text-xl md:text-2xl font-black flex items-center gap-2.5 text-amber-400">
                  <Compass className="w-6 h-6 text-amber-400" />
                  Sơ Đồ Đường Đi Lộ Trình Học Tập Cộng Đồng
                </h3>
                <p className="text-xs text-slate-400 font-medium">
                  Bản đồ sơ đồ tiến trình kết nối các Lộ Trình & Chặng Bài Học nối tiếp trực tiếp với nhau
                </p>
              </div>

              <button
                onClick={() => setShowOverviewModal(false)}
                className="w-9 h-9 rounded-full bg-slate-800 hover:bg-slate-700 text-slate-300 font-bold flex items-center justify-center transition-colors cursor-pointer"
              >
                ✕
              </button>
            </div>

            {/* MAP GRAPH CANVAS */}
            <div className="flex-1 overflow-y-auto p-6 rounded-2xl bg-slate-950 border border-slate-800/80 relative min-h-[400px]">
              <div className="absolute inset-0 bg-[radial-gradient(#3b82f6_1px,transparent_1px)] [background-size:24px_24px] opacity-15 pointer-events-none"></div>

              <div className="relative z-10 space-y-10 max-w-2xl mx-auto">
                {/* START NODE */}
                <div className="flex items-center justify-center">
                  <div className="px-5 py-2.5 rounded-full bg-gradient-to-r from-amber-500 to-yellow-400 text-slate-950 font-black text-xs shadow-lg shadow-amber-500/20 border-2 border-yellow-300 flex items-center gap-2">
                    <Sparkles className="w-4 h-4" />
                    🚩 Trạm Khởi Đầu Audify
                  </div>
                </div>

                {/* IF NO ROADMAPS, SHOW DIRECT MISSIONS PATH */}
                {roadmaps.length === 0 ? (
                  <div className="space-y-8 relative">
                    <div className="text-center text-xs text-slate-400 font-bold uppercase tracking-widest bg-slate-900/80 py-1.5 px-4 rounded-full w-fit mx-auto border border-slate-800">
                      Lộ Trình Mặc Định Cộng Đồng
                    </div>

                    {missions.length === 0 ? (
                      <p className="text-center text-slate-500 text-xs py-8">Chưa có chặng bài học nào được khởi tạo</p>
                    ) : (
                      <div className="space-y-6 relative before:absolute before:left-1/2 before:-translate-x-1/2 before:top-2 before:bottom-2 before:w-1 before:bg-gradient-to-b before:from-purple-500 before:to-indigo-500">
                        {missions.map((m, idx) => (
                          <div
                            key={m.id}
                            className={`flex items-center ${idx % 2 === 0 ? "flex-row-reverse text-right pl-12" : "pr-12"} justify-between relative`}
                          >
                            <div className="w-1/2 p-4 rounded-2xl bg-slate-900 border border-slate-800 hover:border-purple-500 transition-all shadow-md">
                              <span className="text-[10px] font-extrabold text-purple-400">Chặng #{idx + 1}</span>
                              <h4 className="font-bold text-sm text-white">{m.title}</h4>
                              <span className="text-[10px] text-amber-400 font-black">+{getEffectiveMissionXP(m)} XP</span>
                            </div>

                            <div className="absolute left-1/2 -translate-x-1/2 w-8 h-8 rounded-full bg-purple-600 border-4 border-slate-950 flex items-center justify-center text-white text-xs font-black shadow-lg">
                              {idx + 1}
                            </div>
                          </div>
                        ))}
                      </div>
                    )}
                  </div>
                ) : (
                  /* MULTI-ROADMAP TREE CONNECTOR GRAPH */
                  (() => {
                    const rootRoadmaps = roadmaps.filter((r) => !r.prerequisite_roadmap_id);
                    const dependentRoadmaps = roadmaps.filter((r) => Boolean(r.prerequisite_roadmap_id));

                    const renderRoadmapCard = (rm: any, isChild = false) => {
                      const rmMissions = missions.filter((m) => m.roadmap_id === rm.id);
                      const prereq = roadmaps.find((r) => r.id === rm.prerequisite_roadmap_id);
                      const childRoadmaps = roadmaps.filter((r) => r.prerequisite_roadmap_id === rm.id);

                      return (
                        <div key={rm.id} className={`relative space-y-4 ${isChild ? "ml-6 md:ml-12 border-l-2 border-dashed border-amber-500/50 pl-4 md:pl-6 pt-2" : ""}`}>
                          {/* CONNECTING LINK TO PARENT IF SEQUENTIAL */}
                          {rm.unlock_type === "sequential" && prereq && (
                            <div className="flex flex-col items-center justify-center relative -mt-5 mb-1 py-1">
                              {/* Đường kẻ nối phát sáng liên tục 100% không đứt đoạn */}
                              <div className="absolute top-0 bottom-0 w-1 bg-gradient-to-b from-purple-500 via-amber-400 to-amber-500 shadow-[0_0_12px_rgba(245,158,11,0.8)]"></div>

                              <div className="px-4 py-1.5 rounded-full bg-slate-950 text-amber-300 border-2 border-amber-500 text-xs font-black flex items-center gap-2 shadow-xl shadow-amber-500/30 backdrop-blur-md z-10 my-1">
                                <Lock className="w-4 h-4 text-amber-400" />
                                <span>🔒 Nối Tiếp Trực Tiếp Sau: <strong className="text-amber-200 underline">{prereq.title}</strong></span>
                              </div>
                            </div>
                          )}

                          {/* ROADMAP CARD */}
                          <div
                            onClick={() => {
                              setSelectedRoadmapId(rm.id);
                              setShowOverviewModal(false);
                            }}
                            className={`p-5 rounded-3xl border transition-all cursor-pointer shadow-xl relative group ${rm.unlock_type === "sequential"
                              ? "bg-slate-900/95 border-amber-500/60 hover:border-amber-300 shadow-amber-500/10"
                              : "bg-slate-900/95 border-purple-500/60 hover:border-purple-300 shadow-purple-500/10"
                              }`}
                          >
                            <div className="flex items-center justify-between mb-2">
                              <div className="flex items-center gap-2.5">
                                <span className="w-8 h-8 rounded-2xl bg-purple-600/30 border border-purple-500/50 flex items-center justify-center text-purple-300 font-black text-xs">
                                  🏰
                                </span>
                                <div>
                                  <h4 className="text-base font-black text-white group-hover:text-purple-300 transition-colors">
                                    {rm.title}
                                  </h4>
                                  {rm.description && (
                                    <p className="text-xs text-slate-400 font-medium">{rm.description}</p>
                                  )}
                                </div>
                              </div>

                              {rm.unlock_type === "sequential" ? (
                                <span className="px-3 py-1 rounded-full bg-amber-500/20 text-amber-300 border border-amber-500/40 text-xs font-black flex items-center gap-1">
                                  <Lock className="w-3.5 h-3.5" /> Tuần Tự
                                </span>
                              ) : (
                                <span className="px-3 py-1 rounded-full bg-emerald-500/20 text-emerald-300 border border-emerald-500/40 text-xs font-black flex items-center gap-1">
                                  <Unlock className="w-3.5 h-3.5" /> Song Song
                                </span>
                              )}
                            </div>

                            {/* MISSIONS STEPS INSIDE THIS ROADMAP */}
                            <div className="pt-3 border-t border-slate-800 space-y-2">
                              <p className="text-[11px] font-extrabold text-slate-400 uppercase tracking-wider flex items-center gap-1">
                                <Layers className="w-3.5 h-3.5 text-purple-400" /> Các chặng bài học ({rmMissions.length}):
                              </p>

                              {rmMissions.length === 0 ? (
                                <p className="text-xs text-slate-500 italic">Chưa có chặng bài học nào trong Lộ trình này</p>
                              ) : (
                                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                                  {rmMissions.map((m, stepIdx) => (
                                    <div key={m.id} className="p-2.5 rounded-xl bg-slate-950/80 border border-slate-800 flex items-center justify-between text-xs">
                                      <div className="flex items-center gap-2 truncate">
                                        <span className="w-5 h-5 rounded-full bg-purple-500/20 text-purple-300 font-black text-[10px] flex items-center justify-center flex-shrink-0">
                                          {stepIdx + 1}
                                        </span>
                                        <span className="font-bold text-slate-200 truncate">{m.title}</span>
                                      </div>
                                      <span className="text-amber-400 font-black text-[10px] flex-shrink-0 ml-2">+{getEffectiveMissionXP(m)} XP</span>
                                    </div>
                                  ))}
                                </div>
                              )}
                            </div>
                          </div>

                          {/* RECURSIVELY RENDER CHILD SEQUENTIAL ROADMAPS ATTACHED DIRECTLY TO THIS PARENT */}
                          {childRoadmaps.length > 0 && (
                            <div className="space-y-4 pt-2">
                              {childRoadmaps.map((childRm) => renderRoadmapCard(childRm, true))}
                            </div>
                          )}
                        </div>
                      );
                    };

                    return (
                      <div className="space-y-8">
                        {rootRoadmaps.map((r) => renderRoadmapCard(r, false))}
                        {dependentRoadmaps
                          .filter((r) => !roadmaps.some((parent) => parent.id === r.prerequisite_roadmap_id))
                          .map((r) => renderRoadmapCard(r, false))}
                      </div>
                    );
                  })()
                )}
              </div>
            </div>

            <div className="flex justify-end pt-2 flex-shrink-0">
              <button
                type="button"
                onClick={() => setShowOverviewModal(false)}
                className="px-6 py-2.5 rounded-xl bg-purple-600 hover:bg-purple-500 text-white font-black text-sm cursor-pointer shadow-lg shadow-purple-600/30"
              >
                Đóng Sơ Đồ
              </button>
            </div>
          </div>
        </div>
      )}


      {/* MODAL 3: CHỈNH SỬA LỘ TRÌNH HỌC */}
      {showEditRoadmapModal && editingRoadmap && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-slate-950/80 backdrop-blur-md overflow-y-auto">
          <div className="w-full max-w-lg p-6 sm:p-8 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-2xl space-y-6 animate-scale-up my-6">
            <div className="flex items-center justify-between border-b border-slate-200 dark:border-slate-800 pb-4">
              <h3 className="text-xl font-extrabold text-slate-900 dark:text-white flex items-center gap-2">
                <Edit2 className="w-6 h-6 text-purple-600" />
                Chỉnh Sửa Lộ Trình Học
              </h3>
              <button
                type="button"
                onClick={() => setShowEditRoadmapModal(false)}
                className="w-8 h-8 rounded-full bg-slate-100 dark:bg-slate-800 text-slate-500 hover:text-slate-900 dark:hover:text-white flex items-center justify-center font-bold cursor-pointer"
              >
                ✕
              </button>
            </div>

            <form onSubmit={handleUpdateRoadmap} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1">
                  Tên Lộ Trình *
                </label>
                <input
                  type="text"
                  value={editRoadmapTitle}
                  onChange={(e) => setEditRoadmapTitle(e.target.value)}
                  placeholder="VD: Lộ trình 1: Kỹ năng sinh hoạt..."
                  required
                  className="w-full px-3.5 py-2 rounded-xl bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white text-xs font-bold"
                />
              </div>

              <div>
                <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1">
                  Mô Tả Lộ Trình
                </label>
                <textarea
                  rows={2}
                  value={editRoadmapDesc}
                  onChange={(e) => setEditRoadmapDesc(e.target.value)}
                  placeholder="Mô tả mục tiêu của lộ trình này..."
                  className="w-full px-3.5 py-2 rounded-xl bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white text-xs font-medium"
                />
              </div>

              <div>
                <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1">
                  Cơ Chế Mở Khóa Lộ Trình
                </label>
                <div className="grid grid-cols-2 gap-3">
                  <button
                    type="button"
                    onClick={() => setEditUnlockType("parallel")}
                    className={`p-3 rounded-2xl border text-left flex flex-col gap-1 cursor-pointer transition-all ${
                      editUnlockType === "parallel"
                        ? "border-purple-600 bg-purple-50 dark:bg-purple-950/40 text-purple-900 dark:text-purple-200 shadow-sm"
                        : "border-slate-200 dark:border-slate-800 text-slate-600 dark:text-slate-400"
                    }`}
                  >
                    <span className="font-extrabold text-xs flex items-center gap-1.5">
                      <Unlock className="w-3.5 h-3.5 text-emerald-500" /> Song Song
                    </span>
                    <span className="text-[11px] text-slate-500">Mở tự do cùng lúc</span>
                  </button>

                  <button
                    type="button"
                    onClick={() => setEditUnlockType("sequential")}
                    className={`p-3 rounded-2xl border text-left flex flex-col gap-1 cursor-pointer transition-all ${
                      editUnlockType === "sequential"
                        ? "border-purple-600 bg-purple-50 dark:bg-purple-950/40 text-purple-900 dark:text-purple-200 shadow-sm"
                        : "border-slate-200 dark:border-slate-800 text-slate-600 dark:text-slate-400"
                    }`}
                  >
                    <span className="font-extrabold text-xs flex items-center gap-1.5">
                      <Lock className="w-3.5 h-3.5 text-amber-500" /> Tuần Tự
                    </span>
                    <span className="text-[11px] text-slate-500">Cần qua lộ trình trước</span>
                  </button>
                </div>
              </div>

              {editUnlockType === "sequential" && (
                <div>
                  <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1">
                    Lộ Trình Tiên Quyết Bắt Buộc Hoàn Thành Trước
                  </label>
                  <select
                    value={editPrerequisiteRoadmapId}
                    onChange={(e) => setEditPrerequisiteRoadmapId(e.target.value)}
                    className="w-full px-3.5 py-2 rounded-xl bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white text-xs font-bold"
                  >
                    <option value="">-- Mặc định (Lộ trình liền trước) --</option>
                    {roadmaps
                      .filter((r) => r.id !== editingRoadmap.id)
                      .map((r) => (
                        <option key={r.id} value={r.id}>
                          🗺️ {r.title}
                        </option>
                      ))}
                  </select>
                </div>
              )}

              <div className="flex items-center justify-end gap-3 pt-4 border-t border-slate-200 dark:border-slate-800">
                <button
                  type="button"
                  onClick={() => setShowEditRoadmapModal(false)}
                  className="px-4 py-2 rounded-xl bg-slate-100 dark:bg-slate-800 hover:bg-slate-200 text-slate-700 dark:text-slate-300 text-xs font-bold cursor-pointer"
                >
                  Hủy Bỏ
                </button>
                <button
                  type="submit"
                  disabled={updatingRoadmap}
                  className="px-5 py-2 rounded-xl bg-purple-600 hover:bg-purple-500 text-white text-xs font-bold flex items-center gap-2 cursor-pointer shadow-md disabled:opacity-50"
                >
                  {updatingRoadmap ? "Đang lưu..." : "Lưu Cập Nhật"}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* MODAL 4: CHỈNH SỬA CHẶNG LỘ TRÌNH */}
      {showEditMissionModal && editingMission && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-slate-950/80 backdrop-blur-md overflow-y-auto">
          <div className="w-full max-w-lg p-6 sm:p-8 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-2xl space-y-6 animate-scale-up my-6">
            <div className="flex items-center justify-between border-b border-slate-200 dark:border-slate-800 pb-4">
              <h3 className="text-xl font-extrabold text-slate-900 dark:text-white flex items-center gap-2">
                <Edit2 className="w-6 h-6 text-purple-600" />
                Chỉnh Sửa Chặng Lộ Trình
              </h3>
              <button
                type="button"
                onClick={() => setShowEditMissionModal(false)}
                className="w-8 h-8 rounded-full bg-slate-100 dark:bg-slate-800 text-slate-500 hover:text-slate-900 dark:hover:text-white flex items-center justify-center font-bold cursor-pointer"
              >
                ✕
              </button>
            </div>

            <form onSubmit={handleUpdateMission} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1">
                  Thuộc Lộ Trình Nào?
                </label>
                <select
                  value={editMissionRoadmapId}
                  onChange={(e) => setEditMissionRoadmapId(e.target.value)}
                  className="w-full px-3.5 py-2 rounded-xl bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white text-xs font-bold"
                >
                  <option value="">-- Lộ trình mặc định --</option>
                  {roadmaps.map((rm) => (
                    <option key={rm.id} value={rm.id}>
                      🗺️ {rm.title}
                    </option>
                  ))}
                </select>
              </div>

              <div>
                <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1">
                  Tên Chặng Lộ Trình / Bài đọc *
                </label>
                <input
                  type="text"
                  value={editMissionTitle}
                  onChange={(e) => setEditMissionTitle(e.target.value)}
                  placeholder="VD: Chặng 1: Cách sử dụng máy tính..."
                  required
                  className="w-full px-3.5 py-2 rounded-xl bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white text-xs font-bold"
                />
              </div>

              <div>
                <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1">
                  Mô Tả Chặng
                </label>
                <textarea
                  rows={2}
                  value={editMissionDesc}
                  onChange={(e) => setEditMissionDesc(e.target.value)}
                  placeholder="Hướng dẫn cho hội viên khi học chặng này..."
                  className="w-full px-3.5 py-2 rounded-xl bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white text-xs font-medium"
                />
              </div>

              <div>
                <label className="block text-xs font-bold text-slate-900 dark:text-slate-200 mb-1">
                  Gắn Bài Audio Từ Kênh
                </label>
                <select
                  value={editMissionLessonId}
                  onChange={(e) => setEditMissionLessonId(e.target.value)}
                  className="w-full px-3.5 py-2 rounded-xl bg-white dark:bg-slate-900 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-white text-xs font-medium"
                >
                  <option value="">-- Chọn bài audio từ Kênh --</option>
                  {myLessons.map((l) => (
                    <option key={l.id} value={l.id}>
                      {l.title}
                    </option>
                  ))}
                </select>
              </div>

              <div className="flex items-center justify-end gap-3 pt-4 border-t border-slate-200 dark:border-slate-800">
                <button
                  type="button"
                  onClick={() => setShowEditMissionModal(false)}
                  className="px-4 py-2 rounded-xl bg-slate-100 dark:bg-slate-800 hover:bg-slate-200 text-slate-700 dark:text-slate-300 text-xs font-bold cursor-pointer"
                >
                  Hủy Bỏ
                </button>
                <button
                  type="submit"
                  disabled={updatingMission}
                  className="px-5 py-2 rounded-xl bg-purple-600 hover:bg-purple-500 text-white text-xs font-bold flex items-center gap-2 cursor-pointer shadow-md disabled:opacity-50"
                >
                  {updatingMission ? "Đang lưu..." : "Lưu Cập Nhật"}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* MODAL KHIẾU NẠI MỞ KHÓA CỘNG ĐỒNG */}
      {showAppealModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/70 backdrop-blur-sm animate-fadeIn">
          <div className="relative w-full max-w-lg rounded-3xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-6 md:p-8 shadow-2xl space-y-6 text-slate-900 dark:text-white">
            <div className="flex items-center justify-between border-b border-slate-100 dark:border-slate-800 pb-4">
              <div className="flex items-center gap-3">
                <div className="p-2.5 rounded-2xl bg-rose-500/10 text-rose-600 dark:text-rose-400">
                  <FileText className="w-6 h-6" />
                </div>
                <div>
                  <h3 className="text-lg font-black">Đơn Khiếu Nại Mở Khóa</h3>
                  <p className="text-xs text-slate-500 dark:text-slate-400 font-medium">
                    Cộng đồng: <strong>{community?.name}</strong>
                  </p>
                </div>
              </div>
              <button
                onClick={() => setShowAppealModal(false)}
                className="p-2 rounded-xl text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800 transition-colors cursor-pointer"
              >
                ✕
              </button>
            </div>

            <form onSubmit={handleSendAppeal} className="space-y-4">
              <div>
                <label className="block text-xs font-extrabold text-slate-700 dark:text-slate-300 mb-1.5">
                  Lý do khiếu nại chính *
                </label>
                <select
                  value={appealCategory}
                  onChange={(e) => setAppealCategory(e.target.value)}
                  className="w-full px-3.5 py-2.5 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-300 dark:border-slate-700 text-xs font-semibold focus:ring-2 focus:ring-rose-500 outline-none"
                >
                  <option value="Cộng đồng bị báo cáo sai sự thật / công kích ác ý">
                    Cộng đồng bị báo cáo sai sự thật / công kích ác ý
                  </option>
                  <option value="Đã rà soát và loại bỏ toàn bộ nội dung / hội viên vi phạm">
                    Đã rà soát và loại bỏ toàn bộ nội dung / hội viên vi phạm
                  </option>
                  <option value="Nội dung sinh hoạt của cộng đồng bị hiểu lầm">
                    Nội dung sinh hoạt của cộng đồng bị hiểu lầm
                  </option>
                  <option value="Cam kết tuân thủ nghiêm ngặt Quy chuẩn Cộng đồng ALS">
                    Cam kết tuân thủ nghiêm ngặt Quy chuẩn Cộng đồng ALS
                  </option>
                  <option value="Lý do khác (Nhập chi tiết)">
                    Lý do khác (Nhập chi tiết)
                  </option>
                </select>
              </div>

              <div>
                <label className="block text-xs font-extrabold text-slate-700 dark:text-slate-300 mb-1.5">
                  Nội dung giải trình chi tiết & Kế hoạch quản lý *
                </label>
                <textarea
                  rows={4}
                  value={appealReason}
                  onChange={(e) => setAppealReason(e.target.value)}
                  placeholder="Nhập thông tin giải trình, các bằng chứng hoặc cam kết khắc phục để Ban Quản Trị xem xét mở khóa cộng đồng..."
                  required
                  maxLength={600}
                  className="w-full px-3.5 py-2.5 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-300 dark:border-slate-700 text-xs font-medium focus:ring-2 focus:ring-rose-500 outline-none"
                />
                <div className="flex justify-end text-[11px] text-slate-400 mt-1">
                  {appealReason.length}/600 ký tự
                </div>
              </div>

              <div className="flex items-center justify-end gap-3 pt-4 border-t border-slate-100 dark:border-slate-800">
                <button
                  type="button"
                  onClick={() => setShowAppealModal(false)}
                  className="px-4 py-2.5 rounded-xl bg-slate-100 dark:bg-slate-800 hover:bg-slate-200 text-slate-700 dark:text-slate-300 text-xs font-bold cursor-pointer"
                >
                  Hủy Bỏ
                </button>
                <button
                  type="submit"
                  disabled={submittingAppeal}
                  className="px-5 py-2.5 rounded-xl bg-rose-600 hover:bg-rose-700 text-white text-xs font-bold flex items-center gap-2 cursor-pointer shadow-lg shadow-rose-600/30 disabled:opacity-50"
                >
                  <Send className="w-4 h-4" />
                  {submittingAppeal ? "Đang gửi..." : "Gửi Đơn Khiếu Nại"}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* MODAL THÔNG TIN LIÊN HỆ BAN QUẢN TRỊ */}
      {showContactModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/70 backdrop-blur-sm animate-fadeIn">
          <div className="relative w-full max-w-md rounded-3xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-6 md:p-8 shadow-2xl space-y-6 text-slate-900 dark:text-white">
            <div className="flex items-center justify-between border-b border-slate-100 dark:border-slate-800 pb-4">
              <div className="flex items-center gap-3">
                <div className="p-2.5 rounded-2xl bg-indigo-500/10 text-indigo-600 dark:text-indigo-400">
                  <Phone className="w-6 h-6" />
                </div>
                <div>
                  <h3 className="text-lg font-black">Liên Hệ Ban Quản Trị</h3>
                  <p className="text-xs text-slate-500 dark:text-slate-400 font-medium">
                    Hỗ trợ giải quyết tranh chấp & khiếu nại
                  </p>
                </div>
              </div>
              <button
                onClick={() => setShowContactModal(false)}
                className="p-2 rounded-xl text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800 transition-colors cursor-pointer"
              >
                ✕
              </button>
            </div>

            <div className="space-y-3.5 text-xs">
              {/* Email */}
              <div className="p-4 rounded-2xl bg-slate-50 dark:bg-slate-800/80 border border-slate-200 dark:border-slate-700/60 flex items-center justify-between gap-3">
                <div className="flex items-center gap-3">
                  <div className="p-2 rounded-xl bg-blue-500/10 text-blue-500">
                    <Mail className="w-4 h-4" />
                  </div>
                  <div>
                    <p className="text-[11px] text-slate-500 dark:text-slate-400 font-bold">Email Tiếp Nhận Khiếu Nại</p>
                    <p className="text-xs font-extrabold text-slate-900 dark:text-white">support@als.edu.vn</p>
                  </div>
                </div>
                <button
                  onClick={() => handleCopyText("support@als.edu.vn", "email")}
                  className="px-3 py-1.5 rounded-lg bg-white dark:bg-slate-700 hover:bg-slate-100 text-[11px] font-bold border border-slate-200 dark:border-slate-600 flex items-center gap-1 cursor-pointer"
                >
                  {copiedEmail ? <Check className="w-3.5 h-3.5 text-emerald-500" /> : <Copy className="w-3.5 h-3.5" />}
                  {copiedEmail ? "Đã chép" : "Sao chép"}
                </button>
              </div>

              {/* Hotline */}
              <div className="p-4 rounded-2xl bg-slate-50 dark:bg-slate-800/80 border border-slate-200 dark:border-slate-700/60 flex items-center justify-between gap-3">
                <div className="flex items-center gap-3">
                  <div className="p-2 rounded-xl bg-emerald-500/10 text-emerald-500">
                    <Phone className="w-4 h-4" />
                  </div>
                  <div>
                    <p className="text-[11px] text-slate-500 dark:text-slate-400 font-bold">Hotline Hỗ Trợ 24/7</p>
                    <p className="text-xs font-extrabold text-slate-900 dark:text-white">1900 6868</p>
                  </div>
                </div>
                <button
                  onClick={() => handleCopyText("1900 6868", "hotline")}
                  className="px-3 py-1.5 rounded-lg bg-white dark:bg-slate-700 hover:bg-slate-100 text-[11px] font-bold border border-slate-200 dark:border-slate-600 flex items-center gap-1 cursor-pointer"
                >
                  {copiedHotline ? <Check className="w-3.5 h-3.5 text-emerald-500" /> : <Copy className="w-3.5 h-3.5" />}
                  {copiedHotline ? "Đã chép" : "Sao chép"}
                </button>
              </div>

              {/* Thời gian làm việc */}
              <div className="p-3.5 rounded-2xl bg-indigo-50 dark:bg-indigo-950/30 border border-indigo-200 dark:border-indigo-900/40 text-indigo-950 dark:text-indigo-200 space-y-1">
                <div className="flex items-center gap-1.5 font-bold">
                  <Clock className="w-3.5 h-3.5" />
                  Thời gian phản hồi khiếu nại:
                </div>
                <p className="text-[11px] text-indigo-800 dark:text-indigo-300 font-medium">
                  Đơn khiếu nại và email sẽ được Ban Quản Trị xử lý trong vòng <strong>12 - 24 giờ làm việc</strong>.
                </p>
              </div>
            </div>

            <div className="pt-2">
              <button
                onClick={() => setShowContactModal(false)}
                className="w-full py-2.5 rounded-xl bg-slate-900 dark:bg-white text-white dark:text-slate-900 font-bold text-xs cursor-pointer hover:opacity-90 transition-opacity"
              >
                Đã Hiểu & Đóng
              </button>
            </div>
          </div>
        </div>
      )}

      {/* GLOBAL REUSABLE CONFIRM MODAL */}
      <ConfirmModal
        isOpen={confirmModal.isOpen}
        title={confirmModal.title}
        message={confirmModal.message}
        confirmText={confirmModal.confirmText}
        variant={confirmModal.variant}
        onConfirm={confirmModal.onConfirm}
        onCancel={() => setConfirmModal((prev) => ({ ...prev, isOpen: false }))}
      />
    </div>
  );
}
