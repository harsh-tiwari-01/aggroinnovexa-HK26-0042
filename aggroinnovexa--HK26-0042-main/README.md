# TextNexa

**Transparent AI-powered writing quality, probabilistic AI content indicator, and internal similarity analysis platform.**

TextNexa provides an integrated FastAPI backend, PostgreSQL + Alembic persistence layer, modular NLP/transformer analysis pipeline, downloadable PDF reporting, and a Clean Architecture Flutter client.

> **Important Epistemic Notice:** AI detection is strictly probabilistic and cannot conclusively prove whether a human or AI authored a passage. Similarly, similarity checks compare submitted text strictly against reference documents indexed inside TextNexa—never the open internet—and semantic similarity alone is not proof of plagiarism.

---

## Features Implemented

### Core Platform
- **JWT Authentication & Security**: Account registration, login, access/refresh token rotation, forgot/reset password flow, password change, profile editing, Argon2 password hashing, sliding-window rate limiting, and protected endpoints.
- **Document & Reference Ingestion**: Upload and extract text from **TXT**, **PDF**, and **DOCX** files (with extension, empty-file, and size limits), plus raw text submission.
- **Modular AI Content Detection (`backend/app/services/ai_detector.py`)**:
  - Text normalization, abbreviation-aware sentence segmentation, and word tokenization.
  - Statistical & linguistic feature extraction: average sentence length, sentence length variation (std dev), burstiness, vocabulary diversity (TTR), 3-gram repetition ratio, Shannon word frequency entropy, sentence complexity, and CPU-based causal LM perplexity (`distilgpt2`).
  - Transformer sequence classification (`roberta-base-openai-detector`, cached in memory and executed on CPU) with honest fallback (`model_available=false`, `ai_probability=null`) when weights are unavailable—never fabricating random scores.
- **Internal Similarity & Plagiarism Engine (`backend/app/services/plagiarism_detector.py`)**:
  - Sentence-level **TF-IDF + cosine similarity** for exact/near-exact lexical matching.
  - **Sentence Transformers** (`all-MiniLM-L6-v2`) embeddings + cosine similarity for paraphrased semantic matches (with lexical char n-gram fallback if embedding weights are offline).
  - Reference corpus indexing and optional cross-comparison against a user's own saved documents.
  - Explicit separation of `internal_database_similarity`, `external_source_verification` (not performed), and `general_semantic_similarity`.
- **Writing Quality & Optional Groq LLM Feedback (`backend/app/services/writing_analyzer.py`)**:
  - Flesch Reading Ease, Flesch-Kincaid Grade Level, repeated content words, sentence length distribution, rule-based grammar/style suggestions, and actionable recommendations.
  - Optional Groq LLM summary and coaching feedback when `GROQ_API_KEY` is configured on the server; core NLP analysis operates fully without it.
- **PDF & JSON Reporting (`backend/app/services/report_generator.py`)**:
  - Generates downloadable multi-section PDF reports via ReportLab containing summary metrics, linguistic signals, matched passages, sentence-level findings, recommendations, and explicit limitations/disclaimers.
- **Flutter Frontend (`frontend/`)**:
  - Clean Architecture (`core/`, `data/`, `presentation/`, `routing/`) with `Provider` state management and Material 3 UI.
  - Screens: Splash, Login, Register, Forgot/Reset Password, Responsive Dashboard (`NavigationRail` / `NavigationBar`), Text & Document Analysis (live word/char counters, paste/clear, TXT/PDF/DOCX upload), Results Dashboard (`fl_chart` gauges), Interactive Sentence-Level Inspector, Analysis History (search + type filter + delete), Reference Corpus Manager, and Profile & Settings.
- **Legacy Prototype Preserved**: `chakra.py` (earlier Streamlit prototype) is preserved in the repository root.

---

## Architecture & Project Structure

```
aggroinnovexa--HK26-0042-main/
├── backend/
│   ├── alembic/                  # Alembic migrations (0001_initial_schema.py)
│   ├── alembic.ini
│   ├── app/
│   │   ├── api/                  # auth, analysis, documents, references, reports, health
│   │   ├── core/                 # config, security, logging, rate_limit
│   │   ├── database/             # SQLAlchemy engine & session management
│   │   ├── models/               # User, Document, ReferenceDocument, AnalysisResult, PlagiarismMatch, AnalysisHistory
│   │   ├── repositories/         # Database CRUD & aggregation queries
│   │   ├── schemas/              # Pydantic v2 request/response contracts
│   │   ├── services/             # text_preprocessor, ai_detector, plagiarism_detector, writing_analyzer, report_generator
│   │   └── main.py               # FastAPI app, CORS, lifespan, exception handling
│   ├── tests/                    # Pytest automated test suite
│   ├── Dockerfile
│   ├── entrypoint.sh
│   ├── pyproject.toml
│   └── requirements.txt
├── frontend/
│   ├── lib/
│   │   ├── core/                 # constants, theme, network (ApiClient, TokenStorage), utils
│   │   ├── data/                 # models, services, repositories
│   │   ├── presentation/         # providers & screens + charts/badges widgets
│   │   ├── routing/              # AppRouter
│   │   └── main.dart
│   ├── test/                     # Flutter widget tests
│   ├── Dockerfile
│   ├── nginx.conf
│   └── pubspec.yaml
├── chakra.py                     # Preserved legacy Streamlit prototype
├── docker-compose.yml            # PostgreSQL 16 + FastAPI backend + Flutter Web nginx
├── DEPLOYMENT.md                 # Docker Compose & Google Cloud Run guide
├── .env.example
└── README.md
```

---

## Tech Stack

| Layer | Technologies |
|---|---|
| Frontend | Flutter, Dart, Material 3, Provider, `http`, `fl_chart`, `file_picker`, `flutter_secure_storage` |
| Backend | Python 3.12/3.13, FastAPI, Pydantic v2, Uvicorn |
| AI / NLP | `scikit-learn` (TF-IDF, cosine similarity), `sentence-transformers` (`all-MiniLM-L6-v2`), `transformers` (`roberta-base-openai-detector`, `distilgpt2`), `torch` (CPU), optional `groq` SDK |
| Documents & Reports | `pypdf`, `python-docx`, `reportlab` |
| Database | PostgreSQL 16, SQLAlchemy 2.0, Alembic, `psycopg` |
| Security | Argon2id (`argon2-cffi`), JWT (`PyJWT`), per-IP rate limiting |
| Deployment | Docker, Docker Compose, Nginx, Google Cloud Run + Cloud SQL |

---

## Environment Variables

Copy `.env.example` to `.env` before running:

| Variable | Description | Default |
|---|---|---|
| `DATABASE_URL` | PostgreSQL connection URI (`postgresql+psycopg://...`) | `postgresql+psycopg://textnexa:textnexa_dev_password@localhost:5432/textnexa` |
| `JWT_SECRET_KEY` | Secret key for signing JWT access/refresh tokens | Development fallback (must change in prod) |
| `ACCESS_TOKEN_EXPIRE_MINUTES` | Access token TTL | `30` |
| `REFRESH_TOKEN_EXPIRE_DAYS` | Refresh token TTL | `7` |
| `CORS_ORIGINS` | Comma-separated allowed origins | `*` |
| `MAX_UPLOAD_SIZE_MB` | Maximum upload size in MB | `10` |
| `MIN_TEXT_CHARS` / `MAX_TEXT_CHARS` | Input validation bounds | `50` / `100000` |
| `AI_DETECTOR_MODEL` | Hugging Face classifier model ID | `roberta-base-openai-detector` |
| `PERPLEXITY_MODEL` | Hugging Face causal LM ID | `distilgpt2` |
| `EMBEDDING_MODEL` | Sentence Transformers model ID | `all-MiniLM-L6-v2` |
| `ENABLE_MODEL_DOWNLOAD` | Allow downloading HF weights if not cached | `true` |
| `GROQ_API_KEY` | Optional server-side Groq API key | *(empty — optional)* |

---

## Local Setup & Commands

### 1. Backend Setup (Local Python + PostgreSQL)

```bash
cd backend
python -m venv .venv
# Windows:
.venv\Scripts\activate
# Linux/macOS:
# source .venv/bin/activate

pip install -r requirements.txt
```

Configure `.env` (or ensure PostgreSQL is running locally on port `5432`), apply migrations, and start FastAPI:

```bash
alembic upgrade head
uvicorn app.main:app --reload --port 8000
```

Interactive Swagger docs: `http://localhost:8000/docs`

### 2. Backend Automated Tests

```bash
cd backend
.venv\Scripts\pytest.exe -v
```

### 3. Flutter Frontend Setup

Ensure the Flutter SDK (`>= 3.3.0`) is installed and on `PATH`:

```bash
cd frontend
flutter pub get
flutter test
flutter run --dart-define=TEXTNEXA_API_URL=http://localhost:8000
```

### 4. Docker Compose (PostgreSQL + Backend + Flutter Web)

```bash
cp .env.example .env
docker compose up --build
```

- Flutter Web UI: `http://localhost:3000`
- FastAPI Backend & Swagger: `http://localhost:8000/docs`

### 5. Google Cloud Run Deployment

See [DEPLOYMENT.md](DEPLOYMENT.md) for complete Cloud SQL, Secret Manager, and `gcloud run deploy` instructions.

---

## API Overview

| Method | Endpoint | Purpose |
|---|---|---|
| `GET` | `/health` | Service, database, model cache, and Groq status |
| `POST` | `/auth/register` | Create user account and return JWT bundle |
| `POST` | `/auth/login` | Authenticate user and issue JWT tokens |
| `POST` | `/auth/refresh` | Refresh access token |
| `GET` / `PUT` | `/auth/me` | Get or update current user profile |
| `POST` | `/auth/change-password` | Change password while authenticated |
| `POST` | `/auth/forgot-password` | Issue time-limited reset token |
| `POST` | `/auth/reset-password` | Reset password with token |
| `POST` | `/auth/logout` | Client logout notification |
| `POST` | `/documents/upload` | Upload TXT, PDF, or DOCX document |
| `GET` / `DELETE` | `/documents`, `/documents/{id}` | List, inspect, or delete uploaded documents |
| `POST` | `/references/upload` | Index reference file or text for similarity checking |
| `GET` / `DELETE` | `/references`, `/references/{id}` | List or delete indexed references |
| `POST` | `/analysis/ai-detection` | Run AI content indicator & writing analysis |
| `POST` | `/analysis/plagiarism` | Run internal similarity comparison & writing analysis |
| `POST` | `/analysis/full-analysis` | Run combined AI, similarity, and writing analysis |
| `GET` | `/analysis/history` | Search & filter analysis history |
| `GET` | `/analysis/stats` | Aggregated user dashboard statistics |
| `GET` / `DELETE` | `/analysis/{id}` | Retrieve or delete an analysis report |
| `GET` | `/reports/{id}` | Retrieve structured report payload |
| `POST` | `/reports/{id}/export` | Download PDF or JSON report |

---

## Limitations & Responsible Use

1. **AI detection is probabilistic, not proof**: Pretrained detectors (e.g., `roberta-base-openai-detector`) can miss heavily edited or newer-LLM outputs and can occasionally flag non-native or highly structured human prose.
2. **Internal corpus scope**: Similarity checking compares only against reference documents indexed in the TextNexa database (and optionally the user's own uploaded documents). Web-scale crawling is not performed.
3. **Semantic similarity != plagiarism**: High embedding cosine similarity highlights shared meaning for manual review, not confirmed copying.
4. **Input length**: Texts under 50 characters are rejected, and texts under ~80 words produce weaker statistical signals.
5. **Offline / unconfigured environments**: If Hugging Face model weights are unavailable or `GROQ_API_KEY` is unset, TextNexa transparently reports the limitation instead of generating synthetic predictions.

---

## Future Improvements

- Asynchronous background job queue (e.g., Cloud Tasks / Celery) for batch document corpora.
- Optional web-search / academic API connectors for external source verification.
- Multi-language NLP pipelines and regional language support.
- Per-institution admin workspaces and role-based assignment cohorts.
