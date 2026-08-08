"use client";

import { useEffect, useRef, useState } from "react";
import Link from "next/link";
import { ArrowRight, Mic, FileText, Search, PlayCircle, Activity, Menu, X, Shield, CheckCircle2 } from "lucide-react";
import { animate, set, stagger } from "animejs";

export default function HomeClient({ user }: { user: any }) {
  const heroRef = useRef<HTMLDivElement>(null);
  const guideRef = useRef<HTMLDivElement>(null);
  const [isMenuOpen, setIsMenuOpen] = useState(false);
  const [particlesData, setParticlesData] = useState<any[]>([]);
  const runningAnimRef = useRef<any[]>([]);

  // Generate deterministic particles client-side to prevent hydration mismatch
  useEffect(() => {
    const particles = Array.from({ length: 20 }, (_, i) => ({
      width: `${(i % 4) * 1.5 + 3}px`,
      height: `${(i % 4) * 1.5 + 3}px`,
      left: `${(i * 17) % 95 + 2}%`,
      top: `${(i * 23) % 90 + 5}%`,
      animationDelay: `${(i * 0.35) % 4}s`,
      animationDuration: `${5 + (i % 4) * 1.5}s`,
    }));
    setParticlesData(particles);
  }, []);

  useEffect(() => {
    // 1. Initial Styles & Hero Animation
    if (heroRef.current) {
      const texts = heroRef.current.querySelectorAll('.hero-anim');
      set(texts, { opacity: 0, translateY: 30 });
      const animHero = animate(texts, {
        opacity: [0, 1],
        translateY: [30, 0],
        duration: 900,
        delay: stagger(120, { start: 150 }),
        ease: "outExpo",
      });
      runningAnimRef.current.push(animHero);
    }

    // 2. Scroll Animation for Guide Cards
    const observer = new IntersectionObserver((entries) => {
      entries.forEach(entry => {
        if (entry.isIntersecting && guideRef.current) {
          const cards = guideRef.current.querySelectorAll('.guide-card');
          set(cards, { opacity: 0, translateY: 40 });
          const animGuide = animate(cards, {
            opacity: [0, 1],
            translateY: [40, 0],
            duration: 750,
            delay: stagger(120),
            ease: "outCubic",
          });
          runningAnimRef.current.push(animGuide);
          observer.unobserve(entry.target);
        }
      });
    }, { threshold: 0.1 });

    if (guideRef.current) {
      observer.observe(guideRef.current);
    }

    return () => {
      observer.disconnect();
      runningAnimRef.current.forEach(anim => {
        if (anim && typeof anim.pause === 'function') {
          anim.pause();
        }
      });
      runningAnimRef.current = [];
    };
  }, []);

  return (
    <div className="min-h-screen bg-[#050505] text-gray-200 font-sans overflow-x-hidden selection:bg-cyan-900 selection:text-cyan-50 flex flex-col">

      {/* ===== HEADER ===== */}
      <header className="fixed top-0 left-0 right-0 z-50 bg-[#050505]/80 backdrop-blur-md border-b border-white/10 transition-all duration-300">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="flex justify-between items-center h-20">
            {/* Logo */}
            <div className="flex-shrink-0 flex items-center gap-3 z-50">
              <div className="w-10 h-10 rounded-xl flex items-center justify-center shadow-[0_0_15px_rgba(234,179,8,0.3)] bg-white overflow-hidden border border-amber-400/30 p-0.5">
                <img src="/audify-logo.png" alt="Audify Logo" className="w-full h-full object-cover rounded-lg" />
              </div>
              <span className="font-bold text-2xl tracking-tight text-white">Audify</span>
            </div>

            {/* Desktop Navigation */}
            <nav className="hidden lg:flex items-center gap-8">
              <Link href="#" className="text-base font-medium text-gray-300 hover:text-white transition-colors">Trang chủ</Link>
              <Link href="#guide" className="text-base font-medium text-gray-300 hover:text-white transition-colors">Về chúng tôi</Link>
              <Link href="#guide" className="text-base font-medium text-gray-300 hover:text-white transition-colors">Quy trình</Link>
              <Link href="/apply-role" className="text-base font-medium text-gray-300 hover:text-white transition-colors">Ứng tuyển</Link>
              <Link href="/lookup" className="text-base font-medium text-gray-300 hover:text-white transition-colors">Tra cứu</Link>
            </nav>

            {/* Desktop Auth */}
            <div className="hidden lg:flex items-center gap-4">
              {user ? (
                <Link href="/overview" className="inline-flex items-center justify-center px-6 py-2.5 text-base font-medium rounded-lg text-white bg-cyan-600 hover:bg-cyan-500 transition-all shadow-lg hover:shadow-cyan-500/25">
                  Dashboard
                </Link>
              ) : (
                <Link href="/login" className="inline-flex items-center justify-center px-6 py-2.5 text-base font-medium rounded-lg text-white border border-white/20 hover:bg-white/10 transition-all">
                  Đăng nhập
                </Link>
              )}
            </div>

            {/* Mobile Menu Button */}
            <div className="lg:hidden flex items-center z-50">
              <button
                onClick={() => setIsMenuOpen(!isMenuOpen)}
                className="text-gray-300 hover:text-white p-2 focus:outline-none cursor-pointer"
              >
                {isMenuOpen ? <X className="w-7 h-7" /> : <Menu className="w-7 h-7" />}
              </button>
            </div>
          </div>
        </div>

        {/* Mobile Navigation Dropdown */}
        {isMenuOpen && (
          <div className="lg:hidden absolute top-20 left-0 w-full bg-[#0a0a0a] border-b border-white/10 shadow-2xl animate-fade-in">
            <nav className="flex flex-col px-6 py-6 gap-6">
              <Link href="#" onClick={() => setIsMenuOpen(false)} className="text-lg font-medium text-gray-300 hover:text-white">Trang chủ</Link>
              <Link href="#guide" onClick={() => setIsMenuOpen(false)} className="text-lg font-medium text-gray-300 hover:text-white">Về chúng tôi</Link>
              <Link href="#guide" onClick={() => setIsMenuOpen(false)} className="text-lg font-medium text-gray-300 hover:text-white">Quy trình</Link>
              <Link href="/apply-role" onClick={() => setIsMenuOpen(false)} className="text-lg font-medium text-gray-300 hover:text-white">Ứng tuyển</Link>
              <Link href="/lookup" onClick={() => setIsMenuOpen(false)} className="text-lg font-medium text-gray-300 hover:text-white">Tra cứu</Link>
              <hr className="border-white/10 my-2" />
              {user ? (
                <Link href="/overview" className="inline-flex items-center justify-center px-6 py-3 text-base font-medium rounded-lg text-white bg-cyan-600">
                  Dashboard
                </Link>
              ) : (
                <Link href="/login" className="inline-flex items-center justify-center px-6 py-3 text-base font-medium rounded-lg text-white border border-white/20">
                  Đăng nhập
                </Link>
              )}
            </nav>
          </div>
        )}
      </header>

      {/* ===== HERO SECTION ===== */}
      <main className="flex-grow pt-20">
        <section className="relative px-4 pt-28 pb-32 md:pt-40 md:pb-48 overflow-hidden flex flex-col items-center justify-center min-h-[85vh]">

          {/* GPU Accelerated Audio Wave Background */}
          <div className="absolute inset-0 z-0 flex items-center justify-center opacity-30 pointer-events-none">
            <div className="flex items-end justify-center gap-1 sm:gap-3 lg:gap-4 h-64 w-full px-4 sm:px-10">
              {[...Array(30)].map((_, i) => {
                const distFromCenter = Math.abs(15 - i);
                const delay = (distFromCenter * 0.07).toFixed(2);
                return (
                  <div
                    key={i}
                    className="wave-bar animate-wave-bar w-1 sm:w-2 lg:w-4 bg-cyan-500 rounded-full"
                    style={{
                      height: "20%",
                      animationDelay: `${delay}s`,
                    }}
                  ></div>
                );
              })}
            </div>
          </div>

          {/* GPU Accelerated Floating Particles Background */}
          <div className="absolute inset-0 z-0 overflow-hidden pointer-events-none">
            {particlesData.map((p, i) => (
              <div
                key={`p-${i}`}
                className="particle animate-float-particle absolute rounded-full bg-cyan-400 blur-[1px]"
                style={{
                  width: p.width,
                  height: p.height,
                  left: p.left,
                  top: p.top,
                  animationDelay: p.animationDelay,
                  animationDuration: p.animationDuration,
                }}
              ></div>
            ))}
          </div>

          {/* Subtle glow */}
          <div className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[300px] md:w-[600px] h-[300px] md:h-[600px] bg-cyan-900/20 rounded-full blur-[100px] pointer-events-none"></div>

          <div className="relative max-w-5xl mx-auto text-center z-10 px-2" ref={heroRef}>
            <div className="hero-anim inline-flex items-center gap-2 px-4 py-2 rounded-full bg-white/5 border border-white/10 text-cyan-400 text-xs sm:text-sm font-mono uppercase tracking-wider mb-8">
              <span className="flex h-2 w-2 rounded-full bg-cyan-500 animate-pulse"></span>
              Tuyển dụng Cộng tác viên 2026
            </div>

            <h1 className="hero-anim text-5xl sm:text-6xl md:text-7xl lg:text-[5rem] font-bold text-white tracking-tight leading-[1.1] mb-8">
              Mang tri thức đến gần hơn <br className="hidden md:block" />
              <span className="text-transparent bg-clip-text bg-gradient-to-r from-cyan-400 to-blue-500">thông qua âm thanh.</span>
            </h1>

            <p className="hero-anim mt-8 max-w-3xl mx-auto text-lg sm:text-xl md:text-2xl text-gray-400 leading-relaxed mb-12">
              Sử dụng chính giọng nói của bạn để tạo ra những kho tàng kiến thức. Trở thành một phần của hệ thống Audify, hỗ trợ cộng đồng người khiếm thị.
            </p>

            <div className="hero-anim flex flex-col sm:flex-row items-center justify-center gap-4 sm:gap-6 w-full px-4 sm:px-0">
              <Link href="/apply-role" className="w-full sm:w-auto inline-flex items-center justify-center px-8 py-4 sm:py-5 text-base sm:text-lg font-semibold rounded-xl text-black bg-white hover:bg-gray-100 transition-all shadow-[0_0_20px_rgba(255,255,255,0.15)] transform hover:-translate-y-1">
                Ứng tuyển <ArrowRight className="ml-2 w-5 h-5" />
              </Link>
              <Link href="/lookup" className="w-full sm:w-auto inline-flex items-center justify-center px-8 py-4 sm:py-5 text-base sm:text-lg font-semibold rounded-xl text-white bg-white/5 border border-white/10 hover:bg-white/10 transition-all">
                <Search className="mr-2 w-5 h-5 text-gray-400" /> Tra cứu trạng thái
              </Link>
            </div>
          </div>
        </section>

        {/* ===== GUIDE SECTION ===== */}
        <section id="guide" className="py-24 sm:py-32 bg-[#0a0a0a] relative border-t border-white/5">
          <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 relative z-10" ref={guideRef}>
            <div className="text-center max-w-4xl mx-auto mb-16 sm:mb-24 guide-card">
              <h2 className="text-4xl md:text-5xl font-bold text-white mb-6">Quy trình ứng tuyển tiêu chuẩn</h2>
              <p className="text-lg md:text-xl text-gray-400">
                Chỉ với 3 bước bảo mật và rõ ràng, bạn sẽ nhanh chóng gia nhập đội ngũ sáng tạo nội dung và kiểm duyệt viên của Audify.
              </p>
            </div>

            <div className="grid grid-cols-1 md:grid-cols-3 gap-6 sm:gap-8">
              {/* Step 1 */}
              <div className="guide-card relative p-8 sm:p-10 bg-white/5 rounded-3xl border border-white/5 hover:border-white/20 transition-colors group overflow-hidden">
                <div className="absolute top-0 left-0 w-full h-1.5 bg-gradient-to-r from-cyan-500 to-blue-500 transform origin-left scale-x-0 group-hover:scale-x-100 transition-transform duration-500"></div>
                <div className="w-14 h-14 bg-cyan-900/40 rounded-2xl flex items-center justify-center mb-8 border border-cyan-500/20">
                  <Mic className="w-7 h-7 text-cyan-400" />
                </div>
                <h3 className="text-2xl font-bold text-white mb-4">1. Chuẩn bị file Demo</h3>
                <p className="text-gray-400 leading-relaxed text-base sm:text-lg">
                  Đặc thù của Audify là học tập bằng âm thanh. Bạn cần chuẩn bị một bản Voice Demo định dạng MP3 (đọc diễn cảm) hoặc một CV điện tử.
                </p>
              </div>

              {/* Step 2 */}
              <div className="guide-card relative p-8 sm:p-10 bg-white/5 rounded-3xl border border-white/5 hover:border-white/20 transition-colors group overflow-hidden">
                <div className="absolute top-0 left-0 w-full h-1.5 bg-gradient-to-r from-blue-500 to-indigo-500 transform origin-left scale-x-0 group-hover:scale-x-100 transition-transform duration-500"></div>
                <div className="w-14 h-14 bg-blue-900/40 rounded-2xl flex items-center justify-center mb-8 border border-blue-500/20">
                  <FileText className="w-7 h-7 text-blue-400" />
                </div>
                <h3 className="text-2xl font-bold text-white mb-4">2. Gửi đơn ứng tuyển</h3>
                <p className="text-gray-400 leading-relaxed text-base sm:text-lg">
                  Điền form nộp hồ sơ tại trang hệ thống. Dữ liệu file của bạn sẽ được bảo mật qua công nghệ băm (Hash) chống sao chép bản quyền.
                </p>
              </div>

              {/* Step 3 */}
              <div className="guide-card relative p-8 sm:p-10 bg-white/5 rounded-3xl border border-white/5 hover:border-white/20 transition-colors group overflow-hidden">
                <div className="absolute top-0 left-0 w-full h-1.5 bg-gradient-to-r from-indigo-500 to-purple-500 transform origin-left scale-x-0 group-hover:scale-x-100 transition-transform duration-500"></div>
                <div className="w-14 h-14 bg-indigo-900/40 rounded-2xl flex items-center justify-center mb-8 border border-indigo-500/20">
                  <PlayCircle className="w-7 h-7 text-indigo-400" />
                </div>
                <h3 className="text-2xl font-bold text-white mb-4">3. Phỏng vấn & Duyệt</h3>
                <p className="text-gray-400 leading-relaxed text-base sm:text-lg">
                  Admin sẽ lên lịch phỏng vấn Online với bạn. Sau khi vượt qua bài kiểm tra chất lượng, tài khoản hệ thống sẽ tự động được kích hoạt.
                </p>
              </div>
            </div>
          </div>
        </section>
      </main>

      {/* ===== FOOTER ===== */}
      <footer className="bg-[#050505] py-16 border-t border-white/5 mt-auto">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="flex flex-col md:flex-row justify-between items-start md:items-center mb-10 gap-8">
            <div className="flex flex-col gap-4">
              <div className="flex items-center gap-3">
                <div className="w-8 h-8 rounded-lg overflow-hidden border border-amber-400/30 bg-white p-0.5 shadow-sm">
                  <img src="/audify-logo.png" alt="Audify Logo" className="w-full h-full object-cover rounded" />
                </div>
                <span className="font-bold text-2xl text-white tracking-wide">AUDIFY SYSTEM</span>
              </div>
              <p className="text-gray-400 text-base max-w-sm">Hệ thống học tập và sáng tạo nội dung giáo dục bằng âm thanh chuyên nghiệp.</p>
            </div>

            <div className="flex flex-col md:flex-row gap-6 md:gap-12">
              <div className="flex flex-col gap-3">
                <h4 className="text-white font-semibold text-lg flex items-center gap-2"><Shield className="w-4 h-4 text-cyan-500" /> Chính sách bảo mật</h4>
                <a href="#" className="text-gray-400 hover:text-white transition-colors">Bảo vệ quyền riêng tư</a>
                <a href="#" className="text-gray-400 hover:text-white transition-colors">Quản lý dữ liệu file (Hash)</a>
              </div>
              <div className="flex flex-col gap-3">
                <h4 className="text-white font-semibold text-lg flex items-center gap-2"><CheckCircle2 className="w-4 h-4 text-cyan-500" /> Cam kết</h4>
                <a href="#" className="text-gray-400 hover:text-white transition-colors">Điều khoản cộng tác viên</a>
                <a href="#" className="text-gray-400 hover:text-white transition-colors">Chất lượng nội dung</a>
              </div>
            </div>
          </div>

          <div className="pt-8 border-t border-white/5 flex flex-col md:flex-row justify-between items-center gap-4">
            <p className="text-gray-500 text-sm">
              © {new Date().getFullYear()} Audify Audio Learning. All rights reserved.
            </p>
            <div className="flex gap-4">
              <a href="#" className="text-gray-500 hover:text-cyan-400 transition-colors">Facebook</a>
              <a href="#" className="text-gray-500 hover:text-cyan-400 transition-colors">LinkedIn</a>
              <a href="#" className="text-gray-500 hover:text-cyan-400 transition-colors">Twitter</a>
            </div>
          </div>
        </div>
      </footer>
    </div>
  );
}
