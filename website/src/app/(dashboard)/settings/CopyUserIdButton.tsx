"use client";

import { useState } from "react";
import { Copy, Check } from "lucide-react";
import { useToast } from "@/components/ui/Toast";

export default function CopyUserIdButton({ userId }: { userId: string }) {
  const [copied, setCopied] = useState(false);
  const { showToast } = useToast();

  const handleCopy = () => {
    if (!userId) return;
    navigator.clipboard.writeText(userId);
    setCopied(true);
    showToast("success", "📋 Đã sao chép User ID vào khay nhớ tạm!");
    setTimeout(() => setCopied(false), 2000);
  };

  return (
    <div className="flex items-center justify-between gap-1.5 mt-1">
      <span className="font-mono text-gray-800 font-bold truncate text-[11px]" title={userId}>
        {userId?.slice(0, 12)}...
      </span>
      <button
        type="button"
        onClick={handleCopy}
        className="p-1 text-indigo-600 hover:bg-indigo-50 rounded-md transition-colors flex items-center gap-1 font-sans text-[10px] font-bold"
        title="Sao chép toàn bộ User ID"
      >
        {copied ? (
          <>
            <Check className="w-3.5 h-3.5 text-emerald-600" />
            <span className="text-emerald-600">Đã chép</span>
          </>
        ) : (
          <>
            <Copy className="w-3.5 h-3.5" />
            <span>Copy</span>
          </>
        )}
      </button>
    </div>
  );
}
