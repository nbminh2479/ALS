"use client";

import { useState, useEffect } from "react";
import { createClient } from "@/lib/supabase/client";
import { Upload, Loader2, Music } from "lucide-react";
import { useRouter } from "next/navigation";
import { useToast } from "@/components/ui/Toast";
import { useAnime } from "@/hooks/useAnime";

/**
 * Trang đăng bài mới — Creator upload audio + chọn topic
 */
export default function UploadLessonPage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const router = useRouter();
  const [topics, setTopics] = useState<any[]>([]);
  const [loading, setLoading] = useState(false);
  const [audioFile, setAudioFile] = useState<File | null>(null);

  // Áp dụng animation
  const { containerRef } = useAnime<HTMLDivElement>({ type: "stagger-fade-up", staggerDelay: 80 });

  useEffect(() => {
    supabase.from("topics").select("id, name").order("name").then(({ data }) => setTopics(data || []));
  }, []);

  async function handleSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (!audioFile) { showToast("warning", "Vui lòng chọn file audio"); return; }

    // Rút trích dữ liệu từ form ngay lập tức (trước khi gọi await)
    // vì e.currentTarget sẽ bị null sau khi hàm bất đồng bộ tạm dừng.
    const fd = new FormData(e.currentTarget);
    const title = fd.get("title") as string;
    const description = fd.get("description") as string;
    const topicId = fd.get("topic_id") as string;
    const allowComments = fd.get("allow_comments") === "on";
    const isHidden = fd.get("is_hidden") === "on";

    setLoading(true);

    try {
      const { data: { user } } = await supabase.auth.getUser();

      // Upload audio lên Supabase Storage
      const fileExt = audioFile.name.split(".").pop();
      const filePath = `${user!.id}/${crypto.randomUUID()}.${fileExt}`;
      const { error: uploadError } = await supabase.storage
        .from("audio-lessons")
        .upload(filePath, audioFile);

      if (uploadError) { showToast("error", "Lỗi upload: " + uploadError.message); setLoading(false); return; }

      // Lấy public URL
      const { data: { publicUrl } } = supabase.storage.from("audio-lessons").getPublicUrl(filePath);

      // Tính duration (ước lượng)
      const duration = await getAudioDuration(audioFile);

      // Tạo bài học
      const { error: insertError } = await supabase.from("lessons").insert({
        title,
        description: description || null,
        audio_url: publicUrl,
        duration_seconds: Math.round(duration),
        topic_id: topicId,
        creator_id: user!.id,
        is_approved: false,
        allow_comments: allowComments,
        is_hidden: isHidden,
      });

      if (insertError) { showToast("error", insertError.message); setLoading(false); return; }

      showToast("success", "Đã đăng bài thành công! Bài đang chờ duyệt.");
      router.push("/creator/my-lessons");
    } catch (err: any) {
      console.error("Upload error details:", err);
      showToast("error", "Có lỗi xảy ra: " + (err.message || String(err)));
    }
    setLoading(false);
  }

  return (
    <div className="max-w-2xl mx-auto" ref={containerRef}>
      <div className="mb-6">
        <h1 className="text-3xl font-bold text-gray-900 drop-shadow-sm">Đăng bài học mới</h1>
        <p className="text-sm text-gray-500 mt-2">Upload audio và điền thông tin bài học</p>
      </div>

      <form onSubmit={handleSubmit} className="space-y-6 glass p-8 rounded-2xl shadow-xl border border-white/40">
        {/* Title */}
        <div>
          <label className="block text-sm font-semibold text-gray-800 mb-2">Tiêu đề bài học <span className="text-red-500">*</span></label>
          <input name="title" required placeholder="Nhập tiêu đề bài học"
            className="w-full px-4 py-3 text-sm rounded-xl border border-gray-200 bg-white/70 backdrop-blur-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all hover:bg-white/90" />
        </div>

        {/* Topic */}
        <div>
          <label className="block text-sm font-semibold text-gray-800 mb-2">Chủ đề <span className="text-red-500">*</span></label>
          <select name="topic_id" required
            className="w-full px-4 py-3 text-sm rounded-xl border border-gray-200 bg-white/70 backdrop-blur-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all hover:bg-white/90">
            <option value="">— Chọn chủ đề —</option>
            {topics.map((t) => <option key={t.id} value={t.id}>{t.name}</option>)}
          </select>
        </div>

        {/* Description */}
        <div>
          <label className="block text-sm font-semibold text-gray-800 mb-2">Mô tả</label>
          <textarea name="description" rows={3} placeholder="Mô tả ngắn gọn nội dung bài học"
            className="w-full px-4 py-3 text-sm rounded-xl border border-gray-200 bg-white/70 backdrop-blur-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all hover:bg-white/90" />
        </div>

        {/* Audio upload */}
        <div>
          <label className="block text-sm font-semibold text-gray-800 mb-2">File audio <span className="text-red-500">*</span></label>
          <div className="border-2 border-dashed rounded-xl p-8 text-center transition-all cursor-pointer group"
            style={{ 
              borderColor: audioFile ? "var(--primary)" : "rgba(99, 102, 241, 0.3)", 
              background: audioFile ? "rgba(238, 242, 255, 0.7)" : "rgba(255, 255, 255, 0.4)" 
            }}
            onClick={() => document.getElementById("audio-input")?.click()}>
            <input id="audio-input" type="file" accept="audio/*" className="hidden"
              onChange={(e) => setAudioFile(e.target.files?.[0] || null)} />
            {audioFile ? (
              <div className="flex items-center justify-center gap-4 animate-scale-in">
                <div className="p-3 bg-indigo-100 rounded-full">
                  <Music className="w-8 h-8 text-indigo-600" />
                </div>
                <div className="text-left">
                  <p className="text-sm font-bold text-gray-900">{audioFile.name}</p>
                  <p className="text-xs text-indigo-600 font-medium">{(audioFile.size / 1048576).toFixed(1)} MB</p>
                </div>
              </div>
            ) : (
              <div className="group-hover:scale-105 transition-transform duration-300">
                <div className="w-16 h-16 bg-white/60 rounded-full flex items-center justify-center mx-auto mb-3 shadow-sm border border-white">
                  <Upload className="w-8 h-8 text-indigo-400" />
                </div>
                <p className="text-sm font-medium text-gray-700">Nhấn để chọn file audio</p>
                <p className="text-xs text-gray-500 mt-1">MP3, WAV, OGG, AAC — Tối đa 50MB</p>
              </div>
            )}
          </div>
        </div>
        {/* Tùy chỉnh (Settings) */}
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 pt-4 border-t border-white/50">
          {/* Tùy chỉnh ẩn bài học */}
          <label className="flex items-start gap-3 p-4 bg-white/50 backdrop-blur-sm rounded-xl border border-gray-100 cursor-pointer hover:bg-white/70 transition-colors">
            <input type="checkbox" name="is_hidden" className="w-5 h-5 mt-0.5 text-indigo-600 rounded focus:ring-indigo-500 border-gray-300" />
            <div>
              <p className="text-sm font-semibold text-gray-800">Ẩn bài học</p>
              <p className="text-xs text-gray-500 mt-1">Chỉ những ai có link mới có thể nghe</p>
            </div>
          </label>

          {/* Cho phép bình luận */}
          <label className="flex items-start gap-3 p-4 bg-white/50 backdrop-blur-sm rounded-xl border border-gray-100 cursor-pointer hover:bg-white/70 transition-colors">
            <input type="checkbox" name="allow_comments" defaultChecked className="w-5 h-5 mt-0.5 text-indigo-600 rounded focus:ring-indigo-500 border-gray-300" />
            <div>
              <p className="text-sm font-semibold text-gray-800">Cho phép bình luận</p>
              <p className="text-xs text-gray-500 mt-1">Người dùng có thể thảo luận bên dưới</p>
            </div>
          </label>
        </div>

        {/* Submit */}
        <button type="submit" disabled={loading}
          className="w-full flex items-center justify-center gap-2 px-4 py-4 rounded-xl text-white font-bold text-sm transition-all disabled:opacity-60 hover:scale-[1.02] active:scale-[0.98]"
          style={{ background: loading ? "#94a3b8" : "linear-gradient(135deg, #6366f1, #4f46e5)", boxShadow: loading ? "none" : "0 8px 20px rgba(99, 102, 241, 0.3)" }}>
          {loading ? <Loader2 className="w-5 h-5 animate-spin" /> : <Upload className="w-5 h-5" />}
          {loading ? "Đang đăng bài..." : "Đăng bài & Gửi duyệt"}
        </button>
      </form>
    </div>
  );
}

/** Tính duration audio từ File */
function getAudioDuration(file: File): Promise<number> {
  return new Promise((resolve) => {
    const audio = new Audio();
    audio.addEventListener("loadedmetadata", () => resolve(audio.duration));
    audio.addEventListener("error", () => resolve(0));
    audio.src = URL.createObjectURL(file);
  });
}
