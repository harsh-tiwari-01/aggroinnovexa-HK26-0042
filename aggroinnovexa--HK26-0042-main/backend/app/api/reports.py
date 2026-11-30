"""Report retrieval and PDF/JSON export endpoints."""

import json
import re
from typing import Optional

from fastapi import APIRouter, Body, Depends, HTTPException, Response, status
from sqlalchemy.orm import Session

from app.core.security import get_current_user
from app.database.session import get_db
from app.models.models import User
from app.repositories import repository
from app.schemas.analysis import ReportExportRequest
from app.services.report_generator import build_report_payload, generate_pdf_report

router = APIRouter(prefix="/reports", tags=["Reports"])


@router.get("/{analysis_id}")
def get_report(
    analysis_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Retrieve the complete structured report for an analysis."""
    analysis = repository.get_analysis_by_id(db, current_user.id, analysis_id)
    if not analysis:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Report not found.",
        )
    return build_report_payload(analysis)


@router.post("/{analysis_id}/export")
def export_report(
    analysis_id: int,
    payload: Optional[ReportExportRequest] = Body(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Export an analysis report as a downloadable PDF or JSON file."""
    analysis = repository.get_analysis_by_id(db, current_user.id, analysis_id)
    if not analysis:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Report not found.",
        )

    fmt = (payload.format if payload else "pdf").lower()
    safe_slug = re.sub(r"[^A-Za-z0-9_-]+", "_", analysis.title).strip("_") or "report"

    if fmt == "json":
        report_json = json.dumps(build_report_payload(analysis), indent=2)
        return Response(
            content=report_json.encode("utf-8"),
            media_type="application/json",
            headers={
                "Content-Disposition": f'attachment; filename="{safe_slug}_{analysis.id}.json"'
            },
        )

    pdf_bytes = generate_pdf_report(analysis)
    return Response(
        content=pdf_bytes,
        media_type="application/pdf",
        headers={
            "Content-Disposition": f'attachment; filename="{safe_slug}_{analysis.id}.pdf"'
        },
    )
