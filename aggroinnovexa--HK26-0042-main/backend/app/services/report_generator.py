"""Structured report assembly and PDF export using ReportLab."""

import io
from typing import Any, Dict, List
from xml.sax.saxutils import escape

from reportlab.lib import colors
from reportlab.lib.pagesizes import letter
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import inch
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

from app.models.models import AnalysisResult


def build_report_payload(analysis: AnalysisResult) -> Dict[str, Any]:
    """Assemble full structured report dictionary from persisted AnalysisResult."""
    matches = [
        {
            "id": m.id,
            "reference_document_id": m.reference_document_id,
            "source_title": m.source_title,
            "match_type": m.match_type,
            "comparison_scope": m.comparison_scope,
            "submitted_sentence": m.submitted_sentence,
            "matched_sentence": m.matched_sentence,
            "sentence_index": m.sentence_index,
            "tfidf_similarity": m.tfidf_similarity,
            "semantic_similarity": m.semantic_similarity,
            "combined_similarity": m.combined_similarity,
            "explanation": m.explanation,
        }
        for m in sorted(analysis.plagiarism_matches, key=lambda x: x.sentence_index)
    ]

    return {
        "id": analysis.id,
        "user_id": analysis.user_id,
        "document_id": analysis.document_id,
        "title": analysis.title,
        "analysis_type": analysis.analysis_type,
        "word_count": analysis.word_count,
        "char_count": analysis.char_count,
        "sentence_count": analysis.sentence_count,
        "ai_probability": analysis.ai_probability,
        "human_probability": analysis.human_probability,
        "ai_confidence": analysis.ai_confidence,
        "similarity_score": analysis.similarity_score,
        "originality_score": analysis.originality_score,
        "readability_score": analysis.readability_score,
        "ai_signals": analysis.ai_signals_json or {},
        "sentences": analysis.sentence_analysis_json or [],
        "plagiarism_matches": matches,
        "writing_metrics": analysis.writing_metrics_json or {},
        "summary": analysis.summary,
        "limitations": analysis.limitations_json or [],
        "disclaimer": analysis.disclaimer,
        "created_at": analysis.created_at.isoformat() if analysis.created_at else None,
    }


def generate_pdf_report(analysis: AnalysisResult) -> bytes:
    """Render a professional, readable PDF report from an AnalysisResult."""
    buffer = io.BytesIO()
    doc = SimpleDocTemplate(
        buffer,
        pagesize=letter,
        rightMargin=0.7 * inch,
        leftMargin=0.7 * inch,
        topMargin=0.7 * inch,
        bottomMargin=0.7 * inch,
    )

    styles = getSampleStyleSheet()
    title_style = ParagraphStyle(
        "TextNexaTitle",
        parent=styles["Heading1"],
        fontSize=18,
        textColor=colors.HexColor("#132A3E"),
        spaceAfter=6,
    )
    h2_style = ParagraphStyle(
        "TextNexaH2",
        parent=styles["Heading2"],
        fontSize=13,
        textColor=colors.HexColor("#0B7A75"),
        spaceBefore=12,
        spaceAfter=6,
    )
    body_style = ParagraphStyle(
        "TextNexaBody",
        parent=styles["BodyText"],
        fontSize=9.5,
        leading=13.5,
        textColor=colors.HexColor("#1E293B"),
    )
    muted_style = ParagraphStyle(
        "TextNexaMuted",
        parent=styles["BodyText"],
        fontSize=8.5,
        leading=12,
        textColor=colors.HexColor("#475569"),
    )

    story: List[Any] = []
    story.append(Paragraph("TextNexa Content Analysis Report", title_style))
    created_str = (
        analysis.created_at.strftime("%Y-%m-%d %H:%M UTC")
        if analysis.created_at
        else "N/A"
    )
    story.append(
        Paragraph(
            f"<b>Document:</b> {escape(analysis.title)} &nbsp;|&nbsp; "
            f"<b>Type:</b> {escape(analysis.analysis_type)} &nbsp;|&nbsp; "
            f"<b>Date:</b> {escape(created_str)}",
            muted_style,
        )
    )
    story.append(Spacer(1, 10))

    # Summary metrics table
    ai_pct = (
        f"{analysis.ai_probability * 100:.1f}%"
        if analysis.ai_probability is not None
        else "Unavailable"
    )
    human_pct = (
        f"{analysis.human_probability * 100:.1f}%"
        if analysis.human_probability is not None
        else "Unavailable"
    )
    sim_pct = (
        f"{analysis.similarity_score:.1f}%"
        if analysis.similarity_score is not None
        else "N/A"
    )
    orig_pct = (
        f"{analysis.originality_score:.1f}%"
        if analysis.originality_score is not None
        else "N/A"
    )
    read_score = (
        f"{analysis.readability_score:.1f}"
        if analysis.readability_score is not None
        else "N/A"
    )

    metrics_data = [
        ["Metric", "Value", "Metric", "Value"],
        ["AI Indicator", ai_pct, "Human Indicator", human_pct],
        ["AI Confidence", str(analysis.ai_confidence or "N/A").title(), "Readability (Flesch)", read_score],
        ["Internal Similarity", sim_pct, "Originality Score", orig_pct],
        ["Words / Sentences", f"{analysis.word_count} / {analysis.sentence_count}", "Characters", str(analysis.char_count)],
    ]
    table = Table(metrics_data, colWidths=[1.55 * inch, 1.85 * inch, 1.55 * inch, 1.85 * inch])
    table.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#132A3E")),
                ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
                ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
                ("FONTSIZE", (0, 0), (-1, -1), 9),
                ("BACKGROUND", (0, 1), (-1, -1), colors.HexColor("#F8FAFC")),
                ("GRID", (0, 0), (-1, -1), 0.5, colors.HexColor("#CBD5E1")),
                ("PADDING", (0, 0), (-1, -1), 6),
            ]
        )
    )
    story.append(table)
    story.append(Spacer(1, 10))

    if analysis.summary:
        story.append(Paragraph("Executive Summary", h2_style))
        story.append(Paragraph(escape(analysis.summary), body_style))

    # AI Detection Signals
    signals = analysis.ai_signals_json or {}
    if signals:
        story.append(Paragraph("Linguistic & AI Detection Signals", h2_style))
        sig_lines = [
            f"Classifier model: {signals.get('classifier_model', 'N/A')} "
            f"({'active' if signals.get('model_available') else 'unavailable'})",
            f"Average sentence length: {signals.get('avg_sentence_length', 'N/A')} words "
            f"(std dev: {signals.get('sentence_length_std', 'N/A')})",
            f"Vocabulary diversity: {signals.get('vocabulary_diversity', 'N/A')} | "
            f"Burstiness: {signals.get('burstiness', 'N/A')}",
            f"Perplexity: {signals.get('perplexity') if signals.get('perplexity') is not None else 'Unavailable'}",
        ]
        for line in sig_lines:
            story.append(Paragraph(f"&bull; {escape(line)}", body_style))

    # Similarity / Plagiarism Matches
    story.append(Paragraph("Internal Similarity Matches", h2_style))
    matches = sorted(analysis.plagiarism_matches, key=lambda x: x.sentence_index)
    if not matches:
        story.append(
            Paragraph(
                "No matching passages were found in the indexed internal reference database.",
                body_style,
            )
        )
    else:
        for m in matches[:20]:
            story.append(
                Paragraph(
                    f"<b>Sentence #{m.sentence_index + 1}</b> ({escape(m.match_type)}, "
                    f"{m.combined_similarity:.1f}% combined vs. <i>{escape(m.source_title)}</i>)",
                    body_style,
                )
            )
            story.append(Paragraph(f"Submitted: {escape(m.submitted_sentence[:350])}", muted_style))
            story.append(Paragraph(f"Matched: {escape(m.matched_sentence[:350])}", muted_style))
            story.append(Paragraph(f"Note: {escape(m.explanation)}", muted_style))
            story.append(Spacer(1, 4))

    # Sentence-level findings
    story.append(Paragraph("Sentence-Level Findings", h2_style))
    sentences = analysis.sentence_analysis_json or []
    for item in sentences[:30]:
        indicator = str(item.get("indicator", "needs_manual_review")).replace("_", " ").title()
        text_preview = str(item.get("text", ""))[:260]
        expl = str(item.get("explanation", ""))
        story.append(
            Paragraph(
                f"<b>#{int(item.get('index', 0)) + 1} [{escape(indicator)}]</b>: {escape(text_preview)}",
                body_style,
            )
        )
        story.append(Paragraph(f"Reason: {escape(expl)}", muted_style))
        story.append(Spacer(1, 3))

    # Writing quality & recommendations
    writing = analysis.writing_metrics_json or {}
    if writing:
        story.append(Paragraph("Writing Quality & Recommendations", h2_style))
        story.append(
            Paragraph(
                f"Readability: {escape(str(writing.get('readability_label', 'N/A')))} "
                f"(Flesch Reading Ease: {writing.get('flesch_reading_ease', 'N/A')}, "
                f"Grade: {writing.get('flesch_kincaid_grade', 'N/A')})",
                body_style,
            )
        )
        for rec in writing.get("recommendations", [])[:6]:
            story.append(Paragraph(f"&bull; {escape(str(rec))}", body_style))
        for sug in writing.get("grammar_suggestions", [])[:5]:
            story.append(Paragraph(f"&bull; {escape(str(sug))}", muted_style))

    # Limitations & probabilistic disclaimer
    story.append(Paragraph("Detection Limitations & Disclaimer", h2_style))
    for lim in analysis.limitations_json or []:
        story.append(Paragraph(f"&bull; {escape(str(lim))}", muted_style))
    story.append(Spacer(1, 4))
    story.append(Paragraph(f"<b>Important Notice:</b> {escape(analysis.disclaimer)}", body_style))

    doc.build(story)
    return buffer.getvalue()
