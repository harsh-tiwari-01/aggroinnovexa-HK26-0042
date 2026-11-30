"""AI detection, plagiarism comparison, writing analysis, and history endpoints."""

from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session

from app.core.rate_limit import enforce_rate_limit
from app.core.security import get_current_user
from app.database.session import get_db
from app.models.models import AnalysisResult, User
from app.repositories import repository
from app.schemas.analysis import (
    AISignals,
    AnalysisHistoryItem,
    AnalysisResponse,
    DashboardStatsResponse,
    PlagiarismMatchItem,
    SentenceAnalysisItem,
    TextAnalysisRequest,
    WritingMetrics,
)
from app.services.ai_detector import AI_DISCLAIMER, analyze_ai_content
from app.services.plagiarism_detector import analyze_plagiarism
from app.services.text_preprocessor import (
    split_sentences,
    tokenize_words,
    validate_text_length,
)
from app.services.writing_analyzer import analyze_writing_quality

router = APIRouter(prefix="/analysis", tags=["Text Analysis"])


def _resolve_input_text(
    payload: TextAnalysisRequest,
    user: User,
    db: Session,
) -> tuple[str, Optional[int], str]:
    doc_id = payload.document_id
    title = (payload.title or "").strip() or "Untitled Analysis"

    if doc_id is not None:
        doc = repository.get_user_document(db, user.id, doc_id)
        if not doc:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Referenced document_id was not found.",
            )
        text = validate_text_length(doc.content)
        if title == "Untitled Analysis":
            title = doc.title
        return text, doc.id, title[:255]

    text = validate_text_length(payload.text)
    return text, None, title[:255]


def _collect_reference_sources(
    db: Session,
    user_id: int,
    exclude_document_id: Optional[int],
    include_user_documents: bool,
) -> List[Dict[str, Any]]:
    refs = repository.list_reference_documents(db, user_id)
    sources: List[Dict[str, Any]] = [
        {
            "reference_document_id": r.id,
            "title": r.title,
            "sentences": r.sentences_json or split_sentences(r.content),
            "embeddings": r.embeddings_json,
        }
        for r in refs
    ]

    if include_user_documents:
        user_docs = repository.list_user_documents(db, user_id)
        for doc in user_docs:
            if exclude_document_id is not None and doc.id == exclude_document_id:
                continue
            sources.append(
                {
                    "reference_document_id": None,
                    "title": f"User Document: {doc.title}",
                    "sentences": split_sentences(doc.content),
                    "embeddings": None,
                }
            )
    return sources


def _merge_sentence_indicators(
    sentences: List[str],
    ai_sentences: Optional[List[Dict[str, Any]]],
    sentence_matches: Dict[int, Dict[str, Any]],
) -> List[Dict[str, Any]]:
    merged: List[Dict[str, Any]] = []
    for idx, sent in enumerate(sentences):
        ai_item = ai_sentences[idx] if ai_sentences and idx < len(ai_sentences) else None
        match = sentence_matches.get(idx)

        if match is not None:
            indicator = (
                "high_similarity"
                if match["match_type"] == "exact_or_near_exact"
                else "needs_manual_review"
            )
            explanation = match["explanation"]
            if ai_item and ai_item.get("ai_score") is not None:
                explanation += f" (AI indicator: {ai_item['ai_score'] * 100:.0f}%.)"
            merged.append(
                {
                    "index": idx,
                    "text": sent,
                    "indicator": indicator,
                    "ai_score": ai_item.get("ai_score") if ai_item else None,
                    "similarity_score": match["combined_similarity"],
                    "matched_source": match["source_title"],
                    "matched_text": match["matched_sentence"],
                    "explanation": explanation,
                }
            )
        elif ai_item is not None:
            merged.append(ai_item)
        else:
            merged.append(
                {
                    "index": idx,
                    "text": sent,
                    "indicator": "human_like",
                    "ai_score": None,
                    "similarity_score": 0.0,
                    "matched_source": None,
                    "matched_text": None,
                    "explanation": "No significant similarity matched in indexed internal reference documents.",
                }
            )
    return merged


def _to_analysis_response(
    analysis: AnalysisResult,
    comparison_scope_details: Optional[Dict[str, Any]] = None,
) -> AnalysisResponse:
    signals_data = analysis.ai_signals_json or None
    writing_data = analysis.writing_metrics_json or None

    return AnalysisResponse(
        id=analysis.id,
        user_id=analysis.user_id,
        document_id=analysis.document_id,
        title=analysis.title,
        analysis_type=analysis.analysis_type,
        word_count=analysis.word_count,
        char_count=analysis.char_count,
        sentence_count=analysis.sentence_count,
        ai_probability=analysis.ai_probability,
        human_probability=analysis.human_probability,
        ai_confidence=analysis.ai_confidence,
        similarity_score=analysis.similarity_score,
        originality_score=analysis.originality_score,
        readability_score=analysis.readability_score,
        ai_signals=AISignals(**signals_data) if signals_data else None,
        sentences=[SentenceAnalysisItem(**s) for s in (analysis.sentence_analysis_json or [])],
        plagiarism_matches=[
            PlagiarismMatchItem.model_validate(m)
            for m in sorted(analysis.plagiarism_matches, key=lambda x: x.sentence_index)
        ],
        writing_metrics=WritingMetrics(**writing_data) if writing_data else None,
        comparison_scope_details=comparison_scope_details
        or {
            "internal_database_similarity": {
                "performed": analysis.analysis_type in ("plagiarism", "full"),
                "description": "Comparison against reference documents indexed in TextNexa.",
            },
            "external_source_verification": {
                "performed": False,
                "description": "Internet-wide plagiarism verification is not performed.",
            },
        },
        summary=analysis.summary,
        limitations=analysis.limitations_json or [],
        disclaimer=analysis.disclaimer,
        created_at=analysis.created_at,
    )


def _build_summary(
    analysis_type: str,
    ai_prob: Optional[float],
    sim_score: Optional[float],
    writing: Optional[Dict[str, Any]],
) -> str:
    if writing and writing.get("llm_summary"):
        return str(writing["llm_summary"])
    parts: List[str] = []
    if ai_prob is not None:
        parts.append(f"Estimated AI indicator: {ai_prob * 100:.1f}% (probabilistic, not proof).")
    elif analysis_type in ("ai_detection", "full"):
        parts.append("AI classifier weights were unavailable; statistical features are reported.")
    if sim_score is not None:
        parts.append(f"Internal database similarity: {sim_score:.1f}%.")
    if writing:
        parts.append(
            f"Readability: {writing.get('readability_label')} "
            f"(Flesch score {writing.get('flesch_reading_ease')})."
        )
    return " ".join(parts)


@router.post(
    "/ai-detection",
    response_model=AnalysisResponse,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(enforce_rate_limit)],
)
def run_ai_detection(
    payload: TextAnalysisRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Run modular AI content detection and linguistic feature extraction."""
    text, doc_id, title = _resolve_input_text(payload, current_user, db)
    sentences = split_sentences(text)
    words = tokenize_words(text)

    ai_res = analyze_ai_content(text)
    writing_res = analyze_writing_quality(
        text,
        include_llm_feedback=payload.include_llm_feedback,
        context_metrics={"ai_probability": ai_res["ai_probability"]},
    )
    summary = _build_summary("ai_detection", ai_res["ai_probability"], None, writing_res)

    saved = repository.persist_analysis(
        db=db,
        user_id=current_user.id,
        document_id=doc_id,
        title=title,
        analysis_type="ai_detection",
        input_text=text,
        word_count=len(words),
        char_count=len(text),
        sentence_count=len(sentences),
        ai_probability=ai_res["ai_probability"],
        human_probability=ai_res["human_probability"],
        ai_confidence=ai_res["ai_confidence"],
        similarity_score=None,
        originality_score=None,
        readability_score=writing_res["flesch_reading_ease"],
        ai_signals=ai_res["ai_signals"],
        sentence_analysis=ai_res["sentences"],
        writing_metrics=writing_res,
        summary=summary,
        limitations=ai_res["limitations"],
        disclaimer=ai_res["disclaimer"],
        matches=[],
    )
    return _to_analysis_response(saved)


@router.post(
    "/plagiarism",
    response_model=AnalysisResponse,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(enforce_rate_limit)],
)
def run_plagiarism_analysis(
    payload: TextAnalysisRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Compare submitted text against indexed reference documents using TF-IDF & embeddings."""
    text, doc_id, title = _resolve_input_text(payload, current_user, db)
    sentences = split_sentences(text)
    words = tokenize_words(text)

    sources = _collect_reference_sources(
        db=db,
        user_id=current_user.id,
        exclude_document_id=doc_id,
        include_user_documents=payload.compare_user_documents,
    )
    plag_res = analyze_plagiarism(text, sources)
    writing_res = analyze_writing_quality(
        text,
        include_llm_feedback=False,
    )
    merged_sentences = _merge_sentence_indicators(
        sentences=sentences,
        ai_sentences=None,
        sentence_matches=plag_res["sentence_matches"],
    )
    summary = _build_summary("plagiarism", None, plag_res["similarity_score"], writing_res)

    saved = repository.persist_analysis(
        db=db,
        user_id=current_user.id,
        document_id=doc_id,
        title=title,
        analysis_type="plagiarism",
        input_text=text,
        word_count=len(words),
        char_count=len(text),
        sentence_count=len(sentences),
        ai_probability=None,
        human_probability=None,
        ai_confidence=None,
        similarity_score=plag_res["similarity_score"],
        originality_score=plag_res["originality_score"],
        readability_score=writing_res["flesch_reading_ease"],
        ai_signals={},
        sentence_analysis=merged_sentences,
        writing_metrics=writing_res,
        summary=summary,
        limitations=plag_res["limitations"],
        disclaimer=AI_DISCLAIMER,
        matches=plag_res["matches"],
    )
    return _to_analysis_response(saved, plag_res["comparison_scope_details"])


@router.post(
    "/full-analysis",
    response_model=AnalysisResponse,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(enforce_rate_limit)],
)
def run_full_analysis(
    payload: TextAnalysisRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Run AI detection, internal plagiarism/similarity comparison, and writing quality analysis."""
    text, doc_id, title = _resolve_input_text(payload, current_user, db)
    sentences = split_sentences(text)
    words = tokenize_words(text)

    ai_res = analyze_ai_content(text)
    sources = _collect_reference_sources(
        db=db,
        user_id=current_user.id,
        exclude_document_id=doc_id,
        include_user_documents=payload.compare_user_documents,
    )
    plag_res = analyze_plagiarism(text, sources)
    writing_res = analyze_writing_quality(
        text,
        include_llm_feedback=payload.include_llm_feedback,
        context_metrics={
            "ai_probability": ai_res["ai_probability"],
            "similarity_score": plag_res["similarity_score"],
        },
    )
    merged_sentences = _merge_sentence_indicators(
        sentences=sentences,
        ai_sentences=ai_res["sentences"],
        sentence_matches=plag_res["sentence_matches"],
    )
    limitations = list(dict.fromkeys(ai_res["limitations"] + plag_res["limitations"]))
    summary = _build_summary(
        "full",
        ai_res["ai_probability"],
        plag_res["similarity_score"],
        writing_res,
    )

    saved = repository.persist_analysis(
        db=db,
        user_id=current_user.id,
        document_id=doc_id,
        title=title,
        analysis_type="full",
        input_text=text,
        word_count=len(words),
        char_count=len(text),
        sentence_count=len(sentences),
        ai_probability=ai_res["ai_probability"],
        human_probability=ai_res["human_probability"],
        ai_confidence=ai_res["ai_confidence"],
        similarity_score=plag_res["similarity_score"],
        originality_score=plag_res["originality_score"],
        readability_score=writing_res["flesch_reading_ease"],
        ai_signals=ai_res["ai_signals"],
        sentence_analysis=merged_sentences,
        writing_metrics=writing_res,
        summary=summary,
        limitations=limitations,
        disclaimer=ai_res["disclaimer"],
        matches=plag_res["matches"],
    )
    return _to_analysis_response(saved, plag_res["comparison_scope_details"])


@router.get("/history", response_model=List[AnalysisHistoryItem])
def get_analysis_history(
    analysis_type: Optional[str] = Query(default=None),
    search: Optional[str] = Query(default=None),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """List, search, and filter the user's analysis history."""
    return repository.list_analysis_history(
        db=db,
        user_id=current_user.id,
        analysis_type=analysis_type,
        search=search,
        limit=limit,
        offset=offset,
    )


@router.get("/stats", response_model=DashboardStatsResponse)
def get_stats(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Return dashboard statistics and recent analyses for the authenticated user."""
    return repository.get_dashboard_stats(db, current_user.id)


@router.get("/{analysis_id}", response_model=AnalysisResponse)
def get_analysis(
    analysis_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Retrieve a detailed analysis report by ID."""
    analysis = repository.get_analysis_by_id(db, current_user.id, analysis_id)
    if not analysis:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Analysis report not found.",
        )
    return _to_analysis_response(analysis)


@router.delete("/{analysis_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_analysis(
    analysis_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Delete an analysis report and its associated history entry."""
    analysis = repository.get_analysis_by_id(db, current_user.id, analysis_id)
    if not analysis:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Analysis report not found.",
        )
    repository.delete_analysis(db, analysis)
    return None
