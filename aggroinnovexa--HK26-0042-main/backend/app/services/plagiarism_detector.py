"""Text similarity and internal-database plagiarism detection engine.

Clearly distinguishes:
- Internal database similarity: exact/near-exact TF-IDF & lexical matches against
  indexed ReferenceDocument rows (and optionally user's own uploaded documents).
- General semantic similarity: embedding cosine similarity (Sentence Transformers
  `all-MiniLM-L6-v2`) capturing paraphrased meaning; explicitly NOT labeled as
  confirmed plagiarism.
- External source verification: NOT performed (no internet-wide web crawling).
"""

import logging
import threading
from typing import Any, Dict, List, Optional, Sequence, Tuple

import numpy as np
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.metrics.pairwise import cosine_similarity

from app.core.config import get_settings
from app.services.text_preprocessor import clean_text, split_sentences

logger = logging.getLogger(__name__)


class _EmbeddingModelCache:
    """Thread-safe singleton cache for SentenceTransformer embeddings."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._model = None
        self._attempted = False
        self._error: Optional[str] = None

    def get_model(self):
        settings = get_settings()
        if self._attempted:
            return self._model, self._error
        with self._lock:
            if self._attempted:
                return self._model, self._error
            self._attempted = True
            try:
                from sentence_transformers import SentenceTransformer

                self._model = SentenceTransformer(
                    settings.EMBEDDING_MODEL,
                    device="cpu",
                    local_files_only=not settings.ENABLE_MODEL_DOWNLOAD,
                )
                logger.info("Loaded SentenceTransformer model: %s", settings.EMBEDDING_MODEL)
            except Exception as exc:
                self._model = None
                self._error = f"SentenceTransformer unavailable ({type(exc).__name__}: {exc})"
                logger.warning(self._error)
            return self._model, self._error

    def status(self) -> Dict[str, Any]:
        return {
            "embedding_loaded": self._model is not None,
            "embedding_attempted": self._attempted,
            "embedding_error": self._error,
        }


_embedding_cache = _EmbeddingModelCache()


def get_embedding_cache_status() -> Dict[str, Any]:
    """Return status of the SentenceTransformer cache without triggering downloads."""
    return _embedding_cache.status()


def index_reference_text(text: str) -> Tuple[List[str], Optional[List[List[float]]]]:
    """Split reference document into sentences and compute embeddings if available."""
    sentences = split_sentences(clean_text(text))
    if not sentences:
        return [], None
    model, _ = _embedding_cache.get_model()
    if model is None:
        return sentences, None
    try:
        vectors = model.encode(sentences, normalize_embeddings=True, show_progress_bar=False)
        return sentences, vectors.tolist()
    except Exception as exc:
        logger.warning("Failed to encode reference sentences: %s", exc)
        return sentences, None


def _compute_tfidf_matrix(
    submitted_sentences: Sequence[str],
    reference_sentences: Sequence[str],
) -> np.ndarray:
    """Compute pairwise TF-IDF cosine similarity matrix [len(sub), len(ref)]."""
    corpus = list(submitted_sentences) + list(reference_sentences)
    try:
        vec = TfidfVectorizer(ngram_range=(1, 2), lowercase=True, stop_words="english")
        matrix = vec.fit_transform(corpus)
    except ValueError:
        # Fallback if stop_words removal leaves an empty vocabulary
        try:
            vec = TfidfVectorizer(ngram_range=(1, 2), lowercase=True)
            matrix = vec.fit_transform(corpus)
        except ValueError:
            return np.zeros((len(submitted_sentences), len(reference_sentences)), dtype=float)

    n_sub = len(submitted_sentences)
    sub_mat = matrix[:n_sub]
    ref_mat = matrix[n_sub:]
    return cosine_similarity(sub_mat, ref_mat)


def _compute_semantic_matrix(
    submitted_sentences: Sequence[str],
    ref_entries: Sequence[Dict[str, Any]],
) -> Tuple[np.ndarray, bool, Optional[str]]:
    """Compute semantic similarity matrix using SentenceTransformer embeddings or char n-gram fallback."""
    ref_texts = [entry["sentence"] for entry in ref_entries]
    model, err = _embedding_cache.get_model()

    if model is not None:
        try:
            sub_emb = model.encode(
                list(submitted_sentences), normalize_embeddings=True, show_progress_bar=False
            )
            # Reuse cached reference embeddings where present; encode missing ones
            missing_indices = [i for i, e in enumerate(ref_entries) if e.get("embedding") is None]
            ref_vecs: List[Optional[np.ndarray]] = [
                np.asarray(e["embedding"], dtype=float) if e.get("embedding") is not None else None
                for e in ref_entries
            ]
            if missing_indices:
                missing_texts = [ref_entries[i]["sentence"] for i in missing_indices]
                encoded = model.encode(
                    missing_texts, normalize_embeddings=True, show_progress_bar=False
                )
                for idx, vec in zip(missing_indices, encoded):
                    ref_vecs[idx] = vec
            ref_emb = np.vstack(ref_vecs)  # type: ignore[arg-type]
            sim = np.clip(np.matmul(sub_emb, ref_emb.T), 0.0, 1.0)
            return sim, True, None
        except Exception as exc:
            err = f"Embedding similarity failed ({exc}); fell back to char n-gram TF-IDF."
            logger.warning(err)

    # Honest lexical character n-gram fallback when embeddings are unavailable
    try:
        vec = TfidfVectorizer(analyzer="char_wb", ngram_range=(3, 5), lowercase=True)
        matrix = vec.fit_transform(list(submitted_sentences) + ref_texts)
        n_sub = len(submitted_sentences)
        sim = cosine_similarity(matrix[:n_sub], matrix[n_sub:])
        return np.clip(sim, 0.0, 1.0), False, err
    except ValueError:
        return (
            np.zeros((len(submitted_sentences), len(ref_texts)), dtype=float),
            False,
            err,
        )


def analyze_plagiarism(
    raw_text: str,
    reference_sources: Sequence[Dict[str, Any]],
) -> Dict[str, Any]:
    """Compare submitted text against indexed reference sources sentence by sentence.

    Each item in `reference_sources` is a dict:
      {
        "reference_document_id": Optional[int],
        "title": str,
        "sentences": List[str],
        "embeddings": Optional[List[List[float]]],
      }
    """
    cleaned = clean_text(raw_text)
    submitted_sentences = split_sentences(cleaned)

    ref_entries: List[Dict[str, Any]] = []
    for src in reference_sources:
        sents = src.get("sentences") or []
        embs = src.get("embeddings")
        for idx, sent in enumerate(sents):
            emb = embs[idx] if embs and idx < len(embs) else None
            ref_entries.append(
                {
                    "reference_document_id": src.get("reference_document_id"),
                    "title": src.get("title", "Reference Document"),
                    "sentence": sent,
                    "embedding": emb,
                }
            )

    scope_details: Dict[str, Any] = {
        "internal_database_similarity": {
            "performed": len(reference_sources) > 0,
            "indexed_sources_compared": len(reference_sources),
            "indexed_sentences_compared": len(ref_entries),
            "description": "Lexical (TF-IDF) and embedding comparison against documents stored in TextNexa.",
        },
        "external_source_verification": {
            "performed": False,
            "description": "Internet-wide plagiarism checking is not performed; only indexed internal sources are checked.",
        },
        "general_semantic_similarity": {
            "performed": False,
            "description": "Semantic similarity measures shared meaning via embeddings and is flagged for review rather than labeled confirmed plagiarism.",
        },
    }

    limitations: List[str] = [
        "Comparisons are limited strictly to reference documents indexed in TextNexa; external internet sources are not checked."
    ]

    if not submitted_sentences or not ref_entries:
        if not ref_entries:
            limitations.append(
                "No indexed reference documents were available for comparison; similarity is reported as 0% against internal corpus."
            )
        return {
            "similarity_score": 0.0,
            "originality_score": 100.0,
            "matches": [],
            "sentence_matches": {},
            "comparison_scope_details": scope_details,
            "limitations": limitations,
        }

    tfidf_mat = _compute_tfidf_matrix(
        submitted_sentences, [e["sentence"] for e in ref_entries]
    )
    semantic_mat, embeddings_used, emb_err = _compute_semantic_matrix(
        submitted_sentences, ref_entries
    )
    scope_details["general_semantic_similarity"]["performed"] = embeddings_used
    if not embeddings_used and emb_err:
        limitations.append(
            f"{emb_err} Semantic paraphrase detection used character n-gram lexical similarity instead of neural embeddings."
        )

    matches: List[Dict[str, Any]] = []
    sentence_matches: Dict[int, Dict[str, Any]] = {}
    weighted_coverage = 0.0

    for sub_idx, sub_sent in enumerate(submitted_sentences):
        best_ref_idx = -1
        best_combined = 0.0
        best_tfidf = 0.0
        best_sem = 0.0

        for ref_idx in range(len(ref_entries)):
            tf_val = float(tfidf_mat[sub_idx, ref_idx])
            sem_val = float(semantic_mat[sub_idx, ref_idx])
            combined = max(tf_val, 0.4 * tf_val + 0.6 * sem_val) if embeddings_used else tf_val
            if combined > best_combined:
                best_combined = combined
                best_ref_idx = ref_idx
                best_tfidf = tf_val
                best_sem = sem_val

        if best_ref_idx < 0:
            continue

        matched_entry = ref_entries[best_ref_idx]
        is_lexical_match = best_tfidf >= 0.68
        is_semantic_match = embeddings_used and best_sem >= 0.74

        if is_lexical_match or is_semantic_match:
            if is_lexical_match:
                match_type = "exact_or_near_exact"
                explanation = (
                    f"High lexical TF-IDF similarity ({best_tfidf * 100:.0f}%) with "
                    f"'{matched_entry['title']}' (internal database comparison)."
                )
            else:
                match_type = "semantic_paraphrase"
                explanation = (
                    f"High semantic embedding similarity ({best_sem * 100:.0f}%) with lower lexical overlap "
                    f"({best_tfidf * 100:.0f}%) against '{matched_entry['title']}'. "
                    "Indicates similar meaning (possible paraphrase), not confirmed plagiarism."
                )

            match_record = {
                "reference_document_id": matched_entry["reference_document_id"],
                "source_title": matched_entry["title"],
                "match_type": match_type,
                "comparison_scope": "internal_database_similarity",
                "submitted_sentence": sub_sent,
                "matched_sentence": matched_entry["sentence"],
                "sentence_index": sub_idx,
                "tfidf_similarity": round(best_tfidf * 100.0, 2),
                "semantic_similarity": round(best_sem * 100.0, 2),
                "combined_similarity": round(best_combined * 100.0, 2),
                "explanation": explanation,
            }
            matches.append(match_record)
            sentence_matches[sub_idx] = match_record
            weighted_coverage += best_combined

    similarity_score = round(
        min(100.0, (weighted_coverage / max(len(submitted_sentences), 1)) * 100.0),
        2,
    )
    originality_score = round(max(0.0, 100.0 - similarity_score), 2)

    return {
        "similarity_score": similarity_score,
        "originality_score": originality_score,
        "matches": matches,
        "sentence_matches": sentence_matches,
        "comparison_scope_details": scope_details,
        "limitations": limitations,
    }
