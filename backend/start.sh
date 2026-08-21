#!/usr/bin/env bash
set -euo pipefail

echo "Running database migrations (alembic upgrade head)..."
alembic upgrade head

echo "Starting Uvicorn on ${HOST:-0.0.0.0}:${PORT:-8000}..."
exec uvicorn app.main:app --host "${HOST:-0.0.0.0}" --port "${PORT:-8000}"
