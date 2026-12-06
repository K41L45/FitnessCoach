"""
FitnessCoach CrewAI Backend
FastAPI server that exposes crewAI fitness agents via REST API.
Called by the Swift FitnessCoach iOS app.

Run: python3 main.py   (listens on 0.0.0.0:8000, publishes Bonjour so iPhone auto-discovers)
"""

import os
import socket
from contextlib import asynccontextmanager
from dotenv import load_dotenv

load_dotenv()

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from agents import run_fitness_crew, run_quick_coach

try:
    from zeroconf import Zeroconf, ServiceInfo
    _ZEROCONF_AVAILABLE = True
except ImportError:
    _ZEROCONF_AVAILABLE = False

# ─── Bonjour helpers ─────────────────────────────────────────────────────────

_zeroconf: "Zeroconf | None" = None
_service_info: "ServiceInfo | None" = None


def _get_lan_ip() -> str:
    """Return the machine's primary LAN IP (not 127.0.0.1)."""
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        s.close()
        return ip
    except Exception:
        return "127.0.0.1"


def _publish_bonjour(port: int) -> None:
    global _zeroconf, _service_info
    if not _ZEROCONF_AVAILABLE:
        print("⚠️  zeroconf not installed — run: pip install zeroconf>=0.132.0")
        return
    ip = _get_lan_ip()
    _service_info = ServiceInfo(
        "_fitnesscoach._tcp.local.",
        "FitnessCoach._fitnesscoach._tcp.local.",
        addresses=[socket.inet_aton(ip)],
        port=port,
        # iOS reads ip/port from TXT record for instant discovery without TCP probe
        properties={"ip": ip, "port": str(port)},
    )
    _zeroconf = Zeroconf()
    _zeroconf.register_service(_service_info)
    print(f"📡 Bonjour: FitnessCoach backend published at {ip}:{port}")


def _unpublish_bonjour() -> None:
    global _zeroconf, _service_info
    if _zeroconf and _service_info:
        try:
            _zeroconf.unregister_service(_service_info)
            _zeroconf.close()
        except Exception:
            pass


# ─── Request / Response Models ────────────────────────────────────────────────

class UserContext(BaseModel):
    name: str | None = None
    goal: str | None = None          # "weight_loss" | "muscle_gain" | "endurance"
    fitness_level: str | None = None  # "beginner" | "intermediate" | "advanced"
    weight_kg: float | None = None
    height_cm: float | None = None
    age_years: int | None = None


class CoachRequest(BaseModel):
    query: str
    user_context: UserContext | None = None
    use_crew: bool = True            # True = multi-agent, False = quick single-agent


class CoachResponse(BaseModel):
    message: str
    agent_type: str                  # "crewai-multi" | "crewai-quick"
    success: bool


class HealthResponse(BaseModel):
    status: str
    version: str
    groq_key_configured: bool


# ─── App Setup ────────────────────────────────────────────────────────────────

@asynccontextmanager
async def lifespan(app: FastAPI):
    api_key = os.environ.get("GROQ_API_KEY", "")
    if not api_key or not api_key.startswith("gsk_"):
        print("⚠️  WARNING: GROQ_API_KEY not set or invalid format. Set it in backend/.env")
    else:
        print(f"✅ Groq API key configured: {api_key[:12]}...")
    port = int(os.environ.get("PORT", "8000"))
    _publish_bonjour(port)
    print("🤖 FitnessCoach CrewAI backend ready")
    yield
    _unpublish_bonjour()


app = FastAPI(
    title="FitnessCoach CrewAI API",
    description="Multi-agent fitness coaching powered by crewAI + Groq",
    version="1.0.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # iOS simulator / local dev
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# ─── Endpoints ────────────────────────────────────────────────────────────────

@app.get("/health", response_model=HealthResponse)
async def health_check():
    api_key = os.environ.get("GROQ_API_KEY", "")
    return HealthResponse(
        status="ok",
        version="1.0.0",
        groq_key_configured=bool(api_key and api_key.startswith("gsk_")),
    )


@app.post("/coach/message", response_model=CoachResponse)
async def coach_message(request: CoachRequest):
    """
    Main endpoint — called by Swift CoachView when user sends a message.
    Returns AI coach response via crewAI agents using Groq LLM.
    """
    if not request.query.strip():
        raise HTTPException(status_code=400, detail="Query cannot be empty")

    try:
        ctx = request.user_context.model_dump() if request.user_context else None

        if request.use_crew:
            message = run_fitness_crew(request.query, ctx)
            agent_type = "crewai-multi"
        else:
            message = run_quick_coach(request.query)
            agent_type = "crewai-quick"

        return CoachResponse(message=message, agent_type=agent_type, success=True)

    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Agent error: {str(e)}")


@app.post("/coach/quick", response_model=CoachResponse)
async def coach_quick(request: CoachRequest):
    """
    Quick single-agent endpoint — lower latency for real-time chat suggestions.
    """
    if not request.query.strip():
        raise HTTPException(status_code=400, detail="Query cannot be empty")

    try:
        message = run_quick_coach(request.query)
        return CoachResponse(message=message, agent_type="crewai-quick", success=True)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Agent error: {str(e)}")


if __name__ == "__main__":
    import uvicorn
    host = os.environ.get("HOST", "127.0.0.1")
    port = int(os.environ.get("PORT", "8000"))
    uvicorn.run("main:app", host=host, port=port, reload=True)
