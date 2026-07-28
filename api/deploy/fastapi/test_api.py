from fastapi.testclient import TestClient
from main import app

if __name__ == "__main__":
    with TestClient(app) as client:
        payload = {
            "source_topic_id": 12,
            "top_k": 8,
            "exclude_ids": [10, 11],
            "diversity_method": "softmax",
            "temperature": 0.08
        }
        response = client.post("/predict", json=payload)
        data = response.json()
        print("Status code:", response.status_code)
        print("Recommended topic IDs:", [r["topic_id"] for r in data["recommendations"]])

        assert response.status_code == 200
        assert data["status"] == "success"
        assert data["source_topic_id"] == 12
        assert len(data["recommendations"]) <= 8
        print("API Endpoint Test Passed Successfully!")


