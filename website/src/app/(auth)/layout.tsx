import { BookOpen } from "lucide-react";
import AnimatedBackground from "./AnimatedBackground";
import AnimatedLogo from "./AnimatedLogo";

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
      {/* Hiệu ứng nền trang trí động */}
      <AnimatedBackground />

      {/* Card chính */}
      <div className="relative z-10 w-full max-w-md mx-4">
        {/* Logo */}
        <AnimatedLogo />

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
