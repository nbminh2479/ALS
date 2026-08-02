import {
  LayoutDashboard,
  Users,
  BookOpen,
  FolderTree,
  ClipboardCheck,
  Flag,
  BarChart3,
  Settings,
  Upload,
  MessageSquare,
  ListMusic,
  AlertTriangle,
  UserCheck,
  FileText,
  Trophy,
} from "lucide-react";
import type { UserRole } from "@/types/database";

/**
 * Định nghĩa một item trong menu sidebar
 */
export interface NavItem {
  label: string;
  href: string;
  icon: React.ComponentType<{ className?: string }>;
  badge?: string; // Hiển thị badge (ví dụ: số pending)
}

/**
 * Nhóm navigation items
 */
export interface NavGroup {
  title: string;
  items: NavItem[];
}

/**
 * Menu navigation cho Admin
 */
const adminNav: NavGroup[] = [
  {
    title: "Tổng quan",
    items: [
      { label: "Dashboard", href: "/overview", icon: LayoutDashboard },
    ],
  },
  {
    title: "Quản lý",
    items: [
      { label: "Người dùng", href: "/users", icon: Users },
      { label: "Hồ sơ ứng tuyển", href: "/users/applications", icon: UserCheck },
      { label: "Bài học", href: "/lessons", icon: BookOpen },
      { label: "Chủ đề", href: "/topics", icon: FolderTree },
      { label: "Quản lý Cộng đồng", href: "/admin/communities", icon: Users },
      { label: "Quản lý Mùa Giải", href: "/admin/seasons", icon: Trophy },
    ],
  },
  {
    title: "Duyệt & Báo cáo",
    items: [
      { label: "Duyệt bài", href: "/reviews", icon: ClipboardCheck },
      { label: "Báo cáo vi phạm", href: "/reports", icon: Flag },
      { label: "Khiếu nại", href: "/complaints", icon: AlertTriangle },
    ],
  },
  {
    title: "Phân tích",
    items: [
      { label: "Thống kê & Export", href: "/analytics", icon: BarChart3 },
    ],
  },
  {
    title: "Hệ thống",
    items: [
      { label: "Cài đặt", href: "/settings", icon: Settings },
    ],
  },
];

/**
 * Menu navigation cho Content Creator
 */
const creatorNav: NavGroup[] = [
  {
    title: "Tổng quan",
    items: [
      { label: "Dashboard", href: "/overview", icon: LayoutDashboard },
      { label: "Đua Top Cộng đồng", href: "/communities/leaderboard", icon: Flag },
    ],
  },
  {
    title: "Nội dung & Cộng đồng",
    items: [
      { label: "Audio của tôi", href: "/creator/my-lessons", icon: BookOpen },
      { label: "Đăng bài mới", href: "/creator/upload", icon: Upload },
      { label: "Quản lý Quiz", href: "/creator/quizzes", icon: FileText },
      { label: "Quản lý Cộng đồng", href: "/creator/community", icon: Users },
    ],
  },
  {
    title: "Tương tác",
    items: [
      { label: "Playlist", href: "/creator/playlists", icon: ListMusic },
    ],
  },
  {
    title: "Hỗ trợ",
    items: [
      { label: "Khiếu nại", href: "/creator/complaints", icon: AlertTriangle },
    ],
  },
  {
    title: "Hệ thống",
    items: [
      { label: "Cài đặt", href: "/settings", icon: Settings },
    ],
  },
];

/**
 * Menu navigation cho Content Reviewer
 */
const reviewerNav: NavGroup[] = [
  {
    title: "Tổng quan",
    items: [
      { label: "Dashboard", href: "/overview", icon: LayoutDashboard },
    ],
  },
  {
    title: "Duyệt bài & Phản hồi",
    items: [
      { label: "Duyệt bài", href: "/reviews", icon: ClipboardCheck },
      { label: "Khiếu nại", href: "/complaints", icon: AlertTriangle },
    ],
  },
  {
    title: "Hệ thống",
    items: [
      { label: "Cài đặt", href: "/settings", icon: Settings },
    ],
  },
];

/**
 * Menu navigation cho User (chưa được gán vai trò)
 */
const userNav: NavGroup[] = [
  {
    title: "Tổng quan",
    items: [
      { label: "Dashboard", href: "/overview", icon: LayoutDashboard },
    ],
  },
  {
    title: "Vai trò",
    items: [
      { label: "Đăng ký cộng tác viên", href: "/apply-role", icon: UserCheck },
    ],
  },
];

/**
 * Lấy menu navigation theo vai trò người dùng
 */
export function getNavigationByRole(role: UserRole): NavGroup[] {
  switch (role) {
    case "admin":
      return adminNav;
    case "content_creator":
      return creatorNav;
    case "content_reviewer":
      return reviewerNav;
    case "user":
    default:
      return userNav;
  }
}

/**
 * Kiểm tra xem một path có được phép truy cập bởi role hay không
 */
export function isPathAllowedForRole(path: string, role: UserRole): boolean {
  const navGroups = getNavigationByRole(role);
  const allPaths = navGroups.flatMap((g) => g.items.map((i) => i.href));

  // Luôn cho phép truy cập các trang chung
  const commonPaths = ["/overview", "/settings"];
  if (commonPaths.includes(path)) return true;

  // Admin có quyền truy cập mọi trang
  if (role === "admin") return true;

  // Kiểm tra path có trong menu của role
  return allPaths.some((allowedPath) => path.startsWith(allowedPath));
}
