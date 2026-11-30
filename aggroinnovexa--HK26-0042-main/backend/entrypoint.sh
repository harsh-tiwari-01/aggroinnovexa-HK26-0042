#!/usr/bin/env sh
set -eu

if [ -n "${DATABASE_URL:-}" ]; then
  echo "Running Alembic database migrations..."
  alembic upgrade head || echo "Warning: Alembic migration skipped or failed; FastAPI startup will retry schema creation."
fi

PORT_VAL="${PORT:-8080}"
echo "Starting TextNexa API on port ${PORT_VAL}..."
exec uvicorn app.main:app --host 0.0.0.0 --port "${PORT_VAL}"
