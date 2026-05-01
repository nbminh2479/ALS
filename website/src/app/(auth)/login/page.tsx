"use client";

import { useState, Suspense } from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { Eye, EyeOff, LogIn, Loader2, CheckCircle } from "lucide-react";
import { loginAction } from "@/app/actions/auth";
import { useToast } from "@/components/ui/Toast";
import { useAnime } from "@/hooks/useAnime";

/** Banner thông báo từ URL params */
function AuthBanner() {
  const searchParams = useSearchParams();
  const verified = searchParams.get("verified");
  const callbackError = searchParams.get("error");

  if (verified === "true") {
    return (
      <div className="mb-4 p-3 rounded-lg text-sm font-medium flex items-center gap-2"
        style={{ background: "#dcfce7", color: "#166534", border: "1px solid #bbf7d0" }}>
        <CheckCircle className="w-4 h-4 flex-shrink-0" />
        Xác thực tài khoản thành công! Bạn có thể đăng nhập ngay.
      </div>
    );
  }
  if (callbackError) {
    return (
      <div className="mb-4 p-3 rounded-lg text-sm font-medium"
        style={{ background: "var(--danger-light)", color: "#991b1b", border: "1px solid #fecaca" }}>
        Xác thực thất bại. Vui lòng thử lại hoặc yêu cầu gửi lại link.
      </div>
    );
  }
  return null;
}

/**
 * Trang đăng nhập — form email/username + password
 * Hiện thông báo xác thực thành công khi redirect từ callback
 */
export default function LoginPage() {
  const [showPassword, setShowPassword] = useState(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const router = useRouter();
  const { showToast } = useToast();
  
  // Áp dụng animation trượt tuần tự cho form đăng nhập
  const { containerRef } = useAnime<HTMLDivElement>({ type: "stagger-fade-up", staggerDelay: 100 });

  async function handleSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setLoading(true);
    setError("");

    const formData = new FormData(e.currentTarget);
    const result = await loginAction(formData);

    if (result?.error) {
      setError(result.error);
      setLoading(false);
    } else {
      showToast("success", "Đăng nhập thành công!");
    }
  }

  return (
    <div ref={containerRef}>
      <h2 className="text-2xl font-bold text-center text-gray-900 mb-2">
        Đăng nhập
      </h2>
      <p className="text-sm text-gray-500 text-center mb-6">
        Nhập thông tin để truy cập hệ thống quản lý
      </p>

      {/* Thông báo từ URL (verified, error) */}
      <Suspense fallback={null}>
        <AuthBanner />
      </Suspense>

      {/* Thông báo lỗi form */}
      {error && (
        <div className="mb-4 p-3 rounded-lg text-sm font-medium animate-fade-in"
          style={{ background: "var(--danger-light)", color: "#991b1b", border: "1px solid #fecaca" }}
        >
          {error}
        </div>
      )}

      <form onSubmit={handleSubmit} className="space-y-4">
        {/* Email hoặc Username */}
        <div>
          <label htmlFor="login-identifier" className="block text-sm font-medium text-gray-700 mb-1.5">
            Email hoặc Username
          </label>
          <input
            id="login-identifier"
            name="identifier"
            type="text"
            required
            placeholder="email@example.com hoặc username"
            className="w-full px-4 py-3 rounded-xl border border-gray-200 bg-gray-50 text-gray-900 text-sm
              focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent
              transition-all placeholder:text-gray-400"
          />
        </div>

        {/* Mật khẩu */}
        <div>
          <label htmlFor="login-password" className="block text-sm font-medium text-gray-700 mb-1.5">
            Mật khẩu
          </label>
          <div className="relative">
            <input
              id="login-password"
              name="password"
              type={showPassword ? "text" : "password"}
              required
              placeholder="••••••••"
              className="w-full px-4 py-3 pr-12 rounded-xl border border-gray-200 bg-gray-50 text-gray-900 text-sm
                focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent
                transition-all placeholder:text-gray-400"
            />
            <button
              type="button"
              onClick={() => setShowPassword(!showPassword)}
              className="absolute right-3 top-1/2 -translate-y-1/2 text-gray-400 hover:text-gray-600 transition-colors"
            >
              {showPassword ? <EyeOff className="w-5 h-5" /> : <Eye className="w-5 h-5" />}
            </button>
          </div>
        </div>

        {/* Link quên mật khẩu */}
        <div className="flex justify-end">
          <Link href="/forgot-password" className="text-sm text-indigo-600 hover:text-indigo-700 font-medium transition-colors">
            Quên mật khẩu?
          </Link>
        </div>

        {/* Nút đăng nhập */}
        <button
          type="submit"
          disabled={loading}
          className="w-full flex items-center justify-center gap-2 px-4 py-3 rounded-xl text-white font-semibold text-sm
            transition-all disabled:opacity-60 disabled:cursor-not-allowed"
          style={{
            background: loading ? "#94a3b8" : "linear-gradient(135deg, #6366f1, #4f46e5)",
            boxShadow: loading ? "none" : "0 4px 14px rgba(99, 102, 241, 0.4)",
          }}
        >
          {loading ? (
            <Loader2 className="w-5 h-5 animate-spin" />
          ) : (
            <LogIn className="w-5 h-5" />
          )}
          {loading ? "Đang đăng nhập..." : "Đăng nhập"}
        </button>
      </form>

      {/* Link đăng ký */}
      <p className="mt-6 text-center text-sm text-gray-600 leading-relaxed">
        Chưa có tài khoản?{" "}
        <Link href="/register" className="text-indigo-600 hover:text-indigo-700 font-bold transition-colors underline decoration-2 underline-offset-2">
          Đăng ký ngay
        </Link>
        {" "}để trở thành cộng tác viên hợp tác với chúng tôi
      </p>
    </div>
  );
}
