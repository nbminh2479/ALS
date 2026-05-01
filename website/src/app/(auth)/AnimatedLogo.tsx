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
      <div className="inline-flex items-center justify-center w-20 h-20 rounded-[24px] mb-6 relative group"
        style={{
          background: "linear-gradient(135deg, #6366f1 0%, #a855f7 50%, #ec4899 100%)",
          boxShadow: "0 10px 40px -10px rgba(99, 102, 241, 0.8)",
        }}
      >
        <div className="absolute inset-0 bg-white opacity-0 group-hover:opacity-20 transition-opacity rounded-[24px]"></div>
        <BookOpen className="w-10 h-10 text-white relative z-10" />
      </div>
      
      <h1 className="text-6xl font-extrabold tracking-tighter mb-4"
          style={{
            background: "linear-gradient(to right, #ffffff, #c7d2fe, #fbcfe8)",
            WebkitBackgroundClip: "text",
            WebkitTextFillColor: "transparent",
            filter: "drop-shadow(0 0 20px rgba(167, 139, 250, 0.4))"
          }}>
        ALS
      </h1>
      
      <p className="text-base sm:text-lg font-medium tracking-wide text-indigo-100"
         style={{ textShadow: "0 2px 10px rgba(0,0,0,0.5)" }}>
        Hệ thống học tập hỗ trợ người khiếm thị
      </p>
    </div>
  );
}
