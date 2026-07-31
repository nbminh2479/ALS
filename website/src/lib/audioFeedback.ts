/**
 * Utility Phản Hồi Âm Thanh & Giọng Nói Tối Ưu Cho Người Khiếm Thị (Audio Accessibility)
 * Sử dụng Web Audio API (không cần tải file ngoài) & SpeechSynthesis API tích hợp sẵn.
 */

export function playAudioCue(type: "checkin" | "mission" | "tier_up" | "warning") {
  if (typeof window === "undefined") return;

  try {
    const AudioCtx = window.AudioContext || (window as any).webkitAudioContext;
    if (!AudioCtx) return;
    const ctx = new AudioCtx();

    const now = ctx.currentTime;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();

    osc.connect(gain);
    gain.connect(ctx.destination);

    if (type === "checkin") {
      // Âm thanh hai nốt reo vui (C5 -> E5)
      osc.type = "sine";
      osc.frequency.setValueAtTime(523.25, now); // C5
      osc.frequency.setValueAtTime(659.25, now + 0.12); // E5
      gain.gain.setValueAtTime(0.3, now);
      gain.gain.exponentialRampToValueAtTime(0.01, now + 0.4);
      osc.start(now);
      osc.stop(now + 0.4);
    } else if (type === "mission") {
      // Giai điệu chiến thắng (C5 -> E5 -> G5)
      osc.type = "triangle";
      osc.frequency.setValueAtTime(523.25, now);
      osc.frequency.setValueAtTime(659.25, now + 0.1);
      osc.frequency.setValueAtTime(783.99, now + 0.22); // G5
      gain.gain.setValueAtTime(0.4, now);
      gain.gain.exponentialRampToValueAtTime(0.01, now + 0.6);
      osc.start(now);
      osc.stop(now + 0.6);
    } else if (type === "tier_up") {
      // Nhạc hiệu thăng hạng (C5 -> E5 -> G5 -> C6)
      osc.type = "sine";
      osc.frequency.setValueAtTime(523.25, now);
      osc.frequency.setValueAtTime(659.25, now + 0.12);
      osc.frequency.setValueAtTime(783.99, now + 0.24);
      osc.frequency.setValueAtTime(1046.5, now + 0.36); // C6
      gain.gain.setValueAtTime(0.5, now);
      gain.gain.exponentialRampToValueAtTime(0.01, now + 0.8);
      osc.start(now);
      osc.stop(now + 0.8);
    } else if (type === "warning") {
      // Âm cảnh báo trầm (E4 -> C4)
      osc.type = "sawtooth";
      osc.frequency.setValueAtTime(329.63, now);
      osc.frequency.setValueAtTime(261.63, now + 0.15);
      gain.gain.setValueAtTime(0.3, now);
      gain.gain.exponentialRampToValueAtTime(0.01, now + 0.5);
      osc.start(now);
      osc.stop(now + 0.5);
    }
  } catch (e) {
    console.error("Audio Cue Error:", e);
  }
}

/**
 * Đọc thành tựu hoặc lời nhắn phản hồi bằng giọng nói tiếng Việt (Screen Reader Voice)
 */
export function speakText(text: string) {
  if (typeof window === "undefined" || !("speechSynthesis" in window)) return;

  try {
    window.speechSynthesis.cancel(); // Hủy các lời đọc cũ trước đó
    const utterance = new SpeechSynthesisUtterance(text);
    utterance.lang = "vi-VN";
    utterance.rate = 1.0;
    utterance.pitch = 1.0;

    // Tìm giọng tiếng Việt nếu trình duyệt hỗ trợ
    const voices = window.speechSynthesis.getVoices();
    const viVoice = voices.find((v) => v.lang.includes("vi") || v.lang.includes("VI"));
    if (viVoice) utterance.voice = viVoice;

    window.speechSynthesis.speak(utterance);
  } catch (e) {
    console.error("Speech Synthesis Error:", e);
  }
}

/**
 * Kết hợp phát âm hiệu + Giọng nói tiếng Việt
 */
export function announceAudioFeedback(type: "checkin" | "mission" | "tier_up" | "warning", textMessage: string) {
  playAudioCue(type);
  setTimeout(() => {
    speakText(textMessage);
  }, 250);
}
