"""
FastAPI Application — AI Recommendation Service
Triển khai model Decision Tree gợi ý bài học cho người khiếm thị.
"""

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.routers import recommendations

app = FastAPI(
    title="ALS Recommendation API",
    description="API gợi ý bài học dựa trên Decision Tree model",
    version="1.0.0",
)

# CORS - cho phép Flutter app và Next.js website gọi API
app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "http://localhost:3000",  # Next.js dev
        "http://localhost:8080",  # Flutter web dev
    ],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Routers
app.include_router(recommendations.router, prefix="/api/v1", tags=["recommendations"])


@app.get("/health")
async def health_check():
    return {"status": "ok", "service": "als-recommendation-api"}
