"use client";

import { useState, useEffect } from "react";
import { createClient } from "@/lib/supabase/client";
import { UserCheck, Upload, Loader2, FileText, CheckCircle, Trash2, AlertTriangle, Calendar, Video, Search, RefreshCw } from "lucide-react";
import { formatRoleName, formatDateTime, formatStatus } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";
import Link from "next/link";

export default function ApplyRolePage() {
  const supabase = createClient();
  const { showToast } = useToast();

  const [existingList, setExistingList] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [sendingOtp, setSendingOtp] = useState(false);
  const [cancelingId, setCancelingId] = useState<string | null>(null);
  
  const [files, setFiles] = useState<File[]>([]);
  const [isDragging, setIsDragging] = useState(false);
  const [isOtpSent, setIsOtpSent] = useState(false);
  const [hasGuestSession, setHasGuestSession] = useState(false);
  
  const [editingApp, setEditingApp] = useState<any>(null);
  const [usePreviousFiles, setUsePreviousFiles] = useState(false);
  
  const [user, setUser] = useState<any>(null);
  const [formData, setFormData] = useState({
    fullName: "",
    email: "",
    requestedRole: "",
    reason: "",
    otpCode: "",
  });

  const reusableEvidenceUrls: string[] = editingApp?.evidence_urls?.length > 0 
    ? editingApp.evidence_urls 
    : (existingList.length > 0 && existingList[0].evidence_urls?.length > 0 ? existingList[0].evidence_urls : []);

  const handleSelectAppToEdit = (app: any) => {
    setEditingApp(app);
    setFormData({
      fullName: app.full_name || "",
      email: app.email || "",
      requestedRole: app.requested_role || "",
      reason: app.reason || "",
      otpCode: "",
    });
    setFiles([]);
    setUsePreviousFiles(Boolean(app.evidence_urls && app.evidence_urls.length > 0));
    window.scrollTo({ top: 0, behavior: "smooth" });
    showToast("info", `Đang chuyển sang chế độ cập nhật hồ sơ #${app.application_code || app.id.slice(0, 8)}`);
  };

  const handleCancelEdit = () => {
    setEditingApp(null);
    setUsePreviousFiles(false);
    setFormData(prev => ({
      ...prev,
      reason: "",
      requestedRole: "",
    }));
    setFiles([]);
    showToast("info", "Đã trở về chế độ nộp hồ sơ mới");
  };

  // Hủy phiên email cũ để người dùng ứng tuyển bằng Email khác
  const handleSwitchEmail = async () => {
    try {
      await fetch("/api/applications/lookup", { method: "DELETE" });
    } catch (e) {
      console.error(e);
    }
    setHasGuestSession(false);
    setIsOtpSent(false);
    setEditingApp(null);
    setExistingList([]);
    setFiles([]);
    setFormData(prev => ({
      ...prev,
      email: "",
      otpCode: "",
      reason: "",
      requestedRole: "",
      reuseCvUrl: ""
    }));
    showToast("info", "Đã xóa phiên email cũ. Bạn có thể nhập Email mới và bấm Gửi mã để ứng tuyển!");
  };

  useEffect(() => {
    (async () => {
      // 1. Try to get authenticated user
      const { data: { user } } = await supabase.auth.getUser();
      
      if (user) {
        setUser(user);
        const { data: profile } = await supabase.from("profiles").select("full_name, contact_email").eq("id", user.id).single();
        const realEmail = profile?.contact_email || (user.email && !user.email.endsWith("@als.internal") ? user.email : "");
        
        setFormData(prev => ({
          ...prev,
          fullName: profile?.full_name || "",
          email: realEmail
        }));

        const { data } = await supabase
          .from("role_applications")
          .select("*")
          .eq("user_id", user.id)
          .order("created_at", { ascending: false });

        let loadedList: any[] = [];
        if (data) {
          loadedList = data;
          setExistingList(data);
        }

        const editId = typeof window !== "undefined" ? new URLSearchParams(window.location.search).get("editId") : null;
        if (editId && loadedList.length > 0) {
          const target = loadedList.find(a => a.id === editId);
          if (target && target.status === "pending") {
            handleSelectAppToEdit(target);
          }
        }
      } else {
        // 2. If not authenticated, check for guest session
        try {
          const res = await fetch("/api/applications/lookup");
          const data = await res.json();
          if (res.ok && data.success) {
            setHasGuestSession(true);
            setFormData(prev => ({ ...prev, email: data.email }));
            let loadedList: any[] = [];
            if (data.applications) {
              loadedList = data.applications;
              setExistingList(data.applications);
              // Pre-fill name from their latest application if available
              if (data.applications.length > 0 && data.applications[0].full_name) {
                setFormData(prev => ({ ...prev, fullName: data.applications[0].full_name }));
              }
            }

            const editId = typeof window !== "undefined" ? new URLSearchParams(window.location.search).get("editId") : null;
            if (editId && loadedList.length > 0) {
              const target = loadedList.find(a => a.id === editId);
              if (target && target.status === "pending") {
                handleSelectAppToEdit(target);
              }
            }
          }
        } catch (e) {
          // ignore
        }
      }
      setLoading(false);
    })();
  }, []);

  const handleChange = (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement>) => {
    const { name, value } = e.target;
    setFormData(prev => ({ ...prev, [name]: value }));
  };

  const processFiles = (newFilesList: File[]) => {
    // Lọc bỏ file trùng lặp đã có (trùng cả tên và kích thước)
    const uniqueNewFiles = newFilesList.filter(
      newFile => !files.some(f => f.name === newFile.name && f.size === newFile.size)
    );

    if (uniqueNewFiles.length === 0 && newFilesList.length > 0) {
      showToast("info", "Các file này đã được chọn trước đó");
      return;
    }

    const combinedFiles = [...files, ...uniqueNewFiles];
    const totalSize = combinedFiles.reduce((acc, f) => acc + f.size, 0);

    if (totalSize > 10 * 1024 * 1024) {
      showToast("error", "Tổng dung lượng tất cả các file tải lên không được vượt quá 10MB");
      return;
    }

    setUsePreviousFiles(false);
    setFiles(combinedFiles);
  };

  const handleFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const selectedFiles = Array.from(e.target.files || []);
    processFiles(selectedFiles);
    e.target.value = ""; // Reset để có thể chọn lại cùng 1 file
  };

  const handleDrop = (e: React.DragEvent<HTMLDivElement>) => {
    e.preventDefault();
    setIsDragging(false);
    const droppedFiles = Array.from(e.dataTransfer.files || []);
    const validDroppedFiles = droppedFiles.filter(
      file => file.type.startsWith("image/") || file.type === "application/pdf" || file.name.toLowerCase().endsWith(".pdf")
    );

    if (validDroppedFiles.length === 0 && droppedFiles.length > 0) {
      showToast("error", "Chỉ chấp nhận các file ảnh hoặc tài liệu PDF");
      return;
    }

    processFiles(validDroppedFiles);
  };

  const handleSendOtp = async () => {
    if (!formData.email) {
      showToast("error", "Vui lòng nhập email");
      return;
    }
    setSendingOtp(true);
    try {
      const res = await fetch("/api/auth/send-otp", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email: formData.email })
      });
      const data = await res.json();
      if (res.ok) {
        setIsOtpSent(true);
        showToast("success", "Đã gửi mã xác nhận đến email của bạn");
      } else {
        showToast("error", data.error || "Không thể gửi mã xác nhận");
      }
    } catch (err: any) {
      showToast("error", "Đã xảy ra lỗi");
    }
    setSendingOtp(false);
  };

  const handleCancelApp = async (appId: string) => {
    if (!confirm("Bạn có chắc chắn muốn hủy bỏ đơn ứng tuyển này?")) return;
    
    setCancelingId(appId);
    try {
      const res = await fetch(`/api/applications/cancel?id=${appId}`, { method: "DELETE" });
      const data = await res.json();
      
      if (res.ok) {
        showToast("success", "Đã hủy đơn thành công");
        setExistingList(prev => prev.filter(app => app.id !== appId));
      } else {
        showToast("error", data.error || "Không thể hủy đơn");
      }
    } catch (err) {
      showToast("error", "Lỗi hệ thống");
    }
    setCancelingId(null);
  };

  async function handleSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    
    if (!user && !hasGuestSession && !formData.otpCode) {
      showToast("error", "Vui lòng nhập mã xác nhận email");
      return;
    }

    if (!usePreviousFiles && files.length === 0) {
      showToast("error", "Vui lòng tải lên CV hoặc chọn giữ lại các file hồ sơ đã nộp");
      return;
    }

    setSubmitting(true);

    try {
      const fd = new FormData();
      fd.append("fullName", formData.fullName);
      fd.append("email", formData.email);
      fd.append("requestedRole", formData.requestedRole);
      fd.append("reason", formData.reason);
      if (formData.otpCode) fd.append("otpCode", formData.otpCode);
      
      if (usePreviousFiles && reusableEvidenceUrls.length > 0) {
        reusableEvidenceUrls.forEach(url => {
          fd.append("reuseCvUrls", url);
        });
      }
      
      if (files.length > 0) {
        files.forEach(file => {
          fd.append("cvFile", file);
        });
      }

      if (editingApp) {
        fd.append("appId", editingApp.id);
      }

      const res = await fetch("/api/applications/submit", {
        method: "POST",
        body: fd
      });
      
      const data = await res.json();
      
      if (res.ok) {
        showToast("success", editingApp ? "Đã cập nhật hồ sơ thành công!" : "Đã nộp hồ sơ mới thành công!");
        setTimeout(() => window.location.reload(), 1500);
      } else {
        showToast("error", data.error || "Lỗi nộp hồ sơ");
      }
    } catch (err: any) {
      showToast("error", "Có lỗi không xác định xảy ra");
    }
    setSubmitting(false);
  }

  if (loading) {
    return (
      <div className="flex items-center justify-center py-20">
        <Loader2 className="w-8 h-8 animate-spin text-gray-400" />
      </div>
    );
  }

  return (
    <div className="max-w-6xl mx-auto grid grid-cols-1 lg:grid-cols-2 gap-10 lg:gap-16 py-8 sm:py-12 px-4">
      {/* Cột trái: Lịch sử nộp đơn */}
      <div className="space-y-6 flex flex-col h-full">
        {existingList.length > 0 ? (
          <>
            <h2 className="text-2xl font-bold text-gray-900 mb-2">Hồ sơ đã nộp của bạn</h2>
            <div className="space-y-5 flex-1">
              {existingList.map((app, idx) => {
                const statusColors: Record<string, string> = {
                  pending: "bg-yellow-100 text-yellow-800 border-yellow-200",
                  approved: "bg-green-100 text-green-800 border-green-200",
                  rejected: "bg-red-100 text-red-800 border-red-200",
                };
                return (
                  <div key={app.id} className={`p-5 rounded-2xl border bg-white shadow-md shadow-gray-200/40 relative overflow-hidden transition-all hover:shadow-lg ${
                    editingApp?.id === app.id ? "ring-2 ring-indigo-500 border-indigo-300" : ""
                  }`}>
                    <div className="flex flex-col sm:flex-row justify-between sm:items-start gap-3 mb-4">
                      <div>
                        <div className="flex items-center gap-2 mb-1">
                          <h3 className="text-lg font-bold text-gray-900">{formatRoleName(app.requested_role)}</h3>
                          {app.application_code && (
                            <span className="text-xs font-mono bg-cyan-50 text-cyan-700 px-2.5 py-0.5 rounded border border-cyan-200">
                              #{app.application_code}
                            </span>
                          )}
                        </div>
                        <span className="text-sm text-gray-500">{formatDateTime(app.created_at)}</span>
                      </div>
                      <span className={`text-xs font-bold px-3 py-1.5 rounded-full border self-start ${statusColors[app.status]}`}>
                        {formatStatus(app.status)}
                      </span>
                    </div>
                    {app.review_note && (
                      <div className="mt-4 p-4 rounded-xl text-sm bg-gray-50 border border-gray-100 shadow-inner">
                        <span className="font-semibold text-gray-800 block mb-1">Phản hồi từ Admin:</span> 
                        <span className="text-gray-600">{app.review_note}</span>
                      </div>
                    )}
                    
                    {app.interview_time && (
                      <div className="mt-5 p-5 rounded-xl border border-blue-200 bg-gradient-to-br from-blue-50 to-white shadow-sm">
                        <div className="flex items-center gap-2 mb-3 text-blue-900 font-bold text-base">
                          <Calendar className="w-5 h-5 text-blue-600" />
                          Lịch Phỏng Vấn Tuyển Dụng
                        </div>
                        <p className="text-sm text-gray-700 mb-4 bg-white px-4 py-2 rounded-lg border border-blue-100 inline-block">
                          <span className="font-semibold mr-2">Thời gian:</span>{new Date(app.interview_time).toLocaleString('vi-VN')}
                        </p>
                        <a href={app.interview_link} target="_blank" rel="noopener noreferrer"
                           className="w-full sm:w-auto flex items-center justify-center gap-2 px-6 py-3 bg-blue-600 text-white text-sm font-semibold rounded-xl hover:bg-blue-700 hover:shadow-md transition-all active:scale-95">
                          <Video className="w-5 h-5" /> Tham gia Google Meet
                        </a>
                      </div>
                    )}

                    {app.status === 'pending' && (
                      <div className="mt-5 flex items-center justify-end gap-2 border-t border-gray-100 pt-4 flex-wrap">
                        <button
                          type="button"
                          onClick={() => handleSelectAppToEdit(app)}
                          className="text-xs font-semibold text-indigo-600 hover:text-indigo-700 bg-indigo-50 hover:bg-indigo-100 flex items-center gap-1.5 px-3 py-2 rounded-xl transition-all"
                        >
                          ✏️ Chỉnh sửa / Bổ sung file
                        </button>
                        <button 
                          onClick={() => handleCancelApp(app.id)}
                          disabled={cancelingId === app.id}
                          className="text-xs font-semibold text-red-600 hover:text-red-700 flex items-center gap-1.5 px-3 py-2 rounded-xl hover:bg-red-50 transition-all active:scale-95"
                        >
                          {cancelingId === app.id ? <Loader2 className="w-3.5 h-3.5 animate-spin" /> : <Trash2 className="w-3.5 h-3.5" />}
                          Hủy đơn
                        </button>
                      </div>
                    )}
                  </div>
                );
              })}
            </div>
          </>
        ) : (
          <div
            onDragOver={(e) => { e.preventDefault(); setIsDragging(true); }}
            onDragLeave={(e) => { e.preventDefault(); setIsDragging(false); }}
            onDrop={handleDrop}
            onClick={(e) => {
              const target = e.target as HTMLElement;
              if (!target.closest('button')) {
                document.getElementById("evidence-input")?.click();
              }
            }}
            className={`flex-1 flex flex-col justify-center p-8 sm:p-10 border-2 border-dashed rounded-3xl bg-white transition-all min-h-[400px] relative overflow-hidden select-none ${
              isDragging ? "border-indigo-500 bg-indigo-50/20 scale-[1.01]" : "border-gray-200"
            }`}
          >
            {files.length > 0 ? (
              <div className="w-full text-left space-y-5 h-full flex flex-col">
                <div className="flex items-center justify-between border-b pb-3 mb-1 shrink-0">
                  <div className="flex items-center gap-3">
                    <div className="p-2 bg-indigo-50 rounded-xl">
                      <FileText className="w-6 h-6 text-indigo-600" />
                    </div>
                    <div>
                      <h3 className="font-bold text-gray-900 text-lg">Hồ sơ chờ gửi ({files.length})</h3>
                      <p className="text-xs text-gray-500">Kéo thả thêm file hoặc click vào đây để chọn</p>
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={(e) => {
                      e.stopPropagation();
                      document.getElementById("evidence-input")?.click();
                    }}
                    className="text-xs font-semibold text-indigo-600 hover:text-indigo-700 bg-indigo-50 hover:bg-indigo-100 px-3 py-2 rounded-xl transition-all"
                  >
                    + Thêm file
                  </button>
                </div>

                {/* Danh sách file đang chờ */}
                <div className="space-y-2 max-h-[220px] overflow-y-auto pr-1 shrink-0">
                  {files.map((file, index) => (
                    <div key={index} className="flex items-center justify-between p-3 rounded-xl bg-gray-50 border border-gray-100 hover:border-indigo-100 transition-colors">
                      <div className="flex items-center gap-2.5 min-w-0">
                        <div className="w-8 h-8 rounded-lg bg-indigo-100/50 flex items-center justify-center shrink-0">
                          <FileText className="w-4 h-4 text-indigo-600" />
                        </div>
                        <div className="min-w-0">
                          <p className="text-sm font-semibold text-gray-800 truncate" title={file.name}>
                            {file.name}
                          </p>
                          <p className="text-xs text-gray-400">
                            {(file.size / (1024 * 1024)).toFixed(2)} MB
                          </p>
                        </div>
                      </div>
                      <button
                        type="button"
                        onClick={(e) => {
                          e.stopPropagation();
                          setFiles(prev => prev.filter((_, idx) => idx !== index));
                        }}
                        className="p-1.5 rounded-lg hover:bg-red-50 text-gray-400 hover:text-red-500 transition-colors shrink-0"
                        title="Xóa file này"
                      >
                        <Trash2 className="w-4 h-4" />
                      </button>
                    </div>
                  ))}
                </div>

                <div className="pt-2 text-xs text-indigo-600 font-medium flex items-center gap-1.5 justify-center bg-indigo-50/50 p-2.5 rounded-xl border border-indigo-100/30 shrink-0">
                  <CheckCircle className="w-4 h-4" />
                  Tổng dung lượng: {(files.reduce((acc, f) => acc + f.size, 0) / (1024 * 1024)).toFixed(2)} MB / 10 MB
                </div>

                {/* Phần ghi chú hồ sơ liên quan hữu ích */}
                <div className="mt-2 p-4 bg-gray-50/50 border border-gray-100 rounded-2xl text-xs space-y-2 shrink-0">
                  <p className="font-bold text-gray-800 flex items-center gap-1">
                    💡 Gợi ý hồ sơ hữu ích đi kèm:
                  </p>
                  <ul className="list-disc pl-4 space-y-1 text-gray-600">
                    <li><strong>CV cá nhân (Bắt buộc):</strong> Số điện thoại & Email liên hệ rõ ràng.</li>
                    <li><strong>Sản phẩm mẫu (Rất quan trọng):</strong>
                      <ul className="list-circle pl-4 mt-0.5 space-y-0.5">
                        <li><em>Content Creator:</em> Link bài viết, kịch bản mẫu, link trang/kênh cá nhân của bạn.</li>
                        <li><em>Content Reviewer:</em> Bài viết nghiên cứu, bài dịch mẫu hoặc mô tả kinh nghiệm biên dịch/biên tập.</li>
                      </ul>
                    </li>
                    <li><strong>Bằng cấp, chứng chỉ:</strong> Tin học, chuyên ngành hoặc ngoại ngữ (nếu có).</li>
                  </ul>
                </div>
              </div>
            ) : (
              <div
                className="w-full h-full flex flex-col items-center justify-center cursor-pointer"
              >
                <div className="w-20 h-20 rounded-2xl bg-cyan-50 flex items-center justify-center mb-6 shadow-inner border border-cyan-100">
                  <FileText className="w-10 h-10 text-cyan-500" />
                </div>
                <h3 className="text-2xl font-bold text-gray-900 mb-2">Chưa có hồ sơ</h3>
                <p className="text-base text-gray-500 max-w-sm mb-4">Bạn chưa gửi hồ sơ ứng tuyển nào. Kéo thả file hồ sơ vào đây hoặc click để bắt đầu hành trình cùng Audify.</p>
                <span className="text-xs text-indigo-500 font-semibold bg-indigo-50 px-3 py-1.5 rounded-full border border-indigo-100 animate-bounce mb-6">
                  Kéo thả nhiều file hỗ trợ PDF, Ảnh (Tối đa 10MB)
                </span>

                {/* Phần ghi chú hồ sơ liên quan hữu ích hiển thị sẵn */}
                <div
                  className="w-full p-4 bg-gray-50/50 border border-gray-100 rounded-2xl text-xs space-y-2 text-left cursor-auto"
                  onClick={(e) => e.stopPropagation()}
                >
                  <p className="font-bold text-gray-800 flex items-center gap-1">
                    💡 Gợi ý hồ sơ hữu ích đi kèm:
                  </p>
                  <ul className="list-disc pl-4 space-y-1 text-gray-600">
                    <li><strong>CV cá nhân (Bắt buộc):</strong> Số điện thoại & Email liên hệ rõ ràng.</li>
                    <li><strong>Sản phẩm mẫu (Rất quan trọng):</strong>
                      <ul className="list-circle pl-4 mt-0.5 space-y-0.5">
                        <li><em>Content Creator:</em> Link bài viết, kịch bản mẫu, link trang/kênh cá nhân của bạn.</li>
                        <li><em>Content Reviewer:</em> Bài viết nghiên cứu, bài dịch mẫu hoặc mô tả kinh nghiệm biên dịch/biên tập.</li>
                      </ul>
                    </li>
                    <li><strong>Bằng cấp, chứng chỉ:</strong> Tin học, chuyên ngành hoặc ngoại ngữ (nếu có).</li>
                  </ul>
                </div>
              </div>
            )}
          </div>
        )}
      </div>

      {/* Cột phải: Form nộp đơn */}
      <div className="flex-1">
        <div className="text-center mb-8">
          <div className="inline-flex items-center justify-center w-20 h-20 rounded-2xl mb-6 bg-cyan-50 shadow-inner border border-cyan-100">
            <UserCheck className="w-10 h-10 text-cyan-600" />
          </div>
          <h1 className="text-3xl sm:text-4xl font-bold text-gray-900 tracking-tight">Nộp hồ sơ ứng tuyển</h1>
          <p className="text-base sm:text-lg text-gray-500 mt-3">Ứng tuyển vai trò Nhà sáng tạo hoặc Kiểm duyệt viên</p>
          <div className="mt-4">
            <Link href="/lookup" className="inline-flex items-center justify-center gap-2 px-4 py-2 text-sm font-medium text-cyan-700 bg-cyan-50 hover:bg-cyan-100 rounded-lg transition-all">
              <Search className="w-4 h-4" /> Đã nộp? Tra cứu kết quả tại đây
            </Link>
          </div>
        </div>

        <div className="p-8 sm:p-10 rounded-3xl border border-gray-100 bg-white shadow-xl shadow-gray-200/50 relative overflow-hidden">
          {/* Decorative subtle gradient */}
          <div className="absolute top-0 left-0 w-full h-2 bg-gradient-to-r from-cyan-400 to-blue-500"></div>
          
          <div className="mb-6 p-4 rounded-xl bg-orange-50 border border-orange-200 flex gap-3 items-start">
            <AlertTriangle className="w-5 h-5 text-orange-500 shrink-0 mt-0.5" />
            <div className="text-sm text-orange-900">
              <p className="font-semibold mb-1">Yêu cầu bắt buộc (Quy trình xác minh)</p>
              <ul className="list-disc pl-4 space-y-1 text-orange-800">
                <li>CV của bạn <strong>bắt buộc phải có Số điện thoại và Email</strong> liên hệ rõ ràng. Hồ sơ thiếu thông tin sẽ bị loại tự động.</li>
                <li>Sau khi duyệt hồ sơ, <strong>Admin sẽ gọi điện thoại trực tiếp</strong> cho bạn để phỏng vấn sơ bộ.</li>
              </ul>
            </div>
          </div>

          {editingApp && (
            <div className="mb-6 p-4 rounded-2xl bg-indigo-50 border border-indigo-200 flex items-center justify-between gap-3">
              <div>
                <p className="text-sm font-bold text-indigo-950 flex items-center gap-1.5">
                  ✏️ Đang chỉnh sửa hồ sơ #{editingApp.application_code || editingApp.id.slice(0, 8)}
                </p>
                <p className="text-xs text-indigo-700 mt-0.5">
                  Bạn có thể thay đổi thông tin, tải thêm/thay thế file CV rồi bấm Lưu cập nhật.
                </p>
              </div>
              <button
                type="button"
                onClick={handleCancelEdit}
                className="text-xs font-semibold text-gray-700 hover:text-gray-900 bg-white hover:bg-gray-100 px-3 py-2 rounded-xl border border-gray-200 shadow-xs shrink-0 transition-all"
              >
                Hủy (Nộp đơn mới)
              </button>
            </div>
          )}

          <form onSubmit={handleSubmit} className="space-y-4">
            
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1.5">Họ và tên ứng viên *</label>
              <input 
                type="text" 
                name="fullName" 
                required 
                placeholder="Nhập đầy đủ họ và tên"
                value={formData.fullName} 
                onChange={handleChange}
                className="w-full px-4 py-3 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" 
              />
            </div>
            
            <div>
              <div className="flex items-center justify-between mb-1.5">
                <label className="block text-sm font-medium text-gray-700">Email liên hệ *</label>
                {!user && hasGuestSession && (
                  <button
                    type="button"
                    onClick={handleSwitchEmail}
                    className="text-xs text-indigo-600 font-bold hover:underline flex items-center gap-1"
                    title="Xóa phiên email cũ để ứng tuyển bằng email mới"
                  >
                    <RefreshCw className="w-3.5 h-3.5" /> Dùng Email khác
                  </button>
                )}
              </div>
              <div className="flex gap-2">
                <input 
                  type="email" 
                  name="email" 
                  required 
                  placeholder="example@gmail.com"
                  value={formData.email} 
                  onChange={handleChange} 
                  readOnly={Boolean(user || isOtpSent || hasGuestSession)}
                  className="w-full px-4 py-3 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500 disabled:opacity-70" 
                />
                {!user && !isOtpSent && !hasGuestSession && (
                  <button type="button" onClick={handleSendOtp} disabled={sendingOtp || !formData.email}
                    className="px-4 py-2 bg-gray-900 text-white rounded-xl text-sm font-medium whitespace-nowrap disabled:opacity-50 hover:bg-gray-800 transition-colors">
                    {sendingOtp ? <Loader2 className="w-4 h-4 animate-spin" /> : "Gửi mã"}
                  </button>
                )}
              </div>
              {!user && !isOtpSent && !hasGuestSession && (
                <p className="text-xs text-amber-600 mt-1.5 font-medium flex items-center gap-1.5 animate-pulse">
                  <AlertTriangle className="w-3.5 h-3.5 shrink-0" />
                  Bạn cần nhấn "Gửi mã" để xác thực email này trước khi gửi hồ sơ.
                </p>
              )}
              {(user || hasGuestSession) && (
                <div className="flex items-center justify-between mt-1.5">
                  <p className="text-xs text-green-600 font-medium flex items-center gap-1">
                    <CheckCircle className="w-3.5 h-3.5" />
                    {user ? "Tài khoản đã đăng nhập (Email đã xác thực)" : "Email đã được xác thực (Phiên đã lưu)"}
                  </p>
                </div>
              )}
            </div>

            {!user && !hasGuestSession && isOtpSent && (
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1.5">Mã xác nhận (OTP) *</label>
                <input type="text" name="otpCode" required value={formData.otpCode} onChange={handleChange} maxLength={6} placeholder="Nhập mã 6 số từ email"
                  className="w-full px-4 py-3 text-sm rounded-xl border bg-green-50 border-green-200 focus:outline-none focus:ring-2 focus:ring-green-500" />
              </div>
            )}

            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1.5">Vai trò muốn đăng ký *</label>
              <select name="requestedRole" required value={formData.requestedRole} onChange={handleChange}
                className="w-full px-4 py-3 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500">
                <option value="">— Chọn vai trò —</option>
                <option value="content_creator">Cộng tác viên đăng bài (Content Creator)</option>
                <option value="content_reviewer">Cộng tác viên duyệt bài (Content Reviewer)</option>
              </select>
            </div>

            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1.5">Lý do đăng ký *</label>
              <textarea name="reason" required rows={3} value={formData.reason} onChange={handleChange} placeholder="Kinh nghiệm, lý do muốn tham gia..."
                className="w-full px-4 py-3 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" />
            </div>

            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1.5">Hồ sơ CV (PDF, Ảnh) *</label>
              
              {(user || hasGuestSession || editingApp) && reusableEvidenceUrls.length > 0 && (
                <div className="mb-3 p-3.5 bg-indigo-50/90 rounded-2xl border border-indigo-200/80 shadow-xs">
                  <label className="flex items-start gap-2.5 cursor-pointer text-sm text-indigo-950 font-medium select-none">
                    <input type="checkbox" className="rounded text-indigo-600 focus:ring-indigo-500 w-4 h-4 mt-0.5" 
                      checked={usePreviousFiles}
                      onChange={(e) => {
                        setUsePreviousFiles(e.target.checked);
                        if (e.target.checked) setFiles([]);
                      }}
                    />
                    <div className="flex-1">
                      <span className="font-semibold text-indigo-950">
                        Sử dụng lại toàn bộ {reusableEvidenceUrls.length} file tài liệu {editingApp ? "của đơn này" : "đã nộp trước đó"}
                      </span>
                      <p className="text-xs text-indigo-700 mt-1 font-normal">
                        (Bao gồm tất cả các file CV và chứng chỉ đính kèm, không lo bị thiếu file)
                      </p>
                    </div>
                  </label>
                </div>
              )}

              {!usePreviousFiles && (
                <div className="border-2 border-dashed rounded-xl p-4 text-center cursor-pointer hover:border-indigo-400 transition-colors"
                  style={{ borderColor: files.length > 0 ? "var(--primary)" : "var(--border)", background: files.length > 0 ? "var(--primary-50)" : "var(--border-light)" }}
                  onClick={() => document.getElementById("evidence-input")?.click()}>
                  <input id="evidence-input" type="file" accept="image/*,application/pdf" className="hidden" multiple
                    onChange={handleFileChange} />
                  {files.length > 0 ? (
                    <p className="text-sm font-medium text-indigo-700">
                      Đã chọn {files.length} file hồ sơ mới (Tổng cộng {(files.reduce((acc, f) => acc + f.size, 0) / (1024 * 1024)).toFixed(2)} MB)
                    </p>
                  ) : (
                    <>
                      <Upload className="w-8 h-8 text-gray-300 mx-auto mb-1" />
                      <p className="text-sm text-gray-500">Nhấn để tải lên các file CV & chứng chỉ mới (Chọn được nhiều file, tối đa 10MB)</p>
                    </>
                  )}
                </div>
              )}
            </div>

            <button type="submit" disabled={submitting || (!user && !hasGuestSession && !isOtpSent)}
              className="w-full mt-4 flex items-center justify-center gap-2 px-4 py-3 rounded-xl text-white font-semibold text-sm transition-all disabled:opacity-60 shadow-md shadow-indigo-200/50 hover:shadow-lg active:scale-98"
              style={{ background: (submitting || (!user && !hasGuestSession && !isOtpSent)) ? "#94a3b8" : "linear-gradient(135deg, #6366f1, #4f46e5)" }}>
              {submitting ? (
                <><Loader2 className="w-5 h-5 animate-spin" /> Đang xử lý...</>
              ) : editingApp ? (
                <>💾 Lưu cập nhật hồ sơ #{editingApp.application_code || editingApp.id.slice(0, 8)}</>
              ) : (
                <><Upload className="w-5 h-5" /> ✨ Nộp hồ sơ ứng tuyển mới</>
              )}
            </button>
          </form>
        </div>
      </div>
    </div>
  );
}
