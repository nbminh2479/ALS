import AuthBackground from "./AuthBackground";

export default function AuthLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <div className="min-h-screen flex items-center justify-center relative overflow-hidden bg-[#050505] selection:bg-cyan-900 selection:text-cyan-50">
      
      {/* Animated Waves */}
      <AuthBackground />
      
      {/* Nút quay lại trang chủ */}
      <div className="absolute top-6 left-6 sm:top-8 sm:left-8 z-50">
        <a href="/" className="inline-flex items-center gap-2 text-sm font-medium text-gray-400 hover:text-cyan-400 transition-colors bg-white/5 hover:bg-white/10 px-4 py-2 rounded-full border border-white/10 backdrop-blur-md">
          <svg className="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M10 19l-7-7m0 0l7-7m-7 7h18" /></svg>
          Về trang chủ
        </a>
      </div>

      {/* Subtle glow (giống trang chủ) */}
      <div className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[300px] md:w-[600px] h-[300px] md:h-[600px] bg-cyan-900/20 rounded-full blur-[100px] pointer-events-none z-0"></div>

      {/* Grid Pattern Background */}
      <div className="absolute inset-0 bg-[url('/grid.svg')] bg-center [mask-image:linear-gradient(180deg,white,rgba(255,255,255,0))] opacity-5 pointer-events-none"></div>

      {/* Card chính */}
      <div className="relative z-10 w-full max-w-md mx-4">
        {/* Form container */}
        <div className="animate-scale-in">
          {children}
        </div>
      </div>
    </div>
  );
}
