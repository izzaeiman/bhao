from contextlib import asynccontextmanager
from typing import Literal

from fastapi import FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field

from .estimate import ROOT, Estimator


@asynccontextmanager
async def lifespan(app: FastAPI):
    app.state.estimator = Estimator()
    yield


app = FastAPI(
    title="Bhao",
    description="Asking-price estimates for homes in Islamabad, with reasons.",
    lifespan=lifespan,
)
# Open to any website: the API is read-only, has no accounts and stores nothing.
app.add_middleware(
    CORSMiddleware, allow_origins=["*"], allow_methods=["GET", "POST"], allow_headers=["*"]
)


class Home(BaseModel):
    area: str = Field(max_length=80, examples=["F-8"])
    type: Literal["House", "Flat", "Farm house"]
    marla: float = Field(ge=1, le=400, examples=[10])
    bedrooms: int = Field(ge=1, le=12, examples=[5])
    bathrooms: int = Field(ge=1, le=12, examples=[5])


@app.get("/api/health")
def health() -> dict:
    return {"ok": True}


@app.get("/api/info")
def info(request: Request) -> dict:
    """What the app needs to draw its controls, and how well the model did in testing."""
    details = request.app.state.estimator.info
    return {k: v for k, v in details.items() if k != "range"}


@app.post("/api/estimate")
def estimate(home: Home, request: Request) -> dict:
    estimator = request.app.state.estimator
    if home.area not in estimator.areas:
        raise HTTPException(422, "That area is not in the data. Pick one from /api/info.")
    return estimator.estimate(home.area, home.type, home.marla, home.bedrooms, home.bathrooms)


# The built Flutter website, when there is one (see start.py and the Dockerfile).
if (site := ROOT / "app" / "build" / "web").is_dir():
    app.mount("/", StaticFiles(directory=site, html=True))
