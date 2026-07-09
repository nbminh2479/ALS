"use client";

import { useState, useEffect } from "react";
import { createClient } from "@/lib/supabase/client";
import { UserCheck, Upload, Loader2, FileText, CheckCircle, Trash2, AlertTriangle, Calendar, Video, Search } from "lucide-react";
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
  const [isOtpSent, setIsOtpSent] = useState(false);
  const [hasGuestSession, setHasGuestSession] = useState(false);
  
  const [user, setUser] = useState<any>(null);
  const [formData, setFormData] = useState({
    fullName: "",
    email: "",
    requestedRole: "",
    reason: "",
    otpCode: "",
    reuseCvUrl: ""
  });

  const latestCvUrl = existingList.length > 0 && existingList[0].evidence_urls?.length > 0 
    ? existingList[0].evidence_urls[0] 
    : null;

  useEffect(() => {
    (async () => {
      // 1. Try to get authenticated user
      const { data: { user } } = await supabase.auth.getUser();
      
      if (user) {
        setUser(user);
        const { data: profile } = await supabase.from("profiles").select("full_name").eq("id", user.id).single();
        
        setFormData(prev => ({
          ...prev,
          fullName: profile?.full_name || "",
          email: user.email || ""
        }));

        const { data } = await supabase
          .from("role_applications")
          .select("*")
          .eq("user_id", user.id)
          .order("created_at", { ascending: false });

        if (data) setExistingList(data);
      } else {
        // 2. If not authenticated, check for guest session
        try {
          const res = await fetch("/api/applications/lookup");
          const data = await res.json();
          if (res.ok && data.success) {
            setHasGuestSession(true);
            setFormData(prev => ({ ...prev, email: data.email }));
            if (data.applications) {
              setExistingList(data.applications);
              // Pre-fill name from their latest application if available
              if (data.applications.length > 0 && data.applications[0].full_name) {
                setFormData(prev => ({ ...prev, fullName: data.applications[0].full_name }));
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

    if (!formData.reuseCvUrl && files.length === 0) {
      showToast("error", "Vui lòng tải lên CV hoặc chọn dùng lại CV cũ");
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
      if (formData.reuseCvUrl) fd.append("reuseCvUrl", formData.reuseCvUrl);
      if (files.length > 0) fd.append("cvFile", files[0]);

      const res = await fetch("/api/applications/submit", {
        method: "POST",
        body: fd
      });
      
      const data = await res.json();
      
      if (res.ok) {
        showToast("success", "Đã nộp/cập nhật hồ sơ thành công!");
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
                  <div key={app.id} className="p-5 rounded-2xl border bg-white shadow-md shadow-gray-200/40 relative overflow-hidden transition-all hover:shadow-lg">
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
                      <div className="mt-5 flex justify-end border-t border-gray-100 pt-4">
                        <button 
                          onClick={() => handleCancelApp(app.id)}
                          disabled={cancelingId === app.id}
                          className="text-sm font-semibold text-red-600 hover:text-red-700 flex items-center gap-2 px-4 py-2 rounded-xl hover:bg-red-50 transition-all active:scale-95"
                        >
                          {cancelingId === app.id ? <Loader2 className="w-4 h-4 animate-spin" /> : <Trash2 className="w-4 h-4" />}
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
          <div className="flex-1 flex flex-col items-center justify-center p-10 text-center border-2 border-dashed rounded-3xl bg-white border-gray-200 shadow-sm min-h-[400px]">
            <div className="w-20 h-20 rounded-2xl bg-cyan-50 flex items-center justify-center mb-6 shadow-inner border border-cyan-100">
              <FileText className="w-10 h-10 text-cyan-500" />
            </div>
            <h3 className="text-2xl font-bold text-gray-900 mb-2">Chưa có hồ sơ</h3>
            <p className="text-base text-gray-500 max-w-sm">Bạn chưa gửi hồ sơ ứng tuyển nào. Hãy điền form bên cạnh để bắt đầu hành trình cùng ALS.</p>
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

          <form onSubmit={handleSubmit} className="space-y-4">
            
            {!user && (
              <>
                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-1.5">Họ và tên *</label>
                  <input type="text" name="fullName" required value={formData.fullName} onChange={handleChange}
                    className="w-full px-4 py-3 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" />
                </div>
                
                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-1.5">Email *</label>
                  <div className="flex gap-2">
                    <input type="email" name="email" required value={formData.email} onChange={handleChange} readOnly={isOtpSent || hasGuestSession}
                      className="w-full px-4 py-3 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500 disabled:opacity-70" />
                    {!isOtpSent && !hasGuestSession && (
                      <button type="button" onClick={handleSendOtp} disabled={sendingOtp || !formData.email}
                        className="px-4 py-2 bg-gray-900 text-white rounded-xl text-sm font-medium whitespace-nowrap disabled:opacity-50">
                        {sendingOtp ? <Loader2 className="w-4 h-4 animate-spin" /> : "Gửi mã"}
                      </button>
                    )}
                  </div>
                  {hasGuestSession && (
                    <p className="text-xs text-green-600 mt-1.5 font-medium flex items-center gap-1">
                      <CheckCircle className="w-3.5 h-3.5" />
                      Email đã được xác thực
                    </p>
                  )}
                </div>

                {!hasGuestSession && isOtpSent && (
                  <div>
                    <label className="block text-sm font-medium text-gray-700 mb-1.5">Mã xác nhận (OTP) *</label>
                    <input type="text" name="otpCode" required value={formData.otpCode} onChange={handleChange} maxLength={6} placeholder="Nhập mã 6 số từ email"
                      className="w-full px-4 py-3 text-sm rounded-xl border bg-green-50 border-green-200 focus:outline-none focus:ring-2 focus:ring-green-500" />
                  </div>
                )}
              </>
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
              
              {(user || hasGuestSession) && latestCvUrl && (
                <div className="mb-3 p-3 bg-indigo-50 rounded-lg border border-indigo-100">
                  <label className="flex items-center gap-2 cursor-pointer text-sm text-indigo-900 font-medium">
                    <input type="checkbox" className="rounded text-indigo-600 focus:ring-indigo-500 w-4 h-4" 
                      checked={!!formData.reuseCvUrl}
                      onChange={(e) => {
                        setFormData(prev => ({ ...prev, reuseCvUrl: e.target.checked ? latestCvUrl : "" }));
                        if (e.target.checked) setFiles([]);
                      }}
                    />
                    Sử dụng lại CV cũ đã nộp
                  </label>
                </div>
              )}

              {!formData.reuseCvUrl && (
                <div className="border-2 border-dashed rounded-xl p-4 text-center cursor-pointer hover:border-indigo-400 transition-colors"
                  style={{ borderColor: files.length > 0 ? "var(--primary)" : "var(--border)", background: files.length > 0 ? "var(--primary-50)" : "var(--border-light)" }}
                  onClick={() => document.getElementById("evidence-input")?.click()}>
                  <input id="evidence-input" type="file" accept="image/*,application/pdf" className="hidden"
                    onChange={(e) => setFiles(Array.from(e.target.files || []))} />
                  {files.length > 0 ? (
                    <p className="text-sm font-medium text-indigo-700">{files[0].name}</p>
                  ) : (
                    <>
                      <Upload className="w-8 h-8 text-gray-300 mx-auto mb-1" />
                      <p className="text-sm text-gray-500">Nhấn để tải lên bản cập nhật CV</p>
                    </>
                  )}
                </div>
              )}
            </div>

            <button type="submit" disabled={submitting || (!user && !hasGuestSession && !isOtpSent)}
              className="w-full mt-4 flex items-center justify-center gap-2 px-4 py-3 rounded-xl text-white font-semibold text-sm transition-all disabled:opacity-60"
              style={{ background: (submitting || (!user && !hasGuestSession && !isOtpSent)) ? "#94a3b8" : "linear-gradient(135deg, #6366f1, #4f46e5)" }}>
              {submitting ? <Loader2 className="w-5 h-5 animate-spin" /> : <Upload className="w-5 h-5" />}
              {submitting ? "Đang xử lý..." : "Nộp / Cập nhật hồ sơ"}
            </button>
          </form>
        </div>
      </div>
    </div>
  );
}
