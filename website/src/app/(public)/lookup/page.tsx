"use client";

import { useState, useEffect } from "react";
import { Search, Loader2, FileText, Trash2, Mail, KeyRound, Edit, Calendar, Video } from "lucide-react";
import { formatRoleName, formatDateTime, formatStatus } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";
import Link from "next/link";
import { useRouter } from "next/navigation";

export default function LookupPage() {
  const { showToast } = useToast();
  const router = useRouter();

  const [email, setEmail] = useState("");
  const [otpCode, setOtpCode] = useState("");
  const [isOtpSent, setIsOtpSent] = useState(false);
  const [sendingOtp, setSendingOtp] = useState(false);
  const [loading, setLoading] = useState(false);
  
  const [hasSession, setHasSession] = useState(false);
  const [applications, setApplications] = useState<any[] | null>(null);
  const [cancelingId, setCancelingId] = useState<string | null>(null);

  // Auto-login via Guest Session cookie
  useEffect(() => {
    (async () => {
      try {
        const res = await fetch("/api/applications/lookup");
        const data = await res.json();
        if (res.ok && data.success) {
          setApplications(data.applications);
          setEmail(data.email);
          setHasSession(true);
        }
      } catch (e) {
        // Ignore silently
      }
    })();
  }, []);

  const handleSendOtp = async () => {
    if (!email) {
      showToast("error", "Vui lòng nhập email");
      return;
    }
    setSendingOtp(true);
    try {
      const res = await fetch("/api/auth/send-otp", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email })
      });
      const data = await res.json();
      if (res.ok) {
        setIsOtpSent(true);
        showToast("success", "Đã gửi mã xác nhận đến email của bạn");
      } else {
        showToast("error", data.error || "Không thể gửi mã xác nhận");
      }
    } catch (err) {
      showToast("error", "Đã xảy ra lỗi hệ thống");
    }
    setSendingOtp(false);
  };

  const handleLookup = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!email || !otpCode) {
      showToast("error", "Vui lòng nhập email và mã OTP");
      return;
    }
    setLoading(true);
    try {
      const res = await fetch("/api/applications/lookup", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email, otpCode })
      });
      const data = await res.json();
      if (res.ok) {
        setApplications(data.applications);
        setHasSession(true);
        if (data.applications.length === 0) {
          showToast("info", "Không tìm thấy hồ sơ nào ứng với email này");
        }
      } else {
        showToast("error", data.error || "Không thể tra cứu hồ sơ");
      }
    } catch (err) {
      showToast("error", "Lỗi hệ thống");
    }
    setLoading(false);
  };

  const handleCancelApp = async (appId: string) => {
    if (!confirm("Bạn có chắc chắn muốn hủy bỏ đơn ứng tuyển này?")) return;
    
    setCancelingId(appId);
    try {
      const res = await fetch(`/api/applications/cancel?id=${appId}&email=${encodeURIComponent(email)}&otpCode=${otpCode}`, {
        method: "DELETE"
      });
      const data = await res.json();
      
      if (res.ok) {
        showToast("success", "Đã hủy đơn thành công");
        setApplications(prev => prev ? prev.filter(app => app.id !== appId) : null);
      } else {
        showToast("error", data.error || "Không thể hủy đơn");
      }
    } catch (err) {
      showToast("error", "Lỗi hệ thống");
    }
    setCancelingId(null);
  };

  return (
    <div className="max-w-4xl mx-auto py-10 sm:py-16 px-4">
      <div className="text-center mb-10 sm:mb-12">
        <div className="inline-flex items-center justify-center w-20 h-20 rounded-2xl mb-6 bg-cyan-50 shadow-inner border border-cyan-100">
          <Search className="w-10 h-10 text-cyan-600" />
        </div>
        <h1 className="text-3xl sm:text-4xl font-bold text-gray-900 tracking-tight">Tra cứu hồ sơ ứng tuyển</h1>
        <p className="text-base sm:text-lg text-gray-500 mt-3 max-w-xl mx-auto">Kiểm tra tiến độ xét duyệt và kết quả phản hồi từ ban quản trị dành cho hồ sơ của bạn.</p>
      </div>

      {!hasSession && (
        <div className="bg-white rounded-3xl shadow-xl shadow-gray-200/50 border border-gray-100 p-8 sm:p-10 mb-8 max-w-xl mx-auto relative overflow-hidden">
          {/* Decorative subtle gradient */}
          <div className="absolute top-0 left-0 w-full h-2 bg-gradient-to-r from-cyan-400 to-blue-500"></div>
          
          <form onSubmit={handleLookup} className="space-y-6">
            <div>
              <label className="block text-sm sm:text-base font-semibold text-gray-700 mb-2">Địa chỉ Email ứng tuyển</label>
              <div className="flex flex-col sm:flex-row gap-3">
                <div className="relative flex-1">
                  <div className="absolute inset-y-0 left-0 pl-4 flex items-center pointer-events-none">
                    <Mail className="h-5 w-5 text-gray-400" />
                  </div>
                  <input 
                    type="email" 
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    disabled={isOtpSent}
                    className="pl-11 w-full px-4 py-3.5 text-base rounded-xl border border-gray-200 bg-gray-50 focus:outline-none focus:ring-2 focus:ring-cyan-500 focus:bg-white disabled:opacity-70 transition-all shadow-sm"
                    placeholder="vidu@email.com" 
                    required 
                  />
                </div>
                {!isOtpSent && (
                  <button type="button" onClick={handleSendOtp} disabled={sendingOtp || !email}
                    className="px-6 py-3.5 bg-gray-900 hover:bg-gray-800 text-white rounded-xl text-base font-medium whitespace-nowrap disabled:opacity-50 transition-all shadow-md active:scale-95 flex items-center justify-center min-w-[140px]">
                    {sendingOtp ? <Loader2 className="w-5 h-5 animate-spin" /> : "Gửi mã OTP"}
                  </button>
                )}
              </div>
            </div>

            {isOtpSent && (
              <div className="animate-scale-in">
                <label className="block text-sm sm:text-base font-semibold text-gray-700 mb-2">Mã xác nhận (OTP)</label>
                <div className="relative">
                  <div className="absolute inset-y-0 left-0 pl-4 flex items-center pointer-events-none">
                    <KeyRound className="h-5 w-5 text-gray-400" />
                  </div>
                  <input 
                    type="text" 
                    value={otpCode}
                    onChange={(e) => setOtpCode(e.target.value.toUpperCase())}
                    className="pl-11 w-full px-4 py-3.5 text-base font-medium tracking-widest rounded-xl border border-gray-200 bg-gray-50 focus:outline-none focus:ring-2 focus:ring-cyan-500 focus:bg-white transition-all shadow-sm"
                    placeholder="NHẬP MÃ 6 SỐ" 
                    maxLength={6}
                    required 
                  />
                </div>
              </div>
            )}

            {isOtpSent && (
              <button type="submit" disabled={loading}
                className="w-full flex items-center justify-center gap-2 py-4 px-4 border border-transparent rounded-xl shadow-lg text-base font-semibold text-white bg-cyan-600 hover:bg-cyan-500 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-cyan-500 disabled:opacity-50 transition-all active:scale-[0.98]">
                {loading ? <Loader2 className="w-5 h-5 animate-spin" /> : "Xác nhận & Tra cứu"}
              </button>
            )}
          </form>
        </div>
      )}

      {hasSession && (
        <div className="bg-green-50 border border-green-200 text-green-800 px-4 py-3 rounded-2xl mb-6 flex items-center justify-between shadow-xs">
          <div className="text-sm font-semibold">
            <span className="opacity-80 font-normal">Đã xác thực Email: </span> {email}
          </div>
          <button 
            onClick={async () => {
              try { await fetch("/api/applications/lookup", { method: "DELETE" }); } catch(e) {}
              setHasSession(false); 
              setApplications(null); 
              setOtpCode("");
              setEmail("");
              showToast("info", "Đã thoát phiên tra cứu email cũ.");
            }} 
            className="text-xs font-bold bg-white border border-green-300 text-green-900 px-3.5 py-1.5 rounded-xl hover:bg-green-100 transition-colors"
          >
            Tra cứu email khác
          </button>
        </div>
      )}

      {applications && (
        <div className="space-y-4">
          <h2 className="text-lg font-bold text-gray-900 mb-4 border-b pb-2">Kết quả tra cứu ({applications.length})</h2>
          
          {applications.length === 0 ? (
            <div className="text-center py-10 bg-gray-50 rounded-xl border border-gray-100">
              <FileText className="w-10 h-10 text-gray-300 mx-auto mb-3" />
              <p className="text-gray-500 font-medium">Không có hồ sơ nào.</p>
              <Link href="/apply-role" className="text-indigo-600 hover:underline mt-2 inline-block text-sm">
                Đến trang nộp hồ sơ mới
              </Link>
            </div>
          ) : (
            applications.map(app => {
              const statusColors: Record<string, string> = {
                pending: "bg-yellow-100 text-yellow-700 border-yellow-200",
                approved: "bg-green-100 text-green-700 border-green-200",
                rejected: "bg-red-100 text-red-700 border-red-200",
              };
              return (
                <div key={app.id} className="p-5 rounded-xl border bg-white shadow-sm hover:shadow-md transition-shadow">
                  <div className="flex justify-between items-start mb-3">
                    <div>
                      <div className="flex items-center gap-2">
                        <h3 className="font-semibold text-gray-900 text-lg">{formatRoleName(app.requested_role)}</h3>
                        {app.application_code && (
                          <span className="text-xs font-mono bg-indigo-50 text-indigo-700 px-2 py-0.5 rounded border border-indigo-100">
                            #{app.application_code}
                          </span>
                        )}
                      </div>
                      <p className="text-sm text-gray-500 mt-0.5">Nộp ngày: {formatDateTime(app.created_at)}</p>
                    </div>
                    <span className={`text-xs font-semibold px-3 py-1.5 rounded-full border ${statusColors[app.status]}`}>
                      {formatStatus(app.status)}
                    </span>
                  </div>
                  
                  {app.review_note && (
                    <div className="mt-4 p-3 rounded-lg text-sm bg-gray-50 border border-gray-100">
                      <strong className="text-gray-700">Phản hồi từ Admin:</strong> {app.review_note}
                    </div>
                  )}

                  {app.interview_time && (
                    <div className="mt-4 p-4 rounded-xl border border-blue-200 bg-blue-50">
                      <div className="flex items-center gap-2 mb-2 text-blue-800 font-semibold text-base">
                        <Calendar className="w-5 h-5" />
                        Lịch Phỏng Vấn (Google Meet / Zoom)
                      </div>
                      <p className="text-sm text-blue-900 mb-3">
                        <strong>Thời gian:</strong> <span className="font-medium">{new Date(app.interview_time).toLocaleString('vi-VN')}</span>
                      </p>
                      <a href={app.interview_link} target="_blank" rel="noopener noreferrer"
                         className="inline-flex items-center justify-center w-full sm:w-auto gap-2 px-5 py-2.5 bg-blue-600 text-white text-sm font-medium rounded-xl hover:bg-blue-700 transition-colors shadow-sm">
                        <Video className="w-4 h-4" /> Bấm vào đây để tham gia
                      </a>
                    </div>
                  )}
                  
                  {app.status === 'pending' && (
                    <div className="mt-5 flex justify-end gap-2 border-t pt-4">
                      <Link 
                        href={`/apply-role?editId=${app.id}`}
                        className="text-sm font-medium text-indigo-600 hover:text-indigo-700 flex items-center gap-1.5 px-4 py-2 rounded-lg hover:bg-indigo-50 transition-colors"
                      >
                        <Edit className="w-4 h-4" />
                        Chỉnh sửa / Bổ sung file
                      </Link>
                      <button 
                        onClick={() => handleCancelApp(app.id)}
                        disabled={cancelingId === app.id}
                        className="text-sm font-medium text-red-600 hover:text-red-700 flex items-center gap-1.5 px-4 py-2 rounded-lg hover:bg-red-50 transition-colors"
                      >
                        {cancelingId === app.id ? <Loader2 className="w-4 h-4 animate-spin" /> : <Trash2 className="w-4 h-4" />}
                        Hủy đơn
                      </button>
                    </div>
                  )}
                </div>
              );
            })
          )}
        </div>
      )}
    </div>
  );
}
