import { BookOpen } from "lucide-react";

/**
 * Layout cho trang xác thực (Login, Register, Forgot Password, Verify Email).
 * Thiết kế glassmorphism + gradient background premium.
 */
export default function AuthLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <div className="min-h-screen flex items-center justify-center relative overflow-hidden"
      style={{
        background: "linear-gradient(135deg, #0f172a 0%, #1e1b4b 30%, #312e81 60%, #1e3a5f 100%)",
      }}
    >
      {/* Hiệu ứng nền trang trí */}
      <div className="absolute inset-0 overflow-hidden pointer-events-none">
        <div className="absolute -top-40 -right-40 w-80 h-80 rounded-full opacity-20"
          style={{ background: "radial-gradient(circle, #818cf8, transparent)" }}
        />
        <div className="absolute -bottom-32 -left-32 w-96 h-96 rounded-full opacity-15"
          style={{ background: "radial-gradient(circle, #06b6d4, transparent)" }}
        />
        <div className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[600px] h-[600px] rounded-full opacity-10"
          style={{ background: "radial-gradient(circle, #6366f1, transparent)" }}
        />
      </div>

      {/* Card chính */}
      <div className="relative z-10 w-full max-w-md mx-4">
        {/* Logo */}
        <div className="text-center mb-8 animate-fade-in">
          <div className="inline-flex items-center justify-center w-16 h-16 rounded-2xl mb-4"
            style={{
              background: "linear-gradient(135deg, #6366f1, #818cf8)",
              boxShadow: "0 8px 32px rgba(99, 102, 241, 0.3)",
            }}
          >
            <BookOpen className="w-8 h-8 text-white" />
          </div>
          <h1 className="text-2xl font-bold text-white tracking-tight">
            ALS Admin
          </h1>
          <p className="text-sm text-indigo-200 mt-1">
            Hệ thống học tập hỗ trợ người khiếm thị
          </p>
        </div>

        {/* Form container — glassmorphism */}
        <div className="glass rounded-2xl p-8 animate-scale-in"
          style={{ boxShadow: "0 25px 50px -12px rgba(0, 0, 0, 0.4)" }}
        >
          {children}
        </div>
      </div>
    </div>
  );
}
