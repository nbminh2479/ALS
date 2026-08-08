import Link from "next/link";
import { Activity, LogIn, Search, Send } from "lucide-react";

export default function PublicLayout({ children }: { children: React.ReactNode }) {
  return (
    <div className="min-h-screen bg-[#F8FAFC] flex flex-col font-sans selection:bg-cyan-100 selection:text-cyan-900 overflow-x-hidden relative">
      {/* Decorative Light Background Effects */}
      <div className="absolute top-0 left-0 w-full h-96 bg-gradient-to-b from-cyan-50 to-transparent pointer-events-none z-0"></div>
      <div className="absolute top-0 left-1/2 -translate-x-1/2 w-[800px] h-[400px] bg-cyan-400/10 blur-[120px] rounded-full pointer-events-none z-0"></div>

      {/* Top Bar (Light & Glassmorphism) */}
      <header className="sticky top-0 z-50 bg-white/70 backdrop-blur-xl border-b border-gray-200/50 shadow-sm transition-all duration-300">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 h-20 flex items-center justify-between">
          <Link href="/" className="flex items-center gap-3 group">
            <div className="w-10 h-10 rounded-xl flex items-center justify-center shadow-lg shadow-cyan-500/20 group-hover:scale-105 transition-transform bg-white overflow-hidden border border-amber-400/30 p-0.5">
              <img src="/audify-logo.png" alt="Audify Logo" className="w-full h-full object-cover rounded-lg" />
            </div>
            <span className="font-bold text-2xl text-gray-900 tracking-tight">Audify</span>
          </Link>
          
          <nav className="flex items-center gap-1 sm:gap-4">
            <Link href="/" className="hidden md:flex items-center gap-2 px-4 py-2 rounded-lg text-base font-medium text-gray-600 hover:text-cyan-600 hover:bg-cyan-50/50 transition-all">
              Trang chủ
            </Link>
            <Link href="/lookup" className="flex items-center gap-2 px-3 sm:px-4 py-2 rounded-lg text-sm sm:text-base font-medium text-gray-600 hover:text-cyan-600 hover:bg-cyan-50/50 transition-all">
              <Search className="w-4 h-4" />
              <span className="hidden xs:inline">Tra cứu</span>
            </Link>
            <Link href="/apply-role" className="flex items-center gap-2 px-3 sm:px-4 py-2 rounded-lg text-sm sm:text-base font-medium text-cyan-700 bg-cyan-50 hover:bg-cyan-100 transition-all ml-1 sm:ml-2">
              <Send className="w-4 h-4" />
              <span>Ứng tuyển</span>
            </Link>
          </nav>
        </div>
      </header>

      {/* Main Content */}
      <main className="flex-1 w-full max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 py-10 relative z-10 animate-fade-in">
        {children}
      </main>
    </div>
  );
}
