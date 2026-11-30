"""Repository functions encapsulating SQLAlchemy queries and persistence."""

from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from sqlalchemy import func, or_
from sqlalchemy.orm import Session, joinedload

from app.models.models import (
    AnalysisHistory,
    AnalysisResult,
    Document,
    PlagiarismMatch,
    ReferenceDocument,
    User,
)


def get_user_by_email(db: Session, email: str) -> Optional[User]:
    return db.query(User).filter(User.email == email.lower().strip()).first()


def get_user_by_id(db: Session, user_id: int) -> Optional[User]:
    return db.query(User).filter(User.id == user_id).first()


def create_user(db: Session, email: str, full_name: str, hashed_password: str) -> User:
    user = User(
        email=email.lower().strip(),
        full_name=full_name.strip(),
        hashed_password=hashed_password,
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    return user


def create_document(
    db: Session,
    user_id: int,
    title: str,
    filename: Optional[str],
    file_type: str,
    file_size_bytes: int,
    content: str,
    content_hash: str,
    word_count: int,
    char_count: int,
) -> Document:
    doc = Document(
        user_id=user_id,
        title=title,
        filename=filename,
        file_type=file_type,
        file_size_bytes=file_size_bytes,
        content=content,
        content_hash=content_hash,
        word_count=word_count,
        char_count=char_count,
    )
    db.add(doc)
    db.commit()
    db.refresh(doc)
    return doc


def list_user_documents(db: Session, user_id: int) -> List[Document]:
    return (
        db.query(Document)
        .filter(Document.user_id == user_id)
        .order_by(Document.created_at.desc())
        .all()
    )


def get_user_document(db: Session, user_id: int, document_id: int) -> Optional[Document]:
    return (
        db.query(Document)
        .filter(Document.id == document_id, Document.user_id == user_id)
        .first()
    )


def delete_user_document(db: Session, doc: Document) -> None:
    db.delete(doc)
    db.commit()


def create_reference_document(
    db: Session,
    user_id: Optional[int],
    title: str,
    source_name: Optional[str],
    filename: Optional[str],
    file_type: str,
    content: str,
    content_hash: str,
    word_count: int,
    sentences: List[str],
    embeddings: Optional[List[List[float]]],
) -> ReferenceDocument:
    ref = ReferenceDocument(
        user_id=user_id,
        title=title,
        source_name=source_name,
        filename=filename,
        file_type=file_type,
        content=content,
        content_hash=content_hash,
        word_count=word_count,
        sentences_json=sentences,
        embeddings_json=embeddings,
        is_indexed=True,
    )
    db.add(ref)
    db.commit()
    db.refresh(ref)
    return ref


def list_reference_documents(db: Session, user_id: int) -> List[ReferenceDocument]:
    return (
        db.query(ReferenceDocument)
        .filter(
            or_(
                ReferenceDocument.user_id == user_id,
                ReferenceDocument.user_id.is_(None),
            )
        )
        .order_by(ReferenceDocument.created_at.desc())
        .all()
    )


def get_reference_document(
    db: Session, user_id: int, reference_id: int
) -> Optional[ReferenceDocument]:
    return (
        db.query(ReferenceDocument)
        .filter(
            ReferenceDocument.id == reference_id,
            or_(
                ReferenceDocument.user_id == user_id,
                ReferenceDocument.user_id.is_(None),
            ),
        )
        .first()
    )


def delete_reference_document(db: Session, ref: ReferenceDocument) -> None:
    db.delete(ref)
    db.commit()


def persist_analysis(
    db: Session,
    user_id: int,
    document_id: Optional[int],
    title: str,
    analysis_type: str,
    input_text: str,
    word_count: int,
    char_count: int,
    sentence_count: int,
    ai_probability: Optional[float],
    human_probability: Optional[float],
    ai_confidence: Optional[str],
    similarity_score: Optional[float],
    originality_score: Optional[float],
    readability_score: Optional[float],
    ai_signals: Dict[str, Any],
    sentence_analysis: List[Dict[str, Any]],
    writing_metrics: Dict[str, Any],
    summary: Optional[str],
    limitations: List[str],
    disclaimer: str,
    matches: List[Dict[str, Any]],
) -> AnalysisResult:
    analysis = AnalysisResult(
        user_id=user_id,
        document_id=document_id,
        title=title,
        analysis_type=analysis_type,
        input_text=input_text,
        word_count=word_count,
        char_count=char_count,
        sentence_count=sentence_count,
        ai_probability=ai_probability,
        human_probability=human_probability,
        ai_confidence=ai_confidence,
        similarity_score=similarity_score,
        originality_score=originality_score,
        readability_score=readability_score,
        ai_signals_json=ai_signals,
        sentence_analysis_json=sentence_analysis,
        writing_metrics_json=writing_metrics,
        summary=summary,
        limitations_json=limitations,
        disclaimer=disclaimer,
    )
    db.add(analysis)
    db.flush()

    for m in matches:
        db.add(
            PlagiarismMatch(
                analysis_id=analysis.id,
                reference_document_id=m.get("reference_document_id"),
                source_title=m["source_title"],
                match_type=m["match_type"],
                comparison_scope=m.get("comparison_scope", "internal_database_similarity"),
                submitted_sentence=m["submitted_sentence"],
                matched_sentence=m["matched_sentence"],
                sentence_index=m["sentence_index"],
                tfidf_similarity=m["tfidf_similarity"],
                semantic_similarity=m["semantic_similarity"],
                combined_similarity=m["combined_similarity"],
                explanation=m["explanation"],
            )
        )

    db.add(
        AnalysisHistory(
            user_id=user_id,
            analysis_id=analysis.id,
            document_id=document_id,
            title=title,
            analysis_type=analysis_type,
            ai_probability=ai_probability,
            similarity_score=similarity_score,
            originality_score=originality_score,
            word_count=word_count,
            status="completed",
            created_at=datetime.now(timezone.utc),
        )
    )

    db.commit()
    db.refresh(analysis)
    return get_analysis_by_id(db, user_id, analysis.id)  # type: ignore[return-value]


def get_analysis_by_id(
    db: Session, user_id: int, analysis_id: int
) -> Optional[AnalysisResult]:
    return (
        db.query(AnalysisResult)
        .options(joinedload(AnalysisResult.plagiarism_matches))
        .filter(AnalysisResult.id == analysis_id, AnalysisResult.user_id == user_id)
        .first()
    )


def list_analysis_history(
    db: Session,
    user_id: int,
    analysis_type: Optional[str] = None,
    search: Optional[str] = None,
    limit: int = 50,
    offset: int = 0,
) -> List[AnalysisHistory]:
    query = db.query(AnalysisHistory).filter(AnalysisHistory.user_id == user_id)
    if analysis_type and analysis_type != "all":
        query = query.filter(AnalysisHistory.analysis_type == analysis_type)
    if search and search.strip():
        pattern = f"%{search.strip()}%"
        query = query.filter(AnalysisHistory.title.ilike(pattern))
    return (
        query.order_by(AnalysisHistory.created_at.desc())
        .offset(offset)
        .limit(limit)
        .all()
    )


def delete_analysis(db: Session, analysis: AnalysisResult) -> None:
    db.delete(analysis)
    db.commit()


def get_dashboard_stats(db: Session, user_id: int) -> Dict[str, Any]:
    total_docs = db.query(func.count(Document.id)).filter(Document.user_id == user_id).scalar() or 0
    total_refs = (
        db.query(func.count(ReferenceDocument.id))
        .filter(
            or_(
                ReferenceDocument.user_id == user_id,
                ReferenceDocument.user_id.is_(None),
            )
        )
        .scalar()
        or 0
    )

    histories = (
        db.query(AnalysisHistory)
        .filter(AnalysisHistory.user_id == user_id)
        .order_by(AnalysisHistory.created_at.desc())
        .all()
    )

    total_analyses = len(histories)
    ai_count = sum(1 for h in histories if h.analysis_type == "ai_detection")
    plag_count = sum(1 for h in histories if h.analysis_type == "plagiarism")
    full_count = sum(1 for h in histories if h.analysis_type == "full")

    ai_vals = [h.ai_probability for h in histories if h.ai_probability is not None]
    sim_vals = [h.similarity_score for h in histories if h.similarity_score is not None]
    orig_vals = [h.originality_score for h in histories if h.originality_score is not None]

    return {
        "total_documents": total_docs,
        "total_analyses": total_analyses,
        "ai_detection_count": ai_count,
        "plagiarism_count": plag_count,
        "full_analysis_count": full_count,
        "total_reference_documents": total_refs,
        "avg_ai_probability": round(sum(ai_vals) / len(ai_vals), 4) if ai_vals else None,
        "avg_similarity_score": round(sum(sim_vals) / len(sim_vals), 2) if sim_vals else None,
        "avg_originality_score": round(sum(orig_vals) / len(orig_vals), 2) if orig_vals else None,
        "recent_analyses": histories[:10],
    }
