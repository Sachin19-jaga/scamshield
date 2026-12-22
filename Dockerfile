# ScamShield API: builds the seed data, model and graph inside the image.
FROM python:3.11-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY scamshield/ scamshield/
COPY scripts/ scripts/
COPY backend/ backend/
COPY data/real/ data/real/
RUN python scripts/generate_seed.py \
 && python scripts/train_baseline.py \
 && python -m scripts.build_graph
EXPOSE 8000
CMD ["uvicorn", "backend.main:app", "--host", "0.0.0.0", "--port", "8000"]
