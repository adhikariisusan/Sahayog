# AI Workflow Rules

## Approach

Build incrementally using a spec-driven workflow. The `context/` files
define what to build, how to build it, and the current state of progress —
implement against them, don't infer or invent behavior from scratch.

One caveat specific to this project right now: `project-overview.md`
describes the *target* product vision, and in places (payment settlement,
sign-up method, verification, analytics — see `architecture.md` → "Vision
vs. current build") the live codebase has already diverged from it, either
by implementing something simpler or something not yet on that page at all.
When a context file and the actual code under `backend/` or `mobile/`
disagree, treat the code as the current source of truth and raise the
mismatch in `progress-tracker.md` → Open Questions rather than silently
building toward whichever one you read first.

## Scoping Rules

- Work on one feature unit at a time.
- Prefer small, verifiable increments over large speculative changes.
- Do not combine unrelated system boundaries in a single implementation step.

## When to Split Work

Split an implementation step if it combines:

- UI changes (`mobile/lib/presentation/`) and backend/service changes (`backend/app/services/`) — mirrors the strict backend/frontend split in root `CLAUDE.md`.
- Multiple unrelated backend routes/services, or multiple unrelated mobile feature slices.
- Behavior not clearly defined in the context files — resolve the ambiguity in the relevant context file first (see "Handling Missing Requirements" below), then implement.

If a change cannot be verified end to end quickly, the scope is too broad —
split it.

## Handling Missing Requirements

- Do not invent product behavior not defined in the context files.
- If a requirement is ambiguous, resolve it in the relevant context file (`project-overview.md` for product behavior, `architecture.md` for system structure, `ui-context.md` for presentation) before implementing.
- If a requirement is missing entirely, add it as an open question in `progress-tracker.md` before continuing, rather than guessing.

## Protected Files

Do not modify the following unless explicitly instructed:

- `backend/alembic/versions/*.py` — already-applied migrations. Add a new migration for a schema change; never edit a past one in place.
- `mobile/lib/presentation/common/` `Sahayog*` widgets and `core/theme/` tokens — shared design-system surface. Extend by adding a token/component the documented way (see `ui-context.md` → Colors: add to `light`, `dark`, `copyWith`, and `lerp`), don't fork a parallel version.
- Any third-party library internals (`.venv/`, `pub-cache`, generated `build/` output).

## Keeping Docs in Sync

Update the relevant context file whenever implementation changes:

- System architecture or boundaries → `architecture.md`
- Storage model decisions → `architecture.md`
- Code conventions or standards → `code-standards.md`
- UI tokens, components, or layout rules → `ui-context.md`
- Feature scope or product behavior → `project-overview.md`

## Before Moving to the Next Unit

1. The current unit works end to end within its defined scope.
2. No invariant defined in `architecture.md` was violated.
3. `progress-tracker.md` reflects the completed work.
4. Backend: `cd backend && .venv/bin/pytest -v` passes (Postgres must be running).
5. Mobile: `cd mobile && flutter analyze && flutter test` both pass clean.

## Local Development Setup

Prerequisites: Python 3.14, PostgreSQL 16 (native install), Flutter stable.
Day-to-day backend work uses the native Postgres install below, not Docker
— Docker is available and the compose path is verified working (see
`architecture.md` → Scope), but native is faster for the pytest/uvicorn
inner loop. **Docker Desktop and a native Postgres both default to port
5432** — running `docker compose up` with `db`'s port published while
native Postgres is also running will conflict; stop native Postgres first
(`pg_ctl ... stop`) if you need the compose stack, and restart it after.

**Backend, first time:**

```bash
cd backend
python3 -m venv .venv
.venv/bin/pip install --upgrade pip
.venv/bin/pip install -r requirements.txt

# Start Postgres, then create the role/database (matches app/config.py's default):
psql -d postgres -c "CREATE ROLE sahayog LOGIN PASSWORD 'sahayog' CREATEDB;"
createdb -O sahayog sahayog
cp .env.example .env       # see .env.example for what's required vs. optional

.venv/bin/alembic upgrade head
.venv/bin/uvicorn app.main:app --reload
```

`/health` → `http://localhost:8000/health`; Swagger UI → `http://localhost:8000/docs`.

**Backend, everyday commands:**

```bash
cd backend
.venv/bin/pytest -v                                  # full suite (own throwaway DB)
.venv/bin/pytest tests/test_bid_negotiation.py -v     # one file
.venv/bin/alembic revision --autogenerate -m "..."    # new migration — review before applying
.venv/bin/alembic upgrade head
.venv/bin/alembic current
```

If Postgres isn't running, both `pytest` and `uvicorn` fail immediately with
a connection error. If `uvicorn` refuses to serve traffic with a database
schema error, check `schema_check.py`'s message first — it almost always
means `alembic upgrade head` was never run against this database.

**Mobile, first time:**

```bash
cd mobile
flutter pub get
```

Default API base is `http://localhost:8000` (`lib/core/app_config.dart`).
On an Android emulator, `localhost` means the emulator itself — override it:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

On a physical device, use the machine's real LAN IP instead of `localhost`
— see `ui-context.md` → Local Dev Gotchas.

**Mobile, everyday commands:**

```bash
cd mobile
flutter analyze
flutter test
flutter test test/wallet_rewards_test.dart   # a single file
flutter run                                   # device/simulator
```

**Golden path — exercising the whole system by hand**, with the backend
running and Postgres up:

```bash
BASE=http://localhost:8000

CLIENT_TOKEN=$(curl -s -X POST $BASE/register -H 'Content-Type: application/json' \
  -d '{"email":"client@example.com","full_name":"Ana Client","phone_number":"+9779800000000","password":"s3cret-pass","role":"CLIENT"}' \
  | python3 -c 'import sys,json; print(json.load(sys.stdin)["access_token"])')

PROVIDER_TOKEN=$(curl -s -X POST $BASE/register -H 'Content-Type: application/json' \
  -d '{"email":"provider@example.com","full_name":"Pat Provider","phone_number":"+9779800000001","password":"s3cret-pass","role":"PROVIDER"}' \
  | python3 -c 'import sys,json; print(json.load(sys.stdin)["access_token"])')

curl -s -X PUT $BASE/users/me/categories -H "Authorization: Bearer $PROVIDER_TOKEN" \
  -H 'Content-Type: application/json' -d '{"category_ids":[1]}'

JOB_ID=$(curl -s -X POST $BASE/jobs -H "Authorization: Bearer $CLIENT_TOKEN" \
  -H 'Content-Type: application/json' \
  -d '{"title":"Fix leaking sink","description":"Kitchen tap","category_id":1,"offered_amount":"500.00"}' \
  | python3 -c 'import sys,json; print(json.load(sys.stdin)["id"])')

curl -s -X POST $BASE/jobs/$JOB_ID/transitions -H "Authorization: Bearer $CLIENT_TOKEN" \
  -H 'Content-Type: application/json' -d '{"target_status":"PUBLISHED"}'

BID_ID=$(curl -s -X POST $BASE/jobs/$JOB_ID/bids -H "Authorization: Bearer $PROVIDER_TOKEN" \
  -H 'Content-Type: application/json' -d '{"amount":"450.00"}' \
  | python3 -c 'import sys,json; print(json.load(sys.stdin)["id"])')

curl -s -X POST $BASE/jobs/$JOB_ID/bids/$BID_ID/accept -H "Authorization: Bearer $CLIENT_TOKEN"
curl -s -X POST $BASE/jobs/$JOB_ID/start -H "Authorization: Bearer $PROVIDER_TOKEN"
curl -s -X POST $BASE/jobs/$JOB_ID/complete -H "Authorization: Bearer $PROVIDER_TOKEN"
curl -s -X POST $BASE/jobs/$JOB_ID/payments/confirm -H "Authorization: Bearer $PROVIDER_TOKEN"

curl -s $BASE/wallet -H "Authorization: Bearer $PROVIDER_TOKEN"
curl -s $BASE/jobs/$JOB_ID/contact -H "Authorization: Bearer $PROVIDER_TOKEN"
```

**Environment variables** (`backend/.env`) — see `.env.example` for the
full, current list with inline comments on what's required vs. optional
(the `OBJECT_STORAGE_*` block is optional; leaving it blank returns a clean
503 on attachment upload only, per `architecture.md` → Storage Model).
`GEOAPIFY_API_KEY` is the same shape: optional, and leaving it blank
returns a clean 503 from `GET /geocode/autocomplete`/`GET /geocode/reverse`
only — nothing else depends on it. This key is server-side only and never
reaches mobile; it is a *different* key from the one below.

**Mobile map tiles** — a *separate*, client-facing Geoapify key, since a
map widget requests tiles directly from the device (see `ui-context.md` →
Location & Maps for why this one can't be kept server-side the way the
one above is). Set once per machine, not per `dart-define` invocation:

```bash
export GEOAPIFY_API_KEY=your-tile-key   # add to your shell profile
./run_device.sh                          # picks it up automatically
```

Leaving it unset falls back to plain OpenStreetMap tiles with zero config —
nothing breaks, maps just look plainer.

**CI** (`.github/workflows/ci.yml`): two independent jobs on
`ubuntu-latest`, triggered on push/PR to `main` — **backend** (ephemeral
`postgres:16` service, `pip install -r requirements.txt`, `pytest -v` —
does **not** run `alembic upgrade head`, so migration breakage passes
silently, see `architecture.md` → Known Limitations); **mobile** (Flutter
pinned to match local dev, `flutter pub get` → `flutter analyze` →
`flutter test`).

## Collaboration / Ownership Split

When more than one person is working in this codebase at once: this
codebase's Clean Architecture layout means a screen file and its Riverpod
provider usually sit in the *same* `presentation/<feature>/` folder (e.g.
`provider_home_screen.dart` next to `job_providers.dart`), so a UI/backend
split needs a clear line inside that shared folder, not just a directory
boundary.

- **UI owner**: every `*_screen.dart` / `*_dialog.dart` / widget file under `mobile/lib/presentation/`, the shared widgets in `presentation/common/`, `core/theme/`.
- **Everything-else owner**: all of `backend/`, `mobile/lib/domain/`, `mobile/lib/data/`, every `*_providers.dart` file under `presentation/**`, CI/CD, migrations, deployment, test infrastructure.
- **The seam, and the rule for it**: a screen only ever calls `ref.watch(existingProvider)` — it never adds or changes a provider itself. If a screen needs new or different data, the provider/backend owner adds or extends the provider first — even a stub returning fake data with a `// TODO` is enough to unblock — and tells the UI owner the provider's name and return type. Never the other direction; that's what causes both people editing the same file at once.

Mid-point sync convention: after a batch of parallel work, merge both
branches and walk the golden path (above) together — one device/emulator
each, logged in as a real Client and a real Provider — before starting the
next batch. This is the cheapest point to catch integration gaps.
