"""Tests for valid PDF extraction, optional Groq LLM integration, and semantic similarity."""

from unittest.mock import MagicMock, patch

import numpy as np
from reportlab.pdfgen import canvas
import io


def _make_pdf_bytes(text: str) -> bytes:
    buf = io.BytesIO()
    c = canvas.Canvas(buf)
    c.drawString(72, 720, text)
    c.save()
    return buf.getvalue()


def test_valid_pdf_upload_and_analysis(client, auth_headers):
    sample = (
        "Distributed systems require fault tolerance, clear observability, and deterministic recovery "
        "procedures across every microservice boundary."
    )
    pdf_bytes = _make_pdf_bytes(sample)

    up = client.post(
        "/documents/upload",
        files={"file": ("architecture.pdf", pdf_bytes, "application/pdf")},
        headers=auth_headers,
    )
    assert up.status_code == 201, up.text
    doc = up.json()
    assert doc["file_type"] == "pdf"
    assert "Distributed systems" in doc["content"]

    # Run plagiarism analysis referencing the uploaded document_id
    res = client.post(
        "/analysis/plagiarism",
        json={"document_id": doc["id"], "title": "PDF Document Check"},
        headers=auth_headers,
    )
    assert res.status_code == 201, res.text
    assert res.json()["document_id"] == doc["id"]
    assert res.json()["similarity_score"] == 0.0


def test_semantic_paraphrase_detection_with_embeddings(client, auth_headers):
    ref_text = "The mitochondria produces chemical energy required for cellular functions."
    sub_text = (
        "Cells obtain their biological power from the mitochondria during respiration. "
        "This additional sentence ensures the text exceeds fifty characters cleanly."
    )

    class FakeEmbedModel:
        def encode(self, sentences, normalize_embeddings=True, show_progress_bar=False):
            # Return orthogonal vectors except between reference sentence 0 and submitted sentence 0
            out = []
            for s in sentences:
                if "mitochondria" in s.lower():
                    out.append(np.array([0.98, 0.2, 0.0], dtype=float))
                else:
                    out.append(np.array([0.0, 0.1, 0.99], dtype=float))
            arr = np.vstack(out)
            norms = np.linalg.norm(arr, axis=1, keepdims=True)
            return arr / np.maximum(norms, 1e-9)

    with patch(
        "app.services.plagiarism_detector._embedding_cache.get_model",
        return_value=(FakeEmbedModel(), None),
    ):
        ref = client.post(
            "/references/upload",
            json={"title": "Biology Textbook", "text": ref_text},
            headers=auth_headers,
        )
        assert ref.status_code == 201

        res = client.post(
            "/analysis/plagiarism",
            json={"text": sub_text, "title": "Paraphrase Check"},
            headers=auth_headers,
        )
        assert res.status_code == 201, res.text
        data = res.json()
        assert data["comparison_scope_details"]["general_semantic_similarity"]["performed"] is True
        assert len(data["plagiarism_matches"]) == 1
        assert data["plagiarism_matches"][0]["match_type"] == "semantic_paraphrase"


def test_groq_llm_feedback_optional_and_graceful(client, auth_headers):
    text = (
        "Clear technical writing communicates complex trade-offs without hiding assumptions. "
        "Readers benefit from concrete evidence, short sentences, and explicit limitations."
    )
    fake_groq_response = {
        "llm_available": True,
        "llm_summary": "A concise reflection on clear technical writing.",
        "llm_feedback": "Well-structured and direct prose.",
        "llm_suggestions": ["Add a concrete example.", "Define target audience.", "Keep transitions tight."],
    }
    with patch(
        "app.services.writing_analyzer._generate_groq_feedback",
        return_value=fake_groq_response,
    ):
        res = client.post(
            "/analysis/ai-detection",
            json={"text": text, "title": "Groq Feedback Test", "include_llm_feedback": True},
            headers=auth_headers,
        )
    assert res.status_code == 201
    wm = res.json()["writing_metrics"]
    assert wm["llm_available"] is True
    assert wm["llm_summary"] == "A concise reflection on clear technical writing."
    assert len(wm["llm_suggestions"]) == 3
