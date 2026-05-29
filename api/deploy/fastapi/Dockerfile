FROM python:3.11-slim

WORKDIR /app

# Install dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy source code + model files
COPY main.py .
COPY inference.py .
COPY models/ ./models/

# Port mặc định (Railway/Render tự set PORT env)
EXPOSE 8000

# Chạy uvicorn — dùng $PORT nếu có (Railway/Render), fallback 8000
CMD uvicorn main:app --host 0.0.0.0 --port ${PORT:-8000}
