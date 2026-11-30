"""SQLAlchemy ORM models package."""

from app.models.models import (
    AnalysisHistory,
    AnalysisResult,
    Document,
    PlagiarismMatch,
    ReferenceDocument,
    User,
)

__all__ = [
    "User",
    "Document",
    "ReferenceDocument",
    "AnalysisResult",
    "PlagiarismMatch",
    "AnalysisHistory",
]
