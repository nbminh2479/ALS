"use client";

import { useState } from "react";
import Link from "next/link";
import { KeyRound, Loader2, Eye, EyeOff, CheckCircle } from "lucide-react";
import { resetPasswordAction } from "@/app/actions/auth";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang Đặt lại mật khẩu mới — truy cập sau khi bấm link xác thực từ email
 */
export default function ResetPasswordPage() {
  const [showPassword, setShowPassword] = useState(false);
  const [showConfirmPassword, setShowConfirmPassword] = useState(false);
  const [loading, setLoading] = useState(false);
  const [success, setSuccess] = useState(false);
  const [error, setError] = useState("");
  const { showToast } = useToast();

  async function handleSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setLoading(true);
    setError("");

    const formData = new FormData(e.currentTarget);
    const password = formData.get("password") as string;
    const confirmPassword = formData.get("confirmPassword") as string;

    if (!password || password.length < 6) {
      setError("Mật khẩu mới phải có tối thiểu 6 ký tự");
      setLoading(false);
      return;
    }

    if (password !== confirmPassword) {
      setError("Mật khẩu xác nhận không khớp");
      setLoading(false);
      return;
    }

    const result = await resetPasswordAction(formData);

    if (result?.error) {
      setError(result.error);
    } else {
      setSuccess(true);
      showToast("success", result?.message || "Đặt lại mật khẩu thành công!");
    }
    setLoading(false);
  }

  if (success) {
    return (
      <div className="text-center py-4">
        <div
          className="inline-flex items-center justify-center w-16 h-16 rounded-full mb-4 animate-bounce"
          style={{ background: "rgba(16, 185, 129, 0.1)", color: "#10b981" }}
        >
          <CheckCircle className="w-8 h-8" />
        </div>
        <h2 className="text-2xl font-bold text-gray-900 mb-2">Đổi mật khẩu thành công!</h2>
        <p className="text-sm text-gray-500 mb-6">
          Mật khẩu tài khoản của bạn đã được cập nhật an toàn. Vui lòng đăng nhập lại bằng mật khẩu mới.
        </p>
        <Link
          href="/login"
          className="inline-flex items-center justify-center gap-2 w-full px-4 py-3 rounded-xl text-white font-semibold text-sm transition-all shadow-md"
          style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}
        >
          Quay về trang đăng nhập →
        </Link>
      </div>
    );
  }

  return (
    <div>
      <h2 className="text-2xl font-bold text-center text-gray-900 mb-2">Đặt lại mật khẩu mới</h2>
      <p className="text-sm text-gray-500 text-center mb-6">
        Vui lòng tạo mật khẩu mới an toàn cho tài khoản của bạn
      </p>

      {error && (
        <div
          className="mb-4 p-3 rounded-lg text-sm font-medium animate-fade-in"
          style={{ background: "var(--danger-light)", color: "#991b1b", border: "1px solid #fecaca" }}
        >
          {error}
        </div>
      )}

      <form onSubmit={handleSubmit} className="space-y-4">
        <div>
          <label htmlFor="reset-password" className="block text-sm font-medium text-gray-700 mb-1.5">
            Mật khẩu mới
          </label>
          <div className="relative">
            <input
              id="reset-password"
              name="password"
              type={showPassword ? "text" : "password"}
              required
              minLength={6}
              placeholder="Tối thiểu 6 ký tự"
              className="w-full px-4 py-3 pr-10 rounded-xl border border-gray-200 bg-gray-50 text-gray-900 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all placeholder:text-gray-400"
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

        <div>
          <label htmlFor="reset-confirm-password" className="block text-sm font-medium text-gray-700 mb-1.5">
            Xác nhận mật khẩu mới
          </label>
          <div className="relative">
            <input
              id="reset-confirm-password"
              name="confirmPassword"
              type={showConfirmPassword ? "text" : "password"}
              required
              minLength={6}
              placeholder="Nhập lại mật khẩu mới"
              className="w-full px-4 py-3 pr-10 rounded-xl border border-gray-200 bg-gray-50 text-gray-900 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all placeholder:text-gray-400"
            />
            <button
              type="button"
              onClick={() => setShowConfirmPassword(!showConfirmPassword)}
              className="absolute right-3 top-1/2 -translate-y-1/2 text-gray-400 hover:text-gray-600 transition-colors"
            >
              {showConfirmPassword ? <EyeOff className="w-5 h-5" /> : <Eye className="w-5 h-5" />}
            </button>
          </div>
        </div>

        <button
          type="submit"
          disabled={loading}
          className="w-full flex items-center justify-center gap-2 px-4 py-3 rounded-xl text-white font-semibold text-sm transition-all disabled:opacity-60"
          style={{
            background: loading ? "#94a3b8" : "linear-gradient(135deg, #6366f1, #4f46e5)",
            boxShadow: loading ? "none" : "0 4px 14px rgba(99, 102, 241, 0.4)",
          }}
        >
          {loading ? <Loader2 className="w-5 h-5 animate-spin" /> : <KeyRound className="w-5 h-5" />}
          {loading ? "Đang xử lý..." : "Cập nhật mật khẩu mới"}
        </button>
      </form>

      <p className="mt-6 text-center text-sm text-gray-500">
        <Link href="/login" className="text-indigo-600 hover:text-indigo-700 font-semibold transition-colors">
          ← Quay lại trang đăng nhập
        </Link>
      </p>
    </div>
  );
}
