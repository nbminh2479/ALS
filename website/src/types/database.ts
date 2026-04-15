/**
 * Database types matching Supabase schema.
 * Các types này map trực tiếp với bảng trong database_schema.md.
 */

export type UserRole = "user" | "admin" | "content_creator" | "content_reviewer";

export interface Profile {
  id: string;
  role: UserRole;
  full_name: string | null;
  avatar_url: string | null;
  bio: string | null;
  is_active: boolean;
  updated_at: string;
}

export interface Topic {
  id: string;
  name: string;
  description: string | null;
  icon_url: string | null;
  parent_topic_id: string | null;
  created_at: string;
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
  is_hidden: boolean;
  allow_comments: boolean;
  listen_count: number;
  avg_rating: number;
  rating_count: number;
  created_at: string;
  updated_at: string;
  // Joined
  profiles?: Pick<Profile, "full_name" | "avatar_url">;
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
  profiles?: Pick<Profile, "full_name" | "avatar_url">;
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
}

export interface Notification {
  id: string;
  user_id: string;
  type: string;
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
  status: "pending" | "reviewed" | "resolved" | "dismissed";
  reviewed_by: string | null;
  reviewed_at: string | null;
  created_at: string;
}

export interface UserInteractionLog {
  id: string;
  user_id: string;
  lesson_id: string;
  interaction_type: string;
  interaction_data: Record<string, unknown>;
  created_at: string;
}
