# TextNexa Production Deployment Guide

## 1. Local Full-Stack Deployment with Docker Compose

1. Copy `.env.example` to `.env` and set a strong `JWT_SECRET_KEY` and optional `GROQ_API_KEY`:
   ```bash
   cp .env.example .env
   ```
2. Start PostgreSQL, FastAPI backend, and Flutter Web frontend:
   ```bash
   docker compose up --build
   ```
3. Endpoints:
   - Flutter Web App: `http://localhost:3000`
   - FastAPI Swagger Docs: `http://localhost:8000/docs`
   - Health Check: `http://localhost:8000/health`

## 2. Google Cloud Run Deployment (Backend + Cloud SQL PostgreSQL)

### Prerequisites
- Google Cloud CLI (`gcloud`) authenticated to your GCP project
- Enabled APIs: `run.googleapis.com`, `cloudbuild.googleapis.com`, `secretmanager.googleapis.com`, `sqladmin.googleapis.com`

### Step 1: Provision Cloud SQL for PostgreSQL
```bash
gcloud sql instances create textnexa-pg \
  --database-version=POSTGRES_16 \
  --tier=db-f1-micro \
  --region=asia-south1

gcloud sql databases create textnexa --instance=textnexa-pg
gcloud sql users create textnexa --instance=textnexa-pg --password="STRONG_DB_PASSWORD"
```

### Step 2: Store Secrets in Secret Manager
```bash
printf "STRONG_64_CHAR_JWT_SECRET" | gcloud secrets create TEXTNEXA_JWT_SECRET --data-file=-
printf "postgresql+psycopg://textnexa:STRONG_DB_PASSWORD@/textnexa?host=/cloudsql/PROJECT_ID:asia-south1:textnexa-pg" | \
  gcloud secrets create TEXTNEXA_DATABASE_URL --data-file=-
printf "YOUR_GROQ_API_KEY" | gcloud secrets create GROQ_API_KEY --data-file=-
```

### Step 3: Deploy Backend to Cloud Run
```bash
cd backend
gcloud run deploy textnexa-api \
  --source . \
  --region asia-south1 \
  --allow-unauthenticated \
  --memory 2Gi \
  --cpu 2 \
  --timeout 300 \
  --add-cloudsql-instances PROJECT_ID:asia-south1:textnexa-pg \
  --set-env-vars APP_ENV=production,CORS_ORIGINS="*" \
  --set-secrets JWT_SECRET_KEY=TEXTNEXA_JWT_SECRET:latest,DATABASE_URL=TEXTNEXA_DATABASE_URL:latest,GROQ_API_KEY=GROQ_API_KEY:latest
```

### Step 4: Build Flutter Client Against Cloud Run URL
```bash
cd ../frontend
flutter build web --release --dart-define=TEXTNEXA_API_URL=https://YOUR-CLOUD-RUN-URL
```
