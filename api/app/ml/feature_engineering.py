"""
Feature Engineering cho Decision Tree model.
Trích xuất features từ JSONB interaction_data.
Ưu tiên implicit data — không phụ thuộc ý thức người dùng.
"""


class FeatureEngineer:
    """
    Chuyển đổi raw interaction_data (JSONB) thành feature vectors
    cho Decision Tree model.

    Features được chia thành 3 nhóm:
    1. User behavior features (implicit)
    2. Lesson metadata features
    3. Temporal features
    """

    # ============================================================
    # USER BEHAVIOR FEATURES (Implicit - tự động thu thập)
    # ============================================================
    # - completion_ratio: Tỷ lệ nghe hoàn thành (0.0 - 1.0)
    # - avg_pause_count: Số lần tạm dừng trung bình
    # - replay_count: Số lần nghe lại bài
    # - total_lessons_completed: Tổng bài đã hoàn thành
    # - lessons_completed_in_topic: Bài hoàn thành trong topic
    # - playlist_add_count: Số lần thêm vào playlist

    # ============================================================
    # LESSON METADATA FEATURES
    # ============================================================
    # - topic_id: Chủ đề (one-hot encoded)
    # - duration_seconds: Thời lượng bài
    # - listen_count: Tổng lượt nghe
    # - avg_rating: Rating trung bình (bán-implicit)

    # ============================================================
    # TEMPORAL FEATURES (Implicit)
    # ============================================================
    # - session_time_of_day: Buổi học (morning/afternoon/evening/night)
    # - day_of_week: Ngày trong tuần
    # - time_since_last_session_hours: Khoảng cách phiên
    # - days_since_first_listen: Số ngày kể từ lần đầu nghe

    def extract_features(self, interactions: list, lessons: list) -> tuple:
        """
        Trích xuất features từ raw data.

        Returns:
            (X, y) - Feature matrix và labels
        """
        # TODO: Implement feature extraction pipeline
        # 1. Aggregate interactions per user-lesson pair
        # 2. Compute implicit features
        # 3. Join lesson metadata
        # 4. Encode categorical features (topic, time_of_day)
        # 5. Define labels (engagement score > threshold = 1)
        pass

    def extract_user_features(self, user_interactions: list) -> list:
        """
        Trích xuất features cho 1 user cụ thể (inference time).
        """
        # TODO: Implement
        pass
