"use client";

import { useState } from "react";
import Link from "next/link";
import { KeyRound, Loader2 } from "lucide-react";
import { forgotPasswordAction } from "@/app/actions/auth";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang quên mật khẩu — gửi link reset qua email
 */
export default function ForgotPasswordPage() {
  const [loading, setLoading] = useState(false);
  const [sent, setSent] = useState(false);
  const [error, setError] = useState("");
  const { showToast } = useToast();

  async function handleSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setLoading(true);
    setError("");

    const formData = new FormData(e.currentTarget);
    const result = await forgotPasswordAction(formData);

    if (result?.error) {
      setError(result.error);
    } else {
      setSent(true);
      showToast("success", result?.message || "Đã gửi link đặt lại mật khẩu!");
    }
    setLoading(false);
  }

  if (sent) {
    return (
      <div className="text-center">
        <div className="inline-flex items-center justify-center w-16 h-16 rounded-full mb-4"
          style={{ background: "var(--success-light)" }}>
          <KeyRound className="w-8 h-8" style={{ color: "var(--success)" }} />
        </div>
        <h2 className="text-2xl font-bold text-gray-900 mb-2">Kiểm tra email</h2>
        <p className="text-sm text-gray-500 mb-6">
          Nếu email tồn tại trong hệ thống, bạn sẽ nhận được link đặt lại mật khẩu.
        </p>
        <Link href="/login"
          className="inline-flex items-center gap-2 text-sm text-indigo-600 hover:text-indigo-700 font-semibold transition-colors">
          ← Quay lại đăng nhập
        </Link>
      </div>
    );
  }

  return (
    <div>
      <h2 className="text-2xl font-bold text-center text-gray-900 mb-2">Quên mật khẩu</h2>
      <p className="text-sm text-gray-500 text-center mb-6">
        Nhập email để nhận link đặt lại mật khẩu
      </p>

      {error && (
        <div className="mb-4 p-3 rounded-lg text-sm font-medium animate-fade-in"
          style={{ background: "var(--danger-light)", color: "#991b1b", border: "1px solid #fecaca" }}>
          {error}
        </div>
      )}

      <form onSubmit={handleSubmit} className="space-y-4">
        <div>
          <label htmlFor="forgot-email" className="block text-sm font-medium text-gray-700 mb-1.5">Email</label>
          <input id="forgot-email" name="email" type="email" required placeholder="email@example.com"
            className="w-full px-4 py-3 rounded-xl border border-gray-200 bg-gray-50 text-gray-900 text-sm
              focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all placeholder:text-gray-400" />
        </div>

        <button type="submit" disabled={loading}
          className="w-full flex items-center justify-center gap-2 px-4 py-3 rounded-xl text-white font-semibold text-sm transition-all disabled:opacity-60"
          style={{
            background: loading ? "#94a3b8" : "linear-gradient(135deg, #6366f1, #4f46e5)",
            boxShadow: loading ? "none" : "0 4px 14px rgba(99, 102, 241, 0.4)",
          }}>
          {loading ? <Loader2 className="w-5 h-5 animate-spin" /> : <KeyRound className="w-5 h-5" />}
          {loading ? "Đang gửi..." : "Gửi link đặt lại"}
        </button>
      </form>

      <p className="mt-6 text-center text-sm text-gray-500">
        <Link href="/login" className="text-indigo-600 hover:text-indigo-700 font-semibold transition-colors">
          ← Quay lại đăng nhập
        </Link>
      </p>
    </div>
  );
}
