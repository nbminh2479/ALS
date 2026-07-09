"use client";

import { useEffect, useRef } from "react";
import { animate, stagger } from "animejs";

export default function AuthBackground() {
  const waveRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (waveRef.current) {
      const bars = waveRef.current.querySelectorAll('.wave-bar');
      animate(bars, {
        scaleY: [0.1, 3.0, 0.1],
        duration: 1200,
        delay: stagger(80, { from: 'center' }),
        loop: true,
        ease: "inOutQuad",
      });
    }
  }, []);

  return (
    <div className="absolute inset-0 z-0 flex items-center justify-center opacity-30 pointer-events-none" ref={waveRef}>
      <div className="flex items-end justify-center gap-1 sm:gap-3 lg:gap-4 h-64 w-full px-4 sm:px-10">
        {[...Array(30)].map((_, i) => (
          <div key={i} className="wave-bar w-1 sm:w-2 lg:w-4 bg-cyan-500 rounded-full" style={{ height: "10%" }}></div>
        ))}
      </div>
    </div>
  );
}
