# Progress Tracker

Update this file after every meaningful implementation change.

## Current Phase

- In progress — MVP build-out. Core marketplace loop (post → bid → accept →
  chat → complete → pay → reward) is implemented and working end to end;
  several items from `project-overview.md`'s target spec are not yet
  started (see Open Questions).

## Current Goal

**Ship an MVP to Play Store** (Android only for now — see Deployment
Target below). Decided 2026-09-22. This section is the single
next-steps view, segregated by track; each item links to its full detail
elsewhere in this file rather than duplicating it. Update the checkmarks
here as items close, same as everywhere else in this file.

### Backend track

1. **Code simplification pass — top priority, not yet started.**
   `main.py` (1857 lines, 60 routes) works correctly but is large enough
   now that splitting into per-feature router files (`jobs_router.py`,
   `bids_router.py`, etc.) would meaningfully help navigability. Explicit
   decision 2026-09-22: discuss/plan only, **no code changes yet** — see
   Session Notes for the file-size analysis that led to this.
2. Backend hosting — nothing decided or deployed anywhere yet (VPS?
   Railway/Render/Fly? AWS/GCP?). Gates the rest of this list in practice
   (can't do a real Play Store release pointing at a laptop). See
   Deployment Target below.
3. Real object storage bucket (Cloudflare R2 or S3) + 30-day lifecycle
   rule — see Phase 0.
4. ~~Ratings & reviews backend (Phase 6)~~ **Done 2026-09-22** — see Phase 6 below.
5. Analytics backend — `analytics_service.py` wrapping PostHog Cloud SDK,
   called post-commit from `job_service`/`bid_service`/`payment_service`
   — see Phase 5. Event list proposed and accepted 2026-09-22, PII review
   still needed before writing code.
6. `EXPIRED` job state — blocked on deciding the actual expiry rule, see
   Phase 2 / Open Questions.
7. Crash/error tracking (no Sentry or equivalent configured).
8. Deeper correctness/security review pass — Phase 3/4 of the
   2026-09-22 production-readiness plan (Phase 1's automated hygiene
   pass is done — see Session Notes for what it found and fixed).

### Mobile/UI track

1. ~~Code simplification pass — `request_details_screen.dart`'s `build()`~~
   **Done 2026-09-23** — see Session Notes.
2. ~~Remove the Facebook/Apple placeholder buttons from the sign-in screen~~
   **Done 2026-09-23** — see Session Notes.
3. ~~Request-flow draft persistence — leaving `CreateRequestScreen`
   mid-fill loses everything~~ **Done 2026-09-23** — see Session Notes.
4. ~~Refresh-on-app-resume — nothing listens to `AppLifecycleState`~~
   **Done 2026-09-23** — see Session Notes.
5. Push notifications (currently in-app/REST-polling only).
6. ~~Ratings & reviews UI (Phase 6)~~ **Done 2026-09-22** — see Phase 6 below.
7. Analytics mobile — PostHog Flutter SDK, broadened feature-usage event
   list (see Phase 5) — accepted 2026-09-22, not yet implemented.
8. iOS Google Sign-In — deprioritized (Play Store only for now), not on
   the critical path.

### Cross-cutting / release prep

- Android release signing — **done** 2026-09-22 (see In Progress above).
- Play Store submission basics once a backend host + track (internal/
  closed testing vs. production) are decided: privacy policy,
  data-safety form (location, phone numbers, photos all trigger
  disclosure requirements), app icon/screenshots, content rating.

## Completed

- Job lifecycle: `DRAFT → PUBLISHED → BIDS_RECEIVED → ACCEPTED → IN_PROGRESS → COMPLETED → CLOSED`, backend-enforced via `job_service.ALLOWED_TRANSITIONS`.
- Client can delete (`DRAFT`-only, hard delete), edit (`PATCH`, any pre-accept state, notifies live bidders), and cancel (`POST /jobs/{id}/cancel`, any pre-`COMPLETED` state — free before accept, reasoned after) their own job. Backend and mobile both done (2026-09-14) — see Session Notes.
- Fixed a real mobile bug: "Take this job" (`provider_home_screen.dart` and `provider_job_detail_screen.dart`) claimed "someone else took it" for **any** failure whatsoever — network blip, timeout, server error, anything — not just an actual conflict. Now shows the real `AppFailure.message`, which already says the right thing for a genuine 409 (the backend's own "This job has already been taken") and the true cause for everything else.
- Bid negotiation: counter-offers, direct accept-offer, reject, withdraw, concurrency-safe atomic accept (`bid_service.accept_bid`).
- Bid withdrawal: `POST /jobs/{id}/bids/{bid_id}/withdraw` (provider-only, own pending bid, idempotent, notifies the client via new `OFFER_WITHDRAWN` notification type). Backend and mobile both done (2026-09-14) — see Session Notes.
- Chat: REST + WebSocket, conversation auto-created on bid acceptance. Read-receipt/unread tracking (`Message.read_at`) is fully implemented — this was previously mis-documented here as an unreachable/dead column; corrected 2026-09-12 after re-verifying `chat_service.py` directly.
- Coin rewards: idempotent +10 coins on job completion, redeemable reward catalog, atomic wallet decrement.
- Cash/QR Dual-Handshake payment settlement: `payment_service.confirm_job_done()` (client) and `confirm_payment()` (provider, `CASH_ON_COMPLETION` today, `GATEWAY` reserved) are independent, idempotent, order-independent confirmations on the same `JobPayment` row; `COMPLETED → CLOSED` fires only once both are set. New `DISPUTED` status. Backend and mobile both done (2026-09-14) — see Session Notes.
- Admin dispute resolution (Phase 1b, backend + mobile both done): a single `User.is_admin` boolean (not a role, not a separate table, kept `server_default=false` permanently so it fails closed) plus `payment_service.resolve_dispute()` — the only way a `DISPUTED` job ever moves on. `CLOSE` forces `CLOSED` directly; `REOPEN` sends it back to `IN_PROGRESS` and deletes any `JobPayment` row already recorded, so a pre-dispute confirmation can't silently carry over. Both outcomes require a note and notify both parties (new `DISPUTE_RESOLVED` type). Two new admin-only routes: `GET /admin/disputed-jobs`, `POST /jobs/{id}/disputes/resolve`. No signup path sets `is_admin` — it's flipped directly in the database. `tests/test_admin_disputes.py` (12 tests: 403 for non-admins on both routes, list scoping, CLOSE, REOPEN + payment-clearing, notifications, required-note validation, non-`DISPUTED` 400, nonexistent-job 404). `UserRead.is_admin` exposes the flag to mobile as a UI hint (`tests/test_users_me.py`, 2 new tests). Mobile: `AdminDisputesScreen` (list) + `AdminDisputeResolveScreen` (outcome picker + required note), reached from a new "Admin" section on `ProfileScreen` shown only `if (user.isAdmin)` — a display decision only, since both routes independently re-check `is_admin` server-side. New `DisputedJob` domain entity, deliberately separate from the already-stale `Job` entity (see the Dual-Handshake mobile UI note below) rather than retrofitted into it. Added a `DISPUTED` case to `SahayogStatusChip` along the way. `test/admin_disputes_test.dart` (10 new widget tests). Full suite: backend 393 passed (up from 391), mobile 97 passed (up from 87). `flutter analyze` clean, `alembic check` clean (no migration needed — `is_admin` already existed as a column, this only added it to the response schema).
- Contact-info privacy: phone number only ever surfaced via `contact_service`, gated to accepted provider + completed/closed job.
- Location/ETA: Haversine distance + estimated travel time, no PostGIS.
- Auth: email/password + JWT end to end (backend + mobile).
- CI: pytest + `flutter analyze`/`flutter test` on every push/PR.
- `backend/requirements.txt` is fully version-pinned (direct + transitive), verified by a clean `pip install` and a full green test run (310 passed) in a brand-new virtualenv.
- CI now runs `alembic upgrade head` against a real, empty Postgres before pytest — the migration chain is validated on every push/PR, not just read.
- Docker path verified working end to end against current code: `docker compose up --build` on a real Docker daemon, migrations apply inside the container, and a real request round-trip (register → job → bid → withdraw, plus the attachment-upload 503-when-unconfigured path) succeeded against the containerized backend + Postgis db.
- Fixed the `Conversation.job_id`/`JobPayment.job_id` model↔migration drift — `alembic check` now passes cleanly (was failing). New migration `e7db12d70e26` replaces each table's hand-written `UniqueConstraint` + separate non-unique index with the single true unique index the models' `unique=True, index=True` actually declares. `models.py` needed no change — the models were already correct; the drift was entirely in how the original migrations were hand-written. `tests/test_migrations.py`'s invariant-index test updated to assert the correct (unique-index) shape for both tables, extended to cover `conversations` too (previously only checked `job_payments`).
- Mobile: Clean Architecture across auth, client, provider, categories, chat, rewards, notifications, location, profile slices; light + dark theme with animated cross-fade.
- Mobile attachment upload: real multipart upload from `RequestDetailsScreen` (client, via a new "Add photo" action) with Camera/Photo Library picker and client-side downscaling; read-only thumbnail gallery on `ProviderJobDetailScreen`. Full Phase 0 (backend + mobile) is done.
- Ratings: the client's one-time 1-5 star rating of the provider, once a job is `CLOSED`, and the provider's cached average showing up everywhere they're already shown to a client (bid cards, chat header, job detail). Backend + mobile both done 2026-09-22 — see Roadmap → Phase 6 for the full writeup.
- Location/maps (backend + mobile, done 2026-09-14): real GPS, an interactive map picker, address search/autocomplete, reverse geocoding, and a saved-address book, via Geoapify — closes `ui-context.md`'s former Known UI Gap #1 ("the single worst UX problem left"). See `ui-context.md` → Location & Maps for the component map and the security architecture (search/reverse-geocode proxied server-side through new `GET /geocode/autocomplete`/`GET /geocode/reverse`; only a separate, lower-stakes tile-loading key ships to mobile). New backend `SavedAddress` table/routes (`GET/POST /users/me/addresses`, `DELETE /users/me/addresses/{id}`, capped at 15/user) and `app/services/geocoding_service.py`. Wired into `CreateRequestScreen`, the new `EditRequestScreen`, and `ProfileScreen`'s "My location" (now a real picker instead of a manual lat/lng dialog).

- Account deletion, real push notifications, and a Profile/Settings visual redesign (2026-09-24/25) — backend + mobile, all committed on `feature-mobile-redesign`.
  1. **Delete Account**: soft-delete (`User.is_deleted`/`deleted_at`, migration `a4d8e1f3c9b7`) via `account_deletion_service.delete_account()` — cancels the client's open jobs, withdraws the provider's pending bids, anonymizes user fields, purges device tokens. `POST /users/me/delete`, password-confirmed (or blank for Google accounts). Mobile: a red "Danger Zone" card in Settings with a confirm dialog, same teardown as logout. `tests/test_users_me.py::TestDeleteAccount` (7), `test/delete_account_test.dart` (5).
  2. **Real push notifications**: FCM HTTP v1, called directly via `google-auth` (no `firebase-admin` SDK) from `push_service.py`, queued on `notify()` and flushed only `after_commit` so a push never fires for a rolled-back action. New `DeviceToken` table/migration (`b6f2a8d4e1c3`), `POST /users/me/device-tokens` (+ `/unregister`). Mobile: `firebase_messaging` wired in `main.dart`/`auth_screen.dart`/`profile_screen.dart` via `PushNotificationService`. `tests/test_push_service.py` (2), `TestDeviceTokens` (5). **Android works once the backend env var below is set; iOS is code-complete but not yet reachable — see Next Up.**
  3. **Profile/Settings visual redesign**, matching a supplied reference mockup while adding no functionality the app doesn't already have (explicitly dropped: Favorites, a profile-completion banner, Payment Methods, a separate Personal Information screen, Help Center, Report a Problem, Language, an editable Email row, a fake Email Notifications toggle). Profile: bigger avatar, email+phone shown as matching icon rows, stats restyled from a 2-column grid into one segmented 3-across row, a header gear-icon shortcut to Settings. Settings: read-only Email/Phone display rows added (`SettingsTile.onTap` is now nullable for this), Push Notifications/Location Access rows now show a real `Switch` reflecting the actual OS permission instead of subtitle-only text.
  Full suite: backend 490 passed, mobile 187 passed; `flutter analyze` clean.

## In Progress

- Google Sign-In (new, not yet in the Phase 0-5 roadmap — a new auth option
  alongside email/password, not a replacement). Started 2026-09-17, Android
  first (per user's deployment order), iOS after.
  **Architecture decided**: verify the Google ID token directly with the
  lightweight `google-auth` Python library against the Web OAuth client ID
  Firebase auto-created — deliberately *not* Firebase Admin SDK / Firebase
  Auth, to avoid a service-account credential on the backend and
  `firebase_core`/`firebase_auth` on mobile (user's explicit choice between
  the two, "minimal" over "full Firebase"). Firebase project ("Sahayog",
  `sahayog-e3c37`) is only used as a config container: registered Android
  app (`com.sahayog.sahayog_mobile`) and iOS app (bundle ID is
  `com.sahayog.sahayogMobile`, camelCase — **not** the Android package name,
  which has an underscore Apple's bundle-ID rules reject), Google enabled
  under Authentication → Sign-in method (this is what makes Firebase
  auto-create the Web OAuth client ID the backend verifies against).
  `google-services.json` in `mobile/android/app/`, `GoogleService-Info.plist`
  in `mobile/ios/Runner/` (both gitignored, per-developer). Android Gradle
  wiring done (`mobile/android/settings.gradle.kts` +
  `mobile/android/app/build.gradle.kts`, `com.google.gms.google-services`
  plugin). iOS `.plist` downloaded but not yet added to the Xcode target —
  deferred, Android ships first.

  **Backend: done 2026-09-17.** New `app/services/google_auth_service.py`
  (mirrors `geocoding_service.py`'s external-wrapper shape:
  `GoogleSignInNotConfiguredError`/`InvalidGoogleTokenError`,
  `verify_google_id_token()` via `google.oauth2.id_token.verify_oauth2_token`,
  rejects an unverified email). Two new routes: `POST /auth/google`
  (`{id_token}` → existing account found by email → normal `TokenResponse`;
  not found → `{needs_registration: true, signup_token, full_name,
  avatar_url}`, no DB row created yet) and
  `POST /auth/google/complete-registration` (`{signup_token, phone_number,
  role, category_ids}` → creates the account, mirrors `register()` minus
  the password). The two-step shape exists because **role is permanent**
  (confirmed: no field for it in `UserProfileUpdate`) — a brand-new Google
  user still has to pick CLIENT/PROVIDER (+ categories) before an account
  exists, same as email signup already requires; auto-defaulting to CLIENT
  was considered and rejected as a scope-losing shortcut, not a
  simplification. `signup_token` is a short-lived (10 min) signed JWT
  carrying the Google-verified email/name/avatar — deliberately not a DB
  row, so an abandoned signup leaves nothing to clean up.
  Existing email/password account with the same address auto-links (Google
  already verified the email, so no separate "link account" step is
  needed) — this falls straight out of "look the account up by email,"
  no special-casing required.
  `User.hashed_password` changed from `Mapped[str]` to `Mapped[str | None]`
  (migration `a1b2c3d4e5f7`, chained after `be9cca545f2e`) — a Google-only
  account genuinely has no password; represented as `None`, not a fake
  placeholder hash. `security.verify_password()` and `login()` treat a
  `None` hash as "wrong password" rather than crashing. New
  `Settings.google_web_client_id` / `.google_signin_configured`
  (`GOOGLE_WEB_CLIENT_ID` env var, same pattern as `GEOAPIFY_API_KEY`) —
  unset in dev returns a clean 503 from `/auth/google`, same convention as
  every other optional external integration in this backend. New pinned
  dependency `google-auth==2.58.0` (`requests` it needs was already a
  transitive dependency). `tests/test_google_auth.py` (9 tests: new user
  gets a signup token not an account, completes registration as CLIENT,
  completes as PROVIDER with categories, an existing account logs in
  directly via Google, unconfigured → 503, an invalid/rejected token → 401,
  an expired signup token → 400, a mid-flow registration race → 400, and a
  Google-only account can't be password-logged-in). Full suite: 427 passed
  (up from 418), `alembic check` clean, `alembic upgrade head` applied
  clean against a real Postgres (started local `postgresql@16` via
  `brew services start` — it wasn't running at the start of this unit).
  **Mobile (Android): done 2026-09-17.** New `google_sign_in: ^7.2.0`
  dependency (v7's rewritten `GoogleSignIn.instance.initialize()` /
  `.authenticate()` API, not the old `.signIn()` one). `core/
  google_sign_in_client.dart` wraps it — a device capability like
  `core/location_access.dart`'s GPS wrapper, so it's called from the
  repository impl, not the data source. `domain/repositories/
  auth_repository.dart` gained a small sealed result type
  (`GoogleSignInSuccess`/`GoogleSignInCancelled`/
  `GoogleSignInNeedsRegistration`) and two new methods; `AuthRemoteDataSource`
  gained the two HTTP calls; `AuthRepositoryImpl` now takes a
  `GoogleSignInClient` alongside its existing two dependencies.
  `AuthScreen`'s existing "G" button in `SocialLoginButtons` (previously a
  hardcoded "isn't set up yet" snackbar for all three providers) is now real
  for Google only — Facebook/Apple deliberately left as-is, still honest
  placeholders. New `google_phone_number_sheet.dart` (bottom sheet, same
  drag-handle pattern as `location_source_sheet.dart`) collects the one
  field Google can't supply; **no role picker was added** because role is
  already fixed by the time the Google button is reachable — `AuthScreen`
  is always pushed from `RoleSelectionScreen` with `widget.role` already
  known, same as password registration. **No category picker either** —
  checked first: email/password registration already never sends
  `category_ids` through `/register` at signup time, deferring that to the
  post-registration `ProviderServicesScreen` onboarding screen instead, so
  Google's new-provider path reuses that exact same post-registration
  screen rather than inventing a second category-collection point.
  `AppConfig.googleWebClientId` (`GOOGLE_WEB_CLIENT_ID` dart-define, same
  pattern as `GEOAPIFY_API_KEY`). `test/fakes.dart` gained
  `FakeGoogleSignInClient` (subclasses the real client, overrides
  `signIn()` — safe because `GoogleSignIn.instance` touches no platform
  channel until `.initialize()` is called, which the fake never reaches).
  3 new widget tests in `test/auth_screen_test.dart`: existing account logs
  in directly, a brand-new account is prompted for a phone number and then
  registers, cancelling the account picker does nothing. Hit one real
  Flutter test gotcha along the way: the phone-number sheet's lone
  `TextField` auto-focuses (a `ModalRoute` with one focusable descendant
  does this), and the blinking cursor reschedules frames forever, hanging
  `pumpAndSettle()` — fixed with the same bounded-`pump()` pattern
  `device_metrics_test.dart` already established for an analogous
  unsettleable-animation case, not a production-code change. Full mobile
  suite: 146 passed (up from 143), `flutter analyze` clean.
  **Verified end-to-end on a real Android device, 2026-09-22** (Nothing
  Phone "A142P", Android 16/API 36, connected via USB to the user's Mac —
  the sandbox this was built in has no Android SDK, so this required
  setting up Android Studio/SDK/`adb` on the user's machine first). Full
  round trip confirmed: native account picker opened (Android
  `CredManProvService`), `POST /auth/google` → 200 (existing-account path
  not hit — this was a brand-new Google account against the local dev DB),
  phone-number bottom sheet → `POST /auth/google/complete-registration` →
  201, app landed on the logged-in home screen.
  Two real setup issues hit and fixed along the way (neither is
  code-logic, both are one-time machine/project config):
  1. Firebase's Google sign-in provider requires each Android app's SHA-1
     signing fingerprint registered, or the native picker fails outright.
     The user's Mac had no debug keystore yet (fresh SDK install), so one
     was generated (`keytool -genkey`, standard debug alias/password) and
     its SHA-1 added in Firebase console (Project settings → the Android
     app → Add fingerprint) — this Mac's fingerprint is now a *second*
     entry alongside the one already registered from wherever the backend
     unit was originally built. `google-services.json` was re-downloaded
     after adding it (the file embeds the OAuth client per fingerprint) and
     placed at `mobile/android/app/google-services.json` (gitignored,
     per-developer, matches how it's documented above).
  2. `mobile/android/app/build.gradle.kts`'s `compileSdk` was
     `flutter.compileSdkVersion` (resolves to 36 on Flutter 3.47.4), but
     `flutter_secure_storage` needs `compileSdk` 37 — build failed with
     `checkDebugAarMetadata`. Fixed by pinning `compileSdk = 37` explicitly
     (compileSdk is backward-compatible, so this doesn't touch
     minSdk/targetSdk). Real fix, not a workaround — left in place.
  `backend/.env` and `mobile/dev.json` (both gitignored) now carry
  `GOOGLE_WEB_CLIENT_ID` for local runs; `mobile/run_device.sh` already
  handled wiring it through, no script change needed.
  **Still open, deferred to the iOS unit**: adding `GoogleService-Info.plist`
  to the actual Xcode target (not just the folder) and the URL-scheme
  redirect registration iOS's `google_sign_in` needs.
- Phase 0's backend + mobile are both complete as of 2026-09-13; only the
  real-bucket provisioning step remains, deliberately deferred to
  pre-production. See Roadmap → Phase 0 below.

## Next Up

This section had gone stale — the five items below were all still listed
as open as of 2026-09-14, but were actually shipped the next day in
commit `78b1e45` ("Implemented optimistic send, Chat WebSocket reconnect,
Mobile test coverage for the client bid accept/reject UI", merged via
PR #9 "mobile-ui-completion") and never checked off here. Re-verified
directly against the live code on 2026-09-22, not just trusted from the
commit message:

- ~~Add mobile test coverage for the client bid accept/reject UI and the provider accept/counter-offer actions~~ **Done** — `mobile/test/counter_offer_test.dart`.
- ~~Message timestamps, optimistic send, job-feed pagination~~ **Done** — optimistic send + timestamps in `chat_screen.dart` (`mobile/test/chat_header_test.dart`), pagination in `job_providers.dart`/`job_remote_data_source.dart` (`mobile/test/job_feed_pagination_test.dart`).
- ~~Add reconnect/retry to the mobile chat WebSocket on a dropped connection~~ **Done** — `chat_remote_data_source.dart` (`mobile/test/chat_websocket_reconnect_test.dart`).
- ~~Close the mobile session-boundary gap (401 auto-logout vs. explicit login/logout)~~ **Done** — `sessionHttpClientProvider` (`auth_providers.dart`) calls `resetSessionScopedProviders()` on a 401, same as `auth_screen.dart`'s explicit login/logout path; confirmed by reading both call sites directly.

Still genuinely open:

- **Push notifications aren't actually live yet on the running backend** — `FIREBASE_SERVICE_ACCOUNT_JSON` is unset in `backend/.env`, so `settings.push_configured` is `False` and every queued push is silently dropped (by design — never blocks the triggering request). Needs a service-account key from Firebase Console → Project Settings → Service Accounts → Generate new private key, pasted into `backend/.env`, then `docker compose up --build -d backend`. Android will start working the moment that's set; no app code change needed.
- **iOS push still needs manual Xcode + Firebase console steps** the CLI can't do: open `ios/Runner.xcworkspace`, Signing & Capabilities → "+ Capability" → Push Notifications (wires `Runner.entitlements`, already written and waiting), then upload an APNs key to the Firebase console (needs an Apple Developer account) and verify on a real device.
- `alembic check` as its own CI step (not just `alembic upgrade head`) — would catch model/migration drift automatically. Checked `.github/workflows/` on 2026-09-22: not present. Still just a suggestion, not committed to.
- iOS side of Google Sign-In (see In Progress above): `GoogleService-Info.plist` isn't wired into the actual Xcode target yet, no URL-scheme redirect registration, and no on-device iOS verification has happened — the Android half of this same feature was verified end-to-end on a real device on 2026-09-22 (see below), but iOS hasn't been started as its own unit yet.
- ~~**Scope decision, 2026-09-22: Facebook and Apple OAuth are out of scope entirely**~~ **Done 2026-09-23** — `SocialLoginButtons` (`mobile/lib/presentation/common/social_login_buttons.dart`) now shows only a single full-width "Continue with Google" button. See Session Notes.

## Deployment Target (decided 2026-09-22)

**Play Store only, for now** — no App Store/iOS release planned in the
near term. Exact track (internal/closed testing vs. production) not yet
decided. This reprioritizes the pre-deployment list:

- **iOS Google Sign-In work (Xcode wiring, on-device verification) is
  deprioritized** — not needed until an iOS release is actually planned.
  Still tracked above, just not on the critical path.
- ~~Android release signing~~ **Done 2026-09-22.** Real upload keystore
  generated (`mobile/android/upload-keystore.jks`, RSA 2048, 10000-day
  validity, PKCS12 — modern `keytool`'s default, which only supports one
  password for both store and key, not two as older guides assume) +
  `mobile/android/key.properties` (both gitignored — losing either means
  the Play Store app can never be updated again under this package;
  **back the `.jks` + its password up somewhere durable, not just this
  Mac**). `build.gradle.kts` now loads `key.properties` at build time and
  signs `release` with it when present, falling back to the debug key
  otherwise (so a teammate/CI without the real keystore can still build)
  — replaces the old `TODO`/debug-signing stub. Verified for real: built
  both `flutter build apk --release` and `flutter build appbundle
  --release` (the `.aab` is what Play Store actually wants for a new app
  today), then confirmed the signer with `apksigner verify --print-certs`
  — `CN=Sahayog, OU=Mobile, O=Sahayog, C=NP`, not the debug cert. Release
  key's SHA-1 (`5A:6E:C2:22:39:2D:12:EA:63:F5:3E:CB:E5:07:1B:92:29:20:CA:9A`)
  registered in Firebase (now 3 fingerprints total: the teammate's
  original, the local debug key, and this release key) and
  `google-services.json` re-downloaded so it carries all three OAuth
  clients — Google Sign-In will keep working in a real release build, not
  just debug.
  2. A real backend hosting target — nothing is decided yet (VPS?
     Railway/Render/Fly? AWS/GCP?). Currently only runs locally/Docker-
     locally. This decision also determines whether the chat
     WebSocket's single-process/in-memory limitation
     (`architecture.md` → Realtime) is actually a problem worth fixing
     before launch.
  3. Real object storage bucket (Cloudflare R2 or S3) + its 30-day
     lifecycle rule — `OBJECT_STORAGE_*` still blank, deliberately
     deferred since 2026-09-09 (see Phase 0 below).
  4. Play Store submission requirements once a track is chosen: privacy
     policy, data-safety form (this app handles location, phone numbers,
     photos — all disclosure-triggering), app icon/screenshots, content
     rating. Lighter for internal/closed testing tracks than production.
- **Worth doing but not launch-blocking**: crash/error tracking (no
  Sentry or equivalent configured anywhere), push notifications (in-app
  only today), token refresh (24h JWT expiry force-logs-out, no refresh
  flow), offline support/retry on mobile.

## Roadmap to Vision Alignment (project-overview.md)

Decided: work toward the `project-overview.md` spec rather than rewriting
it down to match the current build. Phased so each step is independently
shippable and testable per `ai-workflow-rules.md` (one feature unit at a
time). Ordered by dependency, not by importance — do Phase 0 first because
Phases 3 and part of 1 need it; the rest (1's core, 2, 4, 5) can run in
whatever order matches who's free, and 4/5 can run fully in parallel with
everything else.

### Phase 0 — Unblock: real attachment/object storage pipeline

Prerequisite for the QR-receipt evidence in Phase 1 and the ID upload in
Phase 3.

1. ~~Pick a bucket target~~ **Decided: Cloudflare R2** (S3-compatible API, zero egress fees — matches the cost-minimization approach `project-overview.md` §5 already uses for OSM/lifecycle expiry). Falls back to real AWS S3 by clearing `OBJECT_STORAGE_ENDPOINT_URL`. Credentials added to `Settings` (`config.py`) following the existing env-var pattern; documented in `.env.example`.
2. ~~Wire `build_storage_key()` into a real upload endpoint~~ **Done.** New `app/services/storage_service.py` (boto3 S3-compatible client, `upload_object()`/`public_url()`). `POST /jobs/{id}/attachments` now takes a real multipart file upload (`UploadFile`), reads the actual bytes, validates real mime-type/size against `job_attachment_service.validate_attachment`, generates the storage key server-side, and uploads — the client-supplied `storage_key` JSON field this route used to trust is gone entirely (`JobAttachmentCreate` schema removed). `JobAttachmentRead` now returns a computed `url` field. Unconfigured storage returns `503`, a real upload failure returns `502`, matching the rest of the API's error-shape conventions.
3. **Deliberately deferred to pre-production**: provisioning the actual R2 bucket (and its 30-day lifecycle expiration rule from `project-overview.md` §5) — decided 2026-09-09 to keep `.env`'s `OBJECT_STORAGE_*` fields blank through dev/demo and only create the real bucket + credentials closer to launch. Nothing here blocks on that: with storage unconfigured, every other endpoint works normally and attachment upload alone returns a clean `503` rather than failing startup or any other feature — see `storage_service.StorageNotConfiguredError` / `Settings.object_storage_configured`. When it's time, follow the setup steps recorded in this session (bucket → account ID → API token scoped to that bucket → enable public access → set the lifecycle rule).
4. ~~Mobile: data source, picker, UI wiring~~ **Done 2026-09-13.** Added `image_picker` + `http_parser`; `JobAttachmentRemoteDataSource.createAttachment()` rewritten to send a real `multipart/form-data` upload (matches the backend's contract exactly — field name `file`); `JobAttachment` entity/model gained the `url` field the backend now returns. New shared widget `SahayogAttachmentGallery` (thumbnail row, `presentation/common/`) plus `pickAttachmentSource()` (Camera/Photo Library bottom sheet, downscales to `maxWidth/maxHeight: 1600, imageQuality: 85` so a full-resolution phone photo doesn't blow past the backend's 8MB cap). Wired into `RequestDetailsScreen` (client: "Add photo" action + gallery, via new `_ClientPhotosSection`) and `ProviderJobDetailScreen` (read-only gallery — providers can't upload, matching the backend's client-only restriction). `CreateRequestScreen`'s disabled `_PhotoUploadZone` deliberately left alone — the job doesn't exist yet at that point in the flow, so there's nothing to attach to; upload only happens once a job is real, on its detail screen. iOS `Info.plist` gained `NSPhotoLibraryUsageInfo`/`NSCameraUsageInfo`; Android needed no manifest change (the plugin manages its own).
5. ~~Tests~~ **Done.** Backend: `tests/test_job_attachments.py` rewritten around real multipart uploads against a mocked bucket (`moto`, via the new `s3_bucket` fixture in `conftest.py`) — covers successful upload + retrieval from the mock bucket, server-generated (not client-supplied) storage keys, mime/size/count validation, ownership/auth, 404, and the unconfigured-storage 503 path. New `tests/test_storage_service.py` unit-tests `storage_service` directly. Mobile: `flutter analyze` clean, `flutter test` 75/75 passed (updated `test/fakes.dart`'s `FakeJobAttachmentRepository` to the new signature). Lifecycle-expiry policy can't be tested from CI — flag as manually verified once a real bucket exists.
6. **Verified for real, not just by analyze/test**: booted a real iOS Simulator (iPhone 17), started the backend, ran the app from a clean build — launched successfully with the new `image_picker` plugin registered and the new `Info.plist` keys in place, no startup crash. **Honest limit on this verification**: no tool was available in this environment to script actual taps into the Simulator (no `idb`/`cliclick` installed, and `osascript`/System Events lacks the Accessibility permission needed to synthesize clicks, which nothing here is set up to grant non-interactively) — so the live check confirms the app *builds and boots* with the new code, not that tapping through to "Add photo" → picking a file → seeing the thumbnail appear works end to end on-device. That last mile relies on `flutter analyze` + `flutter test` + the backend's already-verified multipart contract (curl-tested and Docker-verified in an earlier unit) lining up correctly, which they do by inspection, but weren't clicked through together as one live sequence.

**Phase 0 backend + mobile are now both complete.** The only remaining Phase 0 item is step 3 above (provisioning the real R2 bucket + lifecycle rule), deliberately deferred to pre-production per that earlier decision.

### Phase 1 — Payment protocol: single-sided confirm → Cash/QR Dual-Handshake

**Backend: done 2026-09-14.** Brainstormed with the user first (three
decisions locked in before writing code: defer provider-side evidence
upload — no admin view exists yet to review it; `DISPUTED` ships as a
dead end for this pass, admin/superadmin role deferred to a later unit
(built the same day — see Phase 1b below);
the client's "Job Done" action mirrors the provider's existing bare
one-tap pattern exactly, no confirmation dialog).

1. ~~Add a second confirmation column~~ **Done.** `JobPayment.confirmed_at`/`confirmed_by_user_id` (single, provider-only) replaced with `client_confirmed_at`/`provider_confirmed_at` (both nullable, independent). `confirmed_by_user_id` dropped entirely rather than duplicated — the confirmer's identity is always derivable from the job (`job.client_id` / `job.accepted_bid.provider_id`), so a separate column would just be a second, driftable source of the same fact. Migration `541cd57da822`, with a real (not hypothetical) downgrade path and a backfill for any pre-existing rows (none existed in this dev DB, but the logic is correct for a real deployment).
2. ~~Split `confirm_payment` into two calls~~ **Done.** `payment_service.confirm_job_done()` (client) and the existing `confirm_payment()` (provider) — both create-or-update the same `JobPayment` row via a shared `_get_or_create_payment()` helper, both independently idempotent. `_maybe_close()` is the one place that performs `COMPLETED → CLOSED`, and only acts once both columns are set.
3. ~~Add `DISPUTED`~~ **Done.** New `JobStatus.DISPUTED`, reachable only from `COMPLETED`; shipped with zero outgoing transitions per the decision above, until Phase 1b (same day) gave it exactly two, both admin-only — see below.
4. ~~New endpoints~~ **Done**, with a naming change from what was originally scoped: `POST /jobs/{id}/payments/confirm-job-done` (not `confirm-seeker` — matches the vision's own "Job Done" terminology, clearer). `POST /jobs/{id}/disputes` (either party, `COMPLETED`-only).
5. **Evidence collection: deferred**, per the brainstorm decision — not built this pass.
6. **Mobile: not started** — see Next Up. This was deliberately split into its own unit, same pattern as Phase 0.
7. ~~Tests~~ **Done.** `tests/test_payment_closure.py` rewritten (both-confirm success in either order, idempotency of each independent side, `CLOSED` unreachable without both, a new `TestDisputes` class); `tests/test_job_state_machine.py` extended for the `COMPLETED → DISPUTED` edge and `DISPUTED`'s dead-end terminality; `tests/test_db_constraints.py`, `tests/test_job_endpoints.py`, `tests/test_job_lifecycle_edge_cases.py`, `tests/test_provider_feed.py`, `tests/test_unread_state.py` updated for the new confirmation flow and notification shape. Full suite: 338 passed (up from 310). `alembic check` clean both before writing the migration (confirmed it fails without it) and after (confirmed it passes).

**Notifications**: two new types — `AWAITING_YOUR_CONFIRMATION` (sent to whichever party hasn't confirmed yet, once the other one does) and `DISPUTE_RAISED` (sent to the other party when either side disputes). `PAYMENT_CONFIRMED` now fires to **both** parties once the job actually closes, not just the client — previously only the client was ever notified, since only the provider could ever trigger it.

**API surface change worth flagging**: `JobRead.payment_confirmed: bool` (a single flag, `job.payment is not None`) is now two fields, `job_done_confirmed` and `payment_received_confirmed` — the old single flag was ambiguous the moment a row could exist with only one side set. `PaymentRead.confirmed_at`/`confirmed_by_user_id` similarly became `client_confirmed_at`/`provider_confirmed_at` (no `confirmed_by`). No mobile code depended on either field yet (payment/job-done state wasn't surfaced to mobile at all before this), so nothing broke — but this is the shape mobile's Phase 1 unit needs to build against.

**Phase 1b: backend + mobile both done 2026-09-14** (built later the same day, once the user revisited the earlier deferral — see below). `DISPUTED` is no longer a dead end, and it now has a real admin UI.

### Phase 1b — Admin dispute resolution (backend + mobile done 2026-09-14)

Originally deferred deliberately during Phase 1 ("okay for now make it dead
end, we add admin later") — reopened later the same session when the user
asked "how do i approach admin work." Scoped down from the two-tier
admin/superadmin idea floated during the Phase 1 brainstorm: a single
`is_admin: bool`, since nothing in the system yet needs a second privilege
level (no refund/gateway concept exists to justify one).

1. **`User.is_admin: bool`**, `server_default=false`. Unlike most other server-default columns in this codebase (e.g. `messages.is_system`), the default is kept **permanently** rather than backfill-then-dropped — a privilege flag should fail closed if some insert path ever forgets to set it explicitly. (Caught this the hard way: the first version of the migration dropped the default after backfilling, which broke `test_db_constraints.py`'s raw-SQL inserts with a `NotNullViolation`; fixed by downgrading, adding the permanent default, and re-applying.) No signup path sets it — flipped directly in the database.
2. **`DisputeResolution{CLOSE,REOPEN}`** enum, and `Job.dispute_resolution`/`dispute_resolution_note`/`dispute_resolved_at`/`dispute_resolved_by_user_id` (all nullable, only set together).
3. **`payment_service.resolve_dispute()`** — the only caller ever allowed to move a job out of `DISPUTED`. `job_service.ALLOWED_TRANSITIONS[DISPUTED]` changed from `frozenset()` to `{CLOSED, IN_PROGRESS}`. `CLOSE` forces `CLOSED` directly, bypassing the normal both-sides-confirm gate in `_maybe_close()` — that gate is exactly the mechanism a dispute means broke down. `REOPEN` sends the job back to `IN_PROGRESS` and deletes any `JobPayment` row already recorded, so a confirmation made before the dispute doesn't silently carry over once settlement restarts. Both outcomes require a `note` and notify both parties (new `DISPUTE_RESOLVED` notification type). Raises `DisputeNotAllowedError` for an empty note or a non-`DISPUTED` job.
4. **Two new routes**, both admin-only (`403` otherwise): `GET /admin/disputed-jobs`, `POST /jobs/{id}/disputes/resolve` (`DisputeResolveRequest{outcome, note}`).
5. Migration `acc001f6e2a3`: `is_admin` on `users`; `disputeresolution` enum; `dispute_resolution`/`dispute_resolution_note`/`dispute_resolved_at`/`dispute_resolved_by_user_id` (+ FK) on `jobs`; `DISPUTE_RESOLVED` added to `notificationtype`.
6. ~~Tests~~ **Done.** New `tests/test_admin_disputes.py` (12 tests: 403 for non-admins on both routes, a fresh account isn't admin by default, list scoping to only `DISPUTED` jobs, `CLOSE` forcing closure without either side needing to have confirmed, `REOPEN` returning to `IN_PROGRESS`, `REOPEN` clearing a prior `JobPayment` confirmation, notifications to both parties, empty-note 422, non-`DISPUTED` 400, nonexistent-job 404); `tests/test_job_state_machine.py`'s dead-end test rewritten to `test_disputed_only_moves_via_admin_resolution` (asserts exactly `{CLOSED, IN_PROGRESS}` reachable, nothing else). Backend suite: 391 passed (up from 379). `alembic check` clean.
7. ~~Mobile~~ **Done.** `UserRead.is_admin` (new) exposes the flag from `GET /users/me`, purely as a UI hint — both admin routes still independently check `current_user.is_admin` server-side regardless of what the client believes. `User.isAdmin`/`UserModel` updated to parse it. New self-contained slice (deliberately not reusing the already-stale `Job` entity — see the Dual-Handshake mobile UI item below): `DisputedJob` entity, `AdminRepository`/`AdminRepositoryImpl`, `AdminRemoteDataSource`, `AdminDisputesScreen` (list, pull-to-refresh, empty/error states) and `AdminDisputeResolveScreen` (job summary, outcome picker via `SahayogSegmentedTabs`, required note, submit — honest error surfacing via `error is AppFailure`, matching this session's earlier error-masking fixes). Entry point: a new "Admin" `SettingsGroup` on `ProfileScreen`, shown only `if (user.isAdmin)`. Added a `DISPUTED` case to `SahayogStatusChip` (was previously falling through to the raw backend string). `test/admin_disputes_test.dart` (10 tests: list rendering, empty state, load-failure state, note-required validation, CLOSE/REOPEN outcome submission, honest vs. generic error surfacing, admin/non-admin `ProfileScreen` entry-point visibility). Mobile suite: 97 passed (up from 87), `flutter analyze` clean.

### Phase 2 — Job state machine: `CANCELLED`, edit, delete (backend done 2026-09-14; `EXPIRED` still open)

Grew beyond the original scope below after a brainstorm+pushback session
with the user (bug report: "no way to delete/edit/cancel a posted job").
Three genuinely different capabilities, deliberately not conflated:

1. ~~Add `CANCELLED`~~ **Done**, reachable from every pre-`COMPLETED` state (`DRAFT` through `IN_PROGRESS`) — wider than originally scoped (was pre-accept only). Free/reason-less before a bid is accepted; requires a reason once a provider is hired (they're owed an explanation for committed time). Never reachable from `COMPLETED` onward — that's dispute territory, not cancel's. New `POST /jobs/{id}/cancel`; `job_service.cancel_job()` + `CancelNotAllowedError`.
2. **New, not originally scoped: edit.** `PATCH /jobs/{id}`, any of title/description/category/price/location, legal only while `accepted_bid_id IS NULL` (mirrors "free to cancel" exactly — see `job_service.EDITABLE_STATUSES`/`is_editable()`/`assert_editable()`). Editing with any live `PENDING` bid notifies every bidder (new `JOB_EDITED` notification type) so they can withdraw or let it stand — leans on the bid-withdraw feature from earlier. `EditNotAllowedError`.
3. **New, not originally scoped: delete.** `DELETE /jobs/{id}`, `DRAFT`-only, real hard delete (the only lifecycle exit that actually removes the row) — legitimate because nothing else has any stake in a job that was never published. Cleans up any `JobAttachment` rows first (a draft can already carry attachments — no status check ever gated upload) to avoid an FK violation; the object-storage bytes are left to the existing lifecycle-expiry policy rather than actively deleted.
4. Pre-accept cancel cascades every `PENDING` bid to `REJECTED` and notifies each bidder (new `bid_service.reject_all_pending_bids_for_cancelled_job()`, mirrors `accept_bid`'s existing cascade to losing bids) — new `JOB_CANCELLED` notification type, reused for both the pre-accept (every bidder) and post-accept (the hired provider, with the reason) cases.
5. Migration `d1e81faf8b14`: `CANCELLED` + `JOB_CANCELLED`/`JOB_EDITED` enum values, `Job.cancelled_at`/`cancellation_reason` (nullable, only set together).
6. `EXPIRED` — **still not done**, unrelated to this unit, see the original scoping directly below.
7. Mobile — **not started**, next unit. See Next Up.
8. ~~Tests~~ **Done**: `tests/test_job_cancel_edit_delete.py` (22 new — ownership, state-boundary, cascade/notification, 404s for all three routes) plus `tests/test_job_state_machine.py` extended for every new `CANCELLED` edge and its dead-end/not-reachable-post-completion behavior. Full suite: 379 passed (up from 357... which was already up from 338 earlier the same day). `alembic check` clean.

**Original scoping for `EXPIRED` (still applies, untouched by the above):**
`EXPIRED` needs a scheduler, which doesn't exist yet — smallest viable version is a periodic job (APScheduler in-process, or an external cron hitting a new internal `POST /jobs/sweep-expired` endpoint) that moves any `PUBLISHED`/`BIDS_RECEIVED` job past its target date with no accepted bid to `EXPIRED`. **Verified: `Job` has no target/needed-by date today** (only `created_at`/`updated_at`) — add one (e.g. `needed_by: Mapped[datetime.date | None]`) as a prerequisite migration before this step is meaningful; until then "expired" would have to mean something looser like "N days since publish with no accepted bid," which is a product decision, not a technical one. `EXPIRED` treated as a read-only terminal state in `SahayogStatusChip` once built.

### Phase 3 — Trust Badge / ID verification

Depends on Phase 0 (attachment pipeline) for the document upload itself,
and can reuse Phase 1b's `is_admin` gate and its admin UI shell (`ProfileScreen`'s Admin section, `AdminDisputesScreen`'s list/detail pattern).

1. New `IdentityVerification` table: `provider_id`, `document_attachment_id` (FK into the now-real attachment pipeline), `status` (`PENDING`/`APPROVED`/`REJECTED`), `reviewed_by`, `reviewed_at`.
2. `POST /users/me/verification` (provider uploads ID), admin-only `POST /verifications/{id}/review` — gated the same way as Phase 1b's routes (`current_user.is_admin`).
3. Expose a `trust_badge: bool` (or verification status) on `ParticipantRead`/provider-facing responses so seekers can see it, per `project-overview.md` §4's "seekers naturally prioritize verified workers" incentive.
4. Mobile: upload screen under Provider profile; badge indicator on provider-facing cards (`SahayogJobCard`/bid rows).

### Phase 4 — Auth: email/password → WhatsApp/Email OTP

Fully independent of Phases 0–3; can run in parallel. **Blocked on one
product decision before any code**: which OTP delivery vendor (WhatsApp
Business API, an SMS/OTP provider, or email-only OTP as a first cut)? Don't
guess this — pick it explicitly, since it drives the integration shape.

1. Decide vendor + scope (email-only OTP is the cheapest first cut and satisfies half of `project-overview.md` §4 on its own).
2. Add an `OtpCode` table (identifier, code hash, expires_at, consumed_at) + rate limiting on request.
3. New endpoints: `POST /auth/otp/request`, `POST /auth/otp/verify` — verify issues the same JWT shape `login` does today, so nothing downstream of auth changes.
4. Decide migration path for existing password-based accounts (keep password as a fallback, or cut over — affects test fixtures across ~23 backend test files).
5. Mobile: OTP entry screen replacing/supplementing `AuthScreen`.
6. Tests: OTP expiry, rate-limit, replay/reuse protection.

### Phase 5 — PostHog analytics pipeline

Fully independent, lowest risk, can run in parallel with anything above.

**Scope decision, 2026-09-22: broadened beyond the original spec.**
`project-overview.md` §6 only specified narrow funnel-friction signals
(`form_abandoned`, `search_zero_results`) plus two transactional events
(`bid_accepted`, `gig_completed`). The user confirmed 2026-09-22 this
should be **broadened to general feature-usage tracking** (which
screens/actions get used) so usage data can inform what to build next —
not just friction/conversion measurement. **Hosting decision, 2026-09-22:
PostHog Cloud** (not self-hosted) — no extra infra to run, revisit only if
a self-hosting need emerges later.

1. Mobile: add the PostHog Flutter SDK, fire UI events — both the
   original friction signals (`form_abandoned`, `search_zero_results`)
   and broader feature-usage events (see proposed event list below),
   relying on the SDK's built-in offline cache.
2. Backend: small `analytics_service.py` wrapping the PostHog server SDK;
   call it from `job_service`/`bid_service`/`payment_service` **after**
   the triggering DB transaction commits (`bid_accepted`, `gig_completed`,
   and the rest of the broadened list) — never before, to keep the
   pipeline as truthful as the data it reports on.
3. Config: PostHog Cloud project key via `Settings`, same env-var pattern
   as everything else in `config.py`.
4. **Still open**: the exact broadened event list (proposed, not yet
   agreed — see session discussion 2026-09-22) and a PII review of every
   payload — job addresses/phone numbers must never appear in an event,
   respecting `contact_service`'s existing privacy gating; only IDs
   (job/user) should travel, never the private fields those IDs point at.
   Not started — discussion only so far, no code written.

### Phase 6 — Ratings & reviews (backend + mobile done 2026-09-22)

**Not in `project-overview.md`'s original spec at all** — surfaced during
a 2026-09-22 feature-completeness review (`ui-context.md`'s "Known UI
Gaps" had flagged it as "the core marketplace trust primitive" as an
editorial note, not a confirmed requirement; the user confirmed
2026-09-22 it **is** needed for v1). Scoped down deliberately before
writing any code: client → provider only (no bidirectional rating —
nothing has asked for a provider rating a client), stars only, no written
comment (cuts a whole display/moderation/length-limit surface for a
feature that was only ever asked to be "viewable," not a reviews system),
one rating per job, no edit/delete once submitted, no dedicated reviews
list screen. Trust Badge (Phase 3) interaction still unbuilt/unaddressed —
that phase itself hasn't started.

1. **Backend.** New `Rating` table (`job_id` unique — one rating per job,
   `client_id`, `provider_id`, `stars`, `created_at`) — migration
   `b3f7a1c9d2e4`. `User.rating_sum`/`rating_count` are a cached running
   total, the exact relationship `CoinWallet.balance` already has to
   `CoinTransaction` in this codebase — reading a provider's rating never
   sums the whole `Rating` history; `User.rating_avg` is a Python
   `@property` computing `rating_sum/rating_count` at read time so it can
   never drift from stored rounding. Both columns are only ever written in
   the same transaction as the `Rating` insert that justifies them (see
   `app/services/rating_service.py`). New `POST /jobs/{id}/ratings`
   (client-only, only once `job.status == CLOSED`, 400 on a second rating
   for the same job, `stars` range-validated at the Pydantic boundary via
   `Field(ge=1, le=5)` rather than in the service). `ParticipantRead`
   gained `rating_avg`/`rating_count` — since every place a provider is
   already serialized (bid cards, chat header, job detail's
   `accepted_provider`) goes through this one schema, no new GET endpoint
   was needed for "the client can view the provider's rating." `JobRead`
   gained `rating_stars` (null until this job has been rated) so the
   client's own UI knows not to ask twice. `tests/test_ratings.py` (7
   tests) plus one pre-existing test in `test_chat_participants.py`
   updated for `ParticipantRead`'s new field set. Full suite: 434 passed
   (up from 427). `alembic check` clean — hit and fixed the same
   unique-constraint-vs-unique-index drift `e7db12d70e26` fixed once
   already (see that migration's own note) before `alembic check` passed.
2. **Mobile.** `Participant`/`ParticipantModel` gained `ratingAvg`/
   `ratingCount`; new shared `SahayogRatingBadge` ("★ 4.8 (12)", using
   `context.colors.coin` — the same amber slot the coin-reward icon
   already uses, not a new theme token) wired into `SahayogPersonLine`
   (covers the accepted-provider row on `RequestDetailsScreen`, the chat
   header, and the admin dispute screens for free — one shared widget, not
   a per-screen change) and into `_OfferTile`'s provider name on the bid
   list, which is the moment a client actually decides who to hire. New
   `JobLifecycleRepository.rateProvider(jobId, stars)` — deliberately
   returns `void`, not a `Job`, since the backend route returns just the
   rating row and every other action on this screen already works by
   invalidating `jobDetailProvider` and re-fetching rather than trusting a
   returned copy. New `_RateProviderAction` on `RequestDetailsScreen`,
   shown once `job.status == 'CLOSED'`: five tappable stars, submitting
   immediately on tap (same bare-one-tap spirit `_SettlementActions`
   already established for "Job done, I've paid") — becomes a read-only
   "You rated this provider" once `job.ratingStars` is set. 2 new widget
   tests in `test/settlement_test.dart`. Full suite: 148 passed (up from
   146), `flutter analyze` clean.
3. **Bug-fix pass, same day, after live user testing.** Two real issues
   reported against a running build:
   - **"Not Found" tapping a star.** Not a code bug — `backend-backend-1`
     (the Docker container the mobile dev build points at,
     `mobile/dev.json`'s `API_BASE_URL`) was still running the image built
     before this session's work, so `/jobs/{id}/ratings` genuinely didn't
     exist on the running server yet. This is the exact same recurring gap
     documented in the 2026-09-14 session note above — rebuilt
     (`docker compose up --build -d backend`) and confirmed the route (and
     `ParticipantRead`'s new fields) are live via `/openapi.json`. No
     production risk: a real deploy pipeline wouldn't have this staleness
     window, but local dev always needs a rebuild after a backend change.
   - **No rating shown at all when a provider has zero ratings, and no
     tenure/jobs-done signal anywhere** — reported against the "Offers to
     review" bid tile (`_OfferTile`), the exact moment a client is deciding
     whether to accept or counter-offer. `SahayogRatingBadge`'s
     hide-when-zero behavior (fine for the accepted-provider row, chat
     header) was wrong here: at the hiring decision, "we don't know yet"
     has to be said explicitly, not omitted. Added `User.jobs_completed_count`
     (migration `c4a2e8f1b6d3`) — a third cached counter alongside
     `rating_sum`/`rating_count`, incremented in
     `job_service.transition_job_status` the moment a job reaches `CLOSED`
     (the one choke point every CLOSED transition passes through, whether
     normal dual-handshake settlement or an admin's dispute `CLOSE` —
     verified both paths increment it exactly once, never double-counts
     since `CLOSED` has no outgoing transitions). `ParticipantRead` gained
     `jobs_completed_count` and `created_at` (harmless to expose, same as
     `avatar_url`). New `Participant.ratingLabel`/`jobsDoneLabel`/
     `tenureLabel` getters (domain layer, computed from the raw fields —
     `tenureLabel` buckets `createdAt` into "New on Sahayog" / "N months on
     Sahayog" / "N years on Sahayog", null-safe for the handful of
     locally-built `Participant`s that don't carry a `createdAt`). New
     `_ProviderStatsLine` on `_OfferTile` — replaces the old
     hide-when-zero badge with one always-visible line: "No ratings yet ·
     No jobs completed yet" through "4.8 (12) · 9 jobs done · 1 year on
     Sahayog". 2 new backend tests (`TestJobsCompletedCount`, covering both
     the normal-settlement and admin-dispute-CLOSE paths), 1 new backend
     field-set test update, 2 new mobile tests in `counter_offer_test.dart`
     (the exact reported scenario — an unrated provider's offer, and a
     rated/experienced one's). Full backend suite: 436 passed (up from
     434), `alembic check` clean. Full mobile suite: 149 passed (up from
     148), `flutter analyze` clean. Docker backend rebuilt again afterward
     so the running dev server actually serves all of this.

## Open Questions

Each blocks exactly one roadmap phase above — resolve before starting that
phase, not before starting any of the others:

1. ~~Phase 1 timeout-based auto-dispute vs. explicit-only~~ **Resolved 2026-09-14**: explicit-only, decided and built. No scheduler dependency introduced.
2. Phase 2: once a `needed_by` date exists on `Job` (see Phase 2 step 3), what's the actual expiry rule — expire exactly on that date, or some grace window after it?
3. ~~Phase 3/1b: what does "admin" mean in this system today~~ **Resolved and built 2026-09-14.** A single `is_admin: bool` on `User` (not a two-tier admin/superadmin — no basis yet for a second privilege level, e.g. no refund/gateway concept exists to justify one). See Phase 1b above. Still open for Phase 3: whether verification review reuses this same flag (current assumption, see Phase 3 above) or needs a separate reviewer concept once one exists.
4. Phase 4: OTP vendor choice (WhatsApp Business API vs. SMS provider vs. email-only first cut) — and whether password auth is kept as a fallback or fully replaced.
5. Phase 5: self-hosted PostHog vs. Cloud, and event-payload PII review.

## Architecture Decisions

- **`COMPLETED` vs `CLOSED` split** — "work finished" and "job over" are different facts; collapsing them let a job close before payment was confirmed. `CLOSED` is now the only terminal state, reached exclusively through payment confirmation. Kept gateway-ready (`PaymentMethod.GATEWAY` reserved) so a real processor later is a new value + confirmation source, not a lifecycle redesign.
- **Idempotency via unique constraints, not application checks** — coin awards (`CoinTransaction` partial unique index) and payment confirmation (`JobPayment.job_id` unique) both rely on a DB constraint plus catching the conflict, not a check-then-write, so concurrent retries can't double-credit or double-confirm.
- **No PostGIS** — lat/lng are plain floats; distance/ETA is Haversine in Python. Deferred until real usage volume justifies spatial indexing — additive on top of the current schema, not a rewrite, when that day comes.
- **No router split in the backend, no router package in the mobile app** — both are deliberate simplicity choices for the current project size, not oversights.
- **Attachment uploads are server-proxied, not presigned-direct-to-bucket** — the client sends bytes to the backend (`multipart/form-data`), which validates and forwards them to R2/S3. Simpler than a two-step "get an upload URL, then confirm" flow and matches a comment already present in the pre-Phase-0 code (`main.py`'s old `create_job_attachment` explicitly noted the real implementation should generate the key "after receiving the actual file"). Trade-off: attachment bytes now pass through backend bandwidth — acceptable at this project's scale (photos capped at `max_attachment_size_bytes`, 8 MB), revisit if that becomes a real cost/latency issue.
- **Cloudflare R2 over AWS S3** — see Roadmap → Phase 0 step 1. `storage_service.py` is written against the S3 API generically (via `boto3`), so switching to real S3 later is a config change (clear `OBJECT_STORAGE_ENDPOINT_URL`), not a rewrite.

## Session Notes

- 2026-09-24: Fixed a CI failure in GitHub Actions run `35954686681`,
  job `Backend (pytest)` (`107490374515`). Root cause was a Ruff
  `I001` import-order violation in `backend/app/main.py` introduced by
  newly added service imports. Applied the minimal fix by reordering the
  affected imports to Ruff's expected grouping/order (no logic changes),
  then re-ran backend checks (`ruff`, `mypy`, and targeted `pytest`) to
  confirm the pipeline-critical backend steps are green again.

- 2026-09-14 (earliest item this day): User reported "No internet
  connection. Check your network and try again." on login, despite the
  backend being up. Traced the real login/network path first rather than
  guessing (`ResilientHttpClient`, `AppFailure.offline`, `AppConfig.apiBaseUrl`)
  and confirmed the classification logic itself was correct — the actual
  cause was environmental, not a code bug. Two stacked issues: (1)
  `mobile/dev.json` (gitignored, per-machine — see `run_device.sh`'s own
  header comment, which already documented this exact failure mode) held a
  stale LAN IP from a previous network, unreachable from the phone; fixed
  by regenerating it with the Mac's current IP. (2) The Docker backend
  (`backend-backend-1`) turned out to be running a **10-day-stale image**
  (built 2026-09-04, confirmed via `docker ps` and by diffing
  `/openapi.json` against current `main.py` — missing routes going back
  through nearly this entire session's worth of work); rebuilt with
  `docker compose down` + `docker compose up --build` (stopping the
  conflicting native Homebrew Postgres on 5432 first, restarting it after,
  per the documented port-conflict gotcha). Neither issue was a code
  change — both were stale local dev state — but they blocked every
  feature built afterward this session from actually being reachable, so
  this rebuild step was repeated at the end of each later unit below
  whenever backend routes changed.

- 2026-09-14 (later still, final item): Built the location/maps feature end
  to end (backend + mobile) using Geoapify, per an explicit implementation
  plan reviewed with the user first. Key architectural decision, stated to
  the user directly rather than glossed over: a key embedded in a shipped
  mobile app (however it's supplied — dart-define, a gitignored local file)
  can always be extracted from the compiled binary or its network traffic;
  `.gitignore`/`.env` only keep a key out of *this repo*, a different and
  narrower protection. Given the user's single Geoapify key had to cover
  both map tiles (inherently client-facing — a slippy map requests tiles
  directly from the device) and address search/reverse-geocoding (real,
  metered quota, no reason to expose it), the split chosen was: proxy
  search/reverse-geocode through two new backend routes
  (`GET /geocode/autocomplete`, `GET /geocode/reverse` →
  `app/services/geocoding_service.py`, mirroring `storage_service.py`'s
  external-API-wrapper shape exactly) so that key never reaches mobile at
  all, and accept that the tile-loading key is mobile-facing by necessity —
  recommended the user create a second, tile-only, referrer/bundle-ID-
  restricted Geoapify key later to shrink that one's blast radius, since
  only one key was available this session. Real key values live only in
  `backend/.env` and `mobile/dev.json` (both pre-existing gitignored files,
  the same mechanism `API_BASE_URL` already used) — never in a tracked
  file; `docker-compose.yml` and `run_device.sh` reference the env var name
  only, `${GEOAPIFY_API_KEY:-}` and a shell-exported var respectively.
  Backend: new `SavedAddress` model/migration (`be9cca545f2e` — hand-
  trimmed after `alembic revision --autogenerate` also picked up dozens of
  unrelated drop statements for the PostGIS/tiger-geocoder Docker image's
  own lookup tables, not part of this project's schema), `GeocodeSuggestion`
  schema, `GET/POST /users/me/addresses` + `DELETE .../{id}` (capped at 15,
  inline in `main.py` — plain CRUD, no dedicated service file, matching how
  `/users/me/categories` is already handled). Mobile: new `location/`
  Clean-Architecture slice (`GeocodingRepository`/`SavedAddressRepository`
  + data/domain layers), `core/location_access.dart` wrapping `geolocator`
  with a typed `LocationAccessException` (kept separate from `AppFailure` —
  a device-capability failure, not a server response), `core/map_tiles.dart`
  (one shared tile-URL/attribution helper — Geoapify when configured, else
  OpenStreetMap unchanged, so `SahayogMapCard` keeps working with zero
  config), `LocationPickerScreen` (center-pin-on-map, debounced search with
  a stale-result guard via a generation counter, debounced reverse-geocode
  on pan, "use my current location", every failure path — permission
  denied/denied-forever/service-disabled/timeout/network — gets real UI),
  `SavedAddressesScreen`, and `location_source_sheet.dart`'s
  `showLocationSourceSheet()` (the one shared "search/pick on map vs. a
  saved address" entry point `CreateRequestScreen`, the new
  `EditRequestScreen`, and nothing else needs — kept as a single reusable
  helper rather than duplicated per screen). `ProfileScreen`'s "My
  location" now pushes the real picker instead of the old manual lat/lng
  dialog. New `geolocator` dependency (the only new package — GPS and
  permission checks are both built into it, so `permission_handler` wasn't
  added separately); Android gained `ACCESS_FINE_LOCATION`/
  `ACCESS_COARSE_LOCATION`, iOS gained `NSLocationWhenInUseUsageDescription`.
  `savedAddressesProvider` added to `session_reset.dart`'s account-scoped
  invalidation list per `code-standards.md`'s rule for new non-autoDispose
  `FutureProvider`s. Deliberately did not attempt pixel-level `flutter_map`
  drag-gesture widget tests (no existing precedent in this suite for
  pumping a map widget, and real network tile fetches inside a test run are
  a stability risk not worth taking) — backed instead by full backend test
  coverage (`tests/test_geocoding.py`, `tests/test_saved_addresses.py`) and
  mobile tests around everything that doesn't require rendering a live map
  (`test/saved_addresses_test.dart`, `FakeGeocodingRepository`/
  `FakeSavedAddressRepository` in `test/fakes.dart`); the interactive
  picker itself was verified by hand on a running build instead. One
  existing test needed updating for the same reason any UI-shape change
  does: `device_metrics_test.dart`'s keyboard-overflow regression guard
  targeted the old "Where are you working from?" manual dialog by name;
  retargeted to the new picker screen (its real successor), confirmed it
  still passes bounded (non-`pumpAndSettle`) pumps rather than risk an
  indefinite wait on a real tile fetch. Full verification: backend 414
  passed (up from 393), `alembic upgrade head` applied clean; mobile 121
  passed (up from 100 before this unit — includes the prior unit's 15 new
  tests), `flutter analyze` clean. Rebuilt the Docker backend afterward so
  the new routes are actually live (same step as the previous unit).

- 2026-09-14 (later still): Brought mobile UI up to parity with three
  backend-only capabilities — bid withdrawal, job delete/edit/cancel, and
  the Dual-Handshake settlement — per the three items this file already had
  written up in Next Up. Backend untouched throughout; existing patterns
  reused (Riverpod provider chain, `AppFailure`-honest error surfacing,
  confirm-dialog-then-`_run` shape already used by the provider lifecycle
  screen).
  - **Bid withdrawal**: `BidRepository.withdrawBid()` end to end; a
    "Withdraw offer" action (behind a confirm dialog) on the provider's
    "Waiting" tab in `provider_jobs_screen.dart`. `test/bid_withdraw_test.dart`
    (3 tests).
  - **Job delete/edit/cancel**: `JobRepository.editJob()/cancelJob()/deleteJob()`
    end to end. `request_details_screen.dart` gained a status-gated overflow
    menu (mirrors the backend's own `EDITABLE_STATUSES`/cancellable-state
    rules exactly, duplicated as mobile-side constants rather than fetched,
    since the backend already 400s if mobile's gate is ever wrong — the
    same "client-side gate is UX only, server re-checks" pattern used
    everywhere else in this app). New `EditRequestScreen` — deliberately
    *not* built on `CreateRequestScreen`'s guided Q&A flow, since that flow
    composes `description` from a category-specific question spec with no
    reverse mapping back from an already-posted job's freeform text; a
    plain form (description/amount/location) instead. Cancel's reason field
    is conditionally required, matching `job_service.cancel_job` exactly.
    Also fixed a real bug this surfaced: `my_requests_screen.dart`'s status
    tabs didn't include `CANCELLED` or `DISPUTED` at all, so either status
    would make a job silently vanish from every list — both now land in the
    "Finished" tab. `test/request_lifecycle_test.dart` (7 tests).
  - **Dual-Handshake settlement UI**: fixed two real pre-existing bugs this
    unit depended on first. (1) `Job.paymentConfirmed`/`JobModel` still
    parsed a `payment_confirmed` field the backend dropped back in Phase 1
    — always `false`, unused everywhere except a test fake. Replaced with
    `jobDoneConfirmed`/`paymentReceivedConfirmed`, matching `JobRead`'s
    actual current two-flag shape. (2) `EngagementStage.fromApi` had no
    case for `'DISPUTED'`, which `job_query_service._stage_for` has sent
    since Phase 1b — silently fell back to `offerSent`, which would have
    made a disputed job show up in the provider's "Waiting" tab as if it
    were a fresh offer. Added `JobLifecycleRepository.confirmJobDone()`
    (client) and `.raiseDispute()` (either party) end to end. Client side:
    new `_SettlementActions` on `request_details_screen.dart` — "Job done,
    I've paid" as a bare one-tap (no confirmation dialog, matching the
    decision already recorded in this file's Phase 1 section) once
    `COMPLETED`, plus "Raise a dispute" behind a confirm dialog. Provider
    side: `provider_jobs_screen.dart`'s existing "Payment received" flow
    now correctly reflects that confirming alone may not close the job
    (copy and button visibility keyed off `paymentReceivedConfirmed`), plus
    the same "Raise a dispute" action. Both screens' `_WhatHappensNext`-
    style copy updated for the two-sided-wait and `DISPUTED` states;
    `JobProgressIndicator` explicitly skipped for `DISPUTED`/`CANCELLED` on
    both screens rather than fixed to understand them, since the rail only
    ever meant to model the four-step happy path.
  - **Deliberate scope decision**: did not wire a new `GET /jobs/{id}/payment`
    fetch into either screen, despite that being how this file's Next Up
    entry described the remaining gap. `JobRead` already returns
    `job_done_confirmed`/`payment_received_confirmed` directly on every job
    fetch — everything both screens need to know "who has confirmed" — so
    a second network call would have been redundant for what the UI
    actually needed. `JobLifecycleRepository.getPayment()` (payment
    method/amount/timestamps) is left wired but still uncalled by any
    screen; revisit if a screen ever needs to show *how* a job was paid
    (e.g. the method), not just whether both sides confirmed.
  - `test/settlement_test.dart` (5 tests) plus 2 new tests added to the
    existing `test/provider_job_lifecycle_test.dart`, and its 2
    already-passing tests updated: they asserted the provider's
    confirmation alone closes a job, which was the *old*, pre-Phase-1
    single-sided model this session's own bugfix (1) proves is no longer
    true — updated to simulate the client's side as already confirmed
    (`FakeJobLifecycleRepository(clientAlreadyConfirmed: true)`) so they
    still test what they were written to test (idempotency, full happy
    path) without asserting a fact that's no longer accurate.
  - Full verification: `flutter analyze` clean throughout; `flutter test`
    115 passed (up from 100 at the start of this unit), zero regressions in
    any pre-existing test. Backend untouched — no backend test run needed,
    confirmed via `git status` that nothing under `backend/` changed.

- 2026-09-09: Filled in `architecture.md`, `code-standards.md`,
  `ui-context.md`, `ai-workflow-rules.md`, and this file, originally
  drafted from two external reference docs (a backend/mobile architecture
  report and a UI design-system reference) cross-checked directly against
  the live code — found the code had already moved past that architecture
  report's own snapshot in one place: the `CLOSED` payment-confirmation
  state. The product-vision conflicts vs. `project-overview.md` were
  surfaced, not resolved — see Roadmap below for the decision made since.
- 2026-09-09 (same day, later): Implemented Phase 0's backend half — real
  R2/S3 attachment upload pipeline (`storage_service.py`, reworked
  `POST /jobs/{id}/attachments` to a real multipart upload, `moto`-backed
  tests). Full backend suite green (302 passed). **Next unit**: the mobile
  half of Phase 0 (image_picker + updated `JobAttachmentRemoteDataSource`
  contract + wiring `createAttachment()` into an actual screen) — deliberately
  left as a separate unit per `ai-workflow-rules.md`'s UI/backend split, and
  because it needs a real bucket + credentials to test against, which this
  session doesn't have. Also still open: provisioning an actual R2 bucket
  and setting its 30-day lifecycle rule (Phase 0 step 3) — can't be done
  from this repo.
- 2026-09-12: The two external reference docs (`referencearchitecture.md`,
  `referenceui.md`) were retired — every fact from them still current and
  relevant was folded directly into `architecture.md` and `ui-context.md`
  (repo layout, full data model/services/API tables, mobile feature-slice
  table, known-limitations list, full component inventory, no-invented-data
  table, lifecycle rules, tests, local dev gotchas), and the durable dev-setup
  commands + collaboration/ownership-split convention were folded into
  `ai-workflow-rules.md`. `context/` is now the sole, self-contained
  architectural reference for this project — nothing in it points outside
  the folder. Any future architecture/UI change should be written directly
  into these files, not into a new external doc.
- 2026-09-12 (same day, later): Worked the two unblocked backend items from
  Next Up. **`Message.read_at`**: turned out to be a documentation error,
  not a real gap — `chat_service.py` already fully implements read-receipt
  tracking (`mark_conversation_read()`, `unread_message_count()`), exposed
  via `MessageRead.read_at` and called from `GET /conversations/{id}/messages`.
  The "unreachable" claim was carried forward from the old external
  reference doc without re-verifying against this specific file; corrected
  in `architecture.md`. **`Bid.WITHDRAWN`**: user decided to build it
  (mobile's status-chip display support for `WITHDRAWN` already existed,
  making this a completion rather than new scope). Added
  `bid_service.withdraw_bid()` (provider-only, own pending bid, idempotent,
  mirrors `reject_bid()`'s shape), route `POST /jobs/{id}/bids/{bid_id}/withdraw`,
  a new `OFFER_WITHDRAWN` notification type + migration
  (`9ae1561fcd9b`), and 8 new tests in `test_bid_negotiation.py`. Full
  backend suite green (310 passed, up from 302). Backend-only — see Next Up
  for the matching mobile UI work.
- 2026-09-12 (same day, later still): Pinned `backend/requirements.txt` —
  full `pip freeze` output (direct dependencies annotated with a one-line
  reason each, transitive dependencies in their own block), regenerated
  from the venv that was passing all 310 tests. Verified for real, not just
  written: installed into a brand-new throwaway virtualenv from a clean
  clone of this file alone, then ran the full suite there — 310 passed.
  Closes `architecture.md` → Known Limitations' former #2.
- 2026-09-12 (same day, later still): Added `alembic upgrade head` as a CI
  step (`.github/workflows/ci.yml`), between dependency install and pytest.
  Verified for real: simulated CI's fresh-database condition locally
  (a brand-new empty Postgres database, not the persistent dev one) and
  confirmed all 17 migrations apply cleanly in order. While verifying, also
  ran the stricter `alembic check` out of curiosity — it failed, catching a
  real pre-existing model/migration drift on `Conversation.job_id` and
  `JobPayment.job_id` (see `architecture.md` → Known Limitations #4).
  Deliberately did not fix it in this unit — it's new scope beyond what was
  asked ("add alembic upgrade head to CI"), and fixing it means choosing
  between two different resolutions (migrate the DB shape to match the
  model, or the model to match the DB) which deserves its own unit. Left in
  Next Up. Closes `architecture.md` → Known Limitations' former #1.
- 2026-09-12 (same day, final item): Verified the Docker path end to end —
  the last unblocked backend item. Found a `docker compose` stack already
  running (`backend-backend-1`/`backend-db-1`, healthy for 46 hours,
  predating this session and not started by me), which directly
  contradicted the "never actually run" claim this file and
  `architecture.md` carried forward from the old external reference doc.
  Per user's decision, tore it down (`docker compose down -v`, including
  its volume — it was stale, built before today's bid-withdraw/migration
  work), stopped the local native Postgres to free port 5432 (both bind
  the same port, same credentials — a real footgun if left running
  simultaneously, now documented in `ai-workflow-rules.md`), then
  `docker compose up --build` from a clean state. Confirmed for real, not
  by reading: `start.sh` ran all 17 migrations including today's
  `9ae1561fcd9b` inside the container, then a live round trip — register →
  create job → publish → submit bid → withdraw bid (200, `WITHDRAWN`) —
  plus the attachment-upload path returning the correct `503` when object
  storage isn't configured, exactly matching local behavior. Tore the
  stack down afterward and restarted the local native Postgres; full suite
  still green there (310 passed) — nothing left in a different state than
  before. Removed the false "unverified"/"no Docker on this machine"
  claims from `architecture.md` and `ai-workflow-rules.md` and replaced
  them with the port-conflict warning as a real, documented gotcha. This
  closes every item that was on the "unblocked backend tasks" list at the
  start of this stretch of work: `Message.read_at` (was a doc error),
  `Bid.WITHDRAWN` (built), `requirements.txt` pinning (done), CI migration
  validation (done), and the Docker path (verified). The one thing this
  work surfaced but didn't fix — the `Conversation.job_id`/`JobPayment.job_id`
  drift — is the only carryover into Next Up.
- 2026-09-13: Fixed the `Conversation.job_id`/`JobPayment.job_id` drift.
  Root-caused it precisely before touching anything: ran a live SQLAlchemy
  DDL-compile check (`Column(unique=True)` alone vs `Column(unique=True,
  index=True)`) and confirmed the *models* were already correct —
  `unique=True, index=True` is what produces one true unique index, which
  is what both columns declare. The drift was entirely in how the original
  migrations (`b3d4e5f6a7b8`, `a9f3c1d7b204`) were hand-written: each split
  the single intended unique index into a separate named
  `UniqueConstraint` + a plain non-unique index instead. (Briefly went the
  wrong direction first — edited `models.py` to drop `index=True`, thinking
  that matched the codebase's `storage_key`/`user_id` pattern, before the
  DDL-compile check showed that pattern uses bare `unique=True` for a
  *plain* unique constraint, not an index, which would have made the model
  match the *old, wrong* DB shape. Reverted before running the migration —
  `git diff app/models.py` confirmed zero net change to that file.) New
  migration `e7db12d70e26` drops each old constraint + index pair and
  replaces both with one true unique index, same names, fully reversible
  (downgrade tested via `test_the_chain_can_be_stepped_back_and_forward_again`).
  `alembic check` now exits 0 ("No new upgrade operations detected"),
  confirmed on the real dev database, not just reasoned about. Updated
  `tests/test_migrations.py`'s invariant-index test, which had been
  asserting the *old* wrong shape (`uq_job_payments_job_id` as a unique
  constraint) — now asserts a true unique index on both `job_payments` and
  `conversations` (previously only checked the former). Full suite: 310
  passed, same count as before (existing test edited, not a new one).
  Surfaced but did not act on a follow-on idea: add `alembic check` itself
  as a CI step now that it's clean, to catch this class of drift
  automatically going forward — left as a suggestion in Next Up, not
  implemented, since it wasn't what was asked.
- 2026-09-14: Built Phase 1's backend half — the Cash/QR Dual-Handshake
  payment settlement. Brainstormed with the user first and locked in three
  decisions before writing code: defer provider-side evidence upload (no
  admin view exists to review it yet), ship `DISPUTED` as a genuine dead
  end this pass (no admin/superadmin role — user's call, after discussing
  that a single `is_admin` flag would be the right shape *when* it's
  built, not now), client's "Job Done" mirrors the provider's existing
  bare one-tap action exactly. `JobPayment.confirmed_at`/`confirmed_by_user_id`
  (single, provider-only) became `client_confirmed_at`/`provider_confirmed_at`
  (both independent, nullable) — `confirmed_by_user_id` dropped entirely
  since the confirmer's identity is always derivable from the job.
  `payment_service.confirm_job_done()`/`confirm_payment()` are the two
  idempotent halves; `_maybe_close()` performs `COMPLETED → CLOSED` only
  once both are set. New `JobStatus.DISPUTED`, new endpoints
  (`POST /jobs/{id}/payments/confirm-job-done`, `POST /jobs/{id}/disputes`),
  two new notification types. Migration `541cd57da822` — real downgrade
  path, backfill logic for pre-existing rows (none existed in this dev DB).
  Hit one real bug mid-way: forgot a dangling `confirmed_by: relationship()`
  still pointing at the column I'd just dropped, which broke SQLAlchemy's
  *entire* mapper configuration (291 of 302 tests failed, not just the
  payment ones) — diagnosed from the actual traceback
  (`NoForeignKeysError`) rather than guessing, fixed by removing the
  now-dangling relationship, back to a clean fix in one step. Rewrote
  `tests/test_payment_closure.py` fully (order-independence, both-sides
  idempotency, a new `TestDisputes` class) and updated five other test
  files whose fixtures assumed the old single-sided flow. Full suite: 338
  passed (up from 310). `alembic check` clean. Mobile is next — see Next
  Up — deliberately split into its own unit, same pattern as Phase 0.
- 2026-09-14 (same day, later): User reported "job has been taken" showing
  when a provider tries to take a freshly-posted job immediately. Live
  curl repro against the real backend ruled out a backend regression —
  single accept, same-provider double-tap, and a genuine two-provider
  conflict all behaved exactly right (idempotent, correct 409, exact
  detail message "This job has already been taken"). Root cause was
  mobile-side: both `provider_home_screen.dart`'s and
  `provider_job_detail_screen.dart`'s `_takeJob()` had a `catch (error)`
  block that unconditionally showed "someone else took it" for **any**
  failure — a network blip, a 500, anything — never actually checking what
  the error was. A test even encoded this as expected behavior
  (`counter_offer_test.dart`, ironically named "...fails honestly") by
  injecting a generic `AppFailure.unknown()` and asserting the fabricated
  conflict message. Fixed both call sites to show `error.message` when
  it's an `AppFailure` (already correct for a real conflict — the
  backend's own detail *is* "This job has already been taken" — and
  honest for everything else), fixed the test to use a properly-shaped
  409 for the conflict case and added a new test asserting a generic
  failure is *not* misreported as a conflict. Full verification both
  sides: backend 338 passed (unchanged — no backend code touched), mobile
  76 passed (was 75) with `flutter analyze` clean, plus the three live
  curl scenarios re-confirmed against a real running server.
- 2026-09-14 (same day, later): User reported the provider-onboarding
  "What work do you do?" screen — "Save and continue" always shows
  "unable to save," and "I'll choose later" appears to do nothing.
  Investigated thoroughly before touching code: live-tested
  `PUT /users/me/categories` against a real running backend across six
  scenarios (single select, multi-select, repeat/idempotent call, empty
  selection) — all correct. Read through the full mobile call chain
  (datasource, repository, provider wiring, category ID parsing, the
  onboarding role-gate vs. the actual registration payload, `AuthGate`'s
  render states, the `ResilientHttpClient`/`SessionAwareHttpClient`
  layers) — found no defect in any of it. Found the actual bug in
  `provider_services_screen.dart`'s `_save()`: the exact same
  error-masking anti-pattern just fixed in the "take job" flow — a bare
  `catch (error)` that always shows the hardcoded "Unable to save your
  services. Please try again." regardless of what actually failed. Fixed
  it the same way: show `error.message` when it's an `AppFailure`. Added
  `failure` injection to `FakeProviderCategoryRepository` (didn't exist
  before) and a new `test/provider_services_test.dart` (4 tests: a real
  rejection shown honestly, an unrelated failure not mislabeled, a
  successful save calling `onDone`, and — specifically targeting the
  second reported symptom — "I'll choose later" calling `onDone` cleanly
  with no save attempt). That last test passing is real evidence the
  "does nothing" complaint isn't a code defect in this screen's own
  wiring, at least not one a widget test can see; **this symptom is not
  fully explained** — most likely candidates are it actually being tied to
  the same failure as "Save and continue" (once the honest error message
  is seen on a retest, the true cause — permissions, network, something
  else — will be visible for the first time, which may explain both
  symptoms at once), or a device/timing issue outside what static
  analysis and widget tests can catch. Full verification: mobile 80
  passed (was 76), `flutter analyze` clean; backend 338 passed
  (unchanged, no backend code touched this round, already re-verified
  live).
- 2026-09-14 (same day, final item): Swept and fixed every remaining
  instance of the error-masking anti-pattern found while investigating the
  two bugs above. Five more files had it: `chat_screen.dart` (sending a
  message), `rewards_screen.dart` (redeeming), `provider_jobs_screen.dart`
  (two spots — the shared lifecycle-action runner, and opening chat),
  `review_request_screen.dart` (posting a job), `profile_screen.dart`
  (updating the avatar) — 6 catch blocks total across 5 files. Same fix
  everywhere: show `error.message` when it's an `AppFailure`, keep a
  generic fallback only for genuinely non-`AppFailure` errors. Added
  `failure` injection points to five fakes that didn't have one
  (`FakeRewardRepository`, `FakeChatRepository`, `FakeJobLifecycleRepository`,
  `FakeJobRepository`, `FakeUserRepository`) and a regression test for
  each fix, reusing existing test files where coverage already existed
  (`wallet_rewards_test.dart`, `chat_header_test.dart`,
  `provider_job_lifecycle_test.dart`) and writing two new ones for the two
  screens with none (`review_request_test.dart`, `profile_avatar_test.dart`).
  Deliberately skipped a dedicated test for `provider_jobs_screen.dart`'s
  second catch block (opening chat) — lower-value than the lifecycle
  actions, already covered by `flutter analyze`, and the fix is the exact
  same one-line pattern verified everywhere else. Final sweep confirmed
  zero remaining instances of `catch (error)` without an `error is
  AppFailure` check anywhere in `lib/presentation/`. Full verification:
  mobile 87 passed (was 80), `flutter analyze` clean; backend 338 passed
  (untouched).
- 2026-09-14 (same day, final item): User reported a real gap — no way to
  delete, edit, or cancel a posted job. Brainstormed with the user first
  rather than assuming (they explicitly asked for pushback): pointed out
  their own request self-contradicted across two answers (cancel allowed
  post-accept vs. "no edit or cancel" once price is agreed, and accepting
  a bid *is* agreeing on price) — asked directly rather than guessing,
  resolved to: cancel *is* allowed post-accept, with a required reason.
  Pushed back on conflating "delete" and "cancel" — argued hard delete
  should be narrowly `DRAFT`-only (nothing and no one else has a stake in
  a never-published job), everything else a real `CANCELLED` state
  transition that notifies whoever's affected. Built all three: delete
  (`DELETE /jobs/{id}`, cleans up any attachments first — a draft can
  already carry them, the upload endpoint never checked job status — to
  avoid an FK violation), edit (`PATCH /jobs/{id}`, pre-accept only,
  notifies live bidders via new `JOB_EDITED`), cancel (`POST
  /jobs/{id}/cancel`, any pre-`COMPLETED` state, free pre-accept +
  cascades pending bids to `REJECTED` via new
  `bid_service.reject_all_pending_bids_for_cancelled_job()`, reasoned
  post-accept + notifies the hired provider, new `JOB_CANCELLED`). New
  `JobStatus.CANCELLED` (terminal, wider than originally scoped — every
  pre-`COMPLETED` state, not just pre-accept). Migration `d1e81faf8b14`.
  22 new endpoint tests (`test_job_cancel_edit_delete.py`) plus
  `test_job_state_machine.py` extended for every new edge. Full suite:
  379 passed (up from 357), `alembic check` clean. Backend-only — mobile
  is next, see Next Up.
- 2026-09-14 (same day, later still): User asked "how do i approach admin
  work," reopening the admin/dispute-resolution unit explicitly deferred
  earlier this session. Built the backend end to end, same rigor as every
  other unit today: `User.is_admin: bool`, `DisputeResolution{CLOSE,REOPEN}`
  enum, four new `Job` columns recording how/why/when/by-whom a dispute was
  resolved, `payment_service.resolve_dispute()`, and two new admin-only
  routes (`GET /admin/disputed-jobs`, `POST /jobs/{id}/disputes/resolve`).
  `job_service.ALLOWED_TRANSITIONS[DISPUTED]` changed from `frozenset()` to
  `{CLOSED, IN_PROGRESS}` — the first and only genuine dead end in this
  codebase to become resolvable. Hit one real bug mid-way: the first cut of
  the migration followed this codebase's usual backfill-then-drop
  `server_default` pattern (matching `messages.is_system`'s precedent),
  which broke `test_db_constraints.py`'s raw-SQL inserts with a
  `NotNullViolation` the moment the default was dropped. Reasoned through
  why a privilege flag is different from an ordinary column — it should
  fail *closed*, not open, if some insert path ever forgets to set it —
  downgraded the migration, made the default permanent in both
  `models.py` and the migration file, re-applied, confirmed `alembic
  check` clean and the previously-failing tests green with no test-file
  changes needed. Wrote `tests/test_admin_disputes.py` (12 new tests) by
  first reading the actual route/service code for exact request/response
  shapes rather than assuming — caught two of my own test bugs this way
  (checking `/jobs/{id}/payment` as the admin instead of the job's own
  client, which is 403 for a non-party not 404) before they ever became
  false failures. Updated `architecture.md` (data model, services table,
  API surface, invariants, known limitations, vision-vs-build) and this
  file's Phase 1b section throughout, removing every stale "dead end"/"no
  admin tooling" claim now made false by this unit. Full suite: 391
  passed (up from 379), `alembic check` clean. Backend-only — no admin UI
  exists on mobile yet, see Next Up.
- 2026-09-14 (same day, later still): User asked to work the "admin UI"
  open item left from the previous unit. Asked one clarifying question
  first — reach the admin screens as a gated tab inside the existing
  Flutter app, or build a separate standalone admin tool — since it
  decided everything downstream; user chose the in-app route. Added
  `UserRead.is_admin` (backend, no migration needed — the column already
  existed, this only exposed it) and threaded it through to mobile
  (`User.isAdmin`, `UserModel.fromJson`) as a pure UI hint: it decides
  whether `ProfileScreen` shows an "Admin" entry point, never a grant by
  itself, since both admin routes already independently re-check
  `is_admin` server-side. Built a self-contained new slice rather than
  retrofitting the already-known-stale `Job`/`JobModel` (which still
  parses a `payment_confirmed` field the backend dropped — a separate,
  already-tracked gap, not touched here): `DisputedJob` entity,
  `AdminRepository`/`AdminRepositoryImpl`/`AdminRemoteDataSource`,
  `AdminDisputesScreen` (list, pull-to-refresh, empty/error states) and
  `AdminDisputeResolveScreen` (job summary, `SahayogSegmentedTabs` outcome
  picker, required note field, submit — errors shown via
  `error is AppFailure ? error.message : ...`, the same honest-surfacing
  pattern fixed everywhere else this session). Added a `DISPUTED` case to
  `SahayogStatusChip` (previously fell through to the raw backend string).
  Hit one real test-infrastructure bug while writing
  `test/admin_disputes_test.dart`: a plain `ListView(children: [...])`
  still lazily builds only what's near the viewport (same as
  `.builder`), so `tester.ensureVisible()` couldn't find the submit
  button — it requires the element to already exist. Fixed by switching to
  `tester.scrollUntilVisible()`, which then hit a second bug
  (`find.byType(Scrollable)` matched more than one — the multi-line note
  field's own internal `EditableText` scrollable, not just the screen's
  outer `ListView`) — fixed by scoping to `.first`. 10 new tests: list
  rendering, empty state, load-failure state, note-required validation,
  CLOSE/REOPEN outcome submission, honest vs. generic error surfacing, and
  admin/non-admin visibility of `ProfileScreen`'s new entry point. Also
  added 2 backend tests (`test_users_me.py`) confirming `is_admin`
  defaults to false and reflects a directly-set database value. Full
  verification: backend 393 passed (up from 391), mobile 97 passed (up
  from 87), `flutter analyze` clean, `alembic check` clean. Updated
  `architecture.md` (mobile feature-slice table, Known Limitations, Auth
  and Access Model, Vision vs. current build) and this file's Phase 1b
  section to reflect mobile now being done, not just backend.

- 2026-09-23: Three UI/UX gaps the user identified by hand, all mobile-only
  (backend untouched, no rebuild needed):
  1. **A hired provider could never see the client's pinned job location.**
     `SahayogMapCard` only ever rendered on `ProviderJobDetailScreen` — the
     pre-hire browsing screen — never on `ProviderJobsScreen`'s
     `_EngagementCard` (the "My Jobs" view for a job the provider actually
     has). Added the same map-with-distance-caption block there, gated on
     `isMine` (hired onward) and the job carrying coordinates, reusing
     `jobRouteProvider` exactly as the browsing screen already does. New
     test: `provider_job_lifecycle_test.dart` — "a hired job shows the
     client's pinned location on a map".
  2. **Removed the Facebook/Apple placeholder buttons** (`SocialLoginButtons`)
     per the scope decision already recorded above — Google is now the
     only option, one full-width outlined button ("Continue with Google")
     rather than a small centered circle, so it reads as deliberate rather
     than a row missing two entries. `auth_screen_test.dart`'s existing
     `find.text('G')` tap still resolves — the letter is still there, now
     alongside the full label.
  3. **Redesigned `RoleSelectionScreen`** from two small list-style cards
     to two big tiles that split the remaining screen height, each with
     its own accent color so the two paths read as genuinely different at
     a glance: brand sage for "I Need a Service", the existing coin/amber
     token for "I'm a Service Provider" (money-adjacent, not a new color).
     Hit a real overflow bug while building it — the tile's original
     content (60px icon, `headlineSmall` title) didn't fit inside a
     `flutter test` run's default 600pt-tall surface, and the same
     overflow was silently breaking several *unrelated* widget tests
     (`auth_screen_test.dart`'s Google sign-in tests, `lifecycle_test.dart`,
     `counter_offer_test.dart`) that happen to pump through this screen —
     fixed by tightening the tile's sizing (44px icon, `titleMedium`,
     `bodySmall` description capped at 2 lines), which cleared all of
     them at once.
  Full mobile suite: 150 passed (up from 149 — one new test above, the
  rating-feature suite from the previous session note was already
  included in that count), `flutter analyze` clean.

- 2026-09-23 (later, same day): The user picked three more items off the
  Mobile/UI track to close out in one pass — items 1, 3, 4 from that list.
  Backend untouched throughout.
  1. **Code simplification — `request_details_screen.dart`.** The
     165-line `build()` method extracted into three new widget classes:
     `_JobHeaderRow` (category icon/label + title + status chip),
     `_PriceSection` (price block + the "you originally offered" note),
     and `_StatusCard` (the progress rail + `_WhatHappensNext` +
     accepted-provider row + settlement/rating actions + chat row — the
     single biggest chunk, already mostly composed of widgets this file
     had already extracted in earlier units). `build()` is now ~52 lines,
     a thin orchestration method. Deliberately left the description and
     location sections inline (7–11 lines each) — extracting those would
     have added more class-declaration ceremony than they'd save, the
     same "no unrequested abstraction" call this file's own earlier
     extractions already made. Behavior-preserving refactor only, no
     visual or functional change — verified by the full existing test
     suite passing unmodified.
  2. **Request-flow draft persistence.** `CreateRequestScreen` now saves
     everything typed — per-question answers, notes, offered amount,
     location, and the current step — to `shared_preferences` (already a
     project dependency, used the same way `ThemeModeController` already
     does: direct `SharedPreferences.getInstance()` calls, storage errors
     swallowed as non-fatal since a draft that can't be read is no worse
     than no draft). Keyed by category slug alone
     (`requestDraftKey(categorySlug)`, a new top-level function shared
     with `ReviewRequestScreen`) — not by parentSlug, since a category's
     own form spec is what determines its questions and a slug is
     expected to stay stable regardless of which parent it was reached
     through. Saved on every meaningful change (controller listeners on
     every text field, plus explicit calls from step transitions, choice
     selection, and setting a location) rather than only in `dispose()` —
     `dispose()` never fires when the app is merely backgrounded, which
     is exactly the case this item was filed for. Restored on
     `initState()`, landing back on the exact step via
     `_pageController.jumpToPage()` rather than re-walking the flow.
     Cleared by `ReviewRequestScreen._post()` on a successful post (not
     on failure) — deliberately NOT saved-on-dispose in
     `CreateRequestScreen`, since `dispose()` fires as a side effect of
     `ReviewRequestScreen`'s own success-path `popUntil`, and a
     dispose-time save there would have raced the explicit clear and
     silently resurrected an already-submitted draft; continuous saving
     made a dispose-time save unnecessary anyway. New
     `test/create_request_draft_test.dart` (3 tests: a draft survives
     leaving and re-entering the screen, a different category never sees
     another category's draft, posting successfully clears the saved
     draft) — required `SharedPreferences.setMockInitialValues({})`,
     which no test in this suite had needed before.
  3. **Refresh-on-app-resume.** `SahayogApp` (`main.dart`) converted from
     `ConsumerWidget` to `ConsumerStatefulWidget` carrying an
     `AppLifecycleListener` (over `WidgetsBindingObserver` — no manual
     add/removeObserver bookkeeping) whose `onResume` re-invalidates every
     remote-data provider. Rather than duplicate that list,
     `session_reset.dart`'s existing `resetSessionScopedProviders` — until
     now the only place this exhaustive list lived — was split into the
     new `refreshDataProviders` (jobs, offers, chat, notifications,
     wallet, location; everything except auth state) plus the two
     `isLoggedInProvider`/`currentUserProvider` invalidations specific to
     an actual login/logout. `resetSessionScopedProviders` now just calls
     both, unchanged in effect. The resume hook calls `refreshDataProviders`
     alone — invalidating auth state on every app-foreground would be
     wrong, not just redundant. New `test/app_resume_test.dart`: pumps a
     real authenticated `SahayogApp`, drives
     `tester.binding.handleAppLifecycleStateChanged` through
     `inactive → resumed` (the shortest transition pair
     `AppLifecycleListener` accepts — `resumed` reachable only from
     `inactive`/`detached`/null, confirmed by hitting its internal
     assertion first), and confirms the job feed issues a second HTTP
     request afterward.
  Full mobile suite: 154 passed (up from 150), `flutter analyze` clean.

- 2026-09-23 (later, same day): A full UI/UX pass — the user asked for an
  audit of "what needs to be added, removed, or redesigned" across the
  whole app first (screen-by-screen review: theme system, navigation,
  home/discovery, chat, wallet, notifications, profile, auth, request
  flow — most of it already solid: consistent tokens, real empty/error/
  loading states, accessible nav labels, honest error messages instead of
  guessed ones). Full punch list given to the user; they picked three
  items to fix immediately:
  1. **`AuthGate`'s loading/error states used a bare `Scaffold`**, not
     `SahayogScaffold` — skipping the themed background and status-bar
     treatment on the one screen every single app launch passes through
     (splash → here, while the stored session is checked). Invisible in
     light mode, a visible flash of the wrong background in dark mode.
     Fixed all four branches (loading + error, both `AuthGate` and its
     inner `_RoleGate`).
  2. **The splash screen's three loading dots never moved** for the full
     ~2 second minimum display — read as frozen, not loading. `_SplashDots`
     converted from `StatelessWidget` to a `SingleTickerProviderStateMixin`
     with one repeating `AnimationController` driving a staggered
     opacity pulse per dot (phases 0.0/0.15/0.3), a wave passing
     left-to-right rather than three dots blinking in unison.
  3. **Three dead settings entries removed**: "Help / Report a Problem",
     "Privacy Policy", "Terms & Conditions" on `ProfileScreen` every tap
     just showed "isn't available yet" — a settings row that does
     nothing reads as broken, not upcoming, so the whole "Support"
     section was removed until there's real content to link to (same
     "don't fake features" call already made for the Facebook/Apple
     buttons). On `AuthScreen`'s registration form, the "Terms &
     Conditions"/"Privacy Policy" mentions inside the required consent
     checkbox are a different case — that checkbox genuinely gates
     registration and had to stay — so only the fake tap targets came
     out (`GestureDetector` → plain styled `Text.rich`, `_showComingSoon`
     deleted as now-unused) while the consent requirement itself is
     untouched.
  No new tests: all three are either pure visual fixes (AuthGate,
  splash) or dead-code removal with nothing left to cover. Full mobile
  suite: 154 passed (unchanged — same count, still green), `flutter
  analyze` clean.
  **Still open from the same audit, not done this pass**: a real photo
  picker for the profile avatar (currently a raw URL field — deliberate,
  no object-storage pipeline for avatars yet), a reward-redemption
  confirmation. (Logout confirmation — see below — was picked up later
  the same day.)

- 2026-09-23 (later, same day): **Forgot-password, backend + mobile done.**
  The one item from the UI audit flagged as a real functional gap rather
  than polish — no password-reset flow existed anywhere.
  1. **Backend.** New outbound-email capability: `app/services/
     email_service.py`, plain stdlib `smtplib` rather than a provider SDK
     — any SMTP-capable provider (Gmail for dev, SendGrid/SES/Mailgun's
     SMTP relay for production) works through the same `SMTP_HOST`/
     `SMTP_PORT`/`SMTP_USERNAME`/`SMTP_PASSWORD`/`SMTP_FROM_ADDRESS`
     settings, no new dependency, following the exact `_configured`
     property + clean-503-when-unset convention every other optional
     integration in this backend already uses (`geoapify_configured`,
     `object_storage_configured`, `google_signin_configured`). A code is
     emailed, not a link — this app has no deep-link/universal-link
     wiring anywhere (unlike Google Sign-In, which needed real URL-scheme
     setup), so a typed 6-digit code is the simplest thing that works
     identically on iOS and Android with zero platform config. New
     `PasswordResetCode` table (migration `d5b6f3a9c1e7`) — deliberately
     its own table, not a JWT like `create_google_signup_token`: redeeming
     a code means the server has to look up "is this code, typed back by
     a person, still valid" with no token for the client to present, which
     a stateless JWT can't answer on its own. At most one live code per
     account (a new request deletes any prior unconsumed one), 15-minute
     expiry, capped at 5 wrong guesses before the whole code is spent
     (six digits is only 1,000,000 possibilities). New
     `app/services/password_reset_service.py`: `request_reset()` checks
     `email_configured` *before* looking the account up at all, so an
     unconfigured deployment 503s identically regardless of whether the
     address is registered — checking only inside the "account exists"
     branch would have leaked existence through the status code alone.
     Silently no-ops (still 200) for an unregistered email or a
     Google-only account (`hashed_password is None`) — same
     anti-enumeration shape. `confirm_reset()` raises the identical
     "That code is invalid or has expired" message regardless of which of
     no-account / no-code / expired / exhausted / wrong-guess it actually
     was. Two new routes: `POST /auth/password-reset/request` (always
     200 once past the configured-check), `POST /auth/password-reset/
     confirm` (returns a `TokenResponse` — same shape as `/login`/
     `/register`, so resetting a password logs the account straight in
     rather than requiring a second round trip). `new_password` is
     `Field(min_length=8)` at the Pydantic boundary — the mobile app
     already enforced this client-side but the backend never had, for any
     account-creation path, until this one. `tests/test_password_reset.py`
     (13 tests: real account gets a code, unregistered/Google-only email
     is silently skipped, unconfigured 503 identical for both, a new
     request invalidates the old code, successful reset both changes the
     password and returns a working token, wrong code / reused code /
     5-wrong-guesses-exhausts-it / no-outstanding-code / unknown-email all
     rejected the same way, short new password 422). Full suite: 449
     passed (up from 436), `alembic check` clean.
  2. **Mobile.** `AuthRepository` gained `requestPasswordReset(email)` and
     `confirmPasswordReset({email, code, newPassword})` (the latter saves
     the returned token, mirroring `login`/`register` exactly).
     New `ForgotPasswordScreen` — one screen, two steps toggled by local
     state rather than two routes: email → code sent → code + new
     password → resets and signs in via the same `resetSessionScopedProviders`
     + `pushReplacement(AuthGate)` pattern `AuthScreen._completeAuthSuccess`
     already uses. A new "Forgot password?" link on `AuthScreen`'s login
     tab only (hidden while registering, where it makes no sense) opens
     it pre-filled with whatever email was already typed. Hit a real
     pre-existing test-fragility issue along the way: three
     `auth_screen_test.dart` tests tapped the "Log in" button directly
     without scrolling to it first, which happened to work only because
     nothing on that screen was ever tall enough to push the button
     off a 600pt test viewport — adding the new link finally did. Fixed
     by adding `tester.ensureVisible(...)` before each tap, the same
     pattern this file's own other tests already used for
     `SocialLoginButtons`; not a regression these tests were protecting
     against, a latent gap in how they scrolled. New
     `test/forgot_password_test.dart` (7 tests: the link only shows on
     the login tab, the email step pre-fills, a successful request
     advances to the code step, a failed request shows the app's generic
     5xx message rather than silently doing nothing, a full reset signs
     the account in, mismatched passwords are caught client-side before
     any request, an invalid code is shown honestly without losing the
     step the person is on). Full suite: 161 passed (up from 154),
     `flutter analyze` clean.
  `.env.example` documents the new `SMTP_*` vars, unset by default (dev
  works fine without them — the feature just 503s until configured, same
  as attachment upload and address search already do). Docker backend
  rebuilt afterward so the routes are actually live. Real gap found and
  fixed while setting up a Gmail app password for local testing:
  `docker-compose.yml` only ever forwarded `DATABASE_URL` and
  `GEOAPIFY_API_KEY` into the container — `backend/.env` itself is
  `.dockerignore`d, never copied into the image — so the 5 new `SMTP_*`
  vars (and, pre-existing and still unfixed, `GOOGLE_WEB_CLIENT_ID` and
  every `OBJECT_STORAGE_*` var) would have silently kept 503ing under
  Docker even with real values in `.env`. Fixed for `SMTP_*` by adding the
  same `${VAR:-}` passthrough `GEOAPIFY_API_KEY` already had; the same gap
  for Google Sign-In/object storage is still open, noted but not touched.

- 2026-09-23 (later, same day): **Second password-reset path: security
  questions, backend + mobile done.** The user asked for this specifically
  as a no-external-dependency alternative to the emailed code — deferring
  phone/WhatsApp OTP to "when the app is performing a little better" — and
  chose **optional, set up from Profile** over mandatory-at-signup when
  asked, after being warned up front that security questions are a
  weaker mechanism than the emailed code (industry-standard concern:
  guessable/publicly-findable answers, no NIST backing) and agreeing
  anyway.
  1. **Backend.** New `SecurityQuestion` catalog table (mirrors
     `Category`'s flat/seeded shape) and `UserSecurityAnswer` (a user's two
     chosen answers, hashed with the same `hash_password`/`verify_password`
     PBKDF2 utility real passwords use — never plaintext — after
     lowercasing/trimming the input, since capitalization/whitespace drift
     is the most common real-world failure of security-question systems).
     Migration `e8c1a4f7b2d9` seeds 6 starter questions. New
     `app/services/security_question_service.py`: `questions_for_reset()`
     is explicit that this path *can't* be made anti-enumeration-safe the
     way the emailed code is — the client has to be told which questions
     to prompt for, which itself reveals whether the path is available for
     a given email; an accepted, inherent limitation, not a shortcut.
     Failed reset attempts use a **time-windowed lockout**
     (`User.security_reset_failed_attempts`/`security_reset_locked_until`,
     5 attempts → 30-minute cooldown), deliberately not
     `PasswordResetCode`'s hard permanent cap — a wrong answer doesn't come
     with a fresh code to retry the way an emailed one does, so a
     permanent lock would brick a legitimate account with no way back in.
     Four new routes: `GET /security-questions` (the public catalog, for
     the Profile setup screen), `PUT /users/me/security-questions`
     (authenticated, replaces the whole pair — mirrors the existing `PUT
     /users/me/categories` replace-the-set shape exactly),
     `POST /auth/password-reset/security-questions/start` (email → the
     account's 2 questions or 404), `POST .../confirm` (answers + new
     password → `TokenResponse`, same immediate-login shape as every other
     auth endpoint). `tests/test_security_questions.py` (18 tests: catalog
     filters inactive questions, setting answers validates count/
     distinctness/active-status and replaces cleanly, start returns 404 for
     both no-account and no-questions-set, confirm resets+logs-in, answers
     are case/whitespace-insensitive, wrong answers rejected, 5 wrong
     attempts lock the account out and a *correct* attempt resets the
     counter). Full suite: 467 passed (up from 449), `alembic check` clean.
  2. **Mobile.** New `SecurityQuestion` entity/model. `UserRepository`
     gained `fetchSecurityQuestionCatalog()`/`setSecurityAnswers()`
     (living there, not on `AuthRepository`, since both are only ever
     called from the authenticated Profile screen — unlike the reset
     endpoints, which stay on `AuthRepository` since they're pre-login).
     New `SecurityQuestionsScreen`, reachable from a new "Security" group
     on `ProfileScreen` ("Account recovery") — two question dropdowns
     (native `DropdownButtonFormField`, no new dependency) that must be
     distinct, two answer fields, save. `ForgotPasswordScreen` rebuilt
     around a `_Method` choice step ("Answer my security questions" /
     "Email me a code") shown first, with the security-question sub-flow
     re-using the existing shared new-password fields. New
     `test/security_questions_screen_test.dart` (4 tests) and
     `test/forgot_password_security_questions_test.dart` (5 tests) —
     the latter needed `forgot_password_test.dart`'s existing helper
     updated to pick the email method explicitly, since the method-choice
     step now sits in front of what used to be the first screen. Full
     suite: 170 passed (up from 161), `flutter analyze` clean.
  Docker backend rebuilt afterward — confirmed the seeded catalog is live
  via `GET /security-questions`.

- 2026-09-23 (later, same day): **Logout confirmation.** The last item
  from the original UI audit — every other consequential action in the
  app (cancel a request, raise a dispute, withdraw an offer) already sat
  behind a confirm dialog; "Log out" on `ProfileScreen` was the one bare
  one-tap exception, and the easiest of all of them to hit by accident.
  Same `AlertDialog` shape those other confirmations already use
  (`SahayogDestructiveButton` as the confirm action, a plain
  `TextButton` "Cancel"). No backend change. New
  `test/logout_confirmation_test.dart` (3 tests: the dialog appears and
  nothing logs out yet, cancelling leaves the session intact, confirming
  clears the stored token) — had to disambiguate the confirm tap from
  the page's own "Log out" button, since both render as an
  `OutlinedButton` with the same label and are simultaneously in the
  tree once the dialog is open. Full mobile suite: 173 passed (up from
  170), `flutter analyze` clean.

- 2026-09-23 (later, same day): **Two visual usability improvements the
  user picked off the earlier visual-polish suggestions list** — color-
  coded categories, and real star icons for ratings. Both mobile-only, no
  backend change.
  1. **Color-coded category icons.** Every category (20+ across the
     taxonomy) previously rendered in the exact same
     `primarySoft`/`primary` tint everywhere it appeared — the icon glyph
     was the only differentiator in a grid or rail, which made scanning
     slow. New `categoryAccentColorFor()` in `category_icons.dart` groups
     related trades onto one of six accents: reuses four colors the app
     already had for other purposes (`primary` for house help/cleaning,
     `info` for shifting/appliance/moving — "logistics", `coin` amber for
     electrical — reads as "energy", `verified` teal for plumbing/pest
     control — reads as "water") plus two new tokens scoped to this
     concern alone, `SahayogColors.categoryTerracotta` (carpentry/
     gardening) and `categoryRose` (beauty/personal care) — added through
     the full `ThemeExtension` machinery (`light`/`dark` values,
     `copyWith`, `lerp`) so the light/dark cross-fade still animates them
     for free, same as every other token. Deliberately six groups, not a
     unique hue per category — more than that reads as chaotic rather
     than scannable. Wired into `CategoryGlyph` (the shared tile used by
     `SahayogCategoryCard` and `SahayogServiceCard` — covers the category
     grid and home service rails for free) and `SahayogCategoryChip` (the
     circular home-rail chip). Left single-category detail-screen headers
     (job detail, request review, provider services) on the plain
     `primary` tint — those show one category in isolation, not a set
     being compared, so color-coding buys nothing there.
  2. **Real star icons for ratings.** The existing `SahayogRatingBadge`
     (one star glyph + "4.8 (12)") stays as-is for compact inline spots
     next to a name (chat header, accepted-provider row) — a full 5-star
     row there would crowd the name it sits beside. New `SahayogStarRow`
     (`sahayog_avatar.dart`) renders 5 stars with **fractional fill**
     (4.6 → 4 full stars + a 60%-filled 5th, via a background row of
     outline-colored stars plus a `ClipRect`-clipped filled-color overlay
     row) — reads at a glance without the reader doing arithmetic on a
     bare number. Wired into `_ProviderStatsLine` on
     `request_details_screen.dart`'s `_OfferTile` — the bid-comparison
     list, exactly the moment a client is actively deciding who to hire,
     which is where the original text-only rating lived and where a
     glanceable row matters most. New `test/star_row_test.dart` (4 tests:
     background renders regardless of value, out-of-range values clamp
     instead of crashing, the optional label renders, no label means no
     trailing text). Updated the two pre-existing
     `counter_offer_test.dart` assertions that checked the old single
     combined-string `Text` widget, since the stats line is now composed
     of separate Text/SahayogStarRow children rather than one string.
  Full mobile suite: 177 passed (up from 173), `flutter analyze` clean.

- 2026-09-24: Three UI reference-image implementation requests — an
  empty-state illustration, a full Home page redesign, and a role-
  selection redesign — all reproduced from screenshots the user supplied
  (no exportable asset files), so all illustration work here is a
  from-shapes/icons approximation in the same style `SahayogLogo` and
  `OnboardingScreen`'s service bubbles already establish, not a literal
  pixel reproduction of hand-drawn reference art. Mobile-only, no backend
  change.
  1. **Jobs empty-state illustration.** New
     `presentation/common/sahayog_illustrations.dart` →
     `JobsEmptyIllustration`: a soft rounded backdrop, a circular
     "person searching" badge with a small briefcase badge overlapping
     it, and a two-sign "JOBS / THIS WAY" signpost — composed from
     existing `Icon`s and simple `Container`/`Stack` shapes, no new
     asset or SVG package. `SahayogEmptyState` gained an optional
     `illustration` slot (falls back to its existing plain circular
     glyph when omitted, so none of the other 14+ call sites changed).
     Wired into the provider job feed's genuine "no open jobs" empty
     state (`provider_home_screen.dart`) only — not the "no search
     results" variant of the same screen, and not `ProviderJobsScreen`'s
     differently-scoped "no jobs to do" tabs — since an illustration
     earns its place only on a screen's real primary empty state, not
     every empty list in the app. Title text tightened to "No jobs
     available" to match the reference; the message and the (contextually
     accurate) lack of a mismatched CTA button were kept as-is.
  2. **Role-selection screen**, rebuilt to closely match the supplied
     reference structure: fixed-height cards (icon-and-chevron header row,
     description paragraph, a left-aligned "Continue" pill button, a faint
     large corner-motif icon) stacked in a `SingleChildScrollView`,
     replacing the previous two-tiles-filling-the-screen layout. Two
     deliberate departures from the reference, both correctness calls, not
     style choices: no "Skip" button (this app has no anonymous/browsing
     mode to skip *to* — a role is required before `AuthScreen` even
     exists as a destination), and no "you can change this later" note
     (the reference's exact copy — **false** for this app; role is
     permanent once an account exists, per `AuthScreen`'s own
     documentation, so reproducing that line verbatim would have shipped
     a lie). Kept `SahayogLogo`'s existing wordmark+tagline
     ("Your Services, Our Priority") rather than inventing the
     reference's "People • Services • Stronger Communities" — that's not
     an existing Sahayog tagline, and the ask was to use Sahayog's
     existing branding.
  3. **Home page redesign.** The old sparkle-icon "Ask for any
     service..." tappable card — identified as the "Get Help with AI"
     section the user asked removed, since no literal "AI" section
     exists in the codebase and this was the only element on the screen
     that could plausibly read as one — replaced by a real,
     larger `SahayogSearchBar` (in its existing but previously-unused
     `readOnly`+`onTap` mode, purpose-built for exactly this "navigates
     to the real search" case per its own doc comment) with a trailing
     arrow button. Category chips enlarged 54px → 64px circles
     (`SahayogCategoryChip`) with the chip-rail height formula updated to
     match. `SahayogServiceCard` (the "Popular services" rail) rebuilt
     from a horizontal icon-plus-text-link layout to a vertical card with
     a real full-width "Request Now" button (`SahayogPrimaryButton`,
     compact size) — reference used photo cards, which this app has no
     image assets or CDN for, so the icon-glyph card style was kept and
     restyled rather than inventing fake stock photos; `_serviceRailHeight`
     recomputed for the new taller layout. `_TrustBanner` restyled from a
     dark brand-gradient card to a lighter mint card with a left icon
     circle, matching the reference's visual weight relative to the
     lighter cards around it. New `_HowItWorks` section (3 static steps:
     post a request / get proposals / get it done) added between
     "Popular services" and "Recommended for you", matching the
     reference's informational section — purely additive, no new
     navigation. Header greeting gained a wave emoji and the headline's
     hardcoded `\n` line break was removed in favor of natural wrapping.
     New `test/client_home_redesign_test.dart` (4 tests: the old AI-ish
     card is gone, the new search bar renders and navigates to category
     search on tap, the trust strip and "How it works" section render,
     a popular-services card carries a real "Request Now" button).
  Full mobile suite: 181 passed (up from 177), `flutter analyze` clean.
