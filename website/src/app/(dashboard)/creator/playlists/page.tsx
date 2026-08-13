"use client";

import PlaylistsManager from "../my-lessons/PlaylistsManager";

/**
 * Trang quản lý playlist tại /creator/playlists
 * Cho phép Creator chỉnh sửa đầy đủ thông tin metadata (Tiêu đề, Mô tả, Chế độ công khai/riêng tư)
 * và quản lý các bài học audio bên trong playlist.
 */
export default function PlaylistsPage() {
  return <PlaylistsManager />;
}

