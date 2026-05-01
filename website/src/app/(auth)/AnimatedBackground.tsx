"use client";

import { useEffect, useRef } from "react";
import { animate, set } from "animejs";

export default function AnimatedBackground() {
  const blob1 = useRef<HTMLDivElement>(null);
  const blob2 = useRef<HTMLDivElement>(null);
  const blob3 = useRef<HTMLDivElement>(null);
  const particlesRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    // Blob 1: Góc trên phải (bay lơ lửng, thu phóng)
    if (blob1.current) {
      animate(blob1.current, {
        translateX: [0, -80, 0],
        translateY: [0, 60, 0],
        scale: [1, 1.2, 1],
        duration: 12000,
        loop: true,
        ease: "inOutSine",
      });
    }

    // Blob 2: Góc dưới trái
    if (blob2.current) {
      animate(blob2.current, {
        translateX: [0, 90, 0],
        translateY: [0, -90, 0],
        scale: [1, 1.15, 1],
        duration: 15000,
        loop: true,
        ease: "inOutSine",
      });
    }

    // Blob 3: Ở giữa (xoay chậm và thu phóng)
    if (blob3.current) {
      animate(blob3.current, {
        scale: [1, 1.3, 1],
        rotate: [0, 180, 360],
        duration: 25000,
        loop: true,
        ease: "linear",
      });
    }

    // Particles: Các đốm sáng nhỏ bay lơ lửng
    if (particlesRef.current && particlesRef.current.children.length > 0) {
      const particles = Array.from(particlesRef.current.children);
      
      particles.forEach((particle, index) => {
        // Vị trí và thời gian ngẫu nhiên
        const randomX = (Math.random() - 0.5) * 400;
        const randomY = (Math.random() - 0.5) * 400;
        const duration = 15000 + Math.random() * 10000;
        
        // Đặt vị trí ban đầu ngẫu nhiên
        set(particle, {
          left: `${Math.random() * 100}%`,
          top: `${Math.random() * 100}%`,
          scale: Math.random() * 1.5 + 0.5,
          opacity: Math.random() * 0.4 + 0.2
        });

        // Chạy animation di chuyển
        animate(particle, {
          translateX: [0, randomX, 0],
          translateY: [0, randomY, 0],
          opacity: [
            { value: Math.random() * 0.5 + 0.5, duration: duration / 2 },
            { value: 0.2, duration: duration / 2 }
          ],
          duration: duration,
          loop: true,
          ease: "inOutSine",
          delay: Math.random() * 5000
        });
      });
    }
  }, []);

  return (
    <div className="absolute inset-0 overflow-hidden pointer-events-none">
      {/* Các khối màu lớn (Blobs) */}
      <div 
        ref={blob1} 
        className="absolute -top-40 -right-40 w-[500px] h-[500px] rounded-full opacity-30 blur-[100px]"
        style={{ background: "#818cf8" }}
      />
      <div 
        ref={blob2} 
        className="absolute -bottom-32 -left-32 w-[600px] h-[600px] rounded-full opacity-20 blur-[120px]"
        style={{ background: "#06b6d4" }}
      />
      <div 
        ref={blob3} 
        className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[800px] h-[800px] rounded-full opacity-10 blur-[150px]"
        style={{ background: "#6366f1" }}
      />
      
      {/* Các đốm sáng nhỏ (Particles) */}
      <div ref={particlesRef} className="absolute inset-0 z-0">
        {Array.from({ length: 20 }).map((_, i) => (
          <div 
            key={i} 
            className="absolute w-2 h-2 rounded-full blur-[1px] bg-white mix-blend-screen shadow-[0_0_10px_#fff]"
            style={{ 
              boxShadow: "0 0 15px 2px rgba(255, 255, 255, 0.8)",
            }} 
          />
        ))}
      </div>
    </div>
  );
}
