"use client";

import { useState, Suspense } from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { Eye, EyeOff, LogIn, Loader2, CheckCircle, Activity } from "lucide-react";
import { createClient } from "@/lib/supabase/client";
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
        style={{ background: "rgba(16, 185, 129, 0.1)", color: "#34d399", border: "1px solid rgba(52, 211, 153, 0.2)" }}>
        <CheckCircle className="w-4 h-4 flex-shrink-0" />
        Xác thực tài khoản thành công! Bạn có thể đăng nhập ngay.
      </div>
    );
  }
  if (callbackError) {
    return (
      <div className="mb-4 p-3 rounded-lg text-sm font-medium"
        style={{ background: "rgba(239, 68, 68, 0.1)", color: "#f87171", border: "1px solid rgba(248, 113, 113, 0.2)" }}>
        Xác thực thất bại. Vui lòng thử lại hoặc yêu cầu gửi lại link.
      </div>
    );
  }
  return null;
}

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
    const identifier = (formData.get("identifier") as string)?.trim();
    const password = formData.get("password") as string;

    if (!identifier || !password) {
      setError("Vui lòng nhập email/username và mật khẩu.");
      setLoading(false);
      return;
    }

    try {
      let email = identifier;
      // 1. Nếu dùng Username, tra cứu Email siêu tốc qua API
      if (!identifier.includes("@")) {
        const res = await fetch(`/api/auth/lookup-email?username=${encodeURIComponent(identifier)}`);
        const json = await res.json();
        if (json.error) {
          setError(json.error);
          setLoading(false);
          return;
        }
        email = json.email;
      }

      // 2. Client-side direct Supabase Sign In (Tốc độ tối đa < 150ms, 0 Cold Start)
      const supabase = createClient();
      const { data: signInData, error: authError } = await supabase.auth.signInWithPassword({
        email,
        password,
      });

      if (authError) {
        if (authError.message.includes("Invalid login credentials")) {
          setError("Email/username hoặc mật khẩu không đúng.");
        } else if (authError.message.includes("Email not confirmed")) {
          setError("Email chưa được xác thực. Vui lòng kiểm tra hộp thư.");
        } else {
          setError(authError.message);
        }
        setLoading(false);
        return;
      }

      // 3. Kiểm tra trạng thái tài khoản có bị khóa không
      if (signInData?.user) {
        const { data: profile } = await supabase
          .from("profiles")
          .select("is_active")
          .eq("id", signInData.user.id)
          .maybeSingle();

        if (profile && !profile.is_active) {
          await supabase.auth.signOut();
          setError("Tài khoản của bạn đã bị vô hiệu hóa. Vui lòng liên hệ quản trị viên.");
          setLoading(false);
          return;
        }
      }

      // 4. Đăng nhập thành công -> Chuyển hướng siêu tốc
      showToast("success", "Đăng nhập thành công!");
      router.push("/overview");
      router.refresh();
    } catch (err: any) {
      setError(err.message || "Lỗi kết nối máy chủ đăng nhập.");
      setLoading(false);
    }
  }

  return (
    <div ref={containerRef} className="p-8 bg-[#0a0a0a]/90 backdrop-blur-xl rounded-3xl border border-white/10 shadow-[0_0_40px_rgba(8,145,178,0.15)] relative overflow-hidden">
      {/* Decorative top border */}
      <div className="absolute top-0 left-0 w-full h-1 bg-gradient-to-r from-cyan-500 to-blue-500"></div>

      <div className="flex justify-center mb-6">
        <div className="w-12 h-12 bg-cyan-900/40 rounded-xl flex items-center justify-center border border-cyan-500/20 shadow-[0_0_15px_rgba(8,145,178,0.3)]">
          <Activity className="w-7 h-7 text-cyan-400" />
        </div>
      </div>

      <h2 className="text-3xl font-bold text-center text-white mb-2">
        Đăng nhập
      </h2>
      <p className="text-sm text-gray-400 text-center mb-8">
        Hệ thống học tập hỗ trợ người khiếm thị ALS
      </p>

      {/* Thông báo từ URL (verified, error) */}
      <Suspense fallback={null}>
        <AuthBanner />
      </Suspense>

      {/* Thông báo lỗi form */}
      {error && (
        <div className="mb-6 p-3 rounded-xl text-sm font-medium animate-fade-in text-center"
          style={{ background: "rgba(239, 68, 68, 0.1)", color: "#f87171", border: "1px solid rgba(248, 113, 113, 0.2)" }}
        >
          {error}
        </div>
      )}

      <form onSubmit={handleSubmit} className="space-y-5">
        {/* Email hoặc Username */}
        <div>
          <label htmlFor="login-identifier" className="block text-sm font-medium text-gray-300 mb-1.5">
            Email hoặc Username
          </label>
          <input
            id="login-identifier"
            name="identifier"
            type="text"
            className="w-full px-4 py-3.5 rounded-xl border border-white/10 bg-white/5 text-white text-sm
              focus:outline-none focus:ring-2 focus:ring-cyan-500/50 focus:border-cyan-500/50 focus:bg-white/10
              transition-all placeholder:text-gray-500"
            placeholder="admin@als.com"
          />
        </div>

        {/* Mật khẩu */}
        <div>
          <label htmlFor="login-password" className="block text-sm font-medium text-gray-300 mb-1.5">
            Mật khẩu
          </label>
          <div className="relative">
            <input
              id="login-password"
              name="password"
              type={showPassword ? "text" : "password"}
              required
              className="w-full px-4 py-3.5 pr-12 rounded-xl border border-white/10 bg-white/5 text-white text-sm
                focus:outline-none focus:ring-2 focus:ring-cyan-500/50 focus:border-cyan-500/50 focus:bg-white/10
                transition-all placeholder:text-gray-500"
              placeholder="••••••••"
            />
            <button
              type="button"
              onClick={() => setShowPassword(!showPassword)}
              className="absolute right-3 top-1/2 -translate-y-1/2 text-gray-400 hover:text-white transition-colors p-2"
            >
              {showPassword ? <EyeOff className="w-5 h-5" /> : <Eye className="w-5 h-5" />}
            </button>
          </div>
        </div>

        {/* Link quên mật khẩu */}
        <div className="flex justify-end pt-1">
          <Link href="/forgot-password" className="text-sm text-cyan-400 hover:text-cyan-300 font-medium transition-colors">
            Quên mật khẩu?
          </Link>
        </div>

        {/* Nút đăng nhập */}
        <button
          type="submit"
          disabled={loading}
          className="w-full mt-2 flex items-center justify-center gap-2 px-4 py-3.5 rounded-xl text-black font-bold text-sm bg-cyan-400 hover:bg-cyan-300
            transition-all disabled:opacity-60 disabled:cursor-not-allowed shadow-[0_0_20px_rgba(34,211,238,0.3)] transform hover:-translate-y-0.5"
        >
          {loading ? (
            <Loader2 className="w-5 h-5 animate-spin" />
          ) : (
            <LogIn className="w-5 h-5" />
          )}
          {loading ? "Đang xử lý..." : "Đăng nhập ngay"}
        </button>
      </form>

      {/* Link ứng tuyển */}
      <div className="mt-8 pt-6 border-t border-white/10 text-center">
        <p className="text-sm text-gray-400 leading-relaxed">
          Chưa có tài khoản?{" "}
          <Link href="/apply-role" className="text-cyan-400 hover:text-cyan-300 font-bold transition-colors underline decoration-2 underline-offset-4">
            Ứng tuyển ngay
          </Link>
          <br className="hidden sm:block" /> để trở thành cộng tác viên của chúng tôi.
        </p>
      </div>
    </div>
  );
}
