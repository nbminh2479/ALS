"use client";

import { useState, useEffect } from "react";
import { useToast } from "@/components/ui/Toast";
import { Loader2, Mail, Edit3, CheckCircle, ShieldAlert, Volume2, MessageSquare, Sliders } from "lucide-react";

export default function SettingsForms({ 
  user, 
  profile 
}: { 
  user: any; 
  profile: any;
}) {
  const { showToast } = useToast();
  
  const currentContactEmail = profile?.contact_email || user?.email;
  
  // State for username
  const [isEditingUsername, setIsEditingUsername] = useState(false);
  const [newUsername, setNewUsername] = useState("");
  const [usernameOtp, setUsernameOtp] = useState("");
  const [usernameOtpSent, setUsernameOtpSent] = useState(false);
  const [usernameLoading, setUsernameLoading] = useState(false);

  // State for email
  const [isEditingEmail, setIsEditingEmail] = useState(false);
  const [newEmail, setNewEmail] = useState("");
  const [emailOtp, setEmailOtp] = useState("");
  const [emailOtpSent, setEmailOtpSent] = useState(false);
  const [emailLoading, setEmailLoading] = useState(false);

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
        body: JSON.stringify({ email: currentContactEmail }),
      });
      const data = await res.json();
      if (res.ok) {
        setUsernameOtpSent(true);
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
          newUsername, 
          otpCode: usernameOtp, 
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

  // Send OTP for Email Change
  const handleSendEmailOtp = async () => {
    if (!currentContactEmail) return;
    
    setEmailLoading(true);
    try {
      const res = await fetch("/api/auth/settings/send-settings-otp", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email: currentContactEmail }),
      });
      const data = await res.json();
      if (res.ok) {
        setEmailOtpSent(true);
        showToast("success", "Đã gửi mã xác thực đến email cũ của bạn.");
      } else {
        showToast("error", data.error || "Không thể gửi OTP.");
      }
    } catch (err) {
      showToast("error", "Lỗi kết nối mạng.");
    } finally {
      setEmailLoading(false);
    }
  };

  // Submit Email Change
  const handleUpdateEmail = async () => {
    if (!newEmail) return;
    if (currentContactEmail && !emailOtp) {
      showToast("error", "Vui lòng nhập mã OTP từ email cũ.");
      return;
    }
    
    setEmailLoading(true);
    try {
      const res = await fetch("/api/auth/settings/update-email", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ 
          newEmail, 
          otpCode: emailOtp, 
          oldEmail: currentContactEmail 
        }),
      });
      const data = await res.json();
      if (res.ok) {
        showToast("success", "Cập nhật email thành công!");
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
          Email này dùng để nhận thông báo, mã xác thực và khôi phục tài khoản.
        </p>

        <div className="flex items-center gap-2 mb-4">
          <div className="px-4 py-2 bg-gray-100 rounded-lg text-sm font-medium text-gray-700 w-full max-w-sm flex justify-between items-center">
            {currentContactEmail ? (
              <>
                <span>{currentContactEmail}</span>
                <CheckCircle className="w-4 h-4 text-green-600" />
              </>
            ) : (
              <span className="text-gray-400 italic">Chưa có email nào được liên kết</span>
            )}
          </div>
          {!isEditingEmail && (
            <button 
              onClick={() => setIsEditingEmail(true)}
              className="px-4 py-2 bg-indigo-50 text-indigo-700 rounded-lg text-sm font-semibold hover:bg-indigo-100 transition-colors"
            >
              {currentContactEmail ? "Đổi Email" : "Thêm Email"}
            </button>
          )}
        </div>

        {isEditingEmail && (
          <div className="space-y-4 max-w-md bg-gray-50 p-4 rounded-lg border">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">Email mới</label>
              <input 
                type="email" 
                value={newEmail} 
                onChange={(e) => setNewEmail(e.target.value)}
                placeholder="Nhập email mới..."
                className="w-full px-3 py-2 border rounded-lg focus:ring-2 focus:ring-indigo-500 outline-none"
              />
            </div>

            {/* Nếu đã có email cũ thì bắt buộc xác minh bằng OTP */}
            {currentContactEmail ? (
              <>
                {!emailOtpSent ? (
                  <button 
                    onClick={handleSendEmailOtp}
                    disabled={!newEmail || emailLoading}
                    className="w-full px-4 py-2 bg-indigo-600 text-white rounded-lg text-sm font-semibold hover:bg-indigo-700 disabled:opacity-50"
                  >
                    {emailLoading ? <Loader2 className="w-4 h-4 animate-spin mx-auto" /> : `Gửi mã xác minh về ${currentContactEmail}`}
                  </button>
                ) : (
                  <>
                    <div>
                      <label className="block text-sm font-medium text-gray-700 mb-1">Mã xác thực (OTP)</label>
                      <input 
                        type="text" 
                        value={emailOtp} 
                        onChange={(e) => setEmailOtp(e.target.value)}
                        placeholder="Nhập mã 6 số từ email cũ..."
                        className="w-full px-3 py-2 border rounded-lg focus:ring-2 focus:ring-indigo-500 outline-none text-center font-mono tracking-widest text-lg"
                      />
                    </div>
                  </>
                )}
              </>
            ) : null}

            <div className="flex gap-2 mt-4">
              <button 
                onClick={() => setIsEditingEmail(false)}
                className="flex-1 px-4 py-2 bg-gray-200 text-gray-700 rounded-lg text-sm font-semibold hover:bg-gray-300"
              >
                Hủy
              </button>
              <button 
                onClick={handleUpdateEmail}
                disabled={(!currentContactEmail ? !newEmail : (!emailOtp || !newEmail)) || emailLoading}
                className="flex-1 px-4 py-2 bg-green-600 text-white rounded-lg text-sm font-semibold hover:bg-green-700 disabled:opacity-50"
              >
                {emailLoading ? <Loader2 className="w-4 h-4 animate-spin mx-auto" /> : "Lưu Email"}
              </button>
            </div>
          </div>
        )}
      </div>

    </div>
  );
}
