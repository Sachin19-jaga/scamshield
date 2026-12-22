"""ScamShield API.

Run from the project root:
    .venv/Scripts/python -m uvicorn backend.main:app --reload
Then open http://127.0.0.1:8000/docs
"""
from __future__ import annotations

import os
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field

from scamshield import model as m
from scamshield.analyzer import analyze
from scamshield.links import check_url

ROOT = Path(__file__).resolve().parents[1]
MODEL_PATH = Path(os.environ.get("SCAMSHIELD_MODEL", ROOT / "models" / "baseline.joblib"))
state: dict = {"model": None}


@asynccontextmanager
async def lifespan(_: FastAPI):
    if MODEL_PATH.exists():
        state["model"] = m.load(MODEL_PATH)
    yield


app = FastAPI(title="ScamShield API", version="0.1.0", lifespan=lifespan)


class MessageIn(BaseModel):
    text: str = Field(..., min_length=1, max_length=5000)


class LinkIn(BaseModel):
    url: str = Field(..., min_length=1, max_length=2000)


@app.get("/health")
def health() -> dict:
    return {"status": "ok", "model_loaded": state["model"] is not None}


@app.post("/analyze")
def analyze_message(body: MessageIn) -> dict:
    if state["model"] is None:
        raise HTTPException(503, "Model not trained yet: run scripts/train_baseline.py")
    return analyze(body.text, state["model"])


@app.post("/check-link")
def check_link(body: LinkIn) -> dict:
    return check_url(body.url).to_dict()
