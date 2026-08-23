# Sahayog

A two-sided marketplace mobile app: clients post jobs, providers bid on
them, and a job moves through a fixed lifecycle from draft to completion.

- **Backend**: Python, FastAPI, PostgreSQL + PostGIS, SQLAlchemy, Alembic
  migrations, JWT auth.
- **Mobile**: Flutter, Clean Architecture (`presentation` / `domain` /
  `data`), Riverpod for state management.

All business logic and state-machine rules live in the backend, never in
UI code. See `CLAUDE.md` for the project's strict rules and
`ARCHITECTURE.md` for the full architecture report (repository layout,
API surface, job state machine, mobile layering, risks, and next steps).

## Repository layout

```
sahayog/
├── backend/   FastAPI service, PostgreSQL + PostGIS, Alembic migrations
└── mobile/    Flutter app (Clean Architecture, Riverpod)
```

## Prerequisites

| Tool | Version used | Install |
|------|--------------|---------|
| Python | 3.14 | `brew install python` |
| PostgreSQL | 16 (Homebrew — see note below) | `brew install postgresql@16` |
| Flutter | 3.47.1 stable | `brew install --cask flutter` |

Local dev runs Postgres directly via Homebrew, not Docker. A
`backend/docker-compose.yml` (PostGIS-enabled) is kept for anyone who
prefers Docker, but nothing below depends on it.

## Running the backend

```bash
cd backend
python3 -m venv .venv
.venv/bin/pip install --upgrade pip
.venv/bin/pip install -r requirements.txt
```

Start Postgres (this session only):

```bash
/opt/homebrew/opt/postgresql@16/bin/pg_ctl \
  -D /opt/homebrew/var/postgresql@16 \
  -l /opt/homebrew/var/postgresql@16/server.log start
```

Create the role/database (first time only):

```bash
export PATH="/opt/homebrew/opt/postgresql@16/bin:$PATH"
psql -d postgres -c "CREATE ROLE sahayog LOGIN PASSWORD 'sahayog' CREATEDB;"
createdb -O sahayog sahayog
```

Configure and migrate:

```bash
cp .env.example .env
.venv/bin/alembic upgrade head
```

Run the dev server:

```bash
.venv/bin/uvicorn app.main:app --reload
```

`http://localhost:8000/health` should respond, and
`http://localhost:8000/docs` has interactive Swagger UI for every route.

### Backend via Docker Compose (alternative)

```bash
cd backend
docker compose up --build
```

This builds the app image (`Dockerfile` runs migrations, then serves on
`:8000`) and a PostGIS-backed Postgres. If a local Homebrew Postgres is
also running on 5432, stop it first or it'll conflict on the port.

### Backend tests

```bash
cd backend
.venv/bin/pytest -v
```

## Running the mobile app

```bash
cd mobile
flutter pub get
flutter run
```

The app points at `http://localhost:8000` by default
(`lib/core/app_config.dart`). On an Android emulator, override the API
host since `localhost` there refers to the emulator itself:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

### Mobile checks

```bash
cd mobile
flutter analyze
flutter test
```

## CI

`.github/workflows/ci.yml` runs the backend pytest suite (against an
ephemeral Postgres service) and `flutter analyze` + `flutter test` on
every push and pull request to `main`/`master`.

## Further reading

See `ARCHITECTURE.md` for API endpoints, the job state machine, mobile
layering details, current scope/risks, and the full development
procedures reference (including a golden-path `curl` walkthrough of the
whole job lifecycle).
