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
| `freeze_reason` | `text`        | Nullable        |
| `is_frozen`     | `bool`        | Nullable        |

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

# Database Schema — Hệ thống học tập hỗ trợ người khiếm thị (Supabase/PostgreSQL)

Hãy đọc toàn bộ file này sau đó thực hiện các yêu cầu bên dưới. Và nghiên cứu toàn bộ codebase của tôi.

A. Mô tả và mục tiêu đề tài:

1. Hệ thống được xây dựng gồm hai thành phần chính: ứng dụng di động và website quản lý. Ứng dụng di động là nền tảng dành cho người dùng chính – người khiếm thị. Ứng dụng được thiết kế theo hướng tối ưu hóa trải nghiệm thông qua tương tác bằng âm thanh và cử chỉ cảm ứng. Nội dung học tập được tổ chức theo từng chủ đề cụ thể, có cấu trúc rõ ràng và phù hợp với nhu cầu học tập cũng như rèn luyện kỹ năng sống. Sau mỗi bài học, hệ thống cung cấp các câu hỏi kiểm tra nhằm đánh giá mức độ tiếp thu của người học. Ngoài ra, hệ thống còn tích hợp chức năng gợi 2. Trong hệ thống có ba nhóm tác nhân chính. Thứ nhất là người dùng – người khiếm thị, tương tác với ứng dụng thông qua âm thanh và cử chỉ để học tập và làm bài kiểm tra. Thứ hai là quản lý (admin), chịu trách nhiệm quản trị toàn bộ hệ thống thông qua website, bao gồm quản lý người dùng, phân quyền và giám sát nội dung. Thứ ba là cộng tác viên, bao gồm cộng tác viên đăng bài và cộng tác viên duyệt bài. Cộng tác viên đăng bài thực hiện việc xây dựng và đăng tải nội dung học tập, trong khi cộng tác viên duyệt bài có nhiệm vụ kiểm tra, đánh giá và phê duyệt nội dung trước khi được đưa vào sử dụng chính thức trên ứng dụng. Cơ chế này giúp đảm bảo nội dung cung cấp cho người học đạt chất lượng và phù hợp.

Yều cầu: Hãy vào D:\ALS\mobile\lib\presentation\screens\audio\audio_screen.dart thiết kế giao diện nghe audio có nút tạm dừng, tua 10s, tua tới audio trước đó và tua ngược về audio trước đó(nếu có), giao diện audio bao gồm có phần audio player, có tên kênh, số lượng theo dõi, mô tả audio, nút yêu thêm vào playlist yêu thích, nút like audio, phía dưới có chia tab, 1 tab bình luận của audio, 1 tab gợi ý audio liên quan.

Giải quyết vấn đề:
khi ở màn hình chính khi ấn vào 1 audio nó lấy id của audio đó gửi đến trang audio_screen.dart, lúc này audio_screen.dart sẽ nhận id của audio vừa gửi lấy thông tin liên quan đến audio đó bao gồm audio, tên kênh, lượng theo dõi của kênh đó, bình luận, lượt thích,...
, ở tab gợi ý audio liên quan thì gửi truy vấn http đến back-end fastapi hệ thống gợi ý, hãy nghiên cứu codebase của D:\ALS\api\deploy\fastapi và file (../api/deploy/fastapi/trainning_model.py) đây là file code thuật toán gợi ý audio liên quan.

Khi đã bấm nghe audio ở tab gợi ý thì nó cũng thực hiện lại y như bước trên là lấy id của audio đó gửi đến trang audio_screen.dart, lúc này ta ở mục phát audio ta có nút tua về video trước đó, cho nên ta có thể lưu tạm secsion của audio đã nghe trước đó sau đó khi người dùng tua về video trước đó nó sẽ phát tiếp nội dung đang dang dở, còn nếu tua tới audio tiếp theo nó sẽ phát audio đầu tiên trên cùng của mục gợi ý.

Thiết kế phải đồng bộ với app, giao diện tập trung tối ưu cho người kiếm thị bẩm sinh thao tác, có sematic hỗ trợ đọc khi đang ở tab nào.

B. Mô tả cấu trúc cơ sở dữ liệu

## Mục lục

1. [Extensions &amp; Enums](#1-extensions--enums)
2. [Bảng profiles](#2-bảng-profiles)
3. [Trigger tự động tạo profile](#3-trigger-tự-động-tạo-profile)
4. [Bảng topics](#4-bảng-topics)
5. [Bảng lessons](#5-bảng-lessons)
6. [Bảng quiz_questions](#6-bảng-quiz_questions)
7. [Bảng quiz_attempts](#7-bảng-quiz_attempts)
8. [Bảng playlists](#8-bảng-playlists)
9. [Trigger tự động tạo playlist &#34;Yêu thích&#34;](#9-trigger-tự-động-tạo-playlist-yêu-thích)
10. [Bảng playlist_items](#10-bảng-playlist_items)
11. [Bảng listening_history](#11-bảng-listening_history)
12. [Bảng comments](#12-bảng-comments)
13. [Bảng ratings](#13-bảng-ratings)
14. [Trigger tự động cập nhật rating bài học](#14-trigger-tự-động-cập-nhật-rating-bài-học)
15. [Bảng follows](#15-bảng-follows)
16. [Bảng notifications](#16-bảng-notifications)
17. [Bảng reports](#17-bảng-reports)
18. [Bảng user_interaction_logs](#18-bảng-user_interaction_logs)
19. [Indexes tối ưu truy vấn](#19-indexes-tối-ưu-truy-vấn)
20. [RLS Policies](#20-rls-policies)
21. [Supabase Storage Bucket](#21-supabase-storage-bucket)
22. [Trigger thông báo khi creator đăng bài mới](#22-trigger-thông-báo-khi-creator-đăng-bài-mới)
23. Cập nhật lại các bảng trong database ngày 22/5/2026

---

## 1. Extensions & Enums

> Kích hoạt extension `uuid-ossp` hoặc `pgcrypto` (Supabase đã bật sẵn `pgcrypto`).
> Không cần tạo Enum riêng, dùng CHECK constraint để linh hoạt hơn.

```sql
-- ============================================================
-- PHẦN 1: EXTENSIONS
-- ============================================================

-- Supabase đã bật sẵn các extension cần thiết.
-- Đảm bảo moddatetime extension cho auto-update updated_at
CREATE EXTENSION IF NOT EXISTS "moddatetime" SCHEMA extensions;
```

---

## 2. Bảng profiles

> Liên kết 1:1 với `auth.users`. Đây là bảng nền tảng, phải tạo đầu tiên.

```
-- ============================================================
-- PHẦN 2: BẢNG PROFILES
-- ============================================================

CREATE TABLE public.profiles (
  id          UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  role        TEXT NOT NULL DEFAULT 'user'
              CHECK (role IN ('user', 'admin', 'content_creator', 'content_reviewer')),
  full_name   TEXT,
  avatar_url  TEXT,
  bio         TEXT,
  is_active   BOOLEAN NOT NULL DEFAULT true,
  -- Không cần created_at vì auth.users đã có sẵn, JOIN khi cần
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Tự động cập nhật updated_at khi sửa profile
CREATE TRIGGER handle_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION extensions.moddatetime(updated_at);

-- Bật RLS
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.profiles IS 'Bảng mở rộng auth.users - lưu thông tin người dùng';
COMMENT ON COLUMN public.profiles.role IS 'Vai trò: user (khiếm thị), admin, content_creator, content_reviewer';
COMMENT ON COLUMN public.profiles.is_active IS 'Tài khoản đang hoạt động? Admin có thể khóa = false';
```

---

## 3. Trigger tự động tạo profile

> Khi user đăng ký qua Supabase Auth, tự động tạo row trong `profiles`.

```sql
-- ============================================================
-- PHẦN 3: TRIGGER TỰ ĐỘNG TẠO PROFILE KHI ĐĂNG KÝ
-- ============================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, avatar_url, role)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data ->> 'full_name', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'avatar_url', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'role', 'user')
  );
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();
```

---

## 4. Bảng topics

> Chủ đề bài học, hỗ trợ phân cấp (parent_topic_id). Không phụ thuộc profiles.

```sql
-- ============================================================
-- PHẦN 4: BẢNG TOPICS
-- ============================================================

CREATE TABLE public.topics (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name            TEXT NOT NULL,
  description     TEXT,
  icon_url        TEXT,
  parent_topic_id UUID REFERENCES public.topics(id) ON DELETE SET NULL,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.topics ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.topics IS 'Chủ đề bài học, hỗ trợ phân cấp qua parent_topic_id';
```

---

## 5. Bảng lessons

> Bảng trung tâm — bài học audio. Phụ thuộc: `profiles`, `topics`.

```sql
-- ============================================================
-- PHẦN 5: BẢNG LESSONS
-- ============================================================

CREATE TABLE public.lessons (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title             TEXT NOT NULL,
  description       TEXT,
  audio_url         TEXT NOT NULL,
  duration_seconds  INTEGER NOT NULL DEFAULT 0,
  topic_id          UUID NOT NULL REFERENCES public.topics(id) ON DELETE RESTRICT,
  creator_id        UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,

  -- Trạng thái duyệt
  is_approved       BOOLEAN NOT NULL DEFAULT false,
  approved_by       UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  approved_at       TIMESTAMPTZ,

  -- Trạng thái hiển thị (creator có thể ẩn)
  is_hidden         BOOLEAN NOT NULL DEFAULT false,

  -- Bình luận
  allow_comments    BOOLEAN NOT NULL DEFAULT true,

  -- Thống kê (denormalized để query nhanh)
  listen_count      INTEGER NOT NULL DEFAULT 0,
  avg_rating        NUMERIC(2,1) NOT NULL DEFAULT 0.0,
  rating_count      INTEGER NOT NULL DEFAULT 0,

  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TRIGGER handle_lessons_updated_at
  BEFORE UPDATE ON public.lessons
  FOR EACH ROW
  EXECUTE FUNCTION extensions.moddatetime(updated_at);

ALTER TABLE public.lessons ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.lessons IS 'Bài học audio - bảng trung tâm hệ thống';
COMMENT ON COLUMN public.lessons.is_approved IS 'Duyệt bởi content_reviewer: true = đã duyệt, false = chờ duyệt';
COMMENT ON COLUMN public.lessons.is_hidden IS 'Creator có thể ẩn bài: true = ẩn';
COMMENT ON COLUMN public.lessons.audio_url IS 'Path trong Supabase Storage: audio-lessons/{creator_id}/{lesson_id}.mp3';
```

---

## 6. Bảng quiz_questions

> Câu hỏi kiểm tra nhanh sau bài học. Phụ thuộc: `lessons`.

```sql
-- ============================================================
-- PHẦN 6: BẢNG QUIZ_QUESTIONS
-- ============================================================

CREATE TABLE public.quiz_questions (
  id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  lesson_id             UUID NOT NULL REFERENCES public.lessons(id) ON DELETE CASCADE,
  question_text         TEXT NOT NULL,
  options               JSONB NOT NULL,  -- ["Lựa chọn A", "Lựa chọn B", "Lựa chọn C", "Lựa chọn D"]
  correct_option_index  INTEGER NOT NULL CHECK (correct_option_index >= 0 AND correct_option_index <= 3),
  order_index           INTEGER NOT NULL DEFAULT 0,
  created_at            TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.quiz_questions ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.quiz_questions IS 'Câu hỏi quiz kiểm tra nhanh sau mỗi bài học';
COMMENT ON COLUMN public.quiz_questions.options IS 'Mảng JSON chứa 4 lựa chọn: ["A", "B", "C", "D"]';
COMMENT ON COLUMN public.quiz_questions.correct_option_index IS 'Index đáp án đúng (0-3)';
```

---

## 7. Bảng quiz_attempts

> Lịch sử làm quiz. Phụ thuộc: `profiles`, `quiz_questions`, `lessons`.

```sql
-- ============================================================
-- PHẦN 7: BẢNG QUIZ_ATTEMPTS
-- ============================================================

CREATE TABLE public.quiz_attempts (
  id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id                UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  question_id            UUID NOT NULL REFERENCES public.quiz_questions(id) ON DELETE CASCADE,
  lesson_id              UUID NOT NULL REFERENCES public.lessons(id) ON DELETE CASCADE,
  selected_option_index  INTEGER NOT NULL,
  is_correct             BOOLEAN NOT NULL,
  created_at             TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.quiz_attempts ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.quiz_attempts IS 'Lịch sử làm quiz của user';
COMMENT ON COLUMN public.quiz_attempts.lesson_id IS 'Denormalized từ quiz_questions để query nhanh';
```

---

## 8. Bảng playlists

> Playlist cá nhân. Phụ thuộc: `profiles`.

```sql
-- ============================================================
-- PHẦN 8: BẢNG PLAYLISTS
-- ============================================================

CREATE TABLE public.playlists (
  id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id             UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  name                 TEXT NOT NULL,
  description          TEXT,
  is_default_favorite  BOOLEAN NOT NULL DEFAULT false,
  is_public            BOOLEAN NOT NULL DEFAULT false,
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TRIGGER handle_playlists_updated_at
  BEFORE UPDATE ON public.playlists
  FOR EACH ROW
  EXECUTE FUNCTION extensions.moddatetime(updated_at);

ALTER TABLE public.playlists ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.playlists IS 'Playlist cá nhân của user hoặc playlist công khai của creator';
COMMENT ON COLUMN public.playlists.is_default_favorite IS 'Playlist "Yêu thích" mặc định, tự tạo khi đăng ký';
COMMENT ON COLUMN public.playlists.is_public IS 'Playlist công khai (creator tạo playlist theo topic)';
```

---

## 9. Trigger tự động tạo playlist "Yêu thích"

> Khi tạo profile mới, tự động tạo playlist "Yêu thích" cho user.

```sql
-- ============================================================
-- PHẦN 9: TRIGGER TẠO PLAYLIST "YÊU THÍCH" MẶC ĐỊNH
-- ============================================================

CREATE OR REPLACE FUNCTION public.handle_new_profile_playlist()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.playlists (owner_id, name, is_default_favorite)
  VALUES (NEW.id, 'Yêu thích', true);
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_profile_created_create_favorite_playlist
  AFTER INSERT ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_profile_playlist();
```

---

## 10. Bảng playlist_items

> Bài học trong playlist. Phụ thuộc: `playlists`, `lessons`.

```sql
-- ============================================================
-- PHẦN 10: BẢNG PLAYLIST_ITEMS
-- ============================================================

CREATE TABLE public.playlist_items (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  playlist_id  UUID NOT NULL REFERENCES public.playlists(id) ON DELETE CASCADE,
  lesson_id    UUID NOT NULL REFERENCES public.lessons(id) ON DELETE CASCADE,
  order_index  INTEGER NOT NULL DEFAULT 0,
  added_at     TIMESTAMPTZ NOT NULL DEFAULT now(),

  -- Không cho thêm bài trùng trong cùng playlist
  UNIQUE (playlist_id, lesson_id)
);

ALTER TABLE public.playlist_items ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.playlist_items IS 'Liên kết bài học với playlist (many-to-many)';
```

---

## 11. Bảng listening_history

> Lịch sử nghe audio. Phụ thuộc: `profiles`, `lessons`.

```sql
-- ============================================================
-- PHẦN 11: BẢNG LISTENING_HISTORY
-- ============================================================

CREATE TABLE public.listening_history (
  id                        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id                   UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  lesson_id                 UUID NOT NULL REFERENCES public.lessons(id) ON DELETE CASCADE,
  listened_duration_seconds INTEGER NOT NULL DEFAULT 0,
  completed                 BOOLEAN NOT NULL DEFAULT false,
  last_position_seconds     INTEGER NOT NULL DEFAULT 0,
  listened_at               TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.listening_history ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.listening_history IS 'Lịch sử nghe audio, mỗi lần nghe tạo 1 row mới';
COMMENT ON COLUMN public.listening_history.last_position_seconds IS 'Vị trí dừng cuối cùng để resume playback';
```

---

## 12. Bảng comments

> Bình luận với nested replies. Phụ thuộc: `profiles`, `lessons`, self-referencing.

```sql
-- ============================================================
-- PHẦN 12: BẢNG COMMENTS
-- ============================================================

CREATE TABLE public.comments (
  id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  lesson_id          UUID NOT NULL REFERENCES public.lessons(id) ON DELETE CASCADE,
  user_id            UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  parent_comment_id  UUID REFERENCES public.comments(id) ON DELETE CASCADE,
  content            TEXT NOT NULL,
  is_deleted         BOOLEAN NOT NULL DEFAULT false,  -- Soft delete
  created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TRIGGER handle_comments_updated_at
  BEFORE UPDATE ON public.comments
  FOR EACH ROW
  EXECUTE FUNCTION extensions.moddatetime(updated_at);

ALTER TABLE public.comments ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.comments IS 'Bình luận bài học, hỗ trợ reply qua parent_comment_id';
COMMENT ON COLUMN public.comments.is_deleted IS 'Soft delete: true = đã xóa, vẫn lưu trong DB';
```

---

## 13. Bảng ratings

> Đánh giá bài học (1-5 sao). Phụ thuộc: `profiles`, `lessons`.

```sql
-- ============================================================
-- PHẦN 13: BẢNG RATINGS
-- ============================================================

CREATE TABLE public.ratings (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  lesson_id   UUID NOT NULL REFERENCES public.lessons(id) ON DELETE CASCADE,
  user_id     UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  score       INTEGER NOT NULL CHECK (score >= 1 AND score <= 5),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),

  -- Mỗi user chỉ đánh giá 1 lần/bài
  UNIQUE (lesson_id, user_id)
);

CREATE TRIGGER handle_ratings_updated_at
  BEFORE UPDATE ON public.ratings
  FOR EACH ROW
  EXECUTE FUNCTION extensions.moddatetime(updated_at);

ALTER TABLE public.ratings ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.ratings IS 'Đánh giá bài học 1-5 sao, mỗi user 1 lần/bài';
```

---

## 14. Trigger tự động cập nhật rating bài học

> Khi INSERT/UPDATE/DELETE rating, tự động tính lại `avg_rating` và `rating_count` trong `lessons`.

```sql
-- ============================================================
-- PHẦN 14: TRIGGER CẬP NHẬT RATING TRUNG BÌNH
-- ============================================================

CREATE OR REPLACE FUNCTION public.handle_rating_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  target_lesson_id UUID;
BEGIN
  -- Xác định lesson_id bị ảnh hưởng
  IF TG_OP = 'DELETE' THEN
    target_lesson_id := OLD.lesson_id;
  ELSE
    target_lesson_id := NEW.lesson_id;
  END IF;

  -- Cập nhật lại avg_rating và rating_count
  UPDATE public.lessons
  SET
    avg_rating = COALESCE(
      (SELECT ROUND(AVG(score)::numeric, 1) FROM public.ratings WHERE lesson_id = target_lesson_id),
      0
    ),
    rating_count = (SELECT COUNT(*) FROM public.ratings WHERE lesson_id = target_lesson_id)
  WHERE id = target_lesson_id;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_rating_insert
  AFTER INSERT ON public.ratings
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_rating_change();

CREATE TRIGGER on_rating_update
  AFTER UPDATE ON public.ratings
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_rating_change();

CREATE TRIGGER on_rating_delete
  AFTER DELETE ON public.ratings
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_rating_change();
```

---

## 15. Bảng follows

> Theo dõi content_creator. Phụ thuộc: `profiles`.

```sql
-- ============================================================
-- PHẦN 15: BẢNG FOLLOWS
-- ============================================================

CREATE TABLE public.follows (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  follower_id   UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  following_id  UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),

  -- Không follow trùng
  UNIQUE (follower_id, following_id),
  -- Không tự follow chính mình
  CHECK (follower_id != following_id)
);

ALTER TABLE public.follows ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.follows IS 'User theo dõi content_creator để nhận thông báo bài mới';
```

---

## 16. Bảng notifications

> Thông báo cho user. Phụ thuộc: `profiles`.

```sql
-- ============================================================
-- PHẦN 16: BẢNG NOTIFICATIONS
-- ============================================================

CREATE TABLE public.notifications (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  type        TEXT NOT NULL
              CHECK (type IN (
                'new_lesson',         -- Creator đăng bài mới
                'lesson_approved',    -- Bài học được duyệt
                'lesson_rejected',    -- Bài học bị từ chối
                'comment_reply',      -- Có reply bình luận
                'new_follower',       -- Có người follow mới
                'report_resolved',    -- Báo cáo đã xử lý
                'account_locked',     -- Tài khoản bị khóa
                'system'              -- Thông báo hệ thống
              )),
  title       TEXT NOT NULL,
  body        TEXT,
  data        JSONB DEFAULT '{}'::jsonb,  -- Dữ liệu bổ sung: {lesson_id, creator_id, ...}
  is_read     BOOLEAN NOT NULL DEFAULT false,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.notifications IS 'Thông báo cho user, push notification qua FCM ở tầng app';
COMMENT ON COLUMN public.notifications.data IS 'JSONB chứa metadata: lesson_id, creator_id, comment_id, etc.';
```

---

## 17. Bảng reports

> Báo cáo vi phạm audio. Phụ thuộc: `profiles`, `lessons`.

```sql
-- ============================================================
-- PHẦN 17: BẢNG REPORTS
-- ============================================================

CREATE TABLE public.reports (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id  UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  lesson_id    UUID NOT NULL REFERENCES public.lessons(id) ON DELETE CASCADE,
  reason       TEXT NOT NULL,
  status       TEXT NOT NULL DEFAULT 'pending'
               CHECK (status IN ('pending', 'reviewed', 'resolved', 'dismissed')),
  reviewed_by  UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  reviewed_at  TIMESTAMPTZ,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.reports IS 'Báo cáo vi phạm từ user gửi đến sysadmin';
COMMENT ON COLUMN public.reports.status IS 'pending → reviewed → resolved/dismissed';
```

---

## 18. Bảng user_interaction_logs

> ⭐ Bảng quan trọng nhất cho ML — thu thập implicit data cho Decision Tree model.

```sql
-- ============================================================
-- PHẦN 18: BẢNG USER_INTERACTION_LOGS (DỮ LIỆU CHO AI)
-- ============================================================

CREATE TABLE public.user_interaction_logs (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id           UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  lesson_id         UUID NOT NULL REFERENCES public.lessons(id) ON DELETE CASCADE,
  interaction_type  TEXT NOT NULL
                    CHECK (interaction_type IN (
                      'listen',         -- Nghe bài học
                      'replay',         -- Nghe lại
                      'quiz_attempt',   -- Làm quiz
                      'add_playlist',   -- Thêm vào playlist
                      'complete',       -- Hoàn thành bài học
                      'search_click',   -- Click từ kết quả tìm kiếm
                      'recommendation_click'  -- Click từ gợi ý
                    )),
  interaction_data  JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.user_interaction_logs ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.user_interaction_logs IS 'Log tương tác user để training Decision Tree model AI gợi ý';
COMMENT ON COLUMN public.user_interaction_logs.interaction_data IS
'JSONB schema theo từng interaction_type:

== listen ==
{
  "listened_duration_seconds": 245,
  "total_duration_seconds": 300,
  "completion_ratio": 0.82,
  "pause_count": 3,
  "replay_count": 1,
  "session_time_of_day": "morning|afternoon|evening|night",
  "day_of_week": "monday|...|sunday",
  "topic_id": "uuid",
  "time_since_last_session_hours": 12.5
}

== quiz_attempt ==
{
  "total_questions": 5,
  "correct_answers": 3,
  "accuracy_rate": 0.6,
  "time_spent_seconds": 120,
  "avg_time_per_question": 24
}

== replay ==
{
  "replay_count_for_lesson": 3,
  "days_since_first_listen": 5
}

== add_playlist ==
{
  "playlist_type": "custom|favorite",
  "total_playlists_count": 5
}

== complete ==
{
  "is_first_completion": true,
  "total_lessons_completed": 15,
  "lessons_completed_in_topic": 3
}';
```

---

## 19. Indexes tối ưu truy vấn

> Đánh chỉ mục theo các truy vấn phổ biến nhất của hệ thống.

```sql
-- ============================================================
-- PHẦN 19: INDEXES TỐI ƯU TỐC ĐỘ TRUY VẤN
-- ============================================================

-- -------------------------------------------------------
-- PROFILES
-- -------------------------------------------------------
-- Tìm user theo role (admin dashboard, filter)
CREATE INDEX idx_profiles_role ON public.profiles(role);
-- Filter user đang hoạt động
CREATE INDEX idx_profiles_is_active ON public.profiles(is_active) WHERE is_active = false;

-- -------------------------------------------------------
-- TOPICS
-- -------------------------------------------------------
-- Duyệt topic con theo topic cha
CREATE INDEX idx_topics_parent ON public.topics(parent_topic_id);

-- -------------------------------------------------------
-- LESSONS
-- -------------------------------------------------------
-- Lọc bài theo topic (trang chủ, duyệt theo chủ đề)
CREATE INDEX idx_lessons_topic_id ON public.lessons(topic_id);
-- Lọc bài theo creator (trang cá nhân creator)
CREATE INDEX idx_lessons_creator_id ON public.lessons(creator_id);
-- Lọc bài theo người duyệt (admin xem ai duyệt bài nào)
CREATE INDEX idx_lessons_approved_by ON public.lessons(approved_by);
-- ⭐ Composite index quan trọng nhất: hiển thị bài cho user
-- Query pattern: WHERE is_approved = true AND is_hidden = false ORDER BY created_at DESC
CREATE INDEX idx_lessons_visible
  ON public.lessons(created_at DESC)
  WHERE is_approved = true AND is_hidden = false;
-- Lọc bài chờ duyệt (content_reviewer dashboard)
CREATE INDEX idx_lessons_pending_approval
  ON public.lessons(created_at DESC)
  WHERE is_approved = false;
-- Sắp xếp bài theo rating, lượt nghe (trang trending/phổ biến)
CREATE INDEX idx_lessons_popularity ON public.lessons(listen_count DESC, avg_rating DESC);

-- -------------------------------------------------------
-- QUIZ_QUESTIONS
-- -------------------------------------------------------
-- Lấy quiz theo bài học
CREATE INDEX idx_quiz_questions_lesson_id ON public.quiz_questions(lesson_id, order_index);

-- -------------------------------------------------------
-- QUIZ_ATTEMPTS
-- -------------------------------------------------------
-- Lấy lịch sử quiz theo user
CREATE INDEX idx_quiz_attempts_user_id ON public.quiz_attempts(user_id, created_at DESC);
-- Lấy lịch sử quiz theo bài học + user
CREATE INDEX idx_quiz_attempts_lesson_user ON public.quiz_attempts(lesson_id, user_id);

-- -------------------------------------------------------
-- PLAYLISTS
-- -------------------------------------------------------
-- Lấy playlist theo owner
CREATE INDEX idx_playlists_owner_id ON public.playlists(owner_id);
-- Tìm playlist "Yêu thích" mặc định nhanh
CREATE INDEX idx_playlists_default_favorite
  ON public.playlists(owner_id)
  WHERE is_default_favorite = true;

-- -------------------------------------------------------
-- PLAYLIST_ITEMS
-- -------------------------------------------------------
-- Lấy bài trong playlist theo thứ tự
CREATE INDEX idx_playlist_items_playlist ON public.playlist_items(playlist_id, order_index);
-- Kiểm tra bài đã có trong playlist nào chưa (cho nút "đã thích")
CREATE INDEX idx_playlist_items_lesson ON public.playlist_items(lesson_id);

-- -------------------------------------------------------
-- LISTENING_HISTORY
-- -------------------------------------------------------
-- Lấy lịch sử nghe theo user (trang lịch sử)
CREATE INDEX idx_listening_history_user ON public.listening_history(user_id, listened_at DESC);
-- Lấy lịch sử nghe theo bài học (thống kê)
CREATE INDEX idx_listening_history_lesson ON public.listening_history(lesson_id);
-- Composite: user + lesson (kiểm tra đã nghe chưa, resume)
CREATE INDEX idx_listening_history_user_lesson ON public.listening_history(user_id, lesson_id, listened_at DESC);

-- -------------------------------------------------------
-- COMMENTS
-- -------------------------------------------------------
-- Lấy bình luận theo bài học (chỉ lấy chưa xóa)
CREATE INDEX idx_comments_lesson
  ON public.comments(lesson_id, created_at DESC)
  WHERE is_deleted = false;
-- Lấy reply theo comment cha
CREATE INDEX idx_comments_parent ON public.comments(parent_comment_id)
  WHERE parent_comment_id IS NOT NULL;
-- Lấy bình luận theo user (quản lý bình luận cá nhân)
CREATE INDEX idx_comments_user_id ON public.comments(user_id);

-- -------------------------------------------------------
-- RATINGS
-- -------------------------------------------------------
-- Kiểm tra user đã đánh giá bài chưa (UNIQUE đã cover, nhưng index riêng cho read)
CREATE INDEX idx_ratings_lesson_id ON public.ratings(lesson_id);
CREATE INDEX idx_ratings_user_id ON public.ratings(user_id);

-- -------------------------------------------------------
-- FOLLOWS
-- -------------------------------------------------------
-- Lấy danh sách người theo dõi của creator
CREATE INDEX idx_follows_following ON public.follows(following_id);
-- Lấy danh sách creator mà user đang theo dõi
CREATE INDEX idx_follows_follower ON public.follows(follower_id);

-- -------------------------------------------------------
-- NOTIFICATIONS
-- -------------------------------------------------------
-- Lấy thông báo theo user (trang thông báo, sort mới nhất)
CREATE INDEX idx_notifications_user ON public.notifications(user_id, created_at DESC);
-- Lọc thông báo chưa đọc
CREATE INDEX idx_notifications_unread
  ON public.notifications(user_id, created_at DESC)
  WHERE is_read = false;

-- -------------------------------------------------------
-- REPORTS
-- -------------------------------------------------------
-- Lọc report theo trạng thái (admin dashboard)
CREATE INDEX idx_reports_status ON public.reports(status, created_at DESC);
-- Lọc report theo bài học
CREATE INDEX idx_reports_lesson ON public.reports(lesson_id);

-- -------------------------------------------------------
-- USER_INTERACTION_LOGS (⭐ Quan trọng cho ML)
-- -------------------------------------------------------
-- Lấy tất cả interaction của 1 user (export data cho training)
CREATE INDEX idx_interaction_logs_user ON public.user_interaction_logs(user_id, created_at DESC);
-- Lấy interaction theo bài học (phân tích bài học)
CREATE INDEX idx_interaction_logs_lesson ON public.user_interaction_logs(lesson_id);
-- Filter theo loại interaction (phân tích hành vi cụ thể)
CREATE INDEX idx_interaction_logs_type ON public.user_interaction_logs(interaction_type, created_at DESC);
-- Composite: user + type (lấy tất cả lần nghe của user, tất cả quiz, ...)
CREATE INDEX idx_interaction_logs_user_type ON public.user_interaction_logs(user_id, interaction_type, created_at DESC);
-- GIN index trên JSONB để query bên trong interaction_data
CREATE INDEX idx_interaction_logs_data ON public.user_interaction_logs USING GIN (interaction_data);
```

---

## 20. RLS Policies

> Row Level Security — kiểm soát truy cập theo role.

```sql
-- ============================================================
-- PHẦN 20: ROW LEVEL SECURITY POLICIES
-- ============================================================

-- -------------------------------------------------------
-- Helper function: lấy role của user hiện tại
-- -------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_current_user_role()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT role FROM public.profiles WHERE id = auth.uid();
$$;

-- -------------------------------------------------------
-- PROFILES POLICIES
-- -------------------------------------------------------
-- Mọi user authenticated đều xem được profile (cần hiển thị tên creator, avatar, ...)
CREATE POLICY "profiles_select_authenticated"
  ON public.profiles FOR SELECT
  TO authenticated
  USING (true);

-- User chỉ sửa profile của mình
CREATE POLICY "profiles_update_own"
  ON public.profiles FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- Admin có thể update bất kỳ profile (khóa tài khoản)
CREATE POLICY "profiles_update_admin"
  ON public.profiles FOR UPDATE
  TO authenticated
  USING (public.get_current_user_role() = 'admin');

-- -------------------------------------------------------
-- TOPICS POLICIES
-- -------------------------------------------------------
-- Mọi người đều xem được topics
CREATE POLICY "topics_select_all"
  ON public.topics FOR SELECT
  TO authenticated
  USING (true);

-- Chỉ admin tạo/sửa/xóa topics
CREATE POLICY "topics_insert_admin"
  ON public.topics FOR INSERT
  TO authenticated
  WITH CHECK (public.get_current_user_role() = 'admin');

CREATE POLICY "topics_update_admin"
  ON public.topics FOR UPDATE
  TO authenticated
  USING (public.get_current_user_role() = 'admin');

CREATE POLICY "topics_delete_admin"
  ON public.topics FOR DELETE
  TO authenticated
  USING (public.get_current_user_role() = 'admin');

-- -------------------------------------------------------
-- LESSONS POLICIES
-- -------------------------------------------------------
-- User chỉ xem bài đã duyệt và không ẩn
CREATE POLICY "lessons_select_user"
  ON public.lessons FOR SELECT
  TO authenticated
  USING (
    -- Bài đã duyệt + không ẩn: mọi user xem được
    (is_approved = true AND is_hidden = false)
    -- Creator xem được tất cả bài của mình (kể cả chưa duyệt, đã ẩn)
    OR creator_id = auth.uid()
    -- Admin xem tất cả
    OR public.get_current_user_role() = 'admin'
    -- Reviewer xem bài chờ duyệt
    OR (public.get_current_user_role() = 'content_reviewer' AND is_approved = false)
  );

-- Content creator tạo bài
CREATE POLICY "lessons_insert_creator"
  ON public.lessons FOR INSERT
  TO authenticated
  WITH CHECK (
    public.get_current_user_role() = 'content_creator'
    AND creator_id = auth.uid()
  );

-- Creator sửa bài của mình (title, description, ẩn/bật comment, ...)
CREATE POLICY "lessons_update_creator"
  ON public.lessons FOR UPDATE
  TO authenticated
  USING (creator_id = auth.uid())
  WITH CHECK (creator_id = auth.uid());

-- Reviewer duyệt bài (update is_approved, approved_by)
CREATE POLICY "lessons_update_reviewer"
  ON public.lessons FOR UPDATE
  TO authenticated
  USING (public.get_current_user_role() = 'content_reviewer');

-- Admin update bất kỳ lesson
CREATE POLICY "lessons_update_admin"
  ON public.lessons FOR UPDATE
  TO authenticated
  USING (public.get_current_user_role() = 'admin');

-- Creator xóa bài của mình (hard delete)
CREATE POLICY "lessons_delete_creator"
  ON public.lessons FOR DELETE
  TO authenticated
  USING (creator_id = auth.uid());

-- Admin xóa bất kỳ bài
CREATE POLICY "lessons_delete_admin"
  ON public.lessons FOR DELETE
  TO authenticated
  USING (public.get_current_user_role() = 'admin');

-- -------------------------------------------------------
-- QUIZ_QUESTIONS POLICIES
-- -------------------------------------------------------
-- Mọi authenticated user xem quiz (nếu bài đã duyệt)
CREATE POLICY "quiz_questions_select"
  ON public.quiz_questions FOR SELECT
  TO authenticated
  USING (true);

-- Creator tạo quiz cho bài của mình
CREATE POLICY "quiz_questions_insert_creator"
  ON public.quiz_questions FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.lessons
      WHERE id = lesson_id AND creator_id = auth.uid()
    )
  );

-- Creator sửa quiz bài của mình
CREATE POLICY "quiz_questions_update_creator"
  ON public.quiz_questions FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.lessons
      WHERE id = lesson_id AND creator_id = auth.uid()
    )
  );

-- Creator xóa quiz bài của mình
CREATE POLICY "quiz_questions_delete_creator"
  ON public.quiz_questions FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.lessons
      WHERE id = lesson_id AND creator_id = auth.uid()
    )
  );

-- -------------------------------------------------------
-- QUIZ_ATTEMPTS POLICIES
-- -------------------------------------------------------
-- User xem kết quả quiz của mình
CREATE POLICY "quiz_attempts_select_own"
  ON public.quiz_attempts FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

-- User tạo quiz attempt
CREATE POLICY "quiz_attempts_insert_own"
  ON public.quiz_attempts FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

-- -------------------------------------------------------
-- PLAYLISTS POLICIES
-- -------------------------------------------------------
-- User xem playlist của mình + playlist public
CREATE POLICY "playlists_select"
  ON public.playlists FOR SELECT
  TO authenticated
  USING (owner_id = auth.uid() OR is_public = true);

-- User tạo playlist
CREATE POLICY "playlists_insert_own"
  ON public.playlists FOR INSERT
  TO authenticated
  WITH CHECK (owner_id = auth.uid());

-- User sửa playlist của mình
CREATE POLICY "playlists_update_own"
  ON public.playlists FOR UPDATE
  TO authenticated
  USING (owner_id = auth.uid())
  WITH CHECK (owner_id = auth.uid());

-- User xóa playlist của mình (trừ playlist "Yêu thích" mặc định)
CREATE POLICY "playlists_delete_own"
  ON public.playlists FOR DELETE
  TO authenticated
  USING (owner_id = auth.uid() AND is_default_favorite = false);

-- -------------------------------------------------------
-- PLAYLIST_ITEMS POLICIES
-- -------------------------------------------------------
-- User xem items trong playlist mình sở hữu hoặc playlist public
CREATE POLICY "playlist_items_select"
  ON public.playlist_items FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.playlists
      WHERE id = playlist_id AND (owner_id = auth.uid() OR is_public = true)
    )
  );

-- User thêm bài vào playlist của mình
CREATE POLICY "playlist_items_insert_own"
  ON public.playlist_items FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.playlists
      WHERE id = playlist_id AND owner_id = auth.uid()
    )
  );

-- User xóa bài khỏi playlist của mình
CREATE POLICY "playlist_items_delete_own"
  ON public.playlist_items FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.playlists
      WHERE id = playlist_id AND owner_id = auth.uid()
    )
  );

-- -------------------------------------------------------
-- LISTENING_HISTORY POLICIES
-- -------------------------------------------------------
-- User xem lịch sử nghe của mình
CREATE POLICY "listening_history_select_own"
  ON public.listening_history FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

-- User tạo record nghe
CREATE POLICY "listening_history_insert_own"
  ON public.listening_history FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

-- User cập nhật vị trí nghe (resume)
CREATE POLICY "listening_history_update_own"
  ON public.listening_history FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- -------------------------------------------------------
-- COMMENTS POLICIES
-- -------------------------------------------------------
-- Mọi authenticated user xem bình luận (chưa xóa)
CREATE POLICY "comments_select"
  ON public.comments FOR SELECT
  TO authenticated
  USING (is_deleted = false);

-- User tạo bình luận
CREATE POLICY "comments_insert_own"
  ON public.comments FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

-- User sửa bình luận của mình (soft delete)
CREATE POLICY "comments_update_own"
  ON public.comments FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Creator bài học có thể soft-delete bình luận trong bài của mình
CREATE POLICY "comments_update_lesson_creator"
  ON public.comments FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.lessons
      WHERE id = lesson_id AND creator_id = auth.uid()
    )
  );

-- Admin soft-delete bất kỳ bình luận
CREATE POLICY "comments_update_admin"
  ON public.comments FOR UPDATE
  TO authenticated
  USING (public.get_current_user_role() = 'admin');

-- -------------------------------------------------------
-- RATINGS POLICIES
-- -------------------------------------------------------
-- Mọi user xem rating
CREATE POLICY "ratings_select"
  ON public.ratings FOR SELECT
  TO authenticated
  USING (true);

-- User tạo rating
CREATE POLICY "ratings_insert_own"
  ON public.ratings FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

-- User sửa rating của mình
CREATE POLICY "ratings_update_own"
  ON public.ratings FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- User xóa rating của mình
CREATE POLICY "ratings_delete_own"
  ON public.ratings FOR DELETE
  TO authenticated
  USING (user_id = auth.uid());

-- -------------------------------------------------------
-- FOLLOWS POLICIES
-- -------------------------------------------------------
-- Mọi user xem follows (hiển thị số follower)
CREATE POLICY "follows_select"
  ON public.follows FOR SELECT
  TO authenticated
  USING (true);

-- User follow
CREATE POLICY "follows_insert_own"
  ON public.follows FOR INSERT
  TO authenticated
  WITH CHECK (follower_id = auth.uid());

-- User unfollow
CREATE POLICY "follows_delete_own"
  ON public.follows FOR DELETE
  TO authenticated
  USING (follower_id = auth.uid());

-- -------------------------------------------------------
-- NOTIFICATIONS POLICIES
-- -------------------------------------------------------
-- User xem thông báo của mình
CREATE POLICY "notifications_select_own"
  ON public.notifications FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

-- System/trigger tạo thông báo (dùng service_role key)
CREATE POLICY "notifications_insert_service"
  ON public.notifications FOR INSERT
  TO authenticated
  WITH CHECK (true);

-- User đánh dấu đã đọc
CREATE POLICY "notifications_update_own"
  ON public.notifications FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- -------------------------------------------------------
-- REPORTS POLICIES
-- -------------------------------------------------------
-- User tạo report
CREATE POLICY "reports_insert_own"
  ON public.reports FOR INSERT
  TO authenticated
  WITH CHECK (reporter_id = auth.uid());

-- User xem report của mình
CREATE POLICY "reports_select_own"
  ON public.reports FOR SELECT
  TO authenticated
  USING (reporter_id = auth.uid());

-- Admin xem tất cả reports
CREATE POLICY "reports_select_admin"
  ON public.reports FOR SELECT
  TO authenticated
  USING (public.get_current_user_role() = 'admin');

-- Admin cập nhật report (review, resolve, dismiss)
CREATE POLICY "reports_update_admin"
  ON public.reports FOR UPDATE
  TO authenticated
  USING (public.get_current_user_role() = 'admin');

-- -------------------------------------------------------
-- USER_INTERACTION_LOGS POLICIES
-- -------------------------------------------------------
-- User xem log của mình
CREATE POLICY "interaction_logs_select_own"
  ON public.user_interaction_logs FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

-- User tạo log
CREATE POLICY "interaction_logs_insert_own"
  ON public.user_interaction_logs FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

-- Admin xem tất cả logs (cho ML training export)
CREATE POLICY "interaction_logs_select_admin"
  ON public.user_interaction_logs FOR SELECT
  TO authenticated
  USING (public.get_current_user_role() = 'admin');
```

---

## 21. Supabase Storage Bucket

> Tạo bucket lưu audio files. Chạy trong SQL Editor hoặc dùng Supabase Dashboard.

```sql
-- ============================================================
-- PHẦN 21: SUPABASE STORAGE BUCKET
-- ============================================================

-- Tạo bucket cho audio bài học
-- Path convention: audio-lessons/{creator_id}/{lesson_id}.mp3
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'audio-lessons',
  'audio-lessons',
  true,                                    -- Public bucket (audio cần accessible)
  52428800,                                -- 50MB max file size
  ARRAY['audio/mpeg', 'audio/mp3', 'audio/wav', 'audio/ogg', 'audio/aac', 'audio/m4a']
);

-- Storage policies

-- Mọi authenticated user đều có thể nghe audio (read)
CREATE POLICY "audio_lessons_select"
  ON storage.objects FOR SELECT
  TO authenticated
  USING (bucket_id = 'audio-lessons');

-- Content creator upload audio (chỉ vào folder của mình)
CREATE POLICY "audio_lessons_insert_creator"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'audio-lessons'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

-- Content creator xóa audio của mình
CREATE POLICY "audio_lessons_delete_creator"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'audio-lessons'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

-- Admin xóa bất kỳ audio
CREATE POLICY "audio_lessons_delete_admin"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'audio-lessons'
    AND public.get_current_user_role() = 'admin'
  );
```

---

## 22. Trigger thông báo khi creator đăng bài mới

> Khi bài học được duyệt (`is_approved` chuyển từ false → true), gửi notification cho tất cả follower.

```sql
-- ============================================================
-- PHẦN 22: TRIGGER THÔNG BÁO BÀI HỌC MỚI ĐƯỢC DUYỆT
-- ============================================================

CREATE OR REPLACE FUNCTION public.handle_lesson_approved()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  creator_name TEXT;
  lesson_title TEXT;
BEGIN
  -- Chỉ trigger khi is_approved chuyển từ false → true
  IF OLD.is_approved = false AND NEW.is_approved = true THEN
    -- Lấy tên creator
    SELECT full_name INTO creator_name
    FROM public.profiles
    WHERE id = NEW.creator_id;

    lesson_title := NEW.title;

    -- Tạo notification cho tất cả follower của creator
    INSERT INTO public.notifications (user_id, type, title, body, data)
    SELECT
      f.follower_id,
      'new_lesson',
      'Bài học mới từ ' || COALESCE(creator_name, 'Người đăng'),
      lesson_title,
      jsonb_build_object(
        'lesson_id', NEW.id,
        'creator_id', NEW.creator_id,
        'topic_id', NEW.topic_id
      )
    FROM public.follows f
    WHERE f.following_id = NEW.creator_id;

    -- Thông báo cho creator rằng bài đã được duyệt
    INSERT INTO public.notifications (user_id, type, title, body, data)
    VALUES (
      NEW.creator_id,
      'lesson_approved',
      'Bài học đã được duyệt',
      NEW.title || ' đã được phê duyệt và hiển thị cho người dùng.',
      jsonb_build_object('lesson_id', NEW.id, 'approved_by', NEW.approved_by)
    );
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER on_lesson_approved
  AFTER UPDATE ON public.lessons
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_lesson_approved();
```

---

---

## Schema JSONB cho `interaction_data` (tham khảo)

### Loại `listen` — Implicit (tự động thu thập)

```json
{
  "listened_duration_seconds": 245,
  "total_duration_seconds": 300,
  "completion_ratio": 0.82,
  "pause_count": 3,
  "replay_count": 1,
  "session_time_of_day": "morning",
  "day_of_week": "monday",
  "topic_id": "uuid-here",
  "time_since_last_session_hours": 12.5
}
```

### Loại `quiz_attempt` — Bán implicit

```json
{
  "total_questions": 5,
  "correct_answers": 3,
  "accuracy_rate": 0.6,
  "time_spent_seconds": 120,
  "avg_time_per_question": 24
}
```

### Loại `replay` — Implicit

```json
{
  "replay_count_for_lesson": 3,
  "days_since_first_listen": 5
}
```

### Loại `add_playlist` — Implicit

```json
{
  "playlist_type": "custom",
  "total_playlists_count": 5
}
```

### Loại `complete` — Implicit

```json
{
  "is_first_completion": true,
  "total_lessons_completed": 15,
  "lessons_completed_in_topic": 3
}
```

23 Các bảng mới mới cập nhật thêm trong database ngày 22/5/2026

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

| Name            | Type            | Constraints |
| --------------- | --------------- | ----------- |
| `id`          | `uuid`        | Primary     |
| `comment_id`  | `uuid`        | Nullable    |
| `reporter_id` | `uuid`        | Nullable    |
| `reason`      | `text`        |             |
| `status`      | `text`        | Nullable    |
| `created_at`  | `timestamptz` | Nullable    |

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

## Table `follows`

User theo dõi content_creator để nhận thông báo bài mới

### Columns

| Name             | Type            | Constraints |
| ---------------- | --------------- | ----------- |
| `id`           | `uuid`        | Primary     |
| `follower_id`  | `uuid`        |             |
| `following_id` | `uuid`        |             |
| `created_at`   | `timestamptz` |             |

## Table `lessons`

Bài học audio - bảng trung tâm hệ thống

### Columns

| Name                 | Type            | Constraints |
| -------------------- | --------------- | ----------- |
| `id`               | `uuid`        | Primary     |
| `title`            | `text`        |             |
| `description`      | `text`        | Nullable    |
| `audio_url`        | `text`        |             |
| `duration_seconds` | `int4`        |             |
| `topic_id`         | `int4`        |             |
| `creator_id`       | `uuid`        |             |
| `is_approved`      | `bool`        |             |
| `approved_by`      | `uuid`        | Nullable    |
| `approved_at`      | `timestamptz` | Nullable    |
| `is_hidden`        | `bool`        |             |
| `allow_comments`   | `bool`        |             |
| `listen_count`     | `int4`        |             |
| `avg_rating`       | `numeric`     |             |
| `rating_count`     | `int4`        |             |
| `created_at`       | `timestamptz` |             |
| `updated_at`       | `timestamptz` |             |
| `rejection_reason` | `text`        | Nullable    |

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

## Table `profiles`

Bảng mở rộng auth.users - lưu thông tin người dùng

### Columns

| Name           | Type            | Constraints |
| -------------- | --------------- | ----------- |
| `id`         | `uuid`        | Primary     |
| `role`       | `text`        |             |
| `full_name`  | `text`        | Nullable    |
| `avatar_url` | `text`        | Nullable    |
| `bio`        | `text`        | Nullable    |
| `is_active`  | `bool`        |             |
| `updated_at` | `timestamptz` |             |
| `username`   | `text`        | Unique      |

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

## Table `role_applications`

Đơn xin vai trò cộng tác viên, mỗi user chỉ nộp 1 lần

### Columns

| Name               | Type            | Constraints |
| ------------------ | --------------- | ----------- |
| `id`             | `uuid`        | Primary     |
| `user_id`        | `uuid`        | Unique      |
| `requested_role` | `text`        |             |
| `reason`         | `text`        |             |
| `evidence_urls`  | `_text`       | Nullable    |
| `status`         | `text`        |             |
| `reviewed_by`    | `uuid`        | Nullable    |
| `review_note`    | `text`        | Nullable    |
| `reviewed_at`    | `timestamptz` | Nullable    |
| `created_at`     | `timestamptz` |             |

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
