
## Table `profiles`

Bảng mở rộng auth.users - lưu thông tin người dùng

### Columns

| Name                     | Type            | Constraints |
| ------------------------ | --------------- | ----------- |
| `id`                   | `uuid`        | Primary     |
| `role`                 | `text`        |             |
| `full_name`            | `text`        | Nullable    |
| `avatar_url`           | `text`        | Nullable    |
| `bio`                  | `text`        | Nullable    |
| `is_active`            | `bool`        |             |
| `updated_at`           | `timestamptz` |             |
| `username`             | `text`        | Unique      |
| `username_changed`     | `bool`        | Nullable    |
| `contact_email`        | `text`        | Nullable    |
| `banned_until`         | `timestamptz` | Nullable    |
| `comment_banned_until` | `timestamptz` | Nullable    |
| `is_comment_disabled`  | `bool`        | Nullable    |
| `is_banned`            | `bool`        | Nullable    |

## Table `topics`

Chủ đề bài học, hỗ trợ phân cấp qua parent_topic_id

### Columns

| Name                | Type            | Constraints |
| ------------------- | --------------- | ----------- |
| `id`              | `int4`        | Primary     |
| `name`            | `text`        |             |
| `description`     | `text`        | Nullable    |
| `icon_url`        | `text`        | Nullable    |
| `parent_topic_id` | `int4`        | Nullable    |
| `created_at`      | `timestamptz` |             |

## Table `lessons`

Bài học audio - bảng trung tâm hệ thống

### Columns

| Name                   | Type            | Constraints |
| ---------------------- | --------------- | ----------- |
| `id`                 | `uuid`        | Primary     |
| `title`              | `text`        |             |
| `description`        | `text`        | Nullable    |
| `audio_url`          | `text`        |             |
| `duration_seconds`   | `int4`        |             |
| `topic_id`           | `int4`        |             |
| `creator_id`         | `uuid`        |             |
| `is_approved`        | `bool`        |             |
| `approved_by`        | `uuid`        | Nullable    |
| `approved_at`        | `timestamptz` | Nullable    |
| `is_hidden`          | `bool`        |             |
| `allow_comments`     | `bool`        |             |
| `listen_count`       | `int4`        |             |
| `avg_rating`         | `numeric`     |             |
| `rating_count`       | `int4`        |             |
| `created_at`         | `timestamptz` |             |
| `updated_at`         | `timestamptz` |             |
| `rejection_reason`   | `text`        | Nullable    |
| `auto_reply_config`  | `jsonb`       | Nullable    |
| `is_community_only`  | `bool`        | Nullable    |
| `is_seek_disabled`   | `bool`        | Nullable    |
| `scheduled_purge_at` | `timestamptz` | Nullable    |
| `purge_status`       | `text`        | Nullable    |
| `purged_at`          | `timestamptz` | Nullable    |

## Table `quiz_questions`

Câu hỏi quiz kiểm tra nhanh sau mỗi bài học

### Columns

| Name                     | Type            | Constraints |
| ------------------------ | --------------- | ----------- |
| `id`                   | `uuid`        | Primary     |
| `lesson_id`            | `uuid`        |             |
| `question_text`        | `text`        |             |
| `options`              | `jsonb`       |             |
| `correct_option_index` | `int4`        |             |
| `order_index`          | `int4`        |             |
| `created_at`           | `timestamptz` |             |
| `timestamp_seconds`    | `int4`        | Nullable    |

## Table `quiz_attempts`

Lịch sử làm quiz của user

### Columns

| Name                      | Type            | Constraints |
| ------------------------- | --------------- | ----------- |
| `id`                    | `uuid`        | Primary     |
| `user_id`               | `uuid`        |             |
| `question_id`           | `uuid`        |             |
| `lesson_id`             | `uuid`        |             |
| `selected_option_index` | `int4`        |             |
| `is_correct`            | `bool`        |             |
| `created_at`            | `timestamptz` |             |

## Table `playlists`

Playlist cá nhân của user hoặc playlist công khai của creator

### Columns

| Name                    | Type            | Constraints |
| ----------------------- | --------------- | ----------- |
| `id`                  | `uuid`        | Primary     |
| `owner_id`            | `uuid`        |             |
| `name`                | `text`        |             |
| `description`         | `text`        | Nullable    |
| `is_default_favorite` | `bool`        |             |
| `is_public`           | `bool`        |             |
| `created_at`          | `timestamptz` |             |
| `updated_at`          | `timestamptz` |             |

## Table `playlist_items`

Liên kết bài học với playlist (many-to-many)

### Columns

| Name            | Type            | Constraints |
| --------------- | --------------- | ----------- |
| `id`          | `uuid`        | Primary     |
| `playlist_id` | `uuid`        |             |
| `lesson_id`   | `uuid`        |             |
| `order_index` | `int4`        |             |
| `added_at`    | `timestamptz` |             |

## Table `listening_history`

Lịch sử nghe audio, mỗi lần nghe tạo 1 row mới

### Columns

| Name                          | Type            | Constraints |
| ----------------------------- | --------------- | ----------- |
| `id`                        | `uuid`        | Primary     |
| `user_id`                   | `uuid`        |             |
| `lesson_id`                 | `uuid`        |             |
| `listened_duration_seconds` | `int4`        |             |
| `completed`                 | `bool`        |             |
| `last_position_seconds`     | `int4`        |             |
| `listened_at`               | `timestamptz` |             |

## Table `comments`

Bình luận bài học, hỗ trợ reply qua parent_comment_id

### Columns

| Name                  | Type            | Constraints |
| --------------------- | --------------- | ----------- |
| `id`                | `uuid`        | Primary     |
| `lesson_id`         | `uuid`        |             |
| `user_id`           | `uuid`        |             |
| `parent_comment_id` | `uuid`        | Nullable    |
| `content`           | `text`        |             |
| `is_deleted`        | `bool`        |             |
| `created_at`        | `timestamptz` |             |
| `updated_at`        | `timestamptz` |             |
| `is_pinned`         | `bool`        | Nullable    |

## Table `ratings`

Đánh giá bài học 1-5 sao, mỗi user 1 lần/bài

### Columns

| Name           | Type            | Constraints |
| -------------- | --------------- | ----------- |
| `id`         | `uuid`        | Primary     |
| `lesson_id`  | `uuid`        |             |
| `user_id`    | `uuid`        |             |
| `score`      | `int4`        |             |
| `created_at` | `timestamptz` |             |
| `updated_at` | `timestamptz` |             |

## Table `follows`

User theo dõi content_creator để nhận thông báo bài mới

### Columns

| Name             | Type            | Constraints |
| ---------------- | --------------- | ----------- |
| `id`           | `uuid`        | Primary     |
| `follower_id`  | `uuid`        |             |
| `following_id` | `uuid`        |             |
| `created_at`   | `timestamptz` |             |

## Table `notifications`

Thông báo cho user, push notification qua FCM ở tầng app

### Columns

| Name           | Type            | Constraints |
| -------------- | --------------- | ----------- |
| `id`         | `uuid`        | Primary     |
| `user_id`    | `uuid`        |             |
| `type`       | `text`        |             |
| `title`      | `text`        |             |
| `body`       | `text`        | Nullable    |
| `data`       | `jsonb`       | Nullable    |
| `is_read`    | `bool`        |             |
| `created_at` | `timestamptz` |             |

## Table `reports`

Báo cáo vi phạm từ user gửi đến sysadmin

### Columns

| Name            | Type            | Constraints |
| --------------- | --------------- | ----------- |
| `id`          | `uuid`        | Primary     |
| `reporter_id` | `uuid`        |             |
| `lesson_id`   | `uuid`        |             |
| `reason`      | `text`        |             |
| `status`      | `text`        |             |
| `reviewed_by` | `uuid`        | Nullable    |
| `reviewed_at` | `timestamptz` | Nullable    |
| `created_at`  | `timestamptz` |             |

## Table `user_interaction_logs`

Log tương tác user để training Decision Tree model AI gợi ý

### Columns

| Name                 | Type            | Constraints |
| -------------------- | --------------- | ----------- |
| `id`               | `uuid`        | Primary     |
| `user_id`          | `uuid`        |             |
| `lesson_id`        | `uuid`        |             |
| `interaction_type` | `text`        |             |
| `interaction_data` | `jsonb`       |             |
| `created_at`       | `timestamptz` |             |

## Table `role_applications`

Đơn xin vai trò cộng tác viên, mỗi user chỉ nộp 1 lần

### Columns

| Name                 | Type            | Constraints     |
| -------------------- | --------------- | --------------- |
| `id`               | `uuid`        | Primary         |
| `user_id`          | `uuid`        | Nullable        |
| `requested_role`   | `text`        |                 |
| `reason`           | `text`        |                 |
| `evidence_urls`    | `_text`       | Nullable        |
| `status`           | `text`        |                 |
| `reviewed_by`      | `uuid`        | Nullable        |
| `review_note`      | `text`        | Nullable        |
| `reviewed_at`      | `timestamptz` | Nullable        |
| `created_at`       | `timestamptz` |                 |
| `email`            | `text`        | Nullable        |
| `full_name`        | `text`        | Nullable        |
| `cv_hash`          | `text`        | Nullable        |
| `interview_time`   | `timestamptz` | Nullable        |
| `interview_link`   | `text`        | Nullable        |
| `application_code` | `varchar`     | Nullable Unique |
| `ai_summary`       | `text`        | Nullable        |
| `ai_score`         | `int4`        | Nullable        |

## Table `complaints`

Khiếu nại từ content_creator khi audio bị từ chối

### Columns

| Name               | Type            | Constraints |
| ------------------ | --------------- | ----------- |
| `id`             | `uuid`        | Primary     |
| `complainant_id` | `uuid`        |             |
| `lesson_id`      | `uuid`        | Nullable    |
| `subject`        | `text`        |             |
| `description`    | `text`        |             |
| `status`         | `text`        |             |
| `admin_response` | `text`        | Nullable    |
| `resolved_by`    | `uuid`        | Nullable    |
| `resolved_at`    | `timestamptz` | Nullable    |
| `created_at`     | `timestamptz` |             |

## Table `comment_interactions`

### Columns

| Name                 | Type            | Constraints |
| -------------------- | --------------- | ----------- |
| `id`               | `uuid`        | Primary     |
| `comment_id`       | `uuid`        | Nullable    |
| `user_id`          | `uuid`        | Nullable    |
| `interaction_type` | `text`        | Nullable    |
| `created_at`       | `timestamptz` | Nullable    |

## Table `comment_reports`

### Columns

| Name                | Type            | Constraints |
| ------------------- | --------------- | ----------- |
| `id`              | `uuid`        | Primary     |
| `comment_id`      | `uuid`        | Nullable    |
| `reporter_id`     | `uuid`        | Nullable    |
| `reason`          | `text`        |             |
| `status`          | `text`        | Nullable    |
| `created_at`      | `timestamptz` | Nullable    |
| `ai_result`       | `jsonb`       | Nullable    |
| `ai_processed_at` | `timestamptz` | Nullable    |
| `action_taken`    | `text`        | Nullable    |

## Table `email_otps`

### Columns

| Name           | Type            | Constraints |
| -------------- | --------------- | ----------- |
| `id`         | `uuid`        | Primary     |
| `email`      | `text`        |             |
| `otp_code`   | `text`        |             |
| `expires_at` | `timestamptz` |             |
| `created_at` | `timestamptz` |             |

## Table `application_code_seq`

### Columns

| Name         | Type        | Constraints |
| ------------ | ----------- | ----------- |
| `date_str` | `varchar` | Primary     |
| `last_val` | `int4`    |             |

## Table `user_violations`

### Columns

| Name             | Type            | Constraints |
| ---------------- | --------------- | ----------- |
| `id`           | `uuid`        | Primary     |
| `user_id`      | `uuid`        |             |
| `comment_id`   | `uuid`        | Nullable    |
| `report_id`    | `uuid`        | Nullable    |
| `score`        | `int4`        |             |
| `assess`       | `text`        |             |
| `reason`       | `text`        |             |
| `severity`     | `text`        |             |
| `action_taken` | `text`        |             |
| `created_at`   | `timestamptz` |             |

## Table `system_settings`

### Columns

| Name           | Type            | Constraints |
| -------------- | --------------- | ----------- |
| `key`        | `text`        | Primary     |
| `value`      | `jsonb`       |             |
| `updated_at` | `timestamptz` |             |
| `updated_by` | `uuid`        | Nullable    |

## Table `pending_auto_replies`

### Columns

| Name             | Type            | Constraints |
| ---------------- | --------------- | ----------- |
| `id`           | `uuid`        | Primary     |
| `lesson_id`    | `uuid`        |             |
| `creator_id`   | `uuid`        |             |
| `commenter_id` | `uuid`        |             |
| `comment_id`   | `uuid`        |             |
| `reply_text`   | `text`        |             |
| `scheduled_at` | `timestamptz` |             |
| `created_at`   | `timestamptz` |             |

## Table `communities`

### Columns

| Name                | Type            | Constraints     |
| ------------------- | --------------- | --------------- |
| `id`              | `uuid`        | Primary         |
| `creator_id`      | `uuid`        | Unique          |
| `name`            | `text`        |                 |
| `slug`            | `text`        | Nullable Unique |
| `description`     | `text`        | Nullable        |
| `logo_url`        | `text`        | Nullable        |
| `banner_url`      | `text`        | Nullable        |
| `total_points`    | `int4`        |                 |
| `level`           | `int4`        |                 |
| `tier`            | `text`        |                 |
| `is_recruiting`   | `bool`        |                 |
| `created_at`      | `timestamptz` |                 |
| `updated_at`      | `timestamptz` |                 |
| `category`        | `text`        | Nullable        |
| `season_points`   | `int4`        | Nullable        |
| `freeze_reason`   | `text`        | Nullable        |
| `is_frozen`       | `bool`        | Nullable        |
| `frozen_until`    | `timestamptz` | Nullable        |
| `violation_count` | `int4`        | Nullable        |

## Table `community_members`

### Columns

| Name                     | Type            | Constraints |
| ------------------------ | --------------- | ----------- |
| `id`                   | `uuid`        | Primary     |
| `community_id`         | `uuid`        |             |
| `user_id`              | `uuid`        |             |
| `role`                 | `text`        |             |
| `points_contributed`   | `int4`        |             |
| `streak_count`         | `int4`        |             |
| `joined_at`            | `timestamptz` |             |
| `last_check_in_at`     | `timestamptz` | Nullable    |
| `today_xp_contributed` | `int4`        |             |
| `last_xp_reset_at`     | `timestamptz` | Nullable    |

## Table `community_missions`

### Columns

| Name              | Type            | Constraints |
| ----------------- | --------------- | ----------- |
| `id`            | `uuid`        | Primary     |
| `community_id`  | `uuid`        |             |
| `lesson_id`     | `uuid`        | Nullable    |
| `quiz_id`       | `uuid`        | Nullable    |
| `title`         | `text`        |             |
| `description`   | `text`        | Nullable    |
| `points_reward` | `int4`        |             |
| `is_mandatory`  | `bool`        |             |
| `deadline`      | `timestamptz` | Nullable    |
| `created_at`    | `timestamptz` |             |
| `roadmap_id`    | `uuid`        | Nullable    |
| `step_order`    | `int4`        | Nullable    |

## Table `community_mission_completions`

### Columns

| Name              | Type            | Constraints |
| ----------------- | --------------- | ----------- |
| `id`            | `uuid`        | Primary     |
| `mission_id`    | `uuid`        |             |
| `user_id`       | `uuid`        |             |
| `community_id`  | `uuid`        |             |
| `points_earned` | `int4`        |             |
| `completed_at`  | `timestamptz` |             |

## Table `community_seasons`

### Columns

| Name                    | Type            | Constraints |
| ----------------------- | --------------- | ----------- |
| `id`                  | `uuid`        | Primary     |
| `season_number`       | `int4`        |             |
| `name`                | `text`        |             |
| `status`              | `text`        |             |
| `start_date`          | `timestamptz` |             |
| `end_date`            | `timestamptz` | Nullable    |
| `winner_community_id` | `uuid`        | Nullable    |
| `created_at`          | `timestamptz` |             |

## Table `community_roadmaps`

### Columns

| Name                        | Type            | Constraints |
| --------------------------- | --------------- | ----------- |
| `id`                      | `uuid`        | Primary     |
| `community_id`            | `uuid`        |             |
| `title`                   | `text`        |             |
| `description`             | `text`        | Nullable    |
| `unlock_type`             | `text`        |             |
| `prerequisite_roadmap_id` | `uuid`        | Nullable    |
| `order_index`             | `int4`        |             |
| `created_at`              | `timestamptz` |             |

## Table `community_checkin_logs`

### Columns

| Name              | Type            | Constraints |
| ----------------- | --------------- | ----------- |
| `id`            | `uuid`        | Primary     |
| `user_id`       | `uuid`        |             |
| `community_id`  | `uuid`        |             |
| `check_in_date` | `date`        |             |
| `xp_earned`     | `int4`        |             |
| `created_at`    | `timestamptz` |             |

## RLS Policies

### `profiles`

| Policy                            | Command | Roles               | Action     | USING                                         | WITH CHECK            |
| --------------------------------- | ------- | ------------------- | ---------- | --------------------------------------------- | --------------------- |
| `profiles_select_authenticated` | SELECT  | authenticated       | PERMISSIVE | `true`                                      | —                    |
| `profiles_update_own`           | UPDATE  | authenticated       | PERMISSIVE | `(auth.uid() = id)`                         | `(auth.uid() = id)` |
| `profiles_update_admin`         | UPDATE  | authenticated       | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —                    |
| `profiles_select_own`           | SELECT  | public              | PERMISSIVE | `(auth.uid() = id)`                         | —                    |
| `public_select_profiles`        | SELECT  | anon, authenticated | PERMISSIVE | `true`                                      | —                    |

### `topics`

| Policy                   | Command | Roles               | Action     | USING                                         | WITH CHECK                                    |
| ------------------------ | ------- | ------------------- | ---------- | --------------------------------------------- | --------------------------------------------- |
| `topics_select_all`    | SELECT  | authenticated       | PERMISSIVE | `true`                                      | —                                            |
| `topics_insert_admin`  | INSERT  | authenticated       | PERMISSIVE | —                                            | `(get_current_user_role() = 'admin'::text)` |
| `topics_update_admin`  | UPDATE  | authenticated       | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —                                            |
| `topics_delete_admin`  | DELETE  | authenticated       | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —                                            |
| `public_select_topics` | SELECT  | anon, authenticated | PERMISSIVE | `true`                                      | —                                            |

### `lessons`

| Policy                             | Command | Roles               | Action     | USING                                                                                                                                                                                                              | WITH CHECK                                                                              |
| ---------------------------------- | ------- | ------------------- | ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------------- |
| `lessons_select_user`            | SELECT  | authenticated       | PERMISSIVE | `(((is_approved = true) AND (is_hidden = false)) OR (creator_id = auth.uid()) OR (get_current_user_role() = 'admin'::text) OR ((get_current_user_role() = 'content_reviewer'::text) AND (is_approved = false)))` | —                                                                                      |
| `lessons_insert_creator`         | INSERT  | authenticated       | PERMISSIVE | —                                                                                                                                                                                                                 | `((get_current_user_role() = 'content_creator'::text) AND (creator_id = auth.uid()))` |
| `lessons_update_creator`         | UPDATE  | authenticated       | PERMISSIVE | `(creator_id = auth.uid())`                                                                                                                                                                                      | `(creator_id = auth.uid())`                                                           |
| `lessons_update_reviewer`        | UPDATE  | authenticated       | PERMISSIVE | `(get_current_user_role() = 'content_reviewer'::text)`                                                                                                                                                           | —                                                                                      |
| `lessons_update_admin`           | UPDATE  | authenticated       | PERMISSIVE | `(get_current_user_role() = 'admin'::text)`                                                                                                                                                                      | —                                                                                      |
| `lessons_delete_creator`         | DELETE  | authenticated       | PERMISSIVE | `(creator_id = auth.uid())`                                                                                                                                                                                      | —                                                                                      |
| `lessons_delete_admin`           | DELETE  | authenticated       | PERMISSIVE | `(get_current_user_role() = 'admin'::text)`                                                                                                                                                                      | —                                                                                      |
| `public_select_approved_lessons` | SELECT  | anon, authenticated | PERMISSIVE | `((is_approved = true) AND (is_hidden = false) AND (is_community_only = false))`                                                                                                                                 | —                                                                                      |

### `quiz_questions`

| Policy                            | Command | Roles         | Action     | USING                                                                                                                            | WITH CHECK                                                                                                                       |
| --------------------------------- | ------- | ------------- | ---------- | -------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| `quiz_questions_select`         | SELECT  | authenticated | PERMISSIVE | `true`                                                                                                                         | —                                                                                                                               |
| `quiz_questions_insert_creator` | INSERT  | authenticated | PERMISSIVE | —                                                                                                                               | `(EXISTS ( SELECT 1    FROM lessons   WHERE ((lessons.id = quiz_questions.lesson_id) AND (lessons.creator_id = auth.uid()))))` |
| `quiz_questions_update_creator` | UPDATE  | authenticated | PERMISSIVE | `(EXISTS ( SELECT 1    FROM lessons   WHERE ((lessons.id = quiz_questions.lesson_id) AND (lessons.creator_id = auth.uid()))))` | —                                                                                                                               |
| `quiz_questions_delete_creator` | DELETE  | authenticated | PERMISSIVE | `(EXISTS ( SELECT 1    FROM lessons   WHERE ((lessons.id = quiz_questions.lesson_id) AND (lessons.creator_id = auth.uid()))))` | —                                                                                                                               |

### `quiz_attempts`

| Policy                       | Command | Roles         | Action     | USING                      | WITH CHECK                 |
| ---------------------------- | ------- | ------------- | ---------- | -------------------------- | -------------------------- |
| `quiz_attempts_select_own` | SELECT  | authenticated | PERMISSIVE | `(user_id = auth.uid())` | —                         |
| `quiz_attempts_insert_own` | INSERT  | authenticated | PERMISSIVE | —                         | `(user_id = auth.uid())` |

### `playlists`

| Policy                   | Command | Roles         | Action     | USING                                                           | WITH CHECK                  |
| ------------------------ | ------- | ------------- | ---------- | --------------------------------------------------------------- | --------------------------- |
| `playlists_select`     | SELECT  | authenticated | PERMISSIVE | `((owner_id = auth.uid()) OR (is_public = true))`             | —                          |
| `playlists_insert_own` | INSERT  | authenticated | PERMISSIVE | —                                                              | `(owner_id = auth.uid())` |
| `playlists_update_own` | UPDATE  | authenticated | PERMISSIVE | `(owner_id = auth.uid())`                                     | `(owner_id = auth.uid())` |
| `playlists_delete_own` | DELETE  | authenticated | PERMISSIVE | `((owner_id = auth.uid()) AND (is_default_favorite = false))` | —                          |

### `playlist_items`

| Policy                        | Command | Roles         | Action     | USING                                                                                                                                                                    | WITH CHECK                                                                                                                             |
| ----------------------------- | ------- | ------------- | ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------- |
| `playlist_items_select`     | SELECT  | authenticated | PERMISSIVE | `(EXISTS ( SELECT 1    FROM playlists   WHERE ((playlists.id = playlist_items.playlist_id) AND ((playlists.owner_id = auth.uid()) OR (playlists.is_public = true)))))` | —                                                                                                                                     |
| `playlist_items_insert_own` | INSERT  | authenticated | PERMISSIVE | —                                                                                                                                                                       | `(EXISTS ( SELECT 1    FROM playlists   WHERE ((playlists.id = playlist_items.playlist_id) AND (playlists.owner_id = auth.uid()))))` |
| `playlist_items_delete_own` | DELETE  | authenticated | PERMISSIVE | `(EXISTS ( SELECT 1    FROM playlists   WHERE ((playlists.id = playlist_items.playlist_id) AND (playlists.owner_id = auth.uid()))))`                                   | —                                                                                                                                     |

### `listening_history`

| Policy                           | Command | Roles         | Action     | USING                      | WITH CHECK                 |
| -------------------------------- | ------- | ------------- | ---------- | -------------------------- | -------------------------- |
| `listening_history_select_own` | SELECT  | authenticated | PERMISSIVE | `(user_id = auth.uid())` | —                         |
| `listening_history_insert_own` | INSERT  | authenticated | PERMISSIVE | —                         | `(user_id = auth.uid())` |
| `listening_history_update_own` | UPDATE  | authenticated | PERMISSIVE | `(user_id = auth.uid())` | `(user_id = auth.uid())` |

### `comments`

| Policy                             | Command | Roles         | Action     | USING                                                                                                                      | WITH CHECK                 |
| ---------------------------------- | ------- | ------------- | ---------- | -------------------------------------------------------------------------------------------------------------------------- | -------------------------- |
| `comments_select`                | SELECT  | authenticated | PERMISSIVE | `(is_deleted = false)`                                                                                                   | —                         |
| `comments_insert_own`            | INSERT  | authenticated | PERMISSIVE | —                                                                                                                         | `(user_id = auth.uid())` |
| `comments_update_lesson_creator` | UPDATE  | authenticated | PERMISSIVE | `(EXISTS ( SELECT 1    FROM lessons   WHERE ((lessons.id = comments.lesson_id) AND (lessons.creator_id = auth.uid()))))` | —                         |
| `comments_update_admin`          | UPDATE  | authenticated | PERMISSIVE | `(EXISTS ( SELECT 1    FROM profiles   WHERE ((profiles.id = auth.uid()) AND (profiles.role = 'admin'::text))))`         | —                         |
| `comments_update_own`            | UPDATE  | authenticated | PERMISSIVE | `(user_id = auth.uid())`                                                                                                 | `(user_id = auth.uid())` |

### `notifications`

| Policy                                           | Command | Roles         | Action     | USING                      | WITH CHECK                 |
| ------------------------------------------------ | ------- | ------------- | ---------- | -------------------------- | -------------------------- |
| `Users can view their own notifications`       | SELECT  | authenticated | PERMISSIVE | `(auth.uid() = user_id)` | —                         |
| `Users can update their own notifications`     | UPDATE  | authenticated | PERMISSIVE | `(auth.uid() = user_id)` | `(auth.uid() = user_id)` |
| `Users can delete their own notifications`     | DELETE  | authenticated | PERMISSIVE | `(auth.uid() = user_id)` | —                         |
| `Authenticated users can insert notifications` | INSERT  | authenticated | PERMISSIVE | —                         | `true`                   |
| `notifications_select_own`                     | SELECT  | authenticated | PERMISSIVE | `(user_id = auth.uid())` | —                         |
| `notifications_insert_service`                 | INSERT  | authenticated | PERMISSIVE | —                         | `true`                   |
| `notifications_update_own`                     | UPDATE  | authenticated | PERMISSIVE | `(user_id = auth.uid())` | `(user_id = auth.uid())` |

### `ratings`

| Policy                 | Command | Roles         | Action     | USING                      | WITH CHECK                 |
| ---------------------- | ------- | ------------- | ---------- | -------------------------- | -------------------------- |
| `ratings_select`     | SELECT  | authenticated | PERMISSIVE | `true`                   | —                         |
| `ratings_insert_own` | INSERT  | authenticated | PERMISSIVE | —                         | `(user_id = auth.uid())` |
| `ratings_update_own` | UPDATE  | authenticated | PERMISSIVE | `(user_id = auth.uid())` | `(user_id = auth.uid())` |
| `ratings_delete_own` | DELETE  | authenticated | PERMISSIVE | `(user_id = auth.uid())` | —                         |

### `follows`

| Policy                 | Command | Roles         | Action     | USING                          | WITH CHECK                     |
| ---------------------- | ------- | ------------- | ---------- | ------------------------------ | ------------------------------ |
| `follows_select`     | SELECT  | authenticated | PERMISSIVE | `true`                       | —                             |
| `follows_insert_own` | INSERT  | authenticated | PERMISSIVE | —                             | `(follower_id = auth.uid())` |
| `follows_delete_own` | DELETE  | authenticated | PERMISSIVE | `(follower_id = auth.uid())` | —                             |

### `reports`

| Policy                   | Command | Roles         | Action     | USING                                         | WITH CHECK                     |
| ------------------------ | ------- | ------------- | ---------- | --------------------------------------------- | ------------------------------ |
| `reports_insert_own`   | INSERT  | authenticated | PERMISSIVE | —                                            | `(reporter_id = auth.uid())` |
| `reports_select_own`   | SELECT  | authenticated | PERMISSIVE | `(reporter_id = auth.uid())`                | —                             |
| `reports_select_admin` | SELECT  | authenticated | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —                             |
| `reports_update_admin` | UPDATE  | authenticated | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —                             |

### `user_interaction_logs`

| Policy                            | Command | Roles         | Action     | USING                                         | WITH CHECK                 |
| --------------------------------- | ------- | ------------- | ---------- | --------------------------------------------- | -------------------------- |
| `interaction_logs_select_own`   | SELECT  | authenticated | PERMISSIVE | `(user_id = auth.uid())`                    | —                         |
| `interaction_logs_insert_own`   | INSERT  | authenticated | PERMISSIVE | —                                            | `(user_id = auth.uid())` |
| `interaction_logs_select_admin` | SELECT  | authenticated | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —                         |

### `complaints`

| Policy                      | Command | Roles         | Action     | USING                                         | WITH CHECK                        |
| --------------------------- | ------- | ------------- | ---------- | --------------------------------------------- | --------------------------------- |
| `complaints_update_admin` | UPDATE  | authenticated | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —                                |
| `complaints_select_own`   | SELECT  | authenticated | PERMISSIVE | `(complainant_id = auth.uid())`             | —                                |
| `complaints_select_admin` | SELECT  | authenticated | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —                                |
| `complaints_insert_own`   | INSERT  | authenticated | PERMISSIVE | —                                            | `(complainant_id = auth.uid())` |

### `role_applications`

| Policy                             | Command | Roles         | Action     | USING                                         | WITH CHECK                 |
| ---------------------------------- | ------- | ------------- | ---------- | --------------------------------------------- | -------------------------- |
| `role_applications_select_own`   | SELECT  | authenticated | PERMISSIVE | `(user_id = auth.uid())`                    | —                         |
| `role_applications_select_admin` | SELECT  | authenticated | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —                         |
| `role_applications_insert_own`   | INSERT  | authenticated | PERMISSIVE | —                                            | `(user_id = auth.uid())` |
| `role_applications_update_admin` | UPDATE  | authenticated | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —                         |
| `role_applications_insert_anon`  | INSERT  | anon          | PERMISSIVE | —                                            | `true`                   |

### `comment_interactions`

| Policy                 | Command | Roles  | Action     | USING    | WITH CHECK |
| ---------------------- | ------- | ------ | ---------- | -------- | ---------- |
| `Cho phép tất cả` | ALL     | public | PERMISSIVE | `true` | —         |

### `comment_reports`

| Policy                           | Command | Roles  | Action     | USING    | WITH CHECK |
| -------------------------------- | ------- | ------ | ---------- | -------- | ---------- |
| `Cho phép tất cả báo cáo` | ALL     | public | PERMISSIVE | `true` | —         |

### `user_violations`

| Policy                           | Command | Roles         | Action     | USING                                         | WITH CHECK |
| -------------------------------- | ------- | ------------- | ---------- | --------------------------------------------- | ---------- |
| `user_violations_select_admin` | SELECT  | authenticated | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —         |
| `user_violations_insert_admin` | ALL     | authenticated | PERMISSIVE | `true`                                      | —         |

### `system_settings`

| Policy                         | Command | Roles         | Action     | USING    | WITH CHECK |
| ------------------------------ | ------- | ------------- | ---------- | -------- | ---------- |
| `system_settings_select_all` | SELECT  | authenticated | PERMISSIVE | `true` | —         |
| `system_settings_admin`      | ALL     | authenticated | PERMISSIVE | `true` | —         |

### `pending_auto_replies`

| Policy                         | Command | Roles         | Action     | USING    | WITH CHECK |
| ------------------------------ | ------- | ------------- | ---------- | -------- | ---------- |
| `pending_auto_replies_admin` | ALL     | authenticated | PERMISSIVE | `true` | —         |

### `community_seasons`

| Policy                           | Command | Roles               | Action     | USING    | WITH CHECK |
| -------------------------------- | ------- | ------------------- | ---------- | -------- | ---------- |
| `community_seasons_select_all` | SELECT  | anon, authenticated | PERMISSIVE | `true` | —         |
| `community_seasons_admin_all`  | ALL     | authenticated       | PERMISSIVE | `true` | —         |

### `community_roadmaps`

| Policy                             | Command | Roles               | Action     | USING    | WITH CHECK |
| ---------------------------------- | ------- | ------------------- | ---------- | -------- | ---------- |
| `community_roadmaps_select_all`  | SELECT  | anon, authenticated | PERMISSIVE | `true` | —         |
| `community_roadmaps_creator_all` | ALL     | authenticated       | PERMISSIVE | `true` | —         |

### `community_missions`

| Policy                             | Command | Roles               | Action     | USING    | WITH CHECK |
| ---------------------------------- | ------- | ------------------- | ---------- | -------- | ---------- |
| `community_missions_select_all`  | SELECT  | anon, authenticated | PERMISSIVE | `true` | —         |
| `community_missions_creator_all` | ALL     | authenticated       | PERMISSIVE | `true` | —         |

### `communities`

| Policy                                  | Command | Roles               | Action     | USING                                                                                                                            | WITH CHECK                                                                                                                       |
| --------------------------------------- | ------- | ------------------- | ---------- | -------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| `communities_select_policy`           | SELECT  | anon, authenticated | PERMISSIVE | `true`                                                                                                                         | —                                                                                                                               |
| `communities_update_creator_or_admin` | UPDATE  | authenticated       | PERMISSIVE | `((creator_id = auth.uid()) OR (( SELECT profiles.role    FROM profiles   WHERE (profiles.id = auth.uid())) = 'admin'::text))` | `((creator_id = auth.uid()) OR (( SELECT profiles.role    FROM profiles   WHERE (profiles.id = auth.uid())) = 'admin'::text))` |

### `community_members`

| Policy                              | Command | Roles               | Action     | USING                                                                                                                                                                                                                                                         | WITH CHECK                 |
| ----------------------------------- | ------- | ------------------- | ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------- |
| `community_members_select_policy` | SELECT  | anon, authenticated | PERMISSIVE | `true`                                                                                                                                                                                                                                                      | —                         |
| `community_members_insert_policy` | INSERT  | authenticated       | PERMISSIVE | —                                                                                                                                                                                                                                                            | `(user_id = auth.uid())` |
| `community_members_delete_policy` | DELETE  | authenticated       | PERMISSIVE | `((user_id = auth.uid()) OR (EXISTS ( SELECT 1    FROM communities c   WHERE ((c.id = community_members.community_id) AND (c.creator_id = auth.uid())))) OR (( SELECT profiles.role    FROM profiles   WHERE (profiles.id = auth.uid())) = 'admin'::text))` | —                         |

### `community_mission_completions`

| Policy                                          | Command | Roles               | Action     | USING    | WITH CHECK                 |
| ----------------------------------------------- | ------- | ------------------- | ---------- | -------- | -------------------------- |
| `community_mission_completions_select_policy` | SELECT  | anon, authenticated | PERMISSIVE | `true` | —                         |
| `community_mission_completions_insert_policy` | INSERT  | authenticated       | PERMISSIVE | —       | `(user_id = auth.uid())` |
