"""
Router cho API gợi ý bài học.
"""

from fastapi import APIRouter, Query
from app.services.recommendation_service import RecommendationService

router = APIRouter()
recommendation_service = RecommendationService()


@router.get("/recommendations/{user_id}")
async def get_recommendations(
    user_id: str,
    limit: int = Query(default=10, ge=1, le=50),
):
    """
    Lấy danh sách bài học gợi ý cho user dựa trên hành vi tương tác.
    Sử dụng Decision Tree model để dự đoán.
    """
    recommendations = await recommendation_service.get_recommendations(
        user_id=user_id,
        limit=limit,
    )
    return {"user_id": user_id, "recommendations": recommendations}


@router.post("/retrain")
async def retrain_model():
    """
    Trigger retrain model Decision Tree với dữ liệu mới nhất.
    Chỉ admin/service mới gọi được endpoint này.
    """
    result = await recommendation_service.retrain()
    return {"status": "success", "details": result}
