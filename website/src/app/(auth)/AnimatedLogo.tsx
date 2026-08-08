"use client";

import { useEffect, useRef } from "react";
import { BookOpen } from "lucide-react";
import { animate, set, stagger } from "animejs";

export default function AnimatedLogo() {
  const containerRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!containerRef.current) return;

    // Lấy các phần tử con: Icon, Chữ ALS, và Câu Slogan
    const elements = Array.from(containerRef.current.children);

    // Đặt trạng thái ban đầu (ẩn và nằm dưới)
    set(elements, { opacity: 0, translateY: 40, scale: 0.9 });

    // Chạy hiệu ứng đàn hồi nảy lên lần lượt
    animate(elements, {
      opacity: [0, 1],
      translateY: [40, 0],
      scale: [0.9, 1],
      duration: 1500,
      delay: stagger(300, { start: 200 }),
      ease: "outElastic(1, .6)"
    });
    
  }, []);

  return (
    <div ref={containerRef} className="text-center mb-10 relative z-20">
      <div className="inline-flex items-center justify-center w-24 h-24 rounded-[28px] mb-6 relative group overflow-hidden bg-white p-1 border-2 border-amber-400/40 shadow-[0_10px_40px_-10px_rgba(234,179,8,0.5)]">
        <div className="absolute inset-0 bg-white opacity-0 group-hover:opacity-10 transition-opacity rounded-[24px] z-10"></div>
        <img src="/audify-logo.png" alt="Audify Logo" className="w-full h-full object-cover rounded-[24px]" />
      </div>
      
      <h1 className="text-6xl font-extrabold tracking-tighter mb-4"
          style={{
            background: "linear-gradient(to right, #ffffff, #fef08a, #e9d5ff)",
            WebkitBackgroundClip: "text",
            WebkitTextFillColor: "transparent",
            filter: "drop-shadow(0 0 20px rgba(167, 139, 250, 0.4))"
          }}>
        Audify
      </h1>
      
      <p className="text-base sm:text-lg font-medium tracking-wide text-indigo-100"
         style={{ textShadow: "0 2px 10px rgba(0,0,0,0.5)" }}>
        Hệ thống học tập hỗ trợ người khiếm thị
      </p>
    </div>
  );
}
