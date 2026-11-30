"""Document and reference document schemas."""

from datetime import datetime
from typing import Optional

from pydantic import BaseModel, ConfigDict, Field


class DocumentResponse(BaseModel):
    """Metadata and excerpt for an uploaded user document."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: int
    title: str
    filename: Optional[str] = None
    file_type: str
    file_size_bytes: int
    word_count: int
    char_count: int
    content: Optional[str] = None
    created_at: datetime


class DocumentSummaryResponse(BaseModel):
    """Lightweight document listing entry without full text body."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: int
    title: str
    filename: Optional[str] = None
    file_type: str
    file_size_bytes: int
    word_count: int
    char_count: int
    created_at: datetime


class ReferenceDocumentResponse(BaseModel):
    """Metadata for an indexed reference corpus document."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: Optional[int] = None
    title: str
    source_name: Optional[str] = None
    filename: Optional[str] = None
    file_type: str
    word_count: int
    sentence_count: int = 0
    is_indexed: bool
    created_at: datetime


class ReferenceTextUploadRequest(BaseModel):
    """JSON body option for indexing raw reference text."""

    title: str = Field(..., min_length=2, max_length=255)
    source_name: Optional[str] = Field(default=None, max_length=255)
    text: str = Field(..., min_length=20)
