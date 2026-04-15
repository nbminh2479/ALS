"""
Decision Tree Model cho gợi ý bài học.
Sử dụng scikit-learn DecisionTreeClassifier.
"""

import pickle
from pathlib import Path
# from sklearn.tree import DecisionTreeClassifier


class DecisionTreeModel:
    """Wrapper cho Decision Tree model."""

    def __init__(self, model_path: str = "app/ml/saved_models/decision_tree.pkl"):
        self.model_path = Path(model_path)
        self.model = None
        self._load_model()

    def _load_model(self):
        """Load model từ file .pkl nếu tồn tại."""
        if self.model_path.exists():
            with open(self.model_path, "rb") as f:
                self.model = pickle.load(f)

    def train(self, X, y):
        """
        Train Decision Tree model.

        Args:
            X: Feature matrix (numpy array hoặc pandas DataFrame)
               Các features từ interaction_data JSONB:
               - completion_ratio
               - pause_count
               - replay_count
               - session_time_of_day (encoded)
               - time_since_last_session_hours
               - accuracy_rate (from quiz)
               - lessons_completed_in_topic
               - topic_id (encoded)
               - duration_seconds
            y: Labels (1 = user thích/engage, 0 = không)
        """
        # TODO: Implement
        # self.model = DecisionTreeClassifier(
        #     max_depth=10,
        #     min_samples_split=5,
        #     min_samples_leaf=3,
        #     random_state=42,
        # )
        # self.model.fit(X, y)
        # self._save_model()
        pass

    def predict(self, X):
        """Predict score/probability cho từng bài học."""
        if self.model is None:
            return []
        # TODO: return self.model.predict_proba(X)[:, 1]
        return []

    def _save_model(self):
        """Lưu model xuống file .pkl."""
        self.model_path.parent.mkdir(parents=True, exist_ok=True)
        with open(self.model_path, "wb") as f:
            pickle.dump(self.model, f)
