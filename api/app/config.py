"""
Configuration cho FastAPI app.
"""

from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    """App settings, load từ environment variables hoặc .env file."""

    # Supabase
    supabase_url: str = ""
    supabase_service_role_key: str = ""  # Service role key để bypass RLS khi export data

    # ML Model
    model_path: str = "app/ml/saved_models/decision_tree.pkl"
    retrain_interval_hours: int = 24

    # Server
    host: str = "0.0.0.0"
    port: int = 8000
    debug: bool = False

    class Config:
        env_file = ".env"


settings = Settings()
