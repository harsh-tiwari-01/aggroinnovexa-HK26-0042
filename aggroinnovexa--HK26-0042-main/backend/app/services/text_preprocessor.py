"""NLP text preprocessing and secure document text extraction."""

import hashlib
import io
import re
from typing import List, Optional, Tuple
import unicodedata

from docx import Document as DocxDocument
from fastapi import HTTPException, status
from pypdf import PdfReader

from app.core.config import get_settings

ALLOWED_EXTENSIONS = {".txt", ".pdf", ".docx"}

# Protect common abbreviations from naive period-based sentence splitting
_ABBREVIATIONS = (
    "Mr",
    "Mrs",
    "Ms",
    "Dr",
    "Prof",
    "Sr",
    "Jr",
    "St",
    "vs",
    "etc",
    "Fig",
    "Eq",
    "Vol",
    "No",
    "Inc",
    "Ltd",
    "e.g",
    "i.e",
    "U.S",
    "U.K",
)
_ABBREV_PATTERN = re.compile(
    r"\b(" + "|".join(re.escape(a) for a in _ABBREVIATIONS) + r")\.",
    re.IGNORECASE,
)


def clean_text(raw_text: str) -> str:
    """Normalize unicode, strip control chars, and collapse redundant whitespace."""
    if not raw_text:
        return ""
    text = unicodedata.normalize("NFKC", raw_text)
    # Remove non-printable control characters except standard whitespace
    text = "".join(
        ch for ch in text if ch in ("\n", "\r", "\t") or unicodedata.category(ch)[0] != "C"
    )
    # Normalize line endings and collapse excessive blank lines/spaces
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    # Strip spaces around newlines
    lines = [line.strip() for line in text.split("\n")]
    return "\n".join(line for line in lines if line).strip()


def split_sentences(text: str) -> List[str]:
    """Split cleaned text into sentences while respecting common abbreviations."""
    cleaned = clean_text(text)
    if not cleaned:
        return []

    placeholder = "\u2024"
    protected = _ABBREV_PATTERN.sub(lambda m: m.group(0).replace(".", placeholder), cleaned)
    # Protect decimal numbers such as 3.14
    protected = re.sub(r"(?<=\d)\.(?=\d)", placeholder, protected)

    # Replace newlines with spaces after ensuring sentence separation if line ends with punctuation
    protected = re.sub(r"\n+", " ", protected)
    raw_sentences = re.split(r"(?<=[.!?])\s+", protected)

    sentences: List[str] = []
    for sent in raw_sentences:
        restored = sent.replace(placeholder, ".").strip()
        if restored:
            sentences.append(restored)
    return sentences


def tokenize_words(text: str, lowercase: bool = True) -> List[str]:
    """Extract word tokens from text."""
    tokens = re.findall(r"[A-Za-z0-9]+(?:'[A-Za-z0-9]+)?", text)
    if lowercase:
        return [t.lower() for t in tokens]
    return tokens


def count_syllables(word: str) -> int:
    """Estimate syllable count in an English word using vowel-group heuristics."""
    cleaned = re.sub(r"[^a-z]", "", word.lower())
    if not cleaned:
        return 0
    if len(cleaned) <= 3:
        return 1
    cleaned = re.sub(r"(?:[^laeiouy]es|ed|[^laeiouy]e)$", "", cleaned)
    cleaned = re.sub(r"^y", "", cleaned)
    groups = re.findall(r"[aeiouy]{1,2}", cleaned)
    return max(1, len(groups))


def compute_content_hash(text: str) -> str:
    """Compute SHA-256 hash of normalized text."""
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def validate_text_length(
    text: Optional[str],
    min_chars: Optional[int] = None,
    max_chars: Optional[int] = None,
) -> str:
    """Clean and validate submitted text against configured length bounds."""
    settings = get_settings()
    min_len = settings.MIN_TEXT_CHARS if min_chars is None else min_chars
    max_len = settings.MAX_TEXT_CHARS if max_chars is None else max_chars

    cleaned = clean_text(text or "")
    if not cleaned:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Input text cannot be empty.",
        )
    if len(cleaned) < min_len:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Text is too short for reliable analysis (minimum {min_len} characters, got {len(cleaned)}).",
        )
    if len(cleaned) > max_len:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Text exceeds maximum supported length of {max_len} characters.",
        )
    return cleaned


def extract_text_from_upload(
    filename: str,
    content_bytes: bytes,
    max_bytes: Optional[int] = None,
) -> Tuple[str, str]:
    """Validate and extract readable text from TXT, PDF, or DOCX bytes."""
    settings = get_settings()
    limit = settings.max_upload_bytes if max_bytes is None else max_bytes

    if not filename:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded file must include a valid filename.",
        )

    lower_name = filename.lower()
    ext = ""
    for candidate in ALLOWED_EXTENSIONS:
        if lower_name.endswith(candidate):
            ext = candidate
            break

    if not ext:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Unsupported file format. Supported formats: TXT, PDF, DOCX.",
        )

    if len(content_bytes) == 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded file is empty.",
        )

    if len(content_bytes) > limit:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"File exceeds maximum size limit of {limit // (1024 * 1024)} MB.",
        )

    extracted = ""
    if ext == ".txt":
        try:
            extracted = content_bytes.decode("utf-8")
        except UnicodeDecodeError:
            extracted = content_bytes.decode("latin-1", errors="replace")

    elif ext == ".pdf":
        try:
            reader = PdfReader(io.BytesIO(content_bytes))
            if reader.is_encrypted:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Encrypted PDF files are not supported.",
                )
            pages = [(page.extract_text() or "") for page in reader.pages]
            extracted = "\n".join(pages)
        except HTTPException:
            raise
        except Exception as exc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Failed to parse PDF file. Ensure it is a valid, uncorrupted PDF.",
            ) from exc

    elif ext == ".docx":
        try:
            doc = DocxDocument(io.BytesIO(content_bytes))
            parts = [p.text for p in doc.paragraphs if p.text and p.text.strip()]
            for table in doc.tables:
                for row in table.rows:
                    row_text = " ".join(cell.text.strip() for cell in row.cells if cell.text.strip())
                    if row_text:
                        parts.append(row_text)
            extracted = "\n".join(parts)
        except Exception as exc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Failed to parse DOCX file. Ensure it is a valid Word document.",
            ) from exc

    cleaned = clean_text(extracted)
    if not cleaned:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="No extractable text was found in the uploaded file.",
        )

    return cleaned, ext.lstrip(".")
