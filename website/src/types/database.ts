/**
 * Các type mở rộng cho database — map với bảng trong Supabase.
 * Bao gồm cả bảng gốc (required.md) và bảng bổ sung (database-setup.sql).
 */

// === ENUMS / UNION TYPES ===

export type UserRole = "user" | "admin" | "content_creator" | "content_reviewer";

export type ApplicationStatus = "pending" | "approved" | "rejected";

export type ComplaintStatus = "pending" | "reviewing" | "resolved" | "dismissed";

export type ReportStatus = "pending" | "reviewed" | "resolved" | "dismissed";

export type NotificationType =
  | "new_lesson"
  | "lesson_approved"
  | "lesson_rejected"
  | "comment_reply"
  | "new_follower"
  | "report_resolved"
  | "account_locked"
  | "system";

export type InteractionType =
  | "listen"
  | "replay"
  | "quiz_attempt"
  | "add_playlist"
  | "complete"
  | "search_click"
  | "recommendation_click";

// === BẢNG CHÍNH ===

export interface Profile {
  id: string;
  role: UserRole;
  username: string | null;
  full_name: string | null;
  avatar_url: string | null;
  bio: string | null;
  is_active: boolean;
  updated_at: string;
  // Joined fields (tuỳ chọn khi query)
  email?: string;
}

export interface Topic {
  id: string;
  name: string;
  description: string | null;
  icon_url: string | null;
  parent_topic_id: string | null;
  status?: "approved" | "pending" | "rejected";
  suggested_by?: string | null;
  ai_score?: number | null;
  ai_reason?: string | null;
  created_at: string;
  // Joined
  children?: Topic[];
  parent_topic?: Topic;
}

export interface Lesson {
  id: string;
  title: string;
  description: string | null;
  audio_url: string;
  duration_seconds: number;
  topic_id: string;
  creator_id: string;
  is_approved: boolean;
  approved_by: string | null;
  approved_at: string | null;
  rejection_reason: string | null;
  is_hidden: boolean;
  allow_comments: boolean;
  listen_count: number;
  avg_rating: number;
  rating_count: number;
  created_at: string;
  updated_at: string;
  // Joined
  profiles?: Pick<Profile, "full_name" | "avatar_url" | "username">;
  topics?: Pick<Topic, "name">;
  reviewer?: Pick<Profile, "full_name">;
}

export interface QuizQuestion {
  id: string;
  lesson_id: string;
  question_text: string;
  options: string[];
  correct_option_index: number;
  order_index: number;
  created_at: string;
}

export interface QuizAttempt {
  id: string;
  user_id: string;
  question_id: string;
  lesson_id: string;
  selected_option_index: number;
  is_correct: boolean;
  created_at: string;
}

export interface Playlist {
  id: string;
  owner_id: string;
  name: string;
  description: string | null;
  is_default_favorite: boolean;
  is_public: boolean;
  created_at: string;
  updated_at: string;
  // Joined
  item_count?: number;
}

export interface PlaylistItem {
  id: string;
  playlist_id: string;
  lesson_id: string;
  order_index: number;
  added_at: string;
  // Joined
  lessons?: Pick<Lesson, "title" | "audio_url" | "duration_seconds">;
}

export interface ListeningHistory {
  id: string;
  user_id: string;
  lesson_id: string;
  listened_duration_seconds: number;
  completed: boolean;
  last_position_seconds: number;
  listened_at: string;
}

export interface Comment {
  id: string;
  lesson_id: string;
  user_id: string;
  parent_comment_id: string | null;
  content: string;
  is_deleted: boolean;
  created_at: string;
  updated_at: string;
  // Joined
  profiles?: Pick<Profile, "full_name" | "avatar_url" | "username">;
  replies?: Comment[];
}

export interface Rating {
  id: string;
  lesson_id: string;
  user_id: string;
  score: number;
  created_at: string;
  updated_at: string;
}

export interface Follow {
  id: string;
  follower_id: string;
  following_id: string;
  created_at: string;
  // Joined
  follower?: Pick<Profile, "full_name" | "avatar_url" | "username">;
  following?: Pick<Profile, "full_name" | "avatar_url" | "username">;
}

export interface Notification {
  id: string;
  user_id: string;
  type: NotificationType;
  title: string;
  body: string | null;
  data: Record<string, unknown> | null;
  is_read: boolean;
  created_at: string;
}

export interface Report {
  id: string;
  reporter_id: string;
  lesson_id: string;
  reason: string;
  status: ReportStatus;
  reviewed_by: string | null;
  reviewed_at: string | null;
  created_at: string;
  // Joined
  reporter?: Pick<Profile, "full_name" | "avatar_url" | "username">;
  lessons?: Pick<Lesson, "title" | "creator_id">;
}

export interface UserInteractionLog {
  id: string;
  user_id: string;
  lesson_id: string;
  interaction_type: InteractionType;
  interaction_data: Record<string, unknown>;
  created_at: string;
  // Joined
  lessons?: Pick<Lesson, "title" | "topic_id">;
  profiles?: Pick<Profile, "full_name" | "username">;
}

// === BẢNG BỔ SUNG ===

export interface RoleApplication {
  id: string;
  user_id: string;
  requested_role: "content_creator" | "content_reviewer";
  reason: string;
  evidence_urls: string[];
  status: ApplicationStatus;
  reviewed_by: string | null;
  review_note: string | null;
  reviewed_at: string | null;
  created_at: string;
  // Joined
  profiles?: Pick<Profile, "full_name" | "avatar_url" | "username" | "role"> & { email?: string };
}

export interface Complaint {
  id: string;
  complainant_id: string;
  lesson_id: string;
  subject: string;
  description: string;
  status: ComplaintStatus;
  admin_response: string | null;
  resolved_by: string | null;
  resolved_at: string | null;
  created_at: string;
  // Joined
  complainant?: Pick<Profile, "full_name" | "avatar_url" | "username">;
  lessons?: Pick<Lesson, "title">;
}

// === HELPER TYPES ===

/** Thống kê tổng quan cho dashboard */
export interface DashboardStats {
  totalUsers: number;
  totalLessons: number;
  pendingReviews: number;
  pendingReports: number;
  pendingApplications: number;
  pendingComplaints: number;
  totalListens: number;
  activeCreators: number;
}

/** Kết quả phân trang */
export interface PaginatedResult<T> {
  data: T[];
  count: number;
  page: number;
  pageSize: number;
  totalPages: number;
}
