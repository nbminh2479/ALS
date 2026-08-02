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

| Name                  | Type            | Constraints |
| --------------------- | --------------- | ----------- |
| `id`                | `uuid`        | Primary     |
| `title`             | `text`        |             |
| `description`       | `text`        | Nullable    |
| `audio_url`         | `text`        |             |
| `duration_seconds`  | `int4`        |             |
| `topic_id`          | `int4`        |             |
| `creator_id`        | `uuid`        |             |
| `is_approved`       | `bool`        |             |
| `approved_by`       | `uuid`        | Nullable    |
| `approved_at`       | `timestamptz` | Nullable    |
| `is_hidden`         | `bool`        |             |
| `allow_comments`    | `bool`        |             |
| `listen_count`      | `int4`        |             |
| `avg_rating`        | `numeric`     |             |
| `rating_count`      | `int4`        |             |
| `created_at`        | `timestamptz` |             |
| `updated_at`        | `timestamptz` |             |
| `rejection_reason`  | `text`        | Nullable    |
| `auto_reply_config` | `jsonb`       | Nullable    |
| `is_community_only` | `bool`        | Nullable    |
| `is_seek_disabled`  | `bool`        | Nullable    |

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
| `lesson_id`      | `uuid`        |             |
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

| Name              | Type            | Constraints     |
| ----------------- | --------------- | --------------- |
| `id`            | `uuid`        | Primary         |
| `creator_id`    | `uuid`        | Unique          |
| `name`          | `text`        |                 |
| `slug`          | `text`        | Nullable Unique |
| `description`   | `text`        | Nullable        |
| `logo_url`      | `text`        | Nullable        |
| `banner_url`    | `text`        | Nullable        |
| `total_points`  | `int4`        |                 |
| `level`         | `int4`        |                 |
| `tier`          | `text`        |                 |
| `is_recruiting` | `bool`        |                 |
| `created_at`    | `timestamptz` |                 |
| `updated_at`    | `timestamptz` |                 |
| `category`      | `text`        | Nullable        |
| `season_points` | `int4`        | Nullable        |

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

## RLS Policies

### `profiles`

| Policy                            | Command | Roles         | Action     | USING                                         | WITH CHECK            |
| --------------------------------- | ------- | ------------- | ---------- | --------------------------------------------- | --------------------- |
| `profiles_select_authenticated` | SELECT  | authenticated | PERMISSIVE | `true`                                      | —                    |
| `profiles_update_own`           | UPDATE  | authenticated | PERMISSIVE | `(auth.uid() = id)`                         | `(auth.uid() = id)` |
| `profiles_update_admin`         | UPDATE  | authenticated | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —                    |
| `profiles_select_own`           | SELECT  | public        | PERMISSIVE | `(auth.uid() = id)`                         | —                    |

### `topics`

| Policy                  | Command | Roles         | Action     | USING                                         | WITH CHECK                                    |
| ----------------------- | ------- | ------------- | ---------- | --------------------------------------------- | --------------------------------------------- |
| `topics_select_all`   | SELECT  | authenticated | PERMISSIVE | `true`                                      | —                                            |
| `topics_insert_admin` | INSERT  | authenticated | PERMISSIVE | —                                            | `(get_current_user_role() = 'admin'::text)` |
| `topics_update_admin` | UPDATE  | authenticated | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —                                            |
| `topics_delete_admin` | DELETE  | authenticated | PERMISSIVE | `(get_current_user_role() = 'admin'::text)` | —                                            |

### `lessons`

| Policy                      | Command | Roles         | Action     | USING                                                                                                                                                                                                              | WITH CHECK                                                                              |
| --------------------------- | ------- | ------------- | ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------------- |
| `lessons_select_user`     | SELECT  | authenticated | PERMISSIVE | `(((is_approved = true) AND (is_hidden = false)) OR (creator_id = auth.uid()) OR (get_current_user_role() = 'admin'::text) OR ((get_current_user_role() = 'content_reviewer'::text) AND (is_approved = false)))` | —                                                                                      |
| `lessons_insert_creator`  | INSERT  | authenticated | PERMISSIVE | —                                                                                                                                                                                                                 | `((get_current_user_role() = 'content_creator'::text) AND (creator_id = auth.uid()))` |
| `lessons_update_creator`  | UPDATE  | authenticated | PERMISSIVE | `(creator_id = auth.uid())`                                                                                                                                                                                      | `(creator_id = auth.uid())`                                                           |
| `lessons_update_reviewer` | UPDATE  | authenticated | PERMISSIVE | `(get_current_user_role() = 'content_reviewer'::text)`                                                                                                                                                           | —                                                                                      |
| `lessons_update_admin`    | UPDATE  | authenticated | PERMISSIVE | `(get_current_user_role() = 'admin'::text)`                                                                                                                                                                      | —                                                                                      |
| `lessons_delete_creator`  | DELETE  | authenticated | PERMISSIVE | `(creator_id = auth.uid())`                                                                                                                                                                                      | —                                                                                      |
| `lessons_delete_admin`    | DELETE  | authenticated | PERMISSIVE | `(get_current_user_role() = 'admin'::text)`                                                                                                                                                                      | —                                                                                      |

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

### `notifications`

| Policy                           | Command | Roles         | Action     | USING                      | WITH CHECK                 |
| -------------------------------- | ------- | ------------- | ---------- | -------------------------- | -------------------------- |
| `notifications_select_own`     | SELECT  | authenticated | PERMISSIVE | `(user_id = auth.uid())` | —                         |
| `notifications_insert_service` | INSERT  | authenticated | PERMISSIVE | —                         | `true`                   |
| `notifications_update_own`     | UPDATE  | authenticated | PERMISSIVE | `(user_id = auth.uid())` | `(user_id = auth.uid())` |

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

### `communities`

| Policy                      | Command | Roles               | Action     | USING    | WITH CHECK |
| --------------------------- | ------- | ------------------- | ---------- | -------- | ---------- |
| `communities_select_all`  | SELECT  | anon, authenticated | PERMISSIVE | `true` | —         |
| `communities_creator_all` | ALL     | authenticated       | PERMISSIVE | `true` | —         |

### `community_seasons`

| Policy                           | Command | Roles               | Action     | USING    | WITH CHECK |
| -------------------------------- | ------- | ------------------- | ---------- | -------- | ---------- |
| `community_seasons_select_all` | SELECT  | anon, authenticated | PERMISSIVE | `true` | —         |
| `community_seasons_admin_all`  | ALL     | authenticated       | PERMISSIVE | `true` | —         |

### `community_members`

| Policy                           | Command | Roles               | Action     | USING    | WITH CHECK |
| -------------------------------- | ------- | ------------------- | ---------- | -------- | ---------- |
| `community_members_select_all` | SELECT  | anon, authenticated | PERMISSIVE | `true` | —         |
| `community_members_user_all`   | ALL     | authenticated       | PERMISSIVE | `true` | —         |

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

### `community_mission_completions`

| Policy                                       | Command | Roles               | Action     | USING    | WITH CHECK |
| -------------------------------------------- | ------- | ------------------- | ---------- | -------- | ---------- |
| `community_mission_completions_select_all` | SELECT  | anon, authenticated | PERMISSIVE | `true` | —         |
| `community_mission_completions_user_all`   | ALL     | authenticated       | PERMISSIVE | `true` | —         |

code sql

-- WARNING: This schema is for context only and is not meant to be run.
-- Table order and constraints may not be valid for execution.

CREATE TABLE public.profiles (
  id uuid NOT NULL,
  role text NOT NULL DEFAULT 'user'::text CHECK (role = ANY (ARRAY['user'::text, 'admin'::text, 'content_creator'::text, 'content_reviewer'::text])),
  full_name text,
  avatar_url text,
  bio text,
  is_active boolean NOT NULL DEFAULT true,
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  username text NOT NULL UNIQUE,
  username_changed boolean DEFAULT false,
  contact_email text,
  banned_until timestamp with time zone,
  comment_banned_until timestamp with time zone,
  is_comment_disabled boolean DEFAULT false,
  CONSTRAINT profiles_pkey PRIMARY KEY (id),
  CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id)
);
CREATE TABLE public.topics (
  id integer NOT NULL DEFAULT nextval('topics_id_seq'::regclass),
  name text NOT NULL,
  description text,
  icon_url text,
  parent_topic_id integer,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT topics_pkey PRIMARY KEY (id),
  CONSTRAINT topics_parent_topic_id_fkey FOREIGN KEY (parent_topic_id) REFERENCES public.topics(id)
);
CREATE TABLE public.lessons (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text,
  audio_url text NOT NULL,
  duration_seconds integer NOT NULL DEFAULT 0,
  topic_id integer NOT NULL,
  creator_id uuid NOT NULL,
  is_approved boolean NOT NULL DEFAULT false,
  approved_by uuid,
  approved_at timestamp with time zone,
  is_hidden boolean NOT NULL DEFAULT false,
  allow_comments boolean NOT NULL DEFAULT true,
  listen_count integer NOT NULL DEFAULT 0,
  avg_rating numeric NOT NULL DEFAULT 0.0,
  rating_count integer NOT NULL DEFAULT 0,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  rejection_reason text,
  auto_reply_config jsonb DEFAULT '{"delayMinutes": 0, "autoReplyMode": "preset", "presetReplies": ["Cảm ơn bạn rất nhiều vì đã lắng nghe bài đọc! Chúc bạn học tập thật tốt và tràn đầy cảm hứng nhé! ❤️", "Cảm ơn ý kiến đóng góp tuyệt vời của bạn! Đừng quên theo dõi kênh để không bỏ lỡ các bài audio mới nhất nhé!", "Chào bạn, nếu có bất kỳ thắc mắc nào ở các mốc thời gian, hãy để lại bình luận để kênh hỗ trợ bạn ngay nhé!"], "isAutoReplyEnabled": false}'::jsonb,
  is_community_only boolean DEFAULT false,
  is_seek_disabled boolean DEFAULT false,
  CONSTRAINT lessons_pkey PRIMARY KEY (id),
  CONSTRAINT lessons_creator_id_fkey FOREIGN KEY (creator_id) REFERENCES public.profiles(id),
  CONSTRAINT lessons_approved_by_fkey FOREIGN KEY (approved_by) REFERENCES public.profiles(id),
  CONSTRAINT lessons_topic_id_fkey FOREIGN KEY (topic_id) REFERENCES public.topics(id)
);
CREATE TABLE public.quiz_questions (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  lesson_id uuid NOT NULL,
  question_text text NOT NULL,
  options jsonb NOT NULL,
  correct_option_index integer NOT NULL CHECK (correct_option_index >= 0 AND correct_option_index <= 3),
  order_index integer NOT NULL DEFAULT 0,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  timestamp_seconds integer DEFAULT 0,
  CONSTRAINT quiz_questions_pkey PRIMARY KEY (id),
  CONSTRAINT quiz_questions_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES public.lessons(id)
);
CREATE TABLE public.quiz_attempts (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  question_id uuid NOT NULL,
  lesson_id uuid NOT NULL,
  selected_option_index integer NOT NULL,
  is_correct boolean NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT quiz_attempts_pkey PRIMARY KEY (id),
  CONSTRAINT quiz_attempts_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id),
  CONSTRAINT quiz_attempts_question_id_fkey FOREIGN KEY (question_id) REFERENCES public.quiz_questions(id),
  CONSTRAINT quiz_attempts_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES public.lessons(id)
);
CREATE TABLE public.playlists (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL,
  name text NOT NULL,
  description text,
  is_default_favorite boolean NOT NULL DEFAULT false,
  is_public boolean NOT NULL DEFAULT false,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT playlists_pkey PRIMARY KEY (id),
  CONSTRAINT playlists_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES public.profiles(id)
);
CREATE TABLE public.playlist_items (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  playlist_id uuid NOT NULL,
  lesson_id uuid NOT NULL,
  order_index integer NOT NULL DEFAULT 0,
  added_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT playlist_items_pkey PRIMARY KEY (id),
  CONSTRAINT playlist_items_playlist_id_fkey FOREIGN KEY (playlist_id) REFERENCES public.playlists(id),
  CONSTRAINT playlist_items_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES public.lessons(id)
);
CREATE TABLE public.listening_history (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  lesson_id uuid NOT NULL,
  listened_duration_seconds integer NOT NULL DEFAULT 0,
  completed boolean NOT NULL DEFAULT false,
  last_position_seconds integer NOT NULL DEFAULT 0,
  listened_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT listening_history_pkey PRIMARY KEY (id),
  CONSTRAINT listening_history_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id),
  CONSTRAINT listening_history_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES public.lessons(id)
);
CREATE TABLE public.comments (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  lesson_id uuid NOT NULL,
  user_id uuid NOT NULL,
  parent_comment_id uuid,
  content text NOT NULL,
  is_deleted boolean NOT NULL DEFAULT false,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  is_pinned boolean DEFAULT false,
  CONSTRAINT comments_pkey PRIMARY KEY (id),
  CONSTRAINT comments_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES public.lessons(id),
  CONSTRAINT comments_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id),
  CONSTRAINT comments_parent_comment_id_fkey FOREIGN KEY (parent_comment_id) REFERENCES public.comments(id)
);
CREATE TABLE public.ratings (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  lesson_id uuid NOT NULL,
  user_id uuid NOT NULL,
  score integer NOT NULL CHECK (score >= 1 AND score <= 5),
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT ratings_pkey PRIMARY KEY (id),
  CONSTRAINT ratings_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES public.lessons(id),
  CONSTRAINT ratings_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id)
);
CREATE TABLE public.follows (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  follower_id uuid NOT NULL,
  following_id uuid NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT follows_pkey PRIMARY KEY (id),
  CONSTRAINT follows_follower_id_fkey FOREIGN KEY (follower_id) REFERENCES public.profiles(id),
  CONSTRAINT follows_following_id_fkey FOREIGN KEY (following_id) REFERENCES public.profiles(id)
);
CREATE TABLE public.notifications (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  type text NOT NULL CHECK (type = ANY (ARRAY['new_lesson'::text, 'lesson_approved'::text, 'lesson_rejected'::text, 'comment_reply'::text, 'new_follower'::text, 'report_resolved'::text, 'account_locked'::text, 'system'::text])),
  title text NOT NULL,
  body text,
  data jsonb DEFAULT '{}'::jsonb,
  is_read boolean NOT NULL DEFAULT false,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT notifications_pkey PRIMARY KEY (id),
  CONSTRAINT notifications_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id)
);
CREATE TABLE public.reports (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  reporter_id uuid NOT NULL,
  lesson_id uuid NOT NULL,
  reason text NOT NULL,
  status text NOT NULL DEFAULT 'pending'::text CHECK (status = ANY (ARRAY['pending'::text, 'reviewed'::text, 'resolved'::text, 'dismissed'::text])),
  reviewed_by uuid,
  reviewed_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT reports_pkey PRIMARY KEY (id),
  CONSTRAINT reports_reporter_id_fkey FOREIGN KEY (reporter_id) REFERENCES public.profiles(id),
  CONSTRAINT reports_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES public.lessons(id),
  CONSTRAINT reports_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES public.profiles(id)
);
CREATE TABLE public.user_interaction_logs (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  lesson_id uuid NOT NULL,
  interaction_type text NOT NULL CHECK (interaction_type = ANY (ARRAY['listen'::text, 'replay'::text, 'quiz_attempt'::text, 'add_playlist'::text, 'complete'::text, 'search_click'::text, 'recommendation_click'::text])),
  interaction_data jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT user_interaction_logs_pkey PRIMARY KEY (id),
  CONSTRAINT user_interaction_logs_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id),
  CONSTRAINT user_interaction_logs_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES public.lessons(id)
);
CREATE TABLE public.role_applications (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid,
  requested_role text NOT NULL CHECK (requested_role = ANY (ARRAY['content_creator'::text, 'content_reviewer'::text])),
  reason text NOT NULL,
  evidence_urls ARRAY DEFAULT '{}'::text[],
  status text NOT NULL DEFAULT 'pending'::text CHECK (status = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text])),
  reviewed_by uuid,
  review_note text,
  reviewed_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  email text,
  full_name text,
  cv_hash text,
  interview_time timestamp with time zone,
  interview_link text,
  application_code character varying UNIQUE,
  ai_summary text,
  ai_score integer,
  CONSTRAINT role_applications_pkey PRIMARY KEY (id),
  CONSTRAINT role_applications_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id),
  CONSTRAINT role_applications_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES public.profiles(id)
);
CREATE TABLE public.complaints (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  complainant_id uuid NOT NULL,
  lesson_id uuid NOT NULL,
  subject text NOT NULL,
  description text NOT NULL,
  status text NOT NULL DEFAULT 'pending'::text CHECK (status = ANY (ARRAY['pending'::text, 'reviewing'::text, 'resolved'::text, 'dismissed'::text])),
  admin_response text,
  resolved_by uuid,
  resolved_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT complaints_pkey PRIMARY KEY (id),
  CONSTRAINT complaints_complainant_id_fkey FOREIGN KEY (complainant_id) REFERENCES public.profiles(id),
  CONSTRAINT complaints_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES public.lessons(id),
  CONSTRAINT complaints_resolved_by_fkey FOREIGN KEY (resolved_by) REFERENCES public.profiles(id)
);
CREATE TABLE public.comment_interactions (
  id uuid NOT NULL DEFAULT uuid_generate_v4(),
  comment_id uuid,
  user_id uuid,
  interaction_type text CHECK (interaction_type = ANY (ARRAY['like'::text, 'dislike'::text])),
  created_at timestamp with time zone DEFAULT now(),
  CONSTRAINT comment_interactions_pkey PRIMARY KEY (id),
  CONSTRAINT comment_interactions_comment_id_fkey FOREIGN KEY (comment_id) REFERENCES public.comments(id),
  CONSTRAINT comment_interactions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id)
);
CREATE TABLE public.comment_reports (
  id uuid NOT NULL DEFAULT uuid_generate_v4(),
  comment_id uuid,
  reporter_id uuid,
  reason text NOT NULL,
  status text DEFAULT 'pending'::text CHECK (status = ANY (ARRAY['pending'::text, 'resolved'::text, 'dismissed'::text])),
  created_at timestamp with time zone DEFAULT now(),
  ai_result jsonb,
  ai_processed_at timestamp with time zone,
  action_taken text,
  CONSTRAINT comment_reports_pkey PRIMARY KEY (id),
  CONSTRAINT comment_reports_comment_id_fkey FOREIGN KEY (comment_id) REFERENCES public.comments(id),
  CONSTRAINT comment_reports_reporter_id_fkey FOREIGN KEY (reporter_id) REFERENCES public.profiles(id)
);
CREATE TABLE public.email_otps (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  email text NOT NULL,
  otp_code text NOT NULL,
  expires_at timestamp with time zone NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT email_otps_pkey PRIMARY KEY (id)
);
CREATE TABLE public.application_code_seq (
  date_str character varying NOT NULL,
  last_val integer NOT NULL DEFAULT 1000,
  CONSTRAINT application_code_seq_pkey PRIMARY KEY (date_str)
);
CREATE TABLE public.user_violations (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  comment_id uuid,
  report_id uuid,
  score integer NOT NULL DEFAULT 0,
  assess text NOT NULL,
  reason text NOT NULL,
  severity text NOT NULL CHECK (severity = ANY (ARRAY['severe'::text, 'mild'::text])),
  action_taken text NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT user_violations_pkey PRIMARY KEY (id),
  CONSTRAINT user_violations_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id),
  CONSTRAINT user_violations_comment_id_fkey FOREIGN KEY (comment_id) REFERENCES public.comments(id),
  CONSTRAINT user_violations_report_id_fkey FOREIGN KEY (report_id) REFERENCES public.comment_reports(id)
);
CREATE TABLE public.system_settings (
  key text NOT NULL,
  value jsonb NOT NULL,
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_by uuid,
  CONSTRAINT system_settings_pkey PRIMARY KEY (key),
  CONSTRAINT system_settings_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES public.profiles(id)
);
CREATE TABLE public.pending_auto_replies (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  lesson_id uuid NOT NULL,
  creator_id uuid NOT NULL,
  commenter_id uuid NOT NULL,
  comment_id uuid NOT NULL,
  reply_text text NOT NULL,
  scheduled_at timestamp with time zone NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT pending_auto_replies_pkey PRIMARY KEY (id),
  CONSTRAINT pending_auto_replies_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES public.lessons(id),
  CONSTRAINT pending_auto_replies_creator_id_fkey FOREIGN KEY (creator_id) REFERENCES public.profiles(id),
  CONSTRAINT pending_auto_replies_commenter_id_fkey FOREIGN KEY (commenter_id) REFERENCES public.profiles(id),
  CONSTRAINT pending_auto_replies_comment_id_fkey FOREIGN KEY (comment_id) REFERENCES public.comments(id)
);
CREATE TABLE public.communities (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  creator_id uuid NOT NULL UNIQUE,
  name text NOT NULL,
  slug text UNIQUE,
  description text,
  logo_url text,
  banner_url text,
  total_points integer NOT NULL DEFAULT 0,
  level integer NOT NULL DEFAULT 1,
  tier text NOT NULL DEFAULT 'Bronze'::text CHECK (tier = ANY (ARRAY['Bronze'::text, 'Silver'::text, 'Gold'::text, 'Platinum'::text, 'Diamond'::text])),
  is_recruiting boolean NOT NULL DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  category text DEFAULT 'General'::text,
  season_points integer DEFAULT 0,
  CONSTRAINT communities_pkey PRIMARY KEY (id),
  CONSTRAINT communities_creator_id_fkey FOREIGN KEY (creator_id) REFERENCES public.profiles(id)
);
CREATE TABLE public.community_members (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  community_id uuid NOT NULL,
  user_id uuid NOT NULL,
  role text NOT NULL DEFAULT 'member'::text CHECK (role = ANY (ARRAY['owner'::text, 'admin'::text, 'member'::text])),
  points_contributed integer NOT NULL DEFAULT 0,
  streak_count integer NOT NULL DEFAULT 0,
  joined_at timestamp with time zone NOT NULL DEFAULT now(),
  last_check_in_at timestamp with time zone,
  today_xp_contributed integer NOT NULL DEFAULT 0,
  last_xp_reset_at timestamp with time zone DEFAULT now(),
  CONSTRAINT community_members_pkey PRIMARY KEY (id),
  CONSTRAINT community_members_community_id_fkey FOREIGN KEY (community_id) REFERENCES public.communities(id),
  CONSTRAINT community_members_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id)
);
CREATE TABLE public.community_missions (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  community_id uuid NOT NULL,
  lesson_id uuid,
  quiz_id uuid,
  title text NOT NULL,
  description text,
  points_reward integer NOT NULL DEFAULT 50,
  is_mandatory boolean NOT NULL DEFAULT true,
  deadline timestamp with time zone,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  roadmap_id uuid,
  step_order integer DEFAULT 1,
  CONSTRAINT community_missions_pkey PRIMARY KEY (id),
  CONSTRAINT community_missions_community_id_fkey FOREIGN KEY (community_id) REFERENCES public.communities(id),
  CONSTRAINT community_missions_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES public.lessons(id),
  CONSTRAINT community_missions_roadmap_id_fkey FOREIGN KEY (roadmap_id) REFERENCES public.community_roadmaps(id)
);
CREATE TABLE public.community_mission_completions (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  mission_id uuid NOT NULL,
  user_id uuid NOT NULL,
  community_id uuid NOT NULL,
  points_earned integer NOT NULL DEFAULT 50,
  completed_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT community_mission_completions_pkey PRIMARY KEY (id),
  CONSTRAINT community_mission_completions_community_id_fkey FOREIGN KEY (community_id) REFERENCES public.communities(id),
  CONSTRAINT community_mission_completions_mission_id_fkey FOREIGN KEY (mission_id) REFERENCES public.community_missions(id),
  CONSTRAINT community_mission_completions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id)
);
CREATE TABLE public.community_seasons (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  season_number integer NOT NULL DEFAULT 1,
  name text NOT NULL,
  status text NOT NULL DEFAULT 'active'::text CHECK (status = ANY (ARRAY['upcoming'::text, 'active'::text, 'ended'::text])),
  start_date timestamp with time zone NOT NULL DEFAULT now(),
  end_date timestamp with time zone,
  winner_community_id uuid,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT community_seasons_pkey PRIMARY KEY (id),
  CONSTRAINT community_seasons_winner_community_id_fkey FOREIGN KEY (winner_community_id) REFERENCES public.communities(id)
);
CREATE TABLE public.community_roadmaps (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  community_id uuid NOT NULL,
  title text NOT NULL,
  description text,
  unlock_type text NOT NULL DEFAULT 'parallel'::text CHECK (unlock_type = ANY (ARRAY['parallel'::text, 'sequential'::text])),
  prerequisite_roadmap_id uuid,
  order_index integer NOT NULL DEFAULT 1,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT community_roadmaps_pkey PRIMARY KEY (id),
  CONSTRAINT community_roadmaps_community_id_fkey FOREIGN KEY (community_id) REFERENCES public.communities(id),
  CONSTRAINT community_roadmaps_prerequisite_roadmap_id_fkey FOREIGN KEY (prerequisite_roadmap_id) REFERENCES public.community_roadmaps(id)
);
