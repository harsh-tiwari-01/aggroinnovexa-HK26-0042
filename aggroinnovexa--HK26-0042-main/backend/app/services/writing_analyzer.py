"""Writing quality analyzer and optional Groq LLM feedback integration."""

from collections import Counter
import json
import logging
import re
from typing import Any, Dict, List, Optional

from app.core.config import get_settings
from app.services.text_preprocessor import (
    clean_text,
    count_syllables,
    split_sentences,
    tokenize_words,
)

logger = logging.getLogger(__name__)

_STOPWORDS = {
    "the", "a", "an", "and", "or", "but", "if", "in", "on", "at", "to", "for",
    "of", "with", "by", "from", "as", "is", "are", "was", "were", "be", "been",
    "being", "have", "has", "had", "do", "does", "did", "will", "would", "could",
    "should", "may", "might", "must", "can", "that", "this", "these", "those",
    "it", "its", "they", "them", "their", "we", "our", "you", "your", "he",
    "she", "his", "her", "which", "who", "whom", "what", "when", "where", "why",
    "how", "not", "no", "so", "than", "then", "there", "here", "all", "any",
    "into", "about", "more", "very", "also", "just", "only", "such",
}


def _readability_label(flesch_score: float) -> str:
    if flesch_score >= 80:
        return "Easy to read"
    if flesch_score >= 60:
        return "Standard / Clear"
    if flesch_score >= 40:
        return "Moderately difficult"
    return "Complex / Academic"


def _collect_grammar_suggestions(text: str, sentences: List[str]) -> List[str]:
    suggestions: List[str] = []

    # Consecutive repeated words ("the the")
    dup_matches = re.findall(r"\b([A-Za-z]+)\s+\1\b", text, flags=re.IGNORECASE)
    if dup_matches:
        unique_dups = ", ".join(sorted({m.lower() for m in dup_matches})[:5])
        suggestions.append(f"Consecutive repeated word(s) detected: {unique_dups}.")

    # Uncapitalized sentence starts
    uncap_count = sum(
        1 for s in sentences if s and s[0].isalpha() and s[0].islower()
    )
    if uncap_count > 0:
        suggestions.append(
            f"{uncap_count} sentence(s) appear to start with a lowercase letter."
        )

    # Very long sentences (> 35 words)
    long_sents = [
        i + 1 for i, s in enumerate(sentences) if len(tokenize_words(s)) > 35
    ]
    if long_sents:
        preview = ", ".join(str(n) for n in long_sents[:5])
        suggestions.append(
            f"Sentence(s) {preview} exceed 35 words; consider splitting for readability."
        )

    # Simple passive-voice pattern check
    passive_hits = len(
        re.findall(
            r"\b(?:is|are|was|were|be|been|being)\s+[a-z]+(?:ed|en)\b",
            text,
            flags=re.IGNORECASE,
        )
    )
    if passive_hits >= 3 and len(sentences) >= 3:
        suggestions.append(
            f"Detected {passive_hits} potential passive-voice constructions; active voice may improve clarity."
        )

    if not suggestions:
        suggestions.append("No major rule-based grammar or formatting issues detected.")

    return suggestions


def _generate_groq_feedback(
    text: str,
    ai_summary_context: Dict[str, Any],
) -> Dict[str, Any]:
    """Call Groq API optionally for qualitative writing feedback. Never fails core analysis."""
    settings = get_settings()
    if not settings.GROQ_API_KEY.strip():
        return {
            "llm_available": False,
            "llm_summary": None,
            "llm_feedback": None,
            "llm_suggestions": [],
        }

    try:
        from groq import Groq

        client = Groq(api_key=settings.GROQ_API_KEY.strip(), timeout=20.0)
        excerpt = text[:4000]
        prompt = (
            "You are an editorial writing coach. Analyze the excerpt and metrics below.\n"
            "Return valid JSON ONLY with keys:\n"
            '  "summary": concise 2-sentence summary of the text,\n'
            '  "feedback": 2-3 sentence constructive analysis of clarity, tone, and structure,\n'
            '  "suggestions": array of 3 concise actionable writing improvement tips.\n'
            f"Context metrics: {json.dumps(ai_summary_context)}\n\n"
            f"Excerpt:\n{excerpt}"
        )
        completion = client.chat.completions.create(
            model=settings.GROQ_MODEL,
            messages=[
                {
                    "role": "system",
                    "content": "Respond strictly with valid JSON matching the requested schema.",
                },
                {"role": "user", "content": prompt},
            ],
            temperature=0.3,
            max_tokens=450,
            response_format={"type": "json_object"},
        )
        raw_content = completion.choices[0].message.content or "{}"
        parsed = json.loads(raw_content)
        suggestions = [str(item) for item in parsed.get("suggestions", []) if str(item).strip()]
        return {
            "llm_available": True,
            "llm_summary": str(parsed.get("summary") or "").strip() or None,
            "llm_feedback": str(parsed.get("feedback") or "").strip() or None,
            "llm_suggestions": suggestions[:5],
        }
    except Exception as exc:
        logger.warning("Groq LLM feedback unavailable: %s", exc)
        return {
            "llm_available": False,
            "llm_summary": None,
            "llm_feedback": None,
            "llm_suggestions": [],
        }


def analyze_writing_quality(
    raw_text: str,
    include_llm_feedback: bool = True,
    context_metrics: Optional[Dict[str, Any]] = None,
) -> Dict[str, Any]:
    """Compute readability, lexical diversity, repetition, structure, and optional LLM feedback."""
    cleaned = clean_text(raw_text)
    sentences = split_sentences(cleaned)
    words = tokenize_words(cleaned, lowercase=True)

    total_words = max(len(words), 1)
    total_sentences = max(len(sentences), 1)
    total_syllables = sum(count_syllables(w) for w in words)

    avg_sent_len = len(words) / total_sentences
    avg_syllables_per_word = total_syllables / total_words

    # Standard Flesch Reading Ease & Flesch-Kincaid Grade Level
    flesch_ease = 206.835 - 1.015 * avg_sent_len - 84.6 * avg_syllables_per_word
    flesch_ease = round(max(0.0, min(100.0, flesch_ease)), 2)

    fk_grade = 0.39 * avg_sent_len + 11.8 * avg_syllables_per_word - 15.59
    fk_grade = round(max(0.0, fk_grade), 2)

    vocab_diversity = round(len(set(words)) / total_words, 4)

    # Repeated content words (excluding stopwords)
    content_words = [w for w in words if w not in _STOPWORDS and len(w) > 2]
    word_freq = Counter(content_words)
    repeated_words = [
        {"word": word, "count": count}
        for word, count in word_freq.most_common(10)
        if count >= 3
    ]

    # Sentence length distribution
    sent_lengths = [len(tokenize_words(s)) for s in sentences]
    short_count = sum(1 for n in sent_lengths if n <= 10)
    medium_count = sum(1 for n in sent_lengths if 11 <= n <= 24)
    long_count = sum(1 for n in sent_lengths if n >= 25)

    structure_summary = {
        "total_sentences": len(sentences),
        "short_sentences": short_count,
        "medium_sentences": medium_count,
        "long_sentences": long_count,
        "min_sentence_words": min(sent_lengths) if sent_lengths else 0,
        "max_sentence_words": max(sent_lengths) if sent_lengths else 0,
    }

    grammar_suggestions = _collect_grammar_suggestions(cleaned, sentences)

    recommendations: List[str] = []
    if vocab_diversity < 0.45 and len(words) >= 60:
        recommendations.append(
            "Vocabulary diversity is relatively low; vary word choice to reduce repetition."
        )
    if repeated_words:
        top_rep = ", ".join(item["word"] for item in repeated_words[:4])
        recommendations.append(
            f"Frequently repeated content terms ({top_rep}) could be varied with synonyms where appropriate."
        )
    if flesch_ease < 40:
        recommendations.append(
            "Readability score indicates dense prose; shorter sentences or simpler phrasing can improve clarity."
        )
    if short_count == 0 and long_count > 0 and len(sentences) >= 4:
        recommendations.append(
            "Mix shorter sentences with longer analytical ones to improve writing rhythm and readability."
        )
    if not recommendations:
        recommendations.append(
            "Sentence variety and vocabulary diversity look balanced for this excerpt."
        )

    llm_data = (
        _generate_groq_feedback(cleaned, context_metrics or {})
        if include_llm_feedback
        else {
            "llm_available": False,
            "llm_summary": None,
            "llm_feedback": None,
            "llm_suggestions": [],
        }
    )

    return {
        "flesch_reading_ease": flesch_ease,
        "flesch_kincaid_grade": fk_grade,
        "readability_label": _readability_label(flesch_ease),
        "vocabulary_diversity": vocab_diversity,
        "avg_sentence_length": round(avg_sent_len, 2),
        "sentence_structure_summary": structure_summary,
        "repeated_words": repeated_words,
        "grammar_suggestions": grammar_suggestions,
        "recommendations": recommendations,
        **llm_data,
    }
