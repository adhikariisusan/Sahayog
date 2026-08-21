# Single stage: psycopg[binary] ships prebuilt wheels, so there's no
# compiled-artifact story (no gcc/libpq-dev) that would justify a
# multi-stage build here.
FROM python:3.14-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

# Dependencies in their own layer, ahead of application code, so an app
# change doesn't invalidate the (much slower) pip install layer.
COPY requirements.txt .
RUN pip install -r requirements.txt

COPY alembic.ini .
COPY alembic ./alembic
COPY app ./app
COPY start.sh .

RUN chmod +x start.sh \
    && useradd --create-home --uid 1000 appuser \
    && chown -R appuser:appuser /app

USER appuser

EXPOSE 8000

# Uses the app's own /health route, no extra tooling required. Reads PORT
# from the environment (not hardcoded) so it still checks the right port
# if PORT is overridden at `docker run` time, same as start.sh does.
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
    CMD python -c "import os, urllib.request; urllib.request.urlopen('http://localhost:' + os.environ.get('PORT', '8000') + '/health')" || exit 1

# Exec form + start.sh's own `exec uvicorn ...` so uvicorn ends up as PID 1
# and receives SIGTERM directly for a clean shutdown, instead of it going
# to an intermediate shell.
ENTRYPOINT ["./start.sh"]
