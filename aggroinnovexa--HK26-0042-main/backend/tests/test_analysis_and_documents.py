"""Tests for document upload, reference indexing, AI detection, plagiarism, and PDF reports."""

import io
from unittest.mock import patch

from docx import Document as DocxDocument
from pypdf import PdfWriter


SAMPLE_TEXT = (
    "Academic integrity requires transparent evaluation of student essays and research manuscripts. "
    "Modern writing analysis combines statistical burstiness signals with semantic vector similarity. "
    "However, probabilistic detectors should always serve as supporting indicators rather than proof."
)


def test_document_upload_txt_docx_and_invalid_files(client, auth_headers):
    # Upload TXT
    txt_resp = client.post(
        "/documents/upload",
        files={"file": ("essay.txt", SAMPLE_TEXT.encode("utf-8"), "text/plain")},
        headers=auth_headers,
    )
    assert txt_resp.status_code == 201, txt_resp.text
    doc_id = txt_resp.json()["id"]
    assert txt_resp.json()["file_type"] == "txt"
    assert txt_resp.json()["word_count"] > 20

    # Upload DOCX
    docx_buf = io.BytesIO()
    d = DocxDocument()
    d.add_paragraph(SAMPLE_TEXT)
    d.save(docx_buf)
    docx_resp = client.post(
        "/documents/upload",
        files={
            "file": (
                "paper.docx",
                docx_buf.getvalue(),
                "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
            )
        },
        headers=auth_headers,
    )
    assert docx_resp.status_code == 201
    assert docx_resp.json()["file_type"] == "docx"

    # Invalid file extension
    bad_ext = client.post(
        "/documents/upload",
        files={"file": ("malware.exe", b"MZ123", "application/octet-stream")},
        headers=auth_headers,
    )
    assert bad_ext.status_code == 400

    # Empty file
    empty_file = client.post(
        "/documents/upload",
        files={"file": ("empty.txt", b"", "text/plain")},
        headers=auth_headers,
    )
    assert empty_file.status_code == 400

    # Corrupt PDF
    bad_pdf = client.post(
        "/documents/upload",
        files={"file": ("broken.pdf", b"%PDF-1.4-corrupt", "application/pdf")},
        headers=auth_headers,
    )
    assert bad_pdf.status_code == 400

    # List & get & delete
    listed = client.get("/documents", headers=auth_headers)
    assert listed.status_code == 200
    assert len(listed.json()) == 2

    fetched = client.get(f"/documents/{doc_id}", headers=auth_headers)
    assert fetched.status_code == 200
    assert "Academic integrity" in fetched.json()["content"]

    deleted = client.delete(f"/documents/{doc_id}", headers=auth_headers)
    assert deleted.status_code == 204


def test_ai_detection_model_unavailable_honest_limitation(client, auth_headers):
    """When pretrained weights are unavailable, API must NOT fabricate AI scores."""
    resp = client.post(
        "/analysis/ai-detection",
        json={"text": SAMPLE_TEXT, "title": "Honest Fallback Check"},
        headers=auth_headers,
    )
    assert resp.status_code == 201, resp.text
    body = resp.json()
    assert body["ai_signals"]["model_available"] is False
    assert body["ai_probability"] is None
    assert body["ai_confidence"] == "unavailable"
    assert len(body["limitations"]) >= 1
    assert body["writing_metrics"]["flesch_reading_ease"] >= 0.0
    assert len(body["sentences"]) == 3


def test_ai_detection_with_mocked_classifier(client, auth_headers):
    """Verify full classifier integration path when Hugging Face pipeline returns predictions."""
    def fake_classifier(text):
        return [{"label": "Fake", "score": 0.82}]

    with patch("app.services.ai_detector._model_cache.get_classifier", return_value=(fake_classifier, None)):
        resp = client.post(
            "/analysis/ai-detection",
            json={"text": SAMPLE_TEXT, "title": "Classifier Active Check"},
            headers=auth_headers,
        )
    assert resp.status_code == 201, resp.text
    body = resp.json()
    assert body["ai_signals"]["model_available"] is True
    assert body["ai_probability"] == 0.82
    assert body["human_probability"] == 0.18
    assert any(s["indicator"] == "ai_like" for s in body["sentences"])


def test_plagiarism_reference_comparison_and_history_and_pdf_export(client, auth_headers):
    # Index a reference document
    ref_resp = client.post(
        "/references/upload",
        json={
            "title": "Academic Integrity Guidelines",
            "source_name": "University Handbook",
            "text": SAMPLE_TEXT,
        },
        headers=auth_headers,
    )
    assert ref_resp.status_code == 201, ref_resp.text
    ref_id = ref_resp.json()["id"]

    # Run full analysis on duplicate text
    full_resp = client.post(
        "/analysis/full-analysis",
        json={"text": SAMPLE_TEXT, "title": "Duplicate Submission Test"},
        headers=auth_headers,
    )
    assert full_resp.status_code == 201, full_resp.text
    report = full_resp.json()
    assert report["similarity_score"] > 70.0
    assert len(report["plagiarism_matches"]) >= 2
    assert report["comparison_scope_details"]["external_source_verification"]["performed"] is False
    assert any(s["indicator"] == "high_similarity" for s in report["sentences"])

    analysis_id = report["id"]

    # History search & filter
    hist = client.get(
        "/analysis/history",
        params={"analysis_type": "full", "search": "Duplicate"},
        headers=auth_headers,
    )
    assert hist.status_code == 200
    assert len(hist.json()) == 1
    assert hist.json()[0]["analysis_id"] == analysis_id

    # Dashboard stats
    stats = client.get("/analysis/stats", headers=auth_headers)
    assert stats.status_code == 200
    assert stats.json()["total_analyses"] == 1
    assert stats.json()["total_reference_documents"] == 1

    # Report JSON & PDF export
    rep_json = client.get(f"/reports/{analysis_id}", headers=auth_headers)
    assert rep_json.status_code == 200
    assert rep_json.json()["id"] == analysis_id

    pdf_resp = client.post(
        f"/reports/{analysis_id}/export",
        json={"format": "pdf"},
        headers=auth_headers,
    )
    assert pdf_resp.status_code == 200
    assert pdf_resp.headers["content-type"] == "application/pdf"
    assert pdf_resp.content.startswith(b"%PDF-")

    # Cleanup delete analysis and reference
    assert client.delete(f"/analysis/{analysis_id}", headers=auth_headers).status_code == 204
    assert client.delete(f"/references/{ref_id}", headers=auth_headers).status_code == 204
    assert client.get(f"/analysis/{analysis_id}", headers=auth_headers).status_code == 404


def test_edge_cases_and_database_unavailable_health(client, auth_headers):
    # Empty text
    assert (
        client.post("/analysis/ai-detection", json={"text": ""}, headers=auth_headers).status_code
        == 400
    )
    # Very short text
    assert (
        client.post(
            "/analysis/ai-detection", json={"text": "Too short."}, headers=auth_headers
        ).status_code
        == 400
    )
    # Extremely long text (> 100k chars)
    assert (
        client.post(
            "/analysis/ai-detection",
            json={"text": "word " * 25000},
            headers=auth_headers,
        ).status_code
        == 400
    )

    # Simulated database outage on /health
    with patch("app.api.health.check_database_health", return_value=False):
        h = client.get("/health")
    assert h.status_code == 200
    assert h.json()["status"] == "degraded"
    assert h.json()["database"] == "unavailable"
