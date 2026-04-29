"use client";

import { useState, useEffect } from "react";
import { createClient } from "@/lib/supabase/client";
import { UserCheck, Upload, Loader2, FileText, CheckCircle } from "lucide-react";
import { formatRoleName, formatDateTime, formatStatus } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang đăng ký vai trò cộng tác viên — dành cho user thường.
 * Mỗi user chỉ nộp 1 đơn duy nhất.
 */
export default function ApplyRolePage() {
  const supabase = createClient();
  const { showToast } = useToast();
  const [existing, setExisting] = useState<any>(null);
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [files, setFiles] = useState<File[]>([]);

  useEffect(() => {
    (async () => {
      const { data: { user } } = await supabase.auth.getUser();
      const { data } = await supabase
        .from("role_applications")
        .select("*")
        .eq("user_id", user!.id)
        .maybeSingle();
      setExisting(data);
      setLoading(false);
    })();
  }, []);

  async function handleSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setSubmitting(true);

    try {
      const { data: { user } } = await supabase.auth.getUser();
      const fd = new FormData(e.currentTarget);

      // Upload file minh chứng
      const evidenceUrls: string[] = [];
      for (const file of files) {
        const ext = file.name.split(".").pop();
        const path = `${user!.id}/${crypto.randomUUID()}.${ext}`;
        const { error } = await supabase.storage.from("role-applications").upload(path, file);
        if (error) { showToast("error", "Lỗi upload: " + error.message); setSubmitting(false); return; }
        const { data: { publicUrl } } = supabase.storage.from("role-applications").getPublicUrl(path);
        evidenceUrls.push(publicUrl);
      }

      // Tạo đơn
      const { error } = await supabase.from("role_applications").insert({
        user_id: user!.id,
        requested_role: fd.get("requested_role") as string,
        reason: fd.get("reason") as string,
        evidence_urls: evidenceUrls,
      });

      if (error) {
        showToast("error", error.message);
      } else {
        showToast("success", "Đã nộp hồ sơ thành công! Vui lòng đợi admin duyệt.");
        // Reload page
        window.location.reload();
      }
    } catch {
      showToast("error", "Có lỗi xảy ra");
    }
    setSubmitting(false);
  }

  if (loading) {
    return (
      <div className="flex items-center justify-center py-20">
        <Loader2 className="w-8 h-8 animate-spin text-gray-400" />
      </div>
    );
  }

  // Nếu đã nộp đơn — hiện trạng thái
  if (existing) {
    const statusColors: Record<string, string> = {
      pending: "bg-yellow-100 text-yellow-700",
      approved: "bg-green-100 text-green-700",
      rejected: "bg-red-100 text-red-700",
    };

    return (
      <div className="max-w-lg mx-auto">
        <div className="text-center mb-6">
          <div className="inline-flex items-center justify-center w-16 h-16 rounded-full mb-4"
            style={{ background: existing.status === "approved" ? "var(--success-light)" : existing.status === "rejected" ? "var(--danger-light)" : "var(--warning-light)" }}>
            {existing.status === "approved" ? <CheckCircle className="w-8 h-8 text-green-600" /> : <FileText className="w-8 h-8 text-yellow-600" />}
          </div>
          <h1 className="text-2xl font-bold text-gray-900">Hồ sơ đã nộp</h1>
        </div>

        <div className="p-5 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
          <div className="flex items-center justify-between mb-4">
            <span className="text-sm font-medium text-gray-600">Trạng thái</span>
            <span className={`text-xs font-semibold px-2 py-1 rounded-full ${statusColors[existing.status]}`}>
              {formatStatus(existing.status)}
            </span>
          </div>
          <div className="space-y-3 text-sm">
            <div><span className="text-gray-500">Vai trò xin:</span> <span className="font-medium">{formatRoleName(existing.requested_role)}</span></div>
            <div><span className="text-gray-500">Lý do:</span> <p className="mt-1 text-gray-700 bg-gray-50 p-3 rounded-lg">{existing.reason}</p></div>
            <div><span className="text-gray-500">Ngày nộp:</span> <span className="font-medium">{formatDateTime(existing.created_at)}</span></div>
            {existing.review_note && (
              <div className="p-3 rounded-lg" style={{ background: existing.status === "approved" ? "var(--success-light)" : "var(--danger-light)" }}>
                <p className="text-xs font-semibold mb-1">{existing.status === "approved" ? "Ghi chú duyệt:" : "Lý do từ chối:"}</p>
                <p>{existing.review_note}</p>
              </div>
            )}
          </div>
        </div>
      </div>
    );
  }

  // Form nộp hồ sơ
  return (
    <div className="max-w-lg mx-auto">
      <div className="text-center mb-6">
        <div className="inline-flex items-center justify-center w-16 h-16 rounded-full mb-4" style={{ background: "var(--primary-50)" }}>
          <UserCheck className="w-8 h-8" style={{ color: "var(--primary)" }} />
        </div>
        <h1 className="text-2xl font-bold text-gray-900">Đăng ký cộng tác viên</h1>
        <p className="text-sm text-gray-500 mt-1">Nộp hồ sơ để trở thành content creator hoặc reviewer</p>
      </div>

      <div className="p-6 rounded-xl border bg-white" style={{ borderColor: "var(--border)" }}>
        <form onSubmit={handleSubmit} className="space-y-4">
          {/* Vai trò */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1.5">Vai trò muốn đăng ký *</label>
            <select name="requested_role" required
              className="w-full px-4 py-3 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }}>
              <option value="">— Chọn vai trò —</option>
              <option value="content_creator">Cộng tác viên đăng bài (Content Creator)</option>
              <option value="content_reviewer">Cộng tác viên duyệt bài (Content Reviewer)</option>
            </select>
          </div>

          {/* Lý do */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1.5">Lý do đăng ký *</label>
            <textarea name="reason" required rows={4} placeholder="Giới thiệu bản thân, kinh nghiệm, lý do muốn tham gia..."
              className="w-full px-4 py-3 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
          </div>

          {/* Upload minh chứng */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1.5">File minh chứng (ảnh, PDF)</label>
            <div className="border-2 border-dashed rounded-xl p-4 text-center cursor-pointer hover:border-indigo-400 transition-colors"
              style={{ borderColor: files.length > 0 ? "var(--primary)" : "var(--border)", background: files.length > 0 ? "var(--primary-50)" : "var(--border-light)" }}
              onClick={() => document.getElementById("evidence-input")?.click()}>
              <input id="evidence-input" type="file" accept="image/*,application/pdf" multiple className="hidden"
                onChange={(e) => setFiles(Array.from(e.target.files || []))} />
              {files.length > 0 ? (
                <div className="space-y-1">
                  {files.map((f, i) => (
                    <p key={i} className="text-sm text-indigo-700">{f.name} ({(f.size / 1048576).toFixed(1)} MB)</p>
                  ))}
                </div>
              ) : (
                <>
                  <Upload className="w-8 h-8 text-gray-300 mx-auto mb-1" />
                  <p className="text-sm text-gray-500">Nhấn để chọn file</p>
                  <p className="text-xs text-gray-400">JPEG, PNG, PDF — Tối đa 10MB mỗi file</p>
                </>
              )}
            </div>
          </div>

          <button type="submit" disabled={submitting}
            className="w-full flex items-center justify-center gap-2 px-4 py-3 rounded-xl text-white font-semibold text-sm transition-all disabled:opacity-60"
            style={{ background: submitting ? "#94a3b8" : "linear-gradient(135deg, #6366f1, #4f46e5)", boxShadow: submitting ? "none" : "0 4px 14px rgba(99, 102, 241, 0.4)" }}>
            {submitting ? <Loader2 className="w-5 h-5 animate-spin" /> : <UserCheck className="w-5 h-5" />}
            {submitting ? "Đang nộp..." : "Nộp hồ sơ"}
          </button>
        </form>
      </div>
    </div>
  );
}
