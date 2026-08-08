import type { Metadata } from "next";
import { Outfit } from "next/font/google";
import "./globals.css";
import { ToastProvider } from "@/components/ui/Toast";

/* Font Outfit — typography hiện đại, tròn trịa đẹp mắt */
const outfit = Outfit({
  variable: "--font-inter", // Keep variable name to avoid changing Tailwind config
  subsets: ["latin"],
});

export const metadata: Metadata = {
  title: "Audify - Quản lý hệ thống học tập",
  description:
    "Trang quản trị hệ thống học tập hỗ trợ người khiếm thị — Audify Admin Dashboard",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="vi" className={`${outfit.variable} h-full antialiased`}>
      <body className="min-h-full flex flex-col font-sans">
        <ToastProvider>{children}</ToastProvider>
      </body>
    </html>
  );
}
