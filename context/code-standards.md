# Code Standards

> Verified against the live codebase (`backend/app/models.py`, `schemas.py`,
> `services/job_service.py`, `services/payment_service.py`) and
> `ui-context.md`. These are the conventions actually in use — follow them
> rather than introducing a new pattern for the same problem.

## General

- Fix root causes; don't layer workarounds. The state-machine code
  (`job_service.ALLOWED_TRANSITIONS`) documents *why* each edge exists in
  comments — follow that model: comment the non-obvious reasoning behind an
  invariant, not what the code visibly does.
- Keep one concern per service file (`app/services/*.py`) and one feature
  per `presentation/<feature>/` folder — don't fold unrelated logic into an
  existing service or screen because it's nearby.
- Business logic belongs in `app/services/`, never in `main.py` route
  bodies and never in Flutter widgets (CLAUDE.md strict rule).

## Backend (Python / FastAPI)

- **Typing**: SQLAlchemy 2.0 typed columns (`Mapped[...]` / `mapped_column`) everywhere in `models.py`; Pydantic schemas (`ConfigDict(from_attributes=True)` for ORM-backed read models) for every request/response shape in `schemas.py`. No raw dicts across a route boundary.
- **Enums**: domain enums are `class X(str, enum.Enum)` (e.g. `JobStatus`, `BidStatus`, `PaymentMethod`) so they serialize cleanly and store as strings in Postgres.
- **State machines**: a status only ever changes through its service's single transition function (e.g. `job_service.transition_job_status()`), driven by an explicit adjacency map (`ALLOWED_TRANSITIONS`). Never assign `.status =` directly outside that function.
- **Errors**: each service defines its own narrow exception types (`InvalidJobTransitionError`, `JobAlreadyDecidedError`, `PaymentNotAllowedError`, `InsufficientCoinsError`, ...) rather than raising generic `Exception` or `HTTPException` from inside a service — routes in `main.py` catch these and translate to the right HTTP status.
- **Concurrency**: anything that must be safe under concurrent requests (bid accept, coin award, payment confirmation) uses an atomic conditional `UPDATE`/unique-constraint pattern, never read-modify-write. Idempotency for a "confirm/complete" action is enforced by a unique constraint (e.g. `JobPayment.job_id`, the partial unique index on `CoinTransaction`), not by an application-level check-then-write.
- **Routes**: all routes live in `main.py` (no router split by feature) — this is the established convention here, not a gap. Keep route bodies thin: parse/validate input, call one service function, shape the response.
- **Validate unknown input at the boundary**: request bodies are Pydantic models; don't re-validate the same fields deeper in a service that a schema already guaranteed.

## Flutter (Dart)

- **Clean Architecture, one direction**: `presentation` depends on `domain`; `data` depends on `domain`; `domain` depends on nothing. A screen never imports from `data` directly.
- **API calls only in the data layer** — a remote data source (`http.Client` or `WebSocketChannel`) behind a repository implementation. A widget or provider never calls `http` directly.
- **State management**: plain Riverpod, no codegen, no `StateNotifier`/`AsyncNotifier`. Standard shape per feature: `Provider<XRemoteDataSource>` → `Provider<XRepository>` → `FutureProvider`/`FutureProvider.family` for reads, with an explicit `ref.invalidate(...)` after each mutating call (there is no auto-refetch). Purely local/ephemeral UI state (spinners, tab index) stays `StatefulWidget`/`setState` — don't promote it to a provider.
- **Session-scoped providers must be invalidated on login/logout** — see the account-scoped provider list in `architecture.md` → Mobile Architecture. Adding a new account-scoped `FutureProvider` means adding it to that invalidation list in both `auth_screen.dart` and `profile_screen.dart`, or stale cross-account data leaks after a role switch.
- **`ref` lifecycle**: never touch `ref` inside `dispose()`. Capture anything teardown needs (e.g. a repository instance) in `initState()` via `ref.read(...)`, then use the captured value in `dispose()`. Guard any `setState` after an `await` with `mounted`.
- **Never assume a fixed cause in a `catch` block.** A bare `catch (error) { showSnackBar('X happened') }` that always shows the same hardcoded message regardless of what `error` actually is has caused real, confusing, reported bugs more than once (e.g. every failed "take this job" attempt claiming "someone else took it," even for a network timeout). Every remote-data-source failure surfaces as a typed `AppFailure` (`domain/failures/app_failure.dart`) whose `.message` is already written for a person and safe to render directly — check `error is AppFailure` and show `error.message`, falling back to a generic line only for a genuinely non-`AppFailure` error:
  ```dart
  } catch (error) {
    final message = error is AppFailure ? error.message : 'Unable to <do the thing>. Please try again.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
  ```
  This isn't optional polish — a masked error is actively misleading (it asserts a specific, false cause) and makes the real bug undiagnosable from a user's bug report alone.

## Styling

- Read every colour through `context.colors` (`SahayogColors`); never reference `AppPalette.*` from a screen — see `ui-context.md`.
- Take text styles from `Theme.of(context).textTheme`; never set `fontFamily` locally.
- Follow the spacing/radius scale in `ui-context.md` (`AppSpacing`, `AppRadius`) — don't hardcode pixel values.
- Reuse an existing `Sahayog*` component before building a new one (see the inventory in `ui-context.md` → Component Inventory).

## Data and Storage

- Metadata (users, jobs, bids, payments, coin wallets/transactions, chat, notifications) belongs in Postgres — see `architecture.md` → Storage Model.
- Attachment bytes belong in object storage (Cloudflare R2 via `storage_service.py`), never in Postgres — `JobAttachment.storage_key` is a reference, not the data itself. Always generate the storage key server-side (`job_attachment_service.build_storage_key()`); never trust a client-supplied key or file name.
- The UI shows only fields the backend actually returns (`ui-context.md` → Hard Constraint: No Invented Data). Before adding a UI field, confirm the API response actually carries it; if it doesn't, design the empty state or leave the slot out rather than fabricating a placeholder value.

## File Organization

- `backend/app/main.py` — every HTTP route + the one WebSocket route.
- `backend/app/services/` — one file per business-logic concern; this is where state machines, access checks, and side-effecting logic live.
- `backend/app/models.py` / `schemas.py` — the single ORM file and single Pydantic schema file.
- `backend/alembic/versions/` — one linear migration chain; never edit an already-applied migration, only add new ones (see `ai-workflow-rules.md` → Protected Files).
- `mobile/lib/domain/{entities,repositories}/` — plain-Dart entities and repository interfaces, no Flutter/HTTP imports.
- `mobile/lib/data/{models,datasources,repositories}/` — JSON mapping, remote data sources, repository implementations. The only layer that talks to the network.
- `mobile/lib/presentation/<feature>/` — screens + that feature's Riverpod providers, e.g. `provider_home_screen.dart` next to `job_providers.dart`.
- `mobile/lib/presentation/common/` — shared `Sahayog*` widgets and providers; treat as a shared library, not a place to bolt on one-off, feature-specific logic.
