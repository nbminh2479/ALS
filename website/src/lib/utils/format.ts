/**
 * Các hàm tiện ích format dữ liệu hiển thị
 */

/**
 * Format ngày giờ theo kiểu Việt Nam
 */
export function formatDate(dateString: string): string {
  const date = new Date(dateString);
  return date.toLocaleDateString("vi-VN", {
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  });
}

/**
 * Format ngày giờ đầy đủ
 */
export function formatDateTime(dateString: string): string {
  const date = new Date(dateString);
  return date.toLocaleDateString("vi-VN", {
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
  });
}

/**
 * Format thời gian tương đối (vd: "2 giờ trước")
 */
export function formatRelativeTime(dateString: string): string {
  const date = new Date(dateString);
  const now = new Date();
  const diffMs = now.getTime() - date.getTime();
  const diffMinutes = Math.floor(diffMs / 60000);
  const diffHours = Math.floor(diffMs / 3600000);
  const diffDays = Math.floor(diffMs / 86400000);

  if (diffMinutes < 1) return "Vừa xong";
  if (diffMinutes < 60) return `${diffMinutes} phút trước`;
  if (diffHours < 24) return `${diffHours} giờ trước`;
  if (diffDays < 7) return `${diffDays} ngày trước`;
  if (diffDays < 30) return `${Math.floor(diffDays / 7)} tuần trước`;
  return formatDate(dateString);
}

/**
 * Format thời lượng audio (giây → mm:ss hoặc hh:mm:ss)
 */
export function formatDuration(seconds: number): string {
  const hrs = Math.floor(seconds / 3600);
  const mins = Math.floor((seconds % 3600) / 60);
  const secs = seconds % 60;

  if (hrs > 0) {
    return `${hrs}:${String(mins).padStart(2, "0")}:${String(secs).padStart(2, "0")}`;
  }
  return `${mins}:${String(secs).padStart(2, "0")}`;
}

/**
 * Format kích thước file (bytes → KB, MB)
 */
export function formatFileSize(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1048576) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / 1048576).toFixed(1)} MB`;
}

/**
 * Format số lượng rút gọn (vd: 1500 → "1.5K")
 */
export function formatCompactNumber(num: number): string {
  if (num < 1000) return String(num);
  if (num < 1000000) return `${(num / 1000).toFixed(1)}K`;
  return `${(num / 1000000).toFixed(1)}M`;
}

/**
 * Hiển thị tên vai trò bằng tiếng Việt
 */
export function formatRoleName(role: string): string {
  const roleNames: Record<string, string> = {
    user: "Người dùng",
    admin: "Quản trị viên",
    content_creator: "Cộng tác viên đăng bài",
    content_reviewer: "Cộng tác viên duyệt bài",
  };
  return roleNames[role] || role;
}

/**
 * Hiển thị trạng thái bằng tiếng Việt
 */
export function formatStatus(status: string): string {
  const statusNames: Record<string, string> = {
    pending: "Chờ xử lý",
    approved: "Đã duyệt",
    rejected: "Từ chối",
    reviewed: "Đã xem xét",
    resolved: "Đã giải quyết",
    dismissed: "Bác bỏ",
    reviewing: "Đang xem xét",
  };
  return statusNames[status] || status;
}
