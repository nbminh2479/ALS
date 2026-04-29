"use client";

import { useState, useEffect } from "react";
import { createClient } from "@/lib/supabase/client";
import { Upload, Loader2, Music } from "lucide-react";
import { useRouter } from "next/navigation";
import { useToast } from "@/components/ui/Toast";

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

  useEffect(() => {
    supabase.from("topics").select("id, name").order("name").then(({ data }) => setTopics(data || []));
  }, []);

  async function handleSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (!audioFile) { showToast("warning", "Vui lòng chọn file audio"); return; }
    setLoading(true);

    try {
      const { data: { user } } = await supabase.auth.getUser();
      const fd = new FormData(e.currentTarget);
      const title = fd.get("title") as string;
      const description = fd.get("description") as string;
      const topicId = fd.get("topic_id") as string;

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
      });

      if (insertError) { showToast("error", insertError.message); setLoading(false); return; }

      showToast("success", "Đã đăng bài thành công! Bài đang chờ duyệt.");
      router.push("/creator/my-lessons");
    } catch (err) {
      showToast("error", "Có lỗi xảy ra");
    }
    setLoading(false);
  }

  return (
    <div className="max-w-2xl">
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-900">Đăng bài học mới</h1>
        <p className="text-sm text-gray-500 mt-1">Upload audio và điền thông tin bài học</p>
      </div>

      <form onSubmit={handleSubmit} className="space-y-5">
        {/* Title */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-1.5">Tiêu đề bài học *</label>
          <input name="title" required placeholder="Nhập tiêu đề bài học"
            className="w-full px-4 py-3 text-sm rounded-xl border bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500"
            style={{ borderColor: "var(--border)" }} />
        </div>

        {/* Topic */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-1.5">Chủ đề *</label>
          <select name="topic_id" required
            className="w-full px-4 py-3 text-sm rounded-xl border bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500"
            style={{ borderColor: "var(--border)" }}>
            <option value="">— Chọn chủ đề —</option>
            {topics.map((t) => <option key={t.id} value={t.id}>{t.name}</option>)}
          </select>
        </div>

        {/* Description */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-1.5">Mô tả</label>
          <textarea name="description" rows={3} placeholder="Mô tả ngắn gọn nội dung bài học"
            className="w-full px-4 py-3 text-sm rounded-xl border bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500"
            style={{ borderColor: "var(--border)" }} />
        </div>

        {/* Audio upload */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-1.5">File audio *</label>
          <div className="border-2 border-dashed rounded-xl p-6 text-center hover:border-indigo-400 transition-colors cursor-pointer"
            style={{ borderColor: audioFile ? "var(--primary)" : "var(--border)", background: audioFile ? "var(--primary-50)" : "var(--border-light)" }}
            onClick={() => document.getElementById("audio-input")?.click()}>
            <input id="audio-input" type="file" accept="audio/*" className="hidden"
              onChange={(e) => setAudioFile(e.target.files?.[0] || null)} />
            {audioFile ? (
              <div className="flex items-center justify-center gap-3">
                <Music className="w-8 h-8" style={{ color: "var(--primary)" }} />
                <div className="text-left">
                  <p className="text-sm font-medium text-gray-900">{audioFile.name}</p>
                  <p className="text-xs text-gray-500">{(audioFile.size / 1048576).toFixed(1)} MB</p>
                </div>
              </div>
            ) : (
              <>
                <Upload className="w-10 h-10 text-gray-300 mx-auto mb-2" />
                <p className="text-sm text-gray-500">Nhấn để chọn file audio</p>
                <p className="text-xs text-gray-400 mt-1">MP3, WAV, OGG, AAC — Tối đa 50MB</p>
              </>
            )}
          </div>
        </div>

        {/* Submit */}
        <button type="submit" disabled={loading}
          className="w-full flex items-center justify-center gap-2 px-4 py-3 rounded-xl text-white font-semibold text-sm transition-all disabled:opacity-60"
          style={{ background: loading ? "#94a3b8" : "linear-gradient(135deg, #6366f1, #4f46e5)", boxShadow: loading ? "none" : "0 4px 14px rgba(99, 102, 241, 0.4)" }}>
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
