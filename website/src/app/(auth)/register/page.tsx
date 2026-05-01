"use client";

import { useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { Eye, EyeOff, UserPlus, Loader2, Check, X } from "lucide-react";
import { registerAction } from "@/app/actions/auth";
import { useToast } from "@/components/ui/Toast";
import { useAnime } from "@/hooks/useAnime";

/** Kiểm tra các tiêu chí mật khẩu chuẩn quốc tế */
function getPasswordChecks(password: string) {
  return [
    { label: "Ít nhất 8 ký tự", ok: password.length >= 8 },
    { label: "Có chữ hoa (A-Z)", ok: /[A-Z]/.test(password) },
    { label: "Có chữ thường (a-z)", ok: /[a-z]/.test(password) },
    { label: "Có số (0-9)", ok: /[0-9]/.test(password) },
    { label: "Có ký tự đặc biệt (!@#$...)", ok: /[^a-zA-Z0-9]/.test(password) },
  ];
}

export default function RegisterPage() {
  const [showPassword, setShowPassword] = useState(false);
  const [password, setPassword] = useState("");
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const router = useRouter();
  const { showToast } = useToast();
  
  // Áp dụng animation trượt tuần tự cho form đăng ký
  const { containerRef } = useAnime<HTMLDivElement>({ type: "stagger-fade-up", staggerDelay: 100 });

  const checks = getPasswordChecks(password);
  const allChecksPass = checks.every((c) => c.ok);

  async function handleSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setLoading(true);
    setError("");

    const formData = new FormData(e.currentTarget);
    const confirmPassword = formData.get("confirmPassword") as string;

    // Kiểm tra mật khẩu xác nhận
    if (formData.get("password") !== confirmPassword) {
      setError("Mật khẩu xác nhận không khớp");
      setLoading(false);
      return;
    }

    if (!allChecksPass) {
      setError("Mật khẩu chưa đáp ứng đủ yêu cầu bảo mật");
      setLoading(false);
      return;
    }

    const result = await registerAction(formData);

    if (result?.error) {
      setError(result.error);
      setLoading(false);
    } else if (result?.success) {
      showToast("success", result.message || "Đăng ký thành công!");
      router.push("/verify-email?email=" + encodeURIComponent(formData.get("email") as string));
    }
  }

  return (
    <div ref={containerRef}>
      <h2 className="text-2xl font-bold text-center text-gray-900 mb-2">Đăng ký tài khoản</h2>
      <p className="text-sm text-gray-500 text-center mb-6">Tạo tài khoản để truy cập hệ thống</p>

      {error && (
        <div className="mb-4 p-3 rounded-lg text-sm font-medium animate-fade-in"
          style={{ background: "var(--danger-light)", color: "#991b1b", border: "1px solid #fecaca" }}>
          {error}
        </div>
      )}

      <form onSubmit={handleSubmit} className="space-y-4">
        {/* Email */}
        <div>
          <label htmlFor="reg-email" className="block text-sm font-medium text-gray-700 mb-1.5">Email</label>
          <input id="reg-email" name="email" type="email" required placeholder="email@example.com"
            className="w-full px-4 py-3 rounded-xl border border-gray-200 bg-gray-50 text-gray-900 text-sm
              focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all placeholder:text-gray-400" />
        </div>

        {/* Username */}
        <div>
          <label htmlFor="reg-username" className="block text-sm font-medium text-gray-700 mb-1.5">Username</label>
          <input id="reg-username" name="username" type="text" required placeholder="username123"
            pattern="^[a-zA-Z0-9_]+$" minLength={3} maxLength={30}
            className="w-full px-4 py-3 rounded-xl border border-gray-200 bg-gray-50 text-gray-900 text-sm
              focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all placeholder:text-gray-400" />
          <p className="text-xs text-gray-400 mt-1">Chỉ chứa chữ cái, số và dấu gạch dưới</p>
        </div>

        {/* Mật khẩu */}
        <div>
          <label htmlFor="reg-password" className="block text-sm font-medium text-gray-700 mb-1.5">Mật khẩu</label>
          <div className="relative">
            <input id="reg-password" name="password" type={showPassword ? "text" : "password"} required
              value={password} onChange={(e) => setPassword(e.target.value)} placeholder="••••••••"
              className="w-full px-4 py-3 pr-12 rounded-xl border border-gray-200 bg-gray-50 text-gray-900 text-sm
                focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all placeholder:text-gray-400" />
            <button type="button" onClick={() => setShowPassword(!showPassword)}
              className="absolute right-3 top-1/2 -translate-y-1/2 text-gray-400 hover:text-gray-600 transition-colors">
              {showPassword ? <EyeOff className="w-5 h-5" /> : <Eye className="w-5 h-5" />}
            </button>
          </div>
          {/* Checklist mật khẩu */}
          {password.length > 0 && (
            <div className="mt-2 space-y-1 animate-fade-in">
              {checks.map((c) => (
                <div key={c.label} className="flex items-center gap-2 text-xs">
                  {c.ok ? <Check className="w-3.5 h-3.5 text-green-500" /> : <X className="w-3.5 h-3.5 text-red-400" />}
                  <span className={c.ok ? "text-green-600" : "text-gray-400"}>{c.label}</span>
                </div>
              ))}
            </div>
          )}
        </div>

        {/* Xác nhận mật khẩu */}
        <div>
          <label htmlFor="reg-confirm" className="block text-sm font-medium text-gray-700 mb-1.5">Xác nhận mật khẩu</label>
          <input id="reg-confirm" name="confirmPassword" type="password" required placeholder="••••••••"
            className="w-full px-4 py-3 rounded-xl border border-gray-200 bg-gray-50 text-gray-900 text-sm
              focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all placeholder:text-gray-400" />
        </div>

        {/* Nút đăng ký */}
        <button type="submit" disabled={loading}
          className="w-full flex items-center justify-center gap-2 px-4 py-3 rounded-xl text-white font-semibold text-sm
            transition-all disabled:opacity-60 disabled:cursor-not-allowed"
          style={{
            background: loading ? "#94a3b8" : "linear-gradient(135deg, #6366f1, #4f46e5)",
            boxShadow: loading ? "none" : "0 4px 14px rgba(99, 102, 241, 0.4)",
          }}>
          {loading ? <Loader2 className="w-5 h-5 animate-spin" /> : <UserPlus className="w-5 h-5" />}
          {loading ? "Đang đăng ký..." : "Đăng ký"}
        </button>
      </form>

      <p className="mt-6 text-center text-sm text-gray-500">
        Đã có tài khoản?{" "}
        <Link href="/login" className="text-indigo-600 hover:text-indigo-700 font-semibold transition-colors">Đăng nhập</Link>
      </p>
    </div>
  );
}
