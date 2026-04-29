import Link from "next/link";
import { CheckCircle, LogIn } from "lucide-react";

/**
 * Trang thông báo xác thực email thành công.
 * Hiển thị sau khi user nhấn link xác thực từ email.
 */
export default function VerifySuccessPage() {
  return (
    <div className="text-center">
      {/* Icon thành công */}
      <div className="inline-flex items-center justify-center w-20 h-20 rounded-full mb-6 animate-scale-in"
        style={{ background: "linear-gradient(135deg, #dcfce7, #bbf7d0)" }}>
        <CheckCircle className="w-10 h-10 text-green-600" />
      </div>

      <h2 className="text-2xl font-bold text-gray-900 mb-3">
        Xác thực thành công!
      </h2>

      <p className="text-sm text-gray-500 mb-2">
        Tài khoản của bạn đã được xác thực thành công.
      </p>
      <p className="text-sm text-gray-500 mb-8">
        Bạn có thể đăng nhập và bắt đầu sử dụng hệ thống ngay bây giờ.
      </p>

      {/* Thông tin */}
      <div className="p-4 rounded-xl mb-8 text-sm text-gray-600"
        style={{ background: "linear-gradient(135deg, #f0fdf4, #ecfdf5)", border: "1px solid #bbf7d0" }}>
        <p className="font-medium text-green-700 mb-1">Email đã xác thực</p>
        <p className="text-xs text-gray-400">Tài khoản đã sẵn sàng để sử dụng</p>
      </div>

      {/* Nút đăng nhập */}
      <Link href="/login"
        className="w-full flex items-center justify-center gap-2 px-4 py-3.5 rounded-xl text-white font-semibold text-sm transition-all hover:shadow-lg"
        style={{
          background: "linear-gradient(135deg, #6366f1, #4f46e5)",
          boxShadow: "0 4px 14px rgba(99, 102, 241, 0.4)",
        }}>
        <LogIn className="w-5 h-5" />
        Đi đến trang đăng nhập
      </Link>
    </div>
  );
}
