"use client";

import { useState, useEffect, useRef } from "react";
import {
  Play,
  Pause,
  RotateCcw,
  RotateCw,
  Volume2,
  VolumeX,
  Gauge,
  Clock,
} from "lucide-react";
import { useToast } from "@/components/ui/Toast";

interface AdvancedAudioPlayerControlsProps {
  audioRef: React.RefObject<HTMLAudioElement | null>;
  currentTime: number;
  duration: number;
  lessonDuration?: number;
  onSeek: (seconds: number) => void;
}

export default function AdvancedAudioPlayerControls({
  audioRef,
  currentTime,
  duration,
  lessonDuration,
  onSeek,
}: AdvancedAudioPlayerControlsProps) {
  const { showToast } = useToast();

  const realDuration =
    typeof duration === "number" && duration > 0
      ? duration
      : typeof lessonDuration === "number" && lessonDuration > 0
      ? lessonDuration
      : 1;

  // --- 1. STATE TỐC ĐỘ PHÁT (PLAYBACK SPEED) ---
  const [playbackSpeed, setPlaybackSpeed] = useState<number>(1.0);
  const [showSpeedMenu, setShowSpeedMenu] = useState(false);
  const speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  const changeSpeed = (speed: number) => {
    setPlaybackSpeed(speed);
    if (audioRef.current) {
      audioRef.current.playbackRate = speed;
    }
    setShowSpeedMenu(false);
    showToast("info", `Tốc độ phát: ${speed}x`);
  };

  // --- 2. STATE HẸN GIỜ TẮT (SLEEP TIMER) ---
  const [sleepTimerMinutes, setSleepTimerMinutes] = useState<number | null>(null);
  const [remainingTimerSec, setRemainingTimerSec] = useState<number | null>(null);
  const [showTimerMenu, setShowTimerMenu] = useState(false);
  const timerIntervalRef = useRef<any>(null);

  const setTimer = (minutes: number | null) => {
    setSleepTimerMinutes(minutes);
    setShowTimerMenu(false);

    if (timerIntervalRef.current) clearInterval(timerIntervalRef.current);

    if (minutes === null) {
      setRemainingTimerSec(null);
      showToast("info", "Đã hủy hẹn giờ tắt");
      return;
    }

    const totalSec = minutes * 60;
    setRemainingTimerSec(totalSec);
    showToast("success", `Đã hẹn giờ tự động dừng audio sau ${minutes} phút`);

    timerIntervalRef.current = setInterval(() => {
      setRemainingTimerSec((prev) => {
        if (prev === null || prev <= 1) {
          clearInterval(timerIntervalRef.current);
          if (audioRef.current) audioRef.current.pause();
          showToast("info", "⏰ Đã đến giờ! Audio đã tự động tạm dừng.");
          return null;
        }
        return prev - 1;
      });
    }, 1000);
  };

  // --- 4. STATE ÂM LƯỢNG (VOLUME SLIDER) ---
  const [volume, setVolume] = useState<number>(1.0);
  const [isMuted, setIsMuted] = useState<boolean>(false);

  const handleVolumeChange = (newVol: number) => {
    setVolume(newVol);
    if (audioRef.current) {
      audioRef.current.volume = newVol;
      audioRef.current.muted = newVol === 0;
    }
    setIsMuted(newVol === 0);
  };

  const toggleMute = () => {
    if (audioRef.current) {
      const nextMute = !isMuted;
      audioRef.current.muted = nextMute;
      setIsMuted(nextMute);
    }
  };

  const formatTime = (sec: number) => {
    if (!sec || isNaN(sec)) return "00:00";
    const m = Math.floor(sec / 60);
    const s = Math.floor(sec % 60);
    return `${m.toString().padStart(2, "0")}:${s.toString().padStart(2, "0")}`;
  };

  return (
    <div className="w-full bg-white/10 backdrop-blur-md rounded-3xl p-5 border border-white/20 shadow-2xl flex flex-col gap-4 text-white">
      {/* 1. Sóng âm trực quan & Thanh Thời gian */}
      <div className="space-y-2">
        <div className="flex justify-between text-xs font-mono font-bold text-white/80">
          <span>{formatTime(currentTime)}</span>
          <div className="flex items-center gap-2">
            {remainingTimerSec && (
              <span className="bg-indigo-500/80 text-white text-[10px] px-2 py-0.5 rounded-md flex items-center gap-1 font-bold">
                <Clock className="w-3 h-3" /> Tắt sau {formatTime(remainingTimerSec)}
              </span>
            )}
          </div>
          <span>{formatTime(realDuration)}</span>
        </div>

        {/* Custom Progress Bar */}
        <input
          type="range"
          min={0}
          max={realDuration}
          value={Math.min(currentTime, realDuration)}
          onChange={(e) => onSeek(Number(e.target.value))}
          className="w-full h-2 bg-white/20 rounded-lg appearance-none cursor-pointer accent-indigo-400 focus:outline-none"
        />
      </div>

      {/* 2. Hàng Nút Bấm Tua & Play Control Chuyên Sâu */}
      <div className="flex items-center justify-between flex-wrap gap-3 pt-1">
        {/* Nhóm Tua Lùi */}
        <div className="flex items-center gap-2">
          <button
            onClick={() => onSeek(Math.max(0, currentTime - 5))}
            className="p-2 rounded-xl bg-white/10 hover:bg-white/20 transition-all text-xs font-bold flex items-center gap-1"
            title="Tua lại 5 giây"
          >
            <RotateCcw className="w-4 h-4" /> -5s
          </button>

          <button
            onClick={() => onSeek(Math.max(0, currentTime - 10))}
            className="p-2 rounded-xl bg-white/10 hover:bg-white/20 transition-all text-xs font-bold flex items-center gap-1"
            title="Tua lại 10 giây"
          >
            <RotateCcw className="w-4 h-4" /> -10s
          </button>
        </div>

        {/* Nút Play / Pause Trung Tâm */}
        <button
          onClick={() => {
            if (!audioRef.current) return;
            if (audioRef.current.paused) audioRef.current.play();
            else audioRef.current.pause();
          }}
          className="p-3 rounded-2xl bg-indigo-600 hover:bg-indigo-500 text-white font-bold transition-all shadow-lg shadow-indigo-600/30 hover:scale-105 active:scale-95 flex items-center justify-center gap-2 px-6"
          title="Phát / Tạm dừng Audio"
        >
          {audioRef.current && !audioRef.current.paused ? (
            <>
              <Pause className="w-5 h-5 fill-white text-white" /> Tạm dừng
            </>
          ) : (
            <>
              <Play className="w-5 h-5 fill-white text-white ml-0.5" /> Phát Audio
            </>
          )}
        </button>

        {/* Nhóm Tua Tới */}
        <div className="flex items-center gap-2">
          <button
            onClick={() => onSeek(Math.min(duration, currentTime + 10))}
            className="p-2 rounded-xl bg-white/10 hover:bg-white/20 transition-all text-xs font-bold flex items-center gap-1"
            title="Tua tới 10 giây"
          >
            +10s <RotateCw className="w-4 h-4" />
          </button>

          <button
            onClick={() => onSeek(Math.min(duration, currentTime + 15))}
            className="p-2 rounded-xl bg-white/10 hover:bg-white/20 transition-all text-xs font-bold flex items-center gap-1"
            title="Tua tới 15 giây"
          >
            +15s <RotateCw className="w-4 h-4" />
          </button>
        </div>
      </div>

      {/* 3. Thanh Công Cụ Audio Chuyên Sâu (Deep Audio Controls Row) */}
      <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 pt-2 border-t border-white/10">
        {/* Tùy chọn 1: Tốc độ phát (Playback Speed) */}
        <div className="relative">
          <button
            onClick={() => setShowSpeedMenu(!showSpeedMenu)}
            className={`w-full py-2 px-3 rounded-xl text-xs font-bold flex items-center justify-center gap-1.5 transition-all ${
              playbackSpeed !== 1.0
                ? "bg-indigo-500 text-white shadow-md"
                : "bg-white/10 hover:bg-white/20 text-white/90"
            }`}
          >
            <Gauge className="w-4 h-4 text-indigo-300" /> Tốc độ: {playbackSpeed}x
          </button>

          {showSpeedMenu && (
            <div className="absolute bottom-12 left-0 w-36 bg-gray-900 border border-white/20 rounded-2xl p-2 shadow-2xl z-50 animate-scale-in">
              <p className="text-[11px] font-bold text-gray-400 px-2 py-1">Tốc độ phát</p>
              {speedOptions.map((speed) => (
                <button
                  key={speed}
                  onClick={() => changeSpeed(speed)}
                  className={`w-full text-left px-3 py-1.5 text-xs rounded-xl font-semibold transition-colors flex items-center justify-between ${
                    playbackSpeed === speed
                      ? "bg-indigo-600 text-white"
                      : "text-gray-300 hover:bg-white/10"
                  }`}
                >
                  <span>{speed}x</span>
                  {speed === 1.0 && <span className="text-[10px] opacity-70">(Chuẩn)</span>}
                </button>
              ))}
            </div>
          )}
        </div>

        {/* Tùy chọn 2: Hẹn giờ tắt (Sleep / Study Timer) */}
        <div className="relative">
          <button
            onClick={() => setShowTimerMenu(!showTimerMenu)}
            className={`w-full py-2 px-3 rounded-xl text-xs font-bold flex items-center justify-center gap-1.5 transition-all ${
              remainingTimerSec !== null
                ? "bg-indigo-500 text-white shadow-md"
                : "bg-white/10 hover:bg-white/20 text-white/90"
            }`}
          >
            <Clock className="w-4 h-4 text-indigo-300" /> Hẹn giờ Tắt
          </button>

          {showTimerMenu && (
            <div className="absolute bottom-12 right-0 w-36 bg-gray-900 border border-white/20 rounded-2xl p-2 shadow-2xl z-50 animate-scale-in">
              <p className="text-[11px] font-bold text-gray-400 px-2 py-1">Hẹn giờ dừng audio</p>
              {[
                { label: "Tắt hẹn giờ", val: null },
                { label: "15 phút", val: 15 },
                { label: "30 phút", val: 30 },
                { label: "45 phút", val: 45 },
              ].map((item) => (
                <button
                  key={String(item.val)}
                  onClick={() => setTimer(item.val)}
                  className={`w-full text-left px-3 py-1.5 text-xs rounded-xl font-semibold transition-colors ${
                    sleepTimerMinutes === item.val
                      ? "bg-indigo-600 text-white"
                      : "text-gray-300 hover:bg-white/10"
                  }`}
                >
                  {item.label}
                </button>
              ))}
            </div>
          )}
        </div>
      </div>

      {/* 4. Điều chỉnh Âm lượng (Volume Slider) */}
      <div className="flex items-center gap-3 pt-1">
        <button onClick={toggleMute} className="text-white/80 hover:text-white transition-colors">
          {isMuted || volume === 0 ? <VolumeX className="w-5 h-5 text-red-400" /> : <Volume2 className="w-5 h-5" />}
        </button>
        <input
          type="range"
          min={0}
          max={1}
          step={0.05}
          value={isMuted ? 0 : volume}
          onChange={(e) => handleVolumeChange(Number(e.target.value))}
          className="w-28 h-1.5 bg-white/20 rounded-lg appearance-none cursor-pointer accent-indigo-400 focus:outline-none"
        />
        <span className="text-[10px] font-mono text-white/60">{Math.round((isMuted ? 0 : volume) * 100)}%</span>
      </div>
    </div>
  );
}
