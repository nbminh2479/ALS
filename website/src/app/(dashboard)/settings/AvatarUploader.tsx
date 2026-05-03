"use client";

import { useState, useRef } from "react";
import { Camera, Loader2 } from "lucide-react";
import { createClient } from "@/lib/supabase/client";
import { useToast } from "@/components/ui/Toast";

export default function AvatarUploader({ 
  currentAvatarUrl, 
  userId, 
  initials 
}: { 
  currentAvatarUrl?: string | null; 
  userId: string;
  initials: string;
}) {
  const [avatarUrl, setAvatarUrl] = useState(currentAvatarUrl);
  const [uploading, setUploading] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const supabase = createClient();
  const { showToast } = useToast();

  async function handleFileChange(event: React.ChangeEvent<HTMLInputElement>) {
    try {
      setUploading(true);
      if (!event.target.files || event.target.files.length === 0) {
        throw new Error("Vui lòng chọn một hình ảnh.");
      }

      const file = event.target.files[0];
      const fileExt = file.name.split(".").pop();
      const filePath = `${userId}-${Date.now()}.${fileExt}`; // using Date.now() for cache busting

      // Delete old avatar if it exists to save space
      if (avatarUrl && avatarUrl.includes("/avatars/")) {
        const urlParts = avatarUrl.split('/');
        const oldFileName = urlParts[urlParts.length - 1];
        if (oldFileName) {
          // Attempt to delete old file. We ignore errors if it fails (e.g. already deleted)
          await supabase.storage.from("avatars").remove([oldFileName]);
        }
      }

      // Upload file to avatars bucket
      const { error: uploadError } = await supabase.storage
        .from("avatars")
        .upload(filePath, file, { upsert: true });

      if (uploadError) {
        throw uploadError;
      }

      // Get public URL
      const { data: { publicUrl } } = supabase.storage
        .from("avatars")
        .getPublicUrl(filePath);

      // Update profile
      const { error: updateError } = await supabase
        .from("profiles")
        .update({ avatar_url: publicUrl })
        .eq("id", userId);

      if (updateError) {
        throw updateError;
      }

      setAvatarUrl(publicUrl);
      showToast("success", "Cập nhật ảnh đại diện thành công!");
      // Reload page to update layout header
      window.location.reload();
      
    } catch (error: any) {
      showToast("error", error.message || "Có lỗi xảy ra khi tải ảnh lên.");
    } finally {
      setUploading(false);
      if (fileInputRef.current) {
        fileInputRef.current.value = "";
      }
    }
  }

  return (
    <div className="relative group cursor-pointer" onClick={() => !uploading && fileInputRef.current?.click()}>
      {avatarUrl ? (
        <img 
          src={avatarUrl} 
          alt="Avatar" 
          className="w-16 h-16 rounded-full object-cover border-2 border-indigo-100" 
        />
      ) : (
        <div className="w-16 h-16 rounded-full flex items-center justify-center text-white text-2xl font-bold"
          style={{ background: "linear-gradient(135deg, #6366f1, #818cf8)" }}>
          {initials}
        </div>
      )}
      
      {/* Overlay for hovering */}
      <div className="absolute inset-0 bg-black/40 rounded-full opacity-0 group-hover:opacity-100 flex items-center justify-center transition-opacity">
        {uploading ? <Loader2 className="w-5 h-5 text-white animate-spin" /> : <Camera className="w-5 h-5 text-white" />}
      </div>

      <input
        type="file"
        ref={fileInputRef}
        onChange={handleFileChange}
        accept="image/*"
        className="hidden"
      />
    </div>
  );
}
