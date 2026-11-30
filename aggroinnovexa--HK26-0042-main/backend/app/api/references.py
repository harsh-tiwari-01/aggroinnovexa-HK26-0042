"""Reference corpus management endpoints for internal plagiarism comparison."""

from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy.orm import Session

from app.core.security import get_current_user
from app.database.session import get_db
from app.models.models import User
from app.repositories import repository
from app.schemas.documents import ReferenceDocumentResponse
from app.services.plagiarism_detector import index_reference_text
from app.services.text_preprocessor import (
    compute_content_hash,
    extract_text_from_upload,
    tokenize_words,
    validate_text_length,
)

router = APIRouter(prefix="/references", tags=["Reference Documents"])


def _to_ref_response(ref) -> ReferenceDocumentResponse:
    return ReferenceDocumentResponse(
        id=ref.id,
        user_id=ref.user_id,
        title=ref.title,
        source_name=ref.source_name,
        filename=ref.filename,
        file_type=ref.file_type,
        word_count=ref.word_count,
        sentence_count=len(ref.sentences_json or []),
        is_indexed=ref.is_indexed,
        created_at=ref.created_at,
    )


@router.post(
    "/upload",
    response_model=ReferenceDocumentResponse,
    status_code=status.HTTP_201_CREATED,
)
async def upload_reference(
    request: Request,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Upload and index a reference document from multipart file/form or JSON text."""
    content_type = (request.headers.get("content-type") or "").lower()
    title: Optional[str] = None
    source_name: Optional[str] = None
    filename: Optional[str] = None
    file_type = "text"
    extracted_text = ""

    if "application/json" in content_type:
        body = await request.json()
        title = (body.get("title") or "").strip()
        source_name = (body.get("source_name") or "").strip() or None
        raw_text = body.get("text") or ""
        extracted_text = validate_text_length(raw_text, min_chars=20)
    else:
        form = await request.form()
        title = str(form.get("title") or "").strip()
        source_raw = form.get("source_name")
        source_name = str(source_raw).strip() if source_raw else None
        upload = form.get("file")
        raw_text = form.get("text")

        if upload is not None and hasattr(upload, "read"):
            file_bytes = await upload.read()
            filename = getattr(upload, "filename", None)
            extracted_text, file_type = extract_text_from_upload(
                filename=filename or "",
                content_bytes=file_bytes,
            )
            if not title:
                title = (filename or "Reference Document").strip()
        elif raw_text is not None:
            extracted_text = validate_text_length(str(raw_text), min_chars=20)
        else:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Provide either a file (TXT, PDF, DOCX) or reference text.",
            )

    if not title or len(title) < 2:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Reference document title must be at least 2 characters.",
        )

    sentences, embeddings = index_reference_text(extracted_text)
    words = tokenize_words(extracted_text)
    ref = repository.create_reference_document(
        db=db,
        user_id=current_user.id,
        title=title[:255],
        source_name=source_name[:255] if source_name else None,
        filename=filename,
        file_type=file_type,
        content=extracted_text,
        content_hash=compute_content_hash(extracted_text),
        word_count=len(words),
        sentences=sentences,
        embeddings=embeddings,
    )
    return _to_ref_response(ref)


@router.get("", response_model=List[ReferenceDocumentResponse])
def list_references(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """List all indexed reference documents accessible to the user."""
    refs = repository.list_reference_documents(db, current_user.id)
    return [_to_ref_response(r) for r in refs]


@router.delete("/{reference_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_reference(
    reference_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Delete an indexed reference document owned by the current user."""
    ref = repository.get_reference_document(db, current_user.id, reference_id)
    if not ref or ref.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Reference document not found.",
        )
    repository.delete_reference_document(db, ref)
    return None
