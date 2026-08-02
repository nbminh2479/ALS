from fastapi import FastAPI, HTTPException, Request
from pydantic import BaseModel
import joblib
import os
import logging
import time
import uuid
from typing import Any, Dict, List

# Setup logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

app = FastAPI(title="Recommendation System API", version="1.0.0")

# Paths to models
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
MODEL_DIR = os.environ.get("MODEL_DIR", os.path.join(BASE_DIR, "models"))

MODEL_CANDIDATES = [
    'recommendation_ranking_model_v3.pkl',
    'recommendation_ranking_model_v2.pkl'
    
]

ARTIFACT_CANDIDATES = [
    'recommendation_ranking_artifacts_v3.pkl',
    'recommendation_ranking_artifacts_v2.pkl'

]

# Global variables to hold models
model = None
artifacts = None

@app.on_event("startup")
async def load_models():
    global model, artifacts
    try:
        search_dirs = [MODEL_DIR, os.path.join(BASE_DIR, "ml"), BASE_DIR]
        logger.info(f"Searching for models in {search_dirs}...")
        
        for search_dir in search_dirs:
            if not os.path.exists(search_dir):
                continue

            if model is None:
                for fname in MODEL_CANDIDATES:
                    p = os.path.join(search_dir, fname)
                    if os.path.exists(p):
                        model = joblib.load(p)
                        logger.info(f"Loaded ranking model successfully: {p}")
                        break

            if artifacts is None:
                for fname in ARTIFACT_CANDIDATES:
                    p = os.path.join(search_dir, fname)
                    if os.path.exists(p):
                        artifacts = joblib.load(p)
                        logger.info(f"Loaded artifacts successfully: {p}")
                        break

            if model is not None and artifacts is not None:
                break
                
        if model is None:
            logger.warning(f"No model file found in candidate search directories.")
        if artifacts is None:
            logger.warning(f"No artifacts file found in candidate search directories.")
            
    except Exception as e:
        logger.error(f"Error loading models: {e}")

class PredictRequest(BaseModel):
    source_topic_id: int
    top_k: int = 5
    behavior_override: Dict[str, float] | None = None
    exclude_ids: List[int] | None = None
    diversity_method: str = 'softmax'
    temperature: float = 0.08

@app.get("/")
def read_root():
    return {
        "message": "Recommendation API is running",
        "model_loaded": model is not None,
        "artifacts_loaded": artifacts is not None
    }

@app.middleware("http")
async def log_request_response(request: Request, call_next):
    request_id = str(uuid.uuid4())[:8]
    start = time.perf_counter()
    client_ip = request.client.host if request.client else "unknown"
    user_agent = request.headers.get("user-agent", "unknown")

    logger.info(
        "[%s] Incoming request | method=%s path=%s client_ip=%s user_agent=%s",
        request_id,
        request.method,
        request.url.path,
        client_ip,
        user_agent,
    )

    try:
        response = await call_next(request)
    except Exception:
        elapsed_ms = int((time.perf_counter() - start) * 1000)
        logger.exception(
            "[%s] Request failed | method=%s path=%s timeMs=%s",
            request_id,
            request.method,
            request.url.path,
            elapsed_ms,
        )
        raise

    elapsed_ms = int((time.perf_counter() - start) * 1000)
    logger.info(
        "[%s] Response sent | method=%s path=%s status=%s timeMs=%s",
        request_id,
        request.method,
        request.url.path,
        response.status_code,
        elapsed_ms,
    )
    response.headers["X-Request-Id"] = request_id
    return response

@app.post("/predict")
def predict(request: PredictRequest, http_request: Request):
    if model is None or artifacts is None:
        raise HTTPException(status_code=503, detail="Model or artifacts are not loaded.")
    
    try:
        client_ip = http_request.client.host if http_request.client else "unknown"
        user_agent = http_request.headers.get("user-agent", "unknown")
        logger.info(
            "Predict request received | client_ip=%s user_agent=%s source_topic_id=%s top_k=%s has_behavior_override=%s",
            client_ip,
            user_agent,
            request.source_topic_id,
            request.top_k,
            request.behavior_override is not None,
        )

        from inference import recommend_related

        requested_source_id = int(request.source_topic_id)
        all_topics = [int(t) for t in artifacts.get('all_topics', [])]
        all_topics_set = set(all_topics)
        resolved_source_id = requested_source_id

        if resolved_source_id not in all_topics_set:
            topic_parents = artifacts.get('topic_parents', {})
            children_of_parent = sorted(
                int(tid)
                for tid, parent_id in topic_parents.items()
                if int(parent_id) == requested_source_id and int(tid) in all_topics_set
            )
            if children_of_parent:
                resolved_source_id = children_of_parent[0]
                logger.warning(
                    "source_topic_id=%s is parent-level. Auto-mapped to child topic_id=%s",
                    requested_source_id,
                    resolved_source_id,
                )
            else:
                raise ValueError(
                    f"source_id {requested_source_id} khong hop le. "
                    f"Supported source_topic_id: {min(all_topics)}..{max(all_topics)}"
                )
        
        # Enrich behavior override with real-time server context if not provided by mobile
        from datetime import datetime
        effective_behavior_override = dict(request.behavior_override) if request.behavior_override else {}
        
        now = datetime.now()
        hour = now.hour
        if 5 <= hour < 11:
            session_time = 0
        elif 11 <= hour < 14:
            session_time = 1
        elif 14 <= hour < 18:
            session_time = 2
        else:
            session_time = 3
        
        day_of_week = now.weekday()

        if 'session_time_dominant' not in effective_behavior_override:
            effective_behavior_override['session_time_dominant'] = float(session_time)
        if 'day_of_week_dominant' not in effective_behavior_override:
            effective_behavior_override['day_of_week_dominant'] = float(day_of_week)

        # Execute recommendation ranking
        topk_df = recommend_related(
            source_id=resolved_source_id,
            model=model,
            all_topics=artifacts['all_topics'],
            topic_parents=artifacts['topic_parents'],
            behavior_agg=artifacts['behavior_agg'],
            global_defaults=artifacts['global_behavior_defaults'],
            features=artifacts['features'],
            behavior_cols=artifacts['behavior_cols'],
            behavior_map=artifacts['behavior_map'],
            transition_parent_prefs=artifacts['transition_parent_prefs'],
            top_k=request.top_k,
            behavior_override=effective_behavior_override,
            exclude_ids=request.exclude_ids,
            diversity_method=request.diversity_method,
            temperature=request.temperature
        )
        
        # Format results
        results = []
        topic_names = artifacts.get('topic_names', {})
        for _, row in topk_df.iterrows():
            tid = int(row['recommended_topic_id'])
            results.append({
                "topic_id": tid,
                "topic_name": topic_names.get(tid, "Unknown Topic"),
                "score": float(row['score'])
            })

        recommended_topic_ids = [item["topic_id"] for item in results]
        logger.info(
            "Predict response ready | requested_source_topic_id=%s resolved_source_topic_id=%s recommended_topic_ids=%s",
            requested_source_id,
            resolved_source_id,
            recommended_topic_ids,
        )
        if not recommended_topic_ids:
            logger.warning(
                "Predict response empty | requested_source_topic_id=%s resolved_source_topic_id=%s top_k=%s",
                requested_source_id,
                resolved_source_id,
                request.top_k,
            )
            
        return {
            "status": "success",
            "source_topic_id": requested_source_id,
            "resolved_source_topic_id": resolved_source_id,
            "top_k": request.top_k,
            "recommendations": results
        }
    except ValueError as ve:
        logger.warning("Predict value error | source_topic_id=%s error=%s", request.source_topic_id, ve)
        raise HTTPException(status_code=400, detail=str(ve))
    except Exception as e:
        logger.exception(
            "Predict internal error | source_topic_id=%s top_k=%s",
            request.source_topic_id,
            request.top_k,
        )
        raise HTTPException(status_code=500, detail=str(e))

if __name__ == "__main__":
    import uvicorn
    # Run the server with: uvicorn main:app --reload
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)
