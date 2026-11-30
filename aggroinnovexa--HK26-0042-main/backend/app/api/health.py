"""Service health and capability diagnostics endpoint."""

from fastapi import APIRouter

from app.core.config import get_settings
from app.database.session import check_database_health
from app.services.ai_detector import get_ai_model_cache_status
from app.services.plagiarism_detector import get_embedding_cache_status

router = APIRouter(tags=["Health"])


@router.get("/health")
def health_check():
    """Return API, database, NLP model cache, and optional Groq availability."""
    settings = get_settings()
    db_ok = check_database_health()
    return {
        "status": "ok" if db_ok else "degraded",
        "service": settings.APP_NAME,
        "version": settings.APP_VERSION,
        "database": "connected" if db_ok else "unavailable",
        "groq_configured": bool(settings.GROQ_API_KEY.strip()),
        "models": {
            "ai_detector_model": settings.AI_DETECTOR_MODEL,
            "perplexity_model": settings.PERPLEXITY_MODEL,
            "embedding_model": settings.EMBEDDING_MODEL,
            **get_ai_model_cache_status(),
            **get_embedding_cache_status(),
        },
    }
