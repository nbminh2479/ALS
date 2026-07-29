import { redirect } from "next/navigation";

/**
 * Trang bình luận cũ — Tự động chuyển hướng về /creator/my-lessons
 */
export default function CommentsPage() {
  redirect("/creator/my-lessons");
}
