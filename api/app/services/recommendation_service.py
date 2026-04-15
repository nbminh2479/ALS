"""
Service xử lý logic gợi ý bài học.
"""

from app.ml.decision_tree import DecisionTreeModel
from app.ml.feature_engineering import FeatureEngineer
from app.services.data_processor import DataProcessor


class RecommendationService:
    def __init__(self):
        self.model = DecisionTreeModel()
        self.feature_engineer = FeatureEngineer()
        self.data_processor = DataProcessor()

    async def get_recommendations(self, user_id: str, limit: int = 10) -> list:
        """
        1. Lấy interaction data của user từ Supabase
        2. Feature engineering
        3. Predict bằng Decision Tree
        4. Trả về danh sách lesson_id được gợi ý
        """
        # TODO: Implement
        # 1. Fetch user interactions from user_interaction_logs
        # 2. Extract features (completion_ratio, pause_count, replay_count, ...)
        # 3. Predict scores for unseen lessons
        # 4. Sort by predicted score, return top N
        return []

    async def retrain(self) -> dict:
        """
        Retrain model với dữ liệu mới nhất từ user_interaction_logs.
        """
        # TODO: Implement
        # 1. Export all interaction data
        # 2. Feature engineering
        # 3. Train Decision Tree
        # 4. Save model to disk
        # 5. Return training metrics
        return {"trained_samples": 0, "accuracy": 0.0}
