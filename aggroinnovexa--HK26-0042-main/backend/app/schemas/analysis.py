"""Analysis, plagiarism, writing quality, history, and report schemas."""

from datetime import datetime
from typing import Any, Dict, List, Optional

from pydantic import BaseModel, ConfigDict, Field


class TextAnalysisRequest(BaseModel):
    """Request body for AI detection, plagiarism, or full text analysis."""

    text: Optional[str] = Field(default=None, description="Raw text to analyze.")
    document_id: Optional[int] = Field(
        default=None, description="Optional existing uploaded document ID to analyze."
    )
    title: Optional[str] = Field(default="Untitled Analysis", max_length=255)
    include_llm_feedback: bool = Field(
        default=True,
        description="Whether to request optional Groq LLM qualitative feedback when configured.",
    )
    compare_user_documents: bool = Field(
        default=False,
        description="Also compare against the user's other previously uploaded documents.",
    )


class SentenceAnalysisItem(BaseModel):
    """Detailed per-sentence analysis indicator and explanation."""

    index: int
    text: str
    indicator: str  # ai_like | human_like | high_similarity | needs_manual_review
    ai_score: Optional[float] = None
    similarity_score: float = 0.0
    matched_source: Optional[str] = None
    matched_text: Optional[str] = None
    explanation: str


class PlagiarismMatchItem(BaseModel):
    """Sentence-level similarity match against an indexed reference source."""

    model_config = ConfigDict(from_attributes=True)

    id: Optional[int] = None
    reference_document_id: Optional[int] = None
    source_title: str
    match_type: str  # exact_or_near_exact | semantic_paraphrase
    comparison_scope: str = "internal_database_similarity"
    submitted_sentence: str
    matched_sentence: str
    sentence_index: int
    tfidf_similarity: float
    semantic_similarity: float
    combined_similarity: float
    explanation: str


class AISignals(BaseModel):
    """Linguistic, statistical, and model signals extracted for AI detection."""

    avg_sentence_length: float
    sentence_length_std: float
    vocabulary_diversity: float
    repeated_phrase_ratio: float
    word_frequency_entropy: float
    sentence_complexity: float
    burstiness: float
    perplexity: Optional[float] = None
    perplexity_model: Optional[str] = None
    classifier_model: Optional[str] = None
    classifier_ai_score: Optional[float] = None
    model_available: bool = False
    model_status: str = ""


class WritingMetrics(BaseModel):
    """Writing quality, readability, grammar hints, and optional LLM feedback."""

    flesch_reading_ease: float
    flesch_kincaid_grade: float
    readability_label: str
    vocabulary_diversity: float
    avg_sentence_length: float
    sentence_structure_summary: Dict[str, Any] = Field(default_factory=dict)
    repeated_words: List[Dict[str, Any]] = Field(default_factory=list)
    grammar_suggestions: List[str] = Field(default_factory=list)
    recommendations: List[str] = Field(default_factory=list)
    llm_available: bool = False
    llm_summary: Optional[str] = None
    llm_feedback: Optional[str] = None
    llm_suggestions: List[str] = Field(default_factory=list)


class AnalysisResponse(BaseModel):
    """Complete analysis report payload returned by API endpoints."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: int
    document_id: Optional[int] = None
    title: str
    analysis_type: str
    word_count: int
    char_count: int
    sentence_count: int
    ai_probability: Optional[float] = None
    human_probability: Optional[float] = None
    ai_confidence: Optional[str] = None
    similarity_score: Optional[float] = None
    originality_score: Optional[float] = None
    readability_score: Optional[float] = None
    ai_signals: Optional[AISignals] = None
    sentences: List[SentenceAnalysisItem] = Field(default_factory=list)
    plagiarism_matches: List[PlagiarismMatchItem] = Field(default_factory=list)
    writing_metrics: Optional[WritingMetrics] = None
    comparison_scope_details: Dict[str, Any] = Field(default_factory=dict)
    summary: Optional[str] = None
    limitations: List[str] = Field(default_factory=list)
    disclaimer: str
    created_at: datetime


class AnalysisHistoryItem(BaseModel):
    """Compact item for analysis history list and search."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    analysis_id: int
    document_id: Optional[int] = None
    title: str
    analysis_type: str
    ai_probability: Optional[float] = None
    similarity_score: Optional[float] = None
    originality_score: Optional[float] = None
    word_count: int
    status: str
    created_at: datetime


class DashboardStatsResponse(BaseModel):
    """Aggregated user statistics for the dashboard."""

    total_documents: int
    total_analyses: int
    ai_detection_count: int
    plagiarism_count: int
    full_analysis_count: int
    total_reference_documents: int
    avg_ai_probability: Optional[float] = None
    avg_similarity_score: Optional[float] = None
    avg_originality_score: Optional[float] = None
    recent_analyses: List[AnalysisHistoryItem] = Field(default_factory=list)


class ReportExportRequest(BaseModel):
    """Options for report export endpoint."""

    format: str = Field(default="pdf", pattern="^(pdf|json)$")
