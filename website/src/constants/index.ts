export const APP_NAME = "ALS Admin";
export const DEFAULT_PAGE_SIZE = 20;

export const USER_ROLES = {
  USER: "user",
  ADMIN: "admin",
  CONTENT_CREATOR: "content_creator",
  CONTENT_REVIEWER: "content_reviewer",
} as const;

export const REPORT_STATUS = {
  PENDING: "pending",
  REVIEWED: "reviewed",
  RESOLVED: "resolved",
  DISMISSED: "dismissed",
} as const;

export const NOTIFICATION_TYPES = {
  NEW_LESSON: "new_lesson",
  LESSON_APPROVED: "lesson_approved",
  LESSON_REJECTED: "lesson_rejected",
  COMMENT_REPLY: "comment_reply",
  NEW_FOLLOWER: "new_follower",
  REPORT_RESOLVED: "report_resolved",
  ACCOUNT_LOCKED: "account_locked",
  SYSTEM: "system",
} as const;

export const AUDIO_BUCKET = "audio-lessons";
export const MAX_AUDIO_SIZE_MB = 50;
