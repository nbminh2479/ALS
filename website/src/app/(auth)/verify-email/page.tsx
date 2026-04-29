"use client";

import { useState, Suspense } from "react";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { Mail, RefreshCw, Loader2 } from "lucide-react";
import { resendVerificationAction } from "@/app/actions/auth";
import { useToast } from "@/components/ui/Toast";

/**
 * Nội dung trang xác thực email — cần Suspense vì dùng useSearchParams
 */
function VerifyEmailContent() {
  const searchParams = useSearchParams();
  const email = searchParams.get("email") || "";
  const [loading, setLoading] = useState(false);
  const [sent, setSent] = useState(false);
  const { showToast } = useToast();

  async function handleResend() {
    setLoading(true);
    const formData = new FormData();
    formData.set("email", email);
    const result = await resendVerificationAction(formData);
    setLoading(false);

    if (result?.error) {
      showToast("error", result.error);
    } else {
      setSent(true);
      showToast("success", "Đã gửi lại mã xác thực!");
      setTimeout(() => setSent(false), 60000);
    }
  }

  return (
    <div className="text-center">
      <div className="inline-flex items-center justify-center w-16 h-16 rounded-full mb-4"
        style={{ background: "var(--primary-50)" }}>
        <Mail className="w-8 h-8" style={{ color: "var(--primary)" }} />
      </div>

      <h2 className="text-2xl font-bold text-gray-900 mb-2">Xác thực email</h2>
      <p className="text-sm text-gray-500 mb-2">Chúng tôi đã gửi đường xác thực đến</p>
      {email && <p className="text-sm font-semibold text-indigo-600 mb-6">{email}</p>}

      <div className="p-4 rounded-xl mb-6 text-sm text-gray-600" style={{ background: "var(--info-light)" }}>
        <p>Kiểm tra hộp thư đến (và thư rác) để nhấn vào link xác thực.</p>
        <p className="mt-1 text-xs text-gray-400">Link có hiệu lực trong 15 phút.</p>
      </div>

      <button onClick={handleResend} disabled={loading || sent}
        className="w-full flex items-center justify-center gap-2 px-4 py-3 rounded-xl border-2 border-indigo-200 text-indigo-600 font-semibold text-sm
          hover:bg-indigo-50 transition-all disabled:opacity-50 disabled:cursor-not-allowed mb-4">
        {loading ? <Loader2 className="w-5 h-5 animate-spin" /> : <RefreshCw className="w-5 h-5" />}
        {sent ? "Đã gửi — chờ 60s" : loading ? "Đang gửi..." : "Gửi lại mã xác thực"}
      </button>

      <Link href="/login" className="text-sm text-gray-500 hover:text-indigo-600 transition-colors">
        ← Quay lại đăng nhập
      </Link>
    </div>
  );
}

/**
 * Trang xác thực email — wrapped in Suspense (required for useSearchParams)
 */
export default function VerifyEmailPage() {
  return (
    <Suspense fallback={
      <div className="text-center py-8">
        <Loader2 className="w-8 h-8 animate-spin text-gray-400 mx-auto" />
      </div>
    }>
      <VerifyEmailContent />
    </Suspense>
  );
}
