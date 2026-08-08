"use client";

import { useState, useEffect } from "react";
import { useToast } from "@/components/ui/Toast";
import { 
  Loader2, Mail, Edit3, CheckCircle, ShieldAlert, Volume2, 
  MessageSquare, Sliders, Lock, KeyRound, ShieldCheck, Eye, EyeOff, 
  Send, RefreshCw, AlertCircle 
} from "lucide-react";

export default function SettingsForms({ 
  user, 
  profile 
}: { 
  user: any; 
  profile: any;
}) {
  const { showToast } = useToast();
  
  // Chỉ nhận email liên hệ hợp lệ từ profile.contact_email, bỏ qua email ảo @als.internal
  const currentContactEmail = profile?.contact_email && !profile.contact_email.endsWith("@als.internal") 
    ? profile.contact_email 
    : "";
  
  // State for username
  const [isEditingUsername, setIsEditingUsername] = useState(false);
  const [newUsername, setNewUsername] = useState("");
  const [usernameOtp, setUsernameOtp] = useState("");
  const [usernameOtpSent, setUsernameOtpSent] = useState(false);
  const [usernameLoading, setUsernameLoading] = useState(false);
  const [usernameCountdown, setUsernameCountdown] = useState(0);

  // State for email
  const [isEditingEmail, setIsEditingEmail] = useState(false);
  const [newEmail, setNewEmail] = useState("");
  const [emailOtp, setEmailOtp] = useState("");
  const [emailOtpSent, setEmailOtpSent] = useState(false);
  const [emailLoading, setEmailLoading] = useState(false);
  const [emailCountdown, setEmailCountdown] = useState(0);
  const [emailCheckStatus, setEmailCheckStatus] = useState<"idle" | "checking" | "available" | "taken">("idle");
  const [emailCheckMessage, setEmailCheckMessage] = useState("");

  // Kiểm tra email trùng lặp theo thời gian thực (Debounce 400ms)
  useEffect(() => {
    if (!isEditingEmail || !newEmail.trim()) {
      setEmailCheckStatus("idle");
      setEmailCheckMessage("");
      return;
    }

    const cleanEmail = newEmail.trim().toLowerCase();
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

    // Chưa hoàn thiện định dạng email thì để trạng thái idle
    if (!emailRegex.test(cleanEmail)) {
      setEmailCheckStatus("idle");
      setEmailCheckMessage("");
      return;
    }

    if (cleanEmail.endsWith("@als.internal")) {
      setEmailCheckStatus("taken");
      setEmailCheckMessage("Không được sử dụng email nội bộ hệ thống (@als.internal)");
      return;
    }

    let isCancelled = false;
    setEmailCheckStatus("checking");

    const timeout = setTimeout(async () => {
      try {
        const res = await fetch("/api/auth/settings/check-email", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ email: cleanEmail }),
        });
        const data = await res.json();
        if (!isCancelled) {
          if (data.available) {
            setEmailCheckStatus("available");
            setEmailCheckMessage(data.message || "Email hợp lệ và có thể liên kết.");
          } else {
            setEmailCheckStatus("taken");
            setEmailCheckMessage(data.message || "Email này đã được liên kết với một tài khoản khác trong hệ thống.");
          }
        }
      } catch (e) {
        if (!isCancelled) {
          setEmailCheckStatus("idle");
        }
      }
    }, 400);

    return () => {
      isCancelled = true;
      clearTimeout(timeout);
    };
  }, [newEmail, isEditingEmail]);

  // Cooldown timer cho OTP email
  useEffect(() => {
    let timer: NodeJS.Timeout;
    if (emailCountdown > 0) {
      timer = setTimeout(() => setEmailCountdown((prev) => prev - 1), 1000);
    }
    return () => clearTimeout(timer);
  }, [emailCountdown]);

  // Cooldown timer cho OTP username
  useEffect(() => {
    let timer: NodeJS.Timeout;
    if (usernameCountdown > 0) {
      timer = setTimeout(() => setUsernameCountdown((prev) => prev - 1), 1000);
    }
    return () => clearTimeout(timer);
  }, [usernameCountdown]);

  // State for password
  const [isEditingPassword, setIsEditingPassword] = useState(false);
  const [currentPassword, setCurrentPassword] = useState("");
  const [newPassword, setNewPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [showCurrentPassword, setShowCurrentPassword] = useState(false);
  const [showNewPassword, setShowNewPassword] = useState(false);
  const [showConfirmPassword, setShowConfirmPassword] = useState(false);
  const [passwordLoading, setPasswordLoading] = useState(false);

  const handleUpdatePassword = async () => {
    if (!currentPassword || !newPassword || !confirmPassword) {
      showToast("error", "Vui lòng nhập đầy đủ các trường mật khẩu.");
      return;
    }
    if (newPassword.length < 6) {
      showToast("error", "Mật khẩu mới phải có ít nhất 6 ký tự.");
      return;
    }
    if (newPassword !== confirmPassword) {
      showToast("error", "Mật khẩu mới và xác nhận mật khẩu không khớp.");
      return;
    }

    setPasswordLoading(true);
    try {
      const res = await fetch("/api/auth/settings/update-password", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ currentPassword, newPassword, confirmPassword }),
      });
      const data = await res.json();
      if (res.ok) {
        showToast("success", "Đổi mật khẩu thành công!");
        setIsEditingPassword(false);
        setCurrentPassword("");
        setNewPassword("");
        setConfirmPassword("");
      } else {
        showToast("error", data.error || "Không thể đổi mật khẩu.");
      }
    } catch (err) {
      showToast("error", "Lỗi kết nối mạng.");
    } finally {
      setPasswordLoading(false);
    }
  };

  // Send OTP for Username Change
  const handleSendUsernameOtp = async () => {
    if (!currentContactEmail) {
      showToast("error", "Bạn cần cập nhật email trước khi đổi username.");
      return;
    }
    
    setUsernameLoading(true);
    try {
      const res = await fetch("/api/auth/settings/send-settings-otp", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ 
          email: currentContactEmail,
          purpose: "change_username"
        }),
      });
      const data = await res.json();
      if (res.ok) {
        setUsernameOtpSent(true);
        setUsernameCountdown(60);
        showToast("success", "Đã gửi mã xác thực đến email của bạn.");
      } else {
        showToast("error", data.error || "Không thể gửi OTP.");
      }
    } catch (err) {
      showToast("error", "Lỗi kết nối mạng.");
    } finally {
      setUsernameLoading(false);
    }
  };

  // Submit Username Change
  const handleUpdateUsername = async () => {
    if (!newUsername || !usernameOtp) return;
    
    setUsernameLoading(true);
    try {
      const res = await fetch("/api/auth/settings/update-username", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ 
          newUsername: newUsername.trim(), 
          otpCode: usernameOtp.trim(), 
          email: currentContactEmail 
        }),
      });
      const data = await res.json();
      if (res.ok) {
        showToast("success", "Đổi username thành công!");
        window.location.reload();
      } else {
        showToast("error", data.error || "Không thể đổi username.");
      }
    } catch (err) {
      showToast("error", "Lỗi kết nối mạng.");
    } finally {
      setUsernameLoading(false);
    }
  };

  // Send OTP for Email (Thêm mới lần đầu HOẶC Đổi email cũ)
  const handleSendEmailOtp = async () => {
    const targetEmail = currentContactEmail || newEmail.trim().toLowerCase();
    if (!targetEmail) {
      showToast("error", "Vui lòng nhập địa chỉ email.");
      return;
    }

    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(targetEmail)) {
      showToast("error", "Định dạng email không hợp lệ.");
      return;
    }

    if (targetEmail.endsWith("@als.internal")) {
      showToast("error", "Không được dùng email nội bộ hệ thống.");
      return;
    }

    if (emailCheckStatus === "taken") {
      showToast("error", emailCheckMessage || "Email này đã được liên kết với tài khoản khác.");
      return;
    }
    
    setEmailLoading(true);
    try {
      const res = await fetch("/api/auth/settings/send-settings-otp", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ 
          email: targetEmail,
          isNewEmail: !currentContactEmail,
          purpose: !currentContactEmail ? "link_new_email" : "change_email"
        }),
      });
      const data = await res.json();
      if (res.ok) {
        setEmailOtpSent(true);
        setEmailCountdown(60);
        showToast(
          "success", 
          !currentContactEmail 
            ? `Đã gửi mã xác thực 6 số đến ${targetEmail}. Vui lòng kiểm tra hộp thư.` 
            : `Đã gửi mã xác minh đến email hiện tại (${currentContactEmail}).`
        );
      } else {
        showToast("error", data.error || "Không thể gửi OTP.");
      }
    } catch (err) {
      showToast("error", "Lỗi kết nối mạng.");
    } finally {
      setEmailLoading(false);
    }
  };

  // Submit Email (Liên kết lần đầu hoặc Đổi email)
  const handleUpdateEmail = async () => {
    if (!newEmail.trim()) {
      showToast("error", "Vui lòng nhập địa chỉ email mới.");
      return;
    }
    if (!emailOtp.trim()) {
      showToast("error", "Vui lòng nhập mã xác thực (OTP).");
      return;
    }
    
    setEmailLoading(true);
    try {
      const res = await fetch("/api/auth/settings/update-email", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ 
          newEmail: newEmail.trim().toLowerCase(), 
          otpCode: emailOtp.trim(), 
          oldEmail: currentContactEmail 
        }),
      });
      const data = await res.json();
      if (res.ok) {
        showToast("success", data.message || "Cập nhật email thành công!");
        setIsEditingEmail(false);
        setNewEmail("");
        setEmailOtp("");
        setEmailOtpSent(false);
        window.location.reload();
      } else {
        showToast("error", data.error || "Không thể cập nhật email.");
      }
    } catch (err) {
      showToast("error", "Lỗi kết nối mạng.");
    } finally {
      setEmailLoading(false);
    }
  };
  // States cho Cấu hình Trình phát Audio & Trải nghiệm Học tập
  const [autoplayOnOpen, setAutoplayOnOpen] = useState(false);
  const [allowSkipQuiz3s, setAllowSkipQuiz3s] = useState(true);
  const [globalAutoReply, setGlobalAutoReply] = useState(false);

  useEffect(() => {
    try {
      const savedAutoplay = localStorage.getItem("als_autoplay_on_open");
      if (savedAutoplay !== null) setAutoplayOnOpen(JSON.parse(savedAutoplay));

      const savedSkip = localStorage.getItem("als_skip_quiz_global");
      if (savedSkip !== null) setAllowSkipQuiz3s(JSON.parse(savedSkip));

      const savedReply = localStorage.getItem("als_global_auto_reply");
      if (savedReply !== null) setGlobalAutoReply(JSON.parse(savedReply));
    } catch (e) {}
  }, []);

  const handleToggleAutoplay = (enabled: boolean) => {
    setAutoplayOnOpen(enabled);
    try {
      localStorage.setItem("als_autoplay_on_open", JSON.stringify(enabled));
      showToast(
        "info",
        enabled
          ? "🔊 Đã BẬT Tự động phát Audio khi vào trang chi tiết."
          : "⚪ Đã TẮT Tự động phát (Vào trang bài đọc audio sẽ KHÔNG tự phát)."
      );
    } catch (e) {}
  };

  const handleToggleSkip3s = (enabled: boolean) => {
    setAllowSkipQuiz3s(enabled);
    try {
      localStorage.setItem("als_skip_quiz_global", JSON.stringify(enabled));
      showToast(
        "info",
        enabled
          ? "⚡ Đã BẬT Tự động bỏ qua 3s khi tới mốc câu hỏi (Tối ưu người khiếm thị)."
          : "⚪ Đã TẮT Tự động bỏ qua 3s."
      );
    } catch (e) {}
  };

  const handleToggleAutoReply = async (enabled: boolean) => {
    setGlobalAutoReply(enabled);
    try {
      if (user?.id) {
        await fetch("/api/creator/auto-reply-config", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            creator_id: user.id,
            isAutoReplyEnabled: enabled,
            autoReplyMode: "ai_generated",
            delayMinutes: 2,
          }),
        });
      }
      showToast(
        "info",
        enabled
          ? "💬 Đã BẬT Tự động trả lời bình luận độc giả."
          : "⚪ Đã TẮT Tự động trả lời bình luận."
      );
    } catch (e) {}
  };

  return (
    <div className="space-y-6 mt-6">
      {/* 0. CÀI ĐẶT TRÌNH PHÁT AUDIO */}
      <div className="p-6 rounded-2xl border bg-white shadow-sm space-y-4" style={{ borderColor: "var(--border)" }}>
        <div>
          <h3 className="text-base font-extrabold text-gray-900 flex items-center gap-2">
            <Volume2 className="w-5 h-5 text-indigo-600" />
            Cài Đặt Trình Phát Audio
          </h3>
          <p className="text-xs text-gray-500 mt-1">
            Tùy chỉnh tính năng tự động phát âm thanh khi xem chi tiết bài học trên hệ thống.
          </p>
        </div>

        <div className="pt-1">
          {/* Tự động phát Audio khi mở trang */}
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 p-4 bg-gray-50/80 rounded-2xl border border-gray-100">
            <div className="space-y-0.5">
              <p className="text-sm font-bold text-gray-900 flex items-center gap-1.5">
                🔊 Tự Động Phát Audio Khi Mở Trang Chi Tiết
              </p>
              <p className="text-xs text-gray-500">
                Tắt tùy chọn này để âm thanh không tự động phát ngay khi bạn bấm vào xem bài đọc.
              </p>
            </div>

            <div className="flex items-center gap-2.5">
              <span className="text-xs font-bold text-gray-700 whitespace-nowrap">
                {autoplayOnOpen ? "🟢 Bật Tự Phát" : "⚪ Đã Tắt (Không tự phát)"}
              </span>
              <button
                type="button"
                onClick={() => handleToggleAutoplay(!autoplayOnOpen)}
                className={`relative inline-flex h-6 w-11 flex-shrink-0 cursor-pointer rounded-full border-2 border-transparent transition-colors duration-200 ease-in-out focus:outline-none ${
                  autoplayOnOpen ? "bg-emerald-500" : "bg-gray-300"
                }`}
                role="switch"
                aria-checked={autoplayOnOpen}
              >
                <span
                  aria-hidden="true"
                  className={`pointer-events-none inline-block h-5 w-5 transform rounded-full bg-white shadow ring-0 transition duration-200 ease-in-out ${
                    autoplayOnOpen ? "translate-x-5" : "translate-x-0"
                  }`}
                />
              </button>
            </div>
          </div>
        </div>

        <p className="text-[11px] text-gray-400 italic pt-1">
          💡 Lưu ý: Các tính năng như <strong>Trả lời bình luận tự động</strong> & <strong>Bỏ qua câu hỏi mốc 3s (Tối ưu người khiếm thị)</strong> được bật/tắt tùy biến linh hoạt theo từng bài Audio tại trang Studio Quản lý bài học.
        </p>
      </div>
      
      {/* 1. Đổi Username (Chỉ hiển thị nếu chưa đổi) */}
      {!profile?.username_changed && (
        <div className="p-6 rounded-xl border bg-white shadow-sm" style={{ borderColor: "var(--border)" }}>
          <h3 className="text-lg font-semibold flex items-center gap-2 mb-2">
            <Edit3 className="w-5 h-5 text-indigo-600" />
            Đổi Username (Chỉ được đổi 1 lần duy nhất)
          </h3>
          <p className="text-sm text-gray-500 mb-4">
            Ứng viên trúng tuyển có thể thay đổi username mặc định. Yêu cầu tài khoản phải có email để nhận mã OTP xác thực.
          </p>
          
          {!isEditingUsername ? (
            <button 
              onClick={() => setIsEditingUsername(true)}
              className="px-4 py-2 bg-indigo-50 text-indigo-700 rounded-lg text-sm font-semibold hover:bg-indigo-100 transition-colors"
            >
              Yêu cầu đổi Username
            </button>
          ) : (
            <div className="space-y-4 max-w-md bg-gray-50 p-4 rounded-lg border">
              {!currentContactEmail ? (
                <div className="text-red-600 text-sm flex gap-2 items-center">
                  <ShieldAlert className="w-4 h-4" />
                  Bạn cần thêm email ở phần bên dưới trước khi có thể đổi username.
                </div>
              ) : (
                <>
                  <div>
                    <label className="block text-sm font-medium text-gray-700 mb-1">Username mới</label>
                    <input 
                      type="text" 
                      value={newUsername} 
                      onChange={(e) => setNewUsername(e.target.value)}
                      placeholder="Nhập username mong muốn..."
                      className="w-full px-3 py-2 border rounded-lg focus:ring-2 focus:ring-indigo-500 outline-none"
                    />
                  </div>
                  
                  {!usernameOtpSent ? (
                    <button 
                      onClick={handleSendUsernameOtp}
                      disabled={!newUsername || usernameLoading}
                      className="w-full px-4 py-2 bg-indigo-600 text-white rounded-lg text-sm font-semibold hover:bg-indigo-700 disabled:opacity-50"
                    >
                      {usernameLoading ? <Loader2 className="w-4 h-4 animate-spin mx-auto" /> : `Gửi mã OTP về ${currentContactEmail}`}
                    </button>
                  ) : (
                    <>
                      <div>
                        <label className="block text-sm font-medium text-gray-700 mb-1">Mã xác thực (OTP)</label>
                        <input 
                          type="text" 
                          value={usernameOtp} 
                          onChange={(e) => setUsernameOtp(e.target.value)}
                          placeholder="Nhập mã 6 số từ email..."
                          className="w-full px-3 py-2 border rounded-lg focus:ring-2 focus:ring-indigo-500 outline-none text-center font-mono tracking-widest text-lg"
                        />
                      </div>
                      <div className="flex gap-2">
                        <button 
                          onClick={() => setIsEditingUsername(false)}
                          className="flex-1 px-4 py-2 bg-gray-200 text-gray-700 rounded-lg text-sm font-semibold hover:bg-gray-300"
                        >
                          Hủy
                        </button>
                        <button 
                          onClick={handleUpdateUsername}
                          disabled={!usernameOtp || usernameLoading}
                          className="flex-1 px-4 py-2 bg-green-600 text-white rounded-lg text-sm font-semibold hover:bg-green-700 disabled:opacity-50"
                        >
                          {usernameLoading ? <Loader2 className="w-4 h-4 animate-spin mx-auto" /> : "Xác nhận đổi"}
                        </button>
                      </div>
                    </>
                  )}
                </>
              )}
            </div>
          )}
        </div>
      )}

      {/* 2. Cập nhật/Thêm Email */}
      <div className="p-6 rounded-xl border bg-white shadow-sm" style={{ borderColor: "var(--border)" }}>
        <h3 className="text-lg font-semibold flex items-center gap-2 mb-2">
          <Mail className="w-5 h-5 text-indigo-600" />
          Email liên hệ (Mỗi tài khoản 1 email duy nhất)
        </h3>
        <p className="text-sm text-gray-500 mb-4">
          Email này dùng để nhận thông báo, mã xác thực và khôi phục tài khoản khi cần thiết.
        </p>

        <div className="flex items-center gap-2 mb-4">
          <div className="px-4 py-2 bg-gray-100 rounded-lg text-sm font-medium text-gray-700 w-full max-w-sm flex justify-between items-center">
            {currentContactEmail ? (
              <>
                <span className="font-semibold text-gray-900">{currentContactEmail}</span>
                <CheckCircle className="w-4 h-4 text-emerald-600" />
              </>
            ) : (
              <span className="text-gray-400 italic">Chưa có email nào được liên kết</span>
            )}
          </div>
          {!isEditingEmail && (
            <button 
              onClick={() => {
                setIsEditingEmail(true);
                setNewEmail("");
                setEmailOtp("");
                setEmailOtpSent(false);
                setEmailCheckStatus("idle");
                setEmailCheckMessage("");
              }}
              className="px-4 py-2 bg-indigo-50 text-indigo-700 rounded-lg text-sm font-semibold hover:bg-indigo-100 transition-colors"
            >
              {currentContactEmail ? "Đổi Email" : "Thêm Email"}
            </button>
          )}
        </div>

        {isEditingEmail && (
          <div className="space-y-4 max-w-md bg-gray-50 p-5 rounded-xl border border-gray-200">
            {/* Banner lưu ý bảo mật */}
            {!currentContactEmail ? (
              <div className="p-3 bg-amber-50 border border-amber-200 rounded-lg text-xs text-amber-800 flex gap-2 items-start">
                <AlertCircle className="w-4 h-4 text-amber-600 flex-shrink-0 mt-0.5" />
                <div>
                  <strong>Lưu ý xác thực:</strong> Hệ thống sẽ gửi mã OTP về địa chỉ email mới bạn vừa nhập. Bạn cần nhập mã xác nhận để hoàn tất liên kết, tránh việc nhập nhầm email.
                </div>
              </div>
            ) : (
              <div className="p-3 bg-indigo-50 border border-indigo-200 rounded-lg text-xs text-indigo-800 flex gap-2 items-start">
                <AlertCircle className="w-4 h-4 text-indigo-600 flex-shrink-0 mt-0.5" />
                <div>
                  Để đổi sang email mới, hệ thống sẽ gửi mã xác thực về địa chỉ email hiện tại (<strong>{currentContactEmail}</strong>).
                </div>
              </div>
            )}

            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">
                {currentContactEmail ? "Địa chỉ Email mới" : "Địa chỉ Email muốn liên kết"}
              </label>
              <div className="relative">
                <input 
                  type="email" 
                  value={newEmail} 
                  onChange={(e) => {
                    setNewEmail(e.target.value);
                    // Nếu chưa có email cũ và người dùng sửa lại email mới -> reset trạng thái OTP
                    if (!currentContactEmail && emailOtpSent) {
                      setEmailOtpSent(false);
                      setEmailOtp("");
                    }
                  }}
                  placeholder="vidu@gmail.com"
                  className={`w-full px-3 py-2 border rounded-lg outline-none text-sm transition-all duration-200 bg-white ${
                    emailCheckStatus === "taken" 
                      ? "border-red-500 ring-2 ring-red-100 pr-10" 
                      : emailCheckStatus === "available" 
                      ? "border-emerald-500 ring-2 ring-emerald-100 pr-10" 
                      : "border-gray-200 focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500"
                  }`}
                />

                {/* Biểu tượng trạng thái góc phải input */}
                <div className="absolute right-3 top-1/2 -translate-y-1/2">
                  {emailCheckStatus === "checking" && (
                    <Loader2 className="w-4 h-4 text-indigo-600 animate-spin" />
                  )}
                  {emailCheckStatus === "taken" && (
                    <ShieldAlert className="w-4 h-4 text-red-500" />
                  )}
                  {emailCheckStatus === "available" && (
                    <CheckCircle className="w-4 h-4 text-emerald-500" />
                  )}
                </div>
              </div>

              {/* Thông báo kiểm tra email theo thời gian thực */}
              {emailCheckStatus === "checking" && (
                <p className="flex items-center gap-1.5 text-xs text-indigo-600 font-medium mt-1.5 animate-pulse">
                  <span>Đang kiểm tra tính khả dụng của email...</span>
                </p>
              )}

              {emailCheckStatus === "taken" && (
                <div className="flex items-start gap-2 text-xs text-red-700 font-bold mt-2 bg-red-50 p-2.5 rounded-lg border border-red-200 animate-fade-in">
                  <ShieldAlert className="w-4 h-4 text-red-600 flex-shrink-0 mt-0.5" />
                  <div>
                    <span>{emailCheckMessage || "Email này đã được liên kết với một tài khoản khác trong hệ thống."}</span>
                    <p className="font-normal text-[11px] text-red-600 mt-0.5">Vui lòng sử dụng địa chỉ email cá nhân khác chưa đăng ký.</p>
                  </div>
                </div>
              )}

              {emailCheckStatus === "available" && (
                <p className="flex items-center gap-1.5 text-xs text-emerald-600 font-semibold mt-1.5 animate-fade-in">
                  <CheckCircle className="w-3.5 h-3.5 text-emerald-600 flex-shrink-0" />
                  <span>{emailCheckMessage || "Email hợp lệ và có thể liên kết."}</span>
                </p>
              )}
            </div>

            {/* Phần gửi & nhập mã OTP */}
            {!emailOtpSent ? (
              <button 
                type="button"
                onClick={handleSendEmailOtp}
                disabled={
                  !newEmail.trim() || 
                  emailLoading || 
                  emailCountdown > 0 || 
                  emailCheckStatus === "checking" || 
                  emailCheckStatus === "taken"
                }
                className="w-full px-4 py-2.5 bg-indigo-600 text-white rounded-lg text-sm font-semibold hover:bg-indigo-700 disabled:opacity-50 transition-colors flex items-center justify-center gap-2"
              >
                {emailLoading ? (
                  <Loader2 className="w-4 h-4 animate-spin" />
                ) : (
                  <>
                    <Send className="w-4 h-4" />
                    {!currentContactEmail 
                      ? (emailCountdown > 0 ? `Gửi lại sau (${emailCountdown}s)` : "Gửi mã xác thực về email mới")
                      : (emailCountdown > 0 ? `Gửi lại sau (${emailCountdown}s)` : `Gửi mã xác minh về ${currentContactEmail}`)}
                  </>
                )}
              </button>
            ) : (
              <div className="space-y-3 pt-1">
                <div>
                  <div className="flex justify-between items-center mb-1">
                    <label className="block text-sm font-medium text-gray-700">Mã xác thực (OTP 6 số)</label>
                    <span className="text-xs text-indigo-600 font-semibold truncate max-w-[200px]">
                      Gửi tới: {!currentContactEmail ? newEmail : currentContactEmail}
                    </span>
                  </div>
                  <input 
                    type="text" 
                    value={emailOtp} 
                    onChange={(e) => setEmailOtp(e.target.value)}
                    maxLength={6}
                    placeholder="123456"
                    className="w-full px-3 py-2.5 border rounded-lg focus:ring-2 focus:ring-indigo-500 outline-none text-center font-mono tracking-widest text-lg font-bold bg-white"
                  />
                </div>

                <div className="flex justify-between items-center text-xs text-gray-500 px-1">
                  <span>Chưa nhận được mã?</span>
                  {emailCountdown > 0 ? (
                    <span className="text-gray-400 font-medium">Gửi lại sau {emailCountdown}s</span>
                  ) : (
                    <button
                      type="button"
                      onClick={handleSendEmailOtp}
                      disabled={emailLoading || emailCheckStatus === "taken"}
                      className="text-indigo-600 hover:text-indigo-800 font-semibold flex items-center gap-1"
                    >
                      <RefreshCw className="w-3 h-3" /> Gửi lại mã OTP
                    </button>
                  )}
                </div>
              </div>
            )}

            <div className="flex gap-2 pt-2">
              <button 
                type="button"
                onClick={() => {
                  setIsEditingEmail(false);
                  setNewEmail("");
                  setEmailOtp("");
                  setEmailOtpSent(false);
                  setEmailCheckStatus("idle");
                  setEmailCheckMessage("");
                }}
                className="flex-1 px-4 py-2 bg-gray-200 text-gray-700 rounded-lg text-sm font-semibold hover:bg-gray-300 transition-colors"
              >
                Hủy
              </button>
              <button 
                type="button"
                onClick={handleUpdateEmail}
                disabled={!newEmail.trim() || !emailOtp.trim() || emailLoading || emailCheckStatus === "taken"}
                className="flex-1 px-4 py-2 bg-green-600 text-white rounded-lg text-sm font-semibold hover:bg-green-700 disabled:opacity-50 transition-colors flex items-center justify-center gap-1.5"
              >
                {emailLoading ? (
                  <Loader2 className="w-4 h-4 animate-spin" />
                ) : (
                  <>
                    <ShieldCheck className="w-4 h-4" />
                    {!currentContactEmail ? "Xác nhận & Thêm Email" : "Xác nhận Đổi Email"}
                  </>
                )}
              </button>
            </div>
          </div>
        )}
      </div>

      {/* 3. Đổi Mật Khẩu */}
      <div className="p-6 rounded-xl border bg-white shadow-sm" style={{ borderColor: "var(--border)" }}>
        <h3 className="text-lg font-semibold flex items-center gap-2 mb-2">
          <KeyRound className="w-5 h-5 text-indigo-600" />
          Mật khẩu tài khoản
        </h3>
        <p className="text-sm text-gray-500 mb-4">
          Thay đổi mật khẩu đăng nhập trực tiếp trên hệ thống để bảo mật tài khoản tốt hơn.
        </p>

        {!isEditingPassword ? (
          <button 
            onClick={() => setIsEditingPassword(true)}
            className="px-4 py-2 bg-indigo-50 text-indigo-700 rounded-lg text-sm font-semibold hover:bg-indigo-100 transition-colors flex items-center gap-2"
          >
            <Lock className="w-4 h-4" />
            Đổi mật khẩu
          </button>
        ) : (
          <div className="space-y-4 max-w-md bg-gray-50 p-4 rounded-xl border border-gray-200">
            {/* Mật khẩu hiện tại */}
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">Mật khẩu hiện tại</label>
              <div className="relative">
                <input 
                  type={showCurrentPassword ? "text" : "password"} 
                  value={currentPassword} 
                  onChange={(e) => setCurrentPassword(e.target.value)}
                  placeholder="Nhập mật khẩu hiện tại..."
                  className="w-full px-3 py-2 pr-10 border rounded-lg focus:ring-2 focus:ring-indigo-500 outline-none text-sm"
                />
                <button
                  type="button"
                  onClick={() => setShowCurrentPassword(!showCurrentPassword)}
                  className="absolute right-2.5 top-1/2 -translate-y-1/2 text-gray-400 hover:text-gray-600"
                >
                  {showCurrentPassword ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                </button>
              </div>
            </div>

            {/* Mật khẩu mới */}
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">Mật khẩu mới (Tối thiểu 6 ký tự)</label>
              <div className="relative">
                <input 
                  type={showNewPassword ? "text" : "password"} 
                  value={newPassword} 
                  onChange={(e) => setNewPassword(e.target.value)}
                  placeholder="Nhập mật khẩu mới..."
                  className="w-full px-3 py-2 pr-10 border rounded-lg focus:ring-2 focus:ring-indigo-500 outline-none text-sm"
                />
                <button
                  type="button"
                  onClick={() => setShowNewPassword(!showNewPassword)}
                  className="absolute right-2.5 top-1/2 -translate-y-1/2 text-gray-400 hover:text-gray-600"
                >
                  {showNewPassword ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                </button>
              </div>
            </div>

            {/* Xác nhận mật khẩu mới */}
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">Nhập lại mật khẩu mới</label>
              <div className="relative">
                <input 
                  type={showConfirmPassword ? "text" : "password"} 
                  value={confirmPassword} 
                  onChange={(e) => setConfirmPassword(e.target.value)}
                  placeholder="Xác nhận mật khẩu mới..."
                  className="w-full px-3 py-2 pr-10 border rounded-lg focus:ring-2 focus:ring-indigo-500 outline-none text-sm"
                />
                <button
                  type="button"
                  onClick={() => setShowConfirmPassword(!showConfirmPassword)}
                  className="absolute right-2.5 top-1/2 -translate-y-1/2 text-gray-400 hover:text-gray-600"
                >
                  {showConfirmPassword ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                </button>
              </div>
            </div>

            {/* Nút tác vụ */}
            <div className="flex gap-2 pt-2">
              <button 
                type="button"
                onClick={() => {
                  setIsEditingPassword(false);
                  setCurrentPassword("");
                  setNewPassword("");
                  setConfirmPassword("");
                }}
                className="flex-1 px-4 py-2 bg-gray-200 text-gray-700 rounded-lg text-sm font-semibold hover:bg-gray-300 transition-colors"
              >
                Hủy
              </button>
              <button 
                type="button"
                onClick={handleUpdatePassword}
                disabled={!currentPassword || !newPassword || !confirmPassword || passwordLoading}
                className="flex-1 px-4 py-2 bg-green-600 text-white rounded-lg text-sm font-semibold hover:bg-green-700 disabled:opacity-50 transition-colors flex items-center justify-center gap-1.5"
              >
                {passwordLoading ? (
                  <Loader2 className="w-4 h-4 animate-spin mx-auto" />
                ) : (
                  <>
                    <ShieldCheck className="w-4 h-4" />
                    Cập nhật mật khẩu
                  </>
                )}
              </button>
            </div>
          </div>
        )}
      </div>

    </div>
  );
}
