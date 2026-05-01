"use client";

import { useEffect, useRef } from "react";
import { animate, set, stagger } from "animejs";

type AnimationType = "fade-up" | "stagger-fade-up" | "scale-in" | "fade-in";

interface UseAnimeOptions {
  /** Loại hiệu ứng cần chạy */
  type?: AnimationType;
  /** Thời gian chạy (ms) */
  duration?: number;
  /** Thời gian trễ (ms) */
  delay?: number;
  /** Thời gian chênh lệch giữa các phần tử khi stagger (ms) */
  staggerDelay?: number;
  /** Có tự động chạy khi mount không */
  autoplay?: boolean;
}

/**
 * Hook quản lý animation với animejs v4
 * Trả về một `ref` để gắn vào container cần animate.
 */
export function useAnime<T extends HTMLElement>(options: UseAnimeOptions = {}) {
  const {
    type = "fade-up",
    duration = 800,
    delay = 0,
    staggerDelay = 100,
    autoplay = true,
  } = options;

  const containerRef = useRef<T>(null);
  const animationRef = useRef<any>(null);

  useEffect(() => {
    if (!autoplay || !containerRef.current) return;

    // Lấy danh sách phần tử cần animate
    const targetNodes = type === "stagger-fade-up"
      ? Array.from(containerRef.current.children)
      : containerRef.current;

    if (!targetNodes || (Array.isArray(targetNodes) && targetNodes.length === 0)) return;

    // Reset styles trước khi animate để tránh nháy
    if (type === "stagger-fade-up" || type === "fade-up") {
      set(targetNodes, { opacity: 0, translateY: 30 });
    } else if (type === "scale-in") {
      set(targetNodes, { opacity: 0, scale: 0.9 });
    } else if (type === "fade-in") {
      set(targetNodes, { opacity: 0 });
    }

    // Chạy animation (Anime.js v4)
    animationRef.current = animate(targetNodes, {
      opacity: [0, 1],
      translateY: (type === "fade-up" || type === "stagger-fade-up") ? [30, 0] : [0, 0],
      scale: type === "scale-in" ? [0.9, 1] : [1, 1],
      duration,
      delay: type === "stagger-fade-up" ? stagger(staggerDelay, { start: delay }) : delay,
      ease: "outCubic",
    });

    return () => {
      // Cleanup nếu component unmount trong lúc đang animate
      if (animationRef.current && typeof animationRef.current.pause === 'function') {
        animationRef.current.pause();
      }
    };
  }, [type, duration, delay, staggerDelay, autoplay]);

  return { containerRef, animationInstance: animationRef.current };
}
