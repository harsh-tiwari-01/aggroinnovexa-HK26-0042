"""Modular AI-generated content detection pipeline.

Model & Limitations Notice:
- Primary classifier: Hugging Face `roberta-base-openai-detector` (configurable via
  `AI_DETECTOR_MODEL`). This RoBERTa-base model was trained on GPT-2 outputs vs. WebText.
- Perplexity signal: Hugging Face `distilgpt2` (configurable via `PERPLEXITY_MODEL`)
  run on CPU with bounded sequence chunks.
- Known limitations:
  1. AI detection is strictly probabilistic and cannot conclusively prove authorship.
  2. Detectors trained on older LLM distributions may under-detect newer or heavily
     edited AI text and may produce false positives on formulaic or ESL human writing.
  3. Short texts (< 100 words) yield weaker statistical and classifier signals.
  4. If model weights cannot be loaded (e.g., offline environment without cached weights),
     this module reports `model_available=False` and avoids fabricating fake probabilities.
"""

from collections import Counter
import logging
import math
import threading
from typing import Any, Dict, List, Optional, Tuple

import numpy as np

from app.core.config import get_settings
from app.services.text_preprocessor import clean_text, split_sentences, tokenize_words

logger = logging.getLogger(__name__)

AI_DISCLAIMER = (
    "AI detection results are probabilistic estimates based on linguistic patterns and "
    "model signals—they do not conclusively prove whether text was written by a human or AI. "
    "Always apply human judgment before making academic or editorial decisions."
)


class _AIModelCache:
    """Thread-safe singleton cache for Hugging Face AI detection and perplexity models."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._classifier = None
        self._classifier_attempted = False
        self._classifier_error: Optional[str] = None
        self._ppl_model = None
        self._ppl_tokenizer = None
        self._ppl_attempted = False
        self._ppl_error: Optional[str] = None

    def get_classifier(self):
        settings = get_settings()
        if self._classifier_attempted:
            return self._classifier, self._classifier_error
        with self._lock:
            if self._classifier_attempted:
                return self._classifier, self._classifier_error
            self._classifier_attempted = True
            try:
                from transformers import AutoModelForSequenceClassification, AutoTokenizer, pipeline

                local_only = not settings.ENABLE_MODEL_DOWNLOAD
                tokenizer = AutoTokenizer.from_pretrained(
                    settings.AI_DETECTOR_MODEL,
                    local_files_only=local_only,
                )
                model = AutoModelForSequenceClassification.from_pretrained(
                    settings.AI_DETECTOR_MODEL,
                    local_files_only=local_only,
                )
                self._classifier = pipeline(
                    "text-classification",
                    model=model,
                    tokenizer=tokenizer,
                    device=-1,
                    truncation=True,
                    max_length=512,
                )
                logger.info("Loaded AI classifier model: %s", settings.AI_DETECTOR_MODEL)
            except Exception as exc:
                self._classifier = None
                self._classifier_error = f"AI classifier unavailable ({type(exc).__name__}: {exc})"
                logger.warning(self._classifier_error)
            return self._classifier, self._classifier_error

    def get_perplexity_model(self):
        settings = get_settings()
        if self._ppl_attempted:
            return self._ppl_model, self._ppl_tokenizer, self._ppl_error
        with self._lock:
            if self._ppl_attempted:
                return self._ppl_model, self._ppl_tokenizer, self._ppl_error
            self._ppl_attempted = True
            try:
                from transformers import AutoModelForCausalLM, AutoTokenizer

                local_only = not settings.ENABLE_MODEL_DOWNLOAD
                tokenizer = AutoTokenizer.from_pretrained(
                    settings.PERPLEXITY_MODEL,
                    local_files_only=local_only,
                )
                model = AutoModelForCausalLM.from_pretrained(
                    settings.PERPLEXITY_MODEL,
                    local_files_only=local_only,
                )
                model.eval()
                self._ppl_tokenizer = tokenizer
                self._ppl_model = model
                logger.info("Loaded perplexity language model: %s", settings.PERPLEXITY_MODEL)
            except Exception as exc:
                self._ppl_model = None
                self._ppl_tokenizer = None
                self._ppl_error = f"Perplexity model unavailable ({type(exc).__name__}: {exc})"
                logger.warning(self._ppl_error)
            return self._ppl_model, self._ppl_tokenizer, self._ppl_error

    def status(self) -> Dict[str, Any]:
        return {
            "classifier_loaded": self._classifier is not None,
            "classifier_attempted": self._classifier_attempted,
            "classifier_error": self._classifier_error,
            "perplexity_loaded": self._ppl_model is not None,
            "perplexity_attempted": self._ppl_attempted,
            "perplexity_error": self._ppl_error,
        }


_model_cache = _AIModelCache()


def get_ai_model_cache_status() -> Dict[str, Any]:
    """Return cached status of AI detection models without forcing a download."""
    return _model_cache.status()


def extract_linguistic_features(text: str, sentences: List[str]) -> Dict[str, float]:
    """Extract measurable linguistic and statistical features from preprocessed text."""
    words = tokenize_words(text, lowercase=True)
    total_words = len(words)
    sent_lengths = [len(tokenize_words(s, lowercase=True)) for s in sentences] or [total_words]

    avg_sentence_length = float(np.mean(sent_lengths)) if sent_lengths else 0.0
    sentence_length_std = float(np.std(sent_lengths)) if len(sent_lengths) > 1 else 0.0
    burstiness = (
        round(sentence_length_std / avg_sentence_length, 4)
        if avg_sentence_length > 0
        else 0.0
    )

    unique_words = len(set(words))
    vocabulary_diversity = round(unique_words / total_words, 4) if total_words > 0 else 0.0

    # 3-gram phrase repetition ratio
    if total_words >= 6:
        trigrams = [tuple(words[i : i + 3]) for i in range(total_words - 2)]
        counts = Counter(trigrams)
        repeated = sum(c - 1 for c in counts.values() if c > 1)
        repeated_phrase_ratio = round(repeated / len(trigrams), 4)
    else:
        repeated_phrase_ratio = 0.0

    # Shannon entropy over unigram word distribution
    if total_words > 0:
        word_counts = Counter(words)
        entropy = -sum(
            (count / total_words) * math.log2(count / total_words)
            for count in word_counts.values()
        )
        word_frequency_entropy = round(float(entropy), 4)
    else:
        word_frequency_entropy = 0.0

    # Sentence complexity: average word length + clause punctuation density
    avg_word_len = (
        sum(len(w) for w in words) / total_words if total_words > 0 else 0.0
    )
    clause_marks = sum(text.count(ch) for ch in (",", ";", ":", "(", ")"))
    clause_density = clause_marks / max(len(sentences), 1)
    sentence_complexity = round(avg_word_len + 0.5 * clause_density, 4)

    return {
        "avg_sentence_length": round(avg_sentence_length, 2),
        "sentence_length_std": round(sentence_length_std, 2),
        "vocabulary_diversity": vocabulary_diversity,
        "repeated_phrase_ratio": repeated_phrase_ratio,
        "word_frequency_entropy": word_frequency_entropy,
        "sentence_complexity": sentence_complexity,
        "burstiness": burstiness,
    }


def _compute_perplexity(text: str) -> Tuple[Optional[float], Optional[str]]:
    """Compute causal LM perplexity on CPU when DistilGPT-2 is available."""
    model, tokenizer, _ = _model_cache.get_perplexity_model()
    if model is None or tokenizer is None:
        return None, None
    try:
        import torch

        settings = get_settings()
        encodings = tokenizer(text, return_tensors="pt", truncation=True, max_length=512)
        input_ids = encodings.input_ids
        if input_ids.size(1) < 2:
            return None, settings.PERPLEXITY_MODEL
        with torch.no_grad():
            outputs = model(input_ids, labels=input_ids)
            loss = outputs.loss.item()
        ppl = float(math.exp(min(loss, 20.0)))
        return round(ppl, 2), settings.PERPLEXITY_MODEL
    except Exception as exc:
        logger.warning("Perplexity computation failed: %s", exc)
        return None, None


def _score_with_classifier(classifier, text_chunk: str) -> Optional[float]:
    """Run Hugging Face sequence classifier and normalize label to AI probability [0, 1]."""
    try:
        result = classifier(text_chunk)
        if not result:
            return None
        pred = result[0]
        label = str(pred.get("label", "")).lower()
        score = float(pred.get("score", 0.5))
        # roberta-base-openai-detector uses "Fake" (AI) vs "Real" (Human);
        # other models may use "AI", "LABEL_1", "ChatGPT", "generated"
        ai_markers = ("fake", "ai", "generated", "chatgpt", "machine", "label_1")
        human_markers = ("real", "human", "label_0")
        if any(m in label for m in ai_markers):
            return max(0.0, min(1.0, score))
        if any(m in label for m in human_markers):
            return max(0.0, min(1.0, 1.0 - score))
        return None
    except Exception as exc:
        logger.warning("Classifier inference failed on chunk: %s", exc)
        return None


def analyze_ai_content(raw_text: str) -> Dict[str, Any]:
    """Run the full 3-step AI detection pipeline on input text."""
    settings = get_settings()
    cleaned = clean_text(raw_text)
    sentences = split_sentences(cleaned)
    words = tokenize_words(cleaned, lowercase=True)
    word_count = len(words)

    features = extract_linguistic_features(cleaned, sentences)
    perplexity, ppl_model = _compute_perplexity(cleaned)

    classifier, classifier_err = _model_cache.get_classifier()
    limitations: List[str] = []

    if word_count < 80:
        limitations.append(
            f"Short input ({word_count} words): statistical and transformer signals are less reliable below 80 words."
        )

    classifier_ai_score: Optional[float] = None
    ai_probability: Optional[float] = None
    human_probability: Optional[float] = None
    model_available = False
    model_status = "Loaded and active"

    if classifier is not None:
        # Chunk text into ~1500-char windows for full coverage within 512-token limit
        chunks = [cleaned[i : i + 1500] for i in range(0, len(cleaned), 1500)] or [cleaned]
        chunk_scores = [
            s for s in (_score_with_classifier(classifier, chunk) for chunk in chunks[:8]) if s is not None
        ]
        if chunk_scores:
            model_available = True
            classifier_ai_score = round(float(np.mean(chunk_scores)), 4)

            # Combine classifier probability with optional perplexity signal when available
            if perplexity is not None:
                # Lower perplexity suggests higher predictability; keep classifier dominant (0.85 weight)
                ppl_signal = 1.0 / (1.0 + math.exp((perplexity - 35.0) / 15.0))
                combined = 0.85 * classifier_ai_score + 0.15 * ppl_signal
            else:
                combined = classifier_ai_score

            ai_probability = round(max(0.0, min(1.0, combined)), 4)
            human_probability = round(1.0 - ai_probability, 4)
        else:
            model_status = "Classifier loaded but failed to produce predictions."
            limitations.append(model_status)
    else:
        model_status = classifier_err or "Pretrained AI classifier weights are not available."
        limitations.append(
            f"{model_status} Linguistic metrics are provided below; no fabricated AI probability was generated."
        )

    if perplexity is None:
        limitations.append(
            "Causal LM perplexity could not be computed (perplexity model weights unavailable)."
        )

    # Confidence indicator based on model availability, length, and signal clarity
    if not model_available or ai_probability is None:
        confidence = "unavailable"
    elif word_count < 80:
        confidence = "low"
    elif abs(ai_probability - 0.5) >= 0.25 and word_count >= 150:
        confidence = "high"
    else:
        confidence = "medium"

    # Per-sentence assessment
    sentence_items: List[Dict[str, Any]] = []
    for idx, sent in enumerate(sentences):
        sent_words = tokenize_words(sent, lowercase=True)
        sent_ai_score: Optional[float] = None

        if classifier is not None and len(sent_words) >= 6:
            sent_ai_score = _score_with_classifier(classifier, sent)
            if sent_ai_score is not None:
                sent_ai_score = round(sent_ai_score, 4)

        if sent_ai_score is not None:
            if sent_ai_score >= 0.70:
                indicator = "ai_like"
                explanation = (
                    f"Classifier estimated {sent_ai_score * 100:.0f}% AI-style predictability "
                    "for this sentence; treat as an indicator, not proof."
                )
            elif sent_ai_score <= 0.35:
                indicator = "human_like"
                explanation = (
                    f"Classifier estimated {(1.0 - sent_ai_score) * 100:.0f}% human-like phrasing "
                    "variability for this sentence."
                )
            else:
                indicator = "needs_manual_review"
                explanation = (
                    f"Borderline classifier score ({sent_ai_score * 100:.0f}% AI likelihood); "
                    "manual review recommended."
                )
        else:
            if not model_available:
                indicator = "needs_manual_review"
                explanation = (
                    f"Sentence length: {len(sent_words)} words. Pretrained AI classifier is "
                    "unavailable in this environment, so manual review is required."
                )
            else:
                indicator = "needs_manual_review"
                explanation = (
                    f"Sentence is too short ({len(sent_words)} words) for reliable per-sentence "
                    "transformer classification."
                )

        sentence_items.append(
            {
                "index": idx,
                "text": sent,
                "indicator": indicator,
                "ai_score": sent_ai_score,
                "similarity_score": 0.0,
                "matched_source": None,
                "matched_text": None,
                "explanation": explanation,
            }
        )

    ai_signals = {
        **features,
        "perplexity": perplexity,
        "perplexity_model": ppl_model,
        "classifier_model": settings.AI_DETECTOR_MODEL,
        "classifier_ai_score": classifier_ai_score,
        "model_available": model_available,
        "model_status": model_status,
    }

    return {
        "ai_probability": ai_probability,
        "human_probability": human_probability,
        "ai_confidence": confidence,
        "ai_signals": ai_signals,
        "sentences": sentence_items,
        "limitations": limitations,
        "disclaimer": AI_DISCLAIMER,
    }
