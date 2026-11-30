"""Document upload and management endpoints."""

from typing import List, Optional

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile, status
from sqlalchemy.orm import Session

from app.core.security import get_current_user
from app.database.session import get_db
from app.models.models import User
from app.repositories import repository
from app.schemas.documents import DocumentResponse, DocumentSummaryResponse
from app.services.text_preprocessor import (
    compute_content_hash,
    extract_text_from_upload,
    tokenize_words,
)

router = APIRouter(prefix="/documents", tags=["Documents"])


@router.post(
    "/upload",
    response_model=DocumentResponse,
    status_code=status.HTTP_201_CREATED,
)
async def upload_document(
    file: UploadFile = File(...),
    title: Optional[str] = Form(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Upload a TXT, PDF, or DOCX document, extract text, and store metadata."""
    content_bytes = await file.read()
    extracted_text, file_type = extract_text_from_upload(
        filename=file.filename or "",
        content_bytes=content_bytes,
    )
    doc_title = (title or file.filename or "Uploaded Document").strip()[:255]
    words = tokenize_words(extracted_text)

    doc = repository.create_document(
        db=db,
        user_id=current_user.id,
        title=doc_title,
        filename=file.filename,
        file_type=file_type,
        file_size_bytes=len(content_bytes),
        content=extracted_text,
        content_hash=compute_content_hash(extracted_text),
        word_count=len(words),
        char_count=len(extracted_text),
    )
    return doc


@router.get("", response_model=List[DocumentSummaryResponse])
def list_documents(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """List documents uploaded by the authenticated user."""
    return repository.list_user_documents(db, current_user.id)


@router.get("/{document_id}", response_model=DocumentResponse)
def get_document(
    document_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Retrieve a single uploaded document including extracted content."""
    doc = repository.get_user_document(db, current_user.id, document_id)
    if not doc:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Document not found.",
        )
    return doc


@router.delete("/{document_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_document(
    document_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Delete an uploaded document owned by the authenticated user."""
    doc = repository.get_user_document(db, current_user.id, document_id)
    if not doc:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Document not found.",
        )
    repository.delete_user_document(db, doc)
    return None
