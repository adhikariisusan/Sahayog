# UI Context

> Verified against the live theme source (`mobile/lib/core/theme/app_colors.dart`)
> and the mobile codebase's actual widget/test inventory. Self-contained —
> no external design-system doc to fall back on. Read this before changing
> any screen or component.

**One-line summary:** Inter typography, sage-green brand, semantic tokens
read through `context.colors`, phone-first layouts capped at 560px, and a
hard rule against displaying data the backend doesn't actually have.

## Layer Map

Dependency flows one way. Nothing below points upward, so the whole visual
language can be replaced without touching a backend concept.

```
Shells        ClientShell (5 tabs) · ProviderShell (3 tabs)
   ↓
Screens       lib/presentation/<feature>/
   ↓
Composites    JobCard · CategoryCard · MapCard · StateViews · SettingsGroup
   ↓
Primitives    Buttons · TextField · SearchBar · Nav · SegmentedTabs · Chips
   ↓
Tokens        AppPalette · SahayogColors · AppSpacing · AppRadius · AppTheme
```

Screens reach data only through Riverpod providers. **API calls live in the
data layer only** — never in a widget (see `architecture.md` → System
Boundaries).

## Theme

Sahayog ships **both light and dark**, generated from one
`AppTheme._build(colors, brightness)` so the two can't drift apart. Dark is
designed independently, not inverted: greens brighten, neutrals gain a green
cast, and borders (not shadows) do the separating work — a shadow is nearly
invisible on `#08130E`. Brand color is sage green; colour budget is roughly
**70% neutral surfaces, 20% sage, 10% semantic accents**. Sage is the brand
and the interaction colour — never a background wash. Amber (`coin`) is
money and rewards only — never reused for brand.

The toggle lives at Profile → Appearance → Light & Dark Mode
(`settings/appearance_tile.dart`), persists via `shared_preferences`, and
cross-fades over 320ms because every token implements `lerp`. The switch
reads `Theme.of(context).brightness`, **not** the stored `ThemeMode` — under
`ThemeMode.system` the stored value can't tell you what's actually on
screen.

A screen must never reference `AppPalette.*` directly — always read through
`context.colors` (`SahayogColors`, a `ThemeExtension`). `AppPalette` holds
only the raw hex values used to *build* the two themes; reading it from a
screen renders the same colour in both themes, which is the exact bug the
token layer exists to prevent.

### Checklist for any new screen

- Reads every colour from `context.colors`
- Looks deliberate in both themes, not just the one you built it in
- `SahayogScaffold` handles status-bar icon brightness — don't set it per screen

## Colors

24 semantic tokens, each defined for **both** light and dark in
`SahayogColors.light` / `SahayogColors.dark`. Adding a token means giving it
a value in both, plus `copyWith` **and** `lerp` — missing `lerp` makes the
theme switch snap that one colour instead of cross-fading.

| Role              | Token             | Light      | Dark       |
| ----------------- | ----------------- | ---------- | ---------- |
| Page background    | `background`       | `#F4F8F5`  | `#08130E`  |
| Surface (default)  | `surface`          | `#FFFFFF`  | `#0E1D15`  |
| Surface (subtle)   | `surfaceSubtle`     | `#EDF5EF`  | `#14281D`  |
| Surface (elevated) | `surfaceElevated`   | `#FFFFFF`  | `#193322`  |
| Primary (brand)    | `primary`           | `#3F7D5A`  | `#62B982`  |
| Primary pressed    | `primaryPressed`    | `#2F6849`  | `#7BD39A`  |
| Primary soft       | `primarySoft`       | `#E0F0E5`  | `#17301F`  |
| On-primary         | `onPrimary`         | `#FFFFFF`  | `#06170E`  |
| Primary text       | `textPrimary`       | `#17231C`  | `#F2F8F4`  |
| Secondary text     | `textSecondary`     | `#4F6256`  | `#B7C9BE`  |
| Muted text         | `textMuted`         | `#5F7065`  | `#8EA397`  |
| Border             | `border`            | `#D7E4DA`  | `#274635`  |
| Border (soft)      | `borderSoft`        | `#E6EFE9`  | `#1D3527`  |
| Success            | `success`           | `#3F7D5A`  | `#62B982`  |
| Warning            | `warning`           | `#B4700E`  | `#E0A44A`  |
| Error              | `error`             | `#C0453F`  | `#E87B7B`  |
| Info               | `info`              | `#3B6CB0`  | `#7BA7E8`  |
| Coin / earnings    | `coin`              | `#F2A93B`  | `#F2A93B`  |
| Coin text          | `coinText`          | `#8A5A08`  | `#F2C578`  |
| Verified           | `verified`          | `#2A9D8F`  | `#4FBFB0`  |
| Premium            | `premium`           | `#8067C8`  | `#A391DC`  |

`textMuted` is the token most likely to fail a contrast audit; it's held to
WCAG AA against `background` in both themes (`theme_test.dart` checks this
for every text token in both themes).

## Typography

**Inter only** — four weights bundled in `assets/fonts/`. Never introduce a
second family, never set `fontFamily` in a screen; take styles from
`Theme.of(context).textTheme`.

| Role          | Style            | Size / weight |
| ------------- | ---------------- | -------------- |
| Hero          | `displaySmall`    | 32 / 700       |
| Screen title  | `headlineMedium`  | 28 / 700       |
| Section head  | `headlineSmall`   | 24 / 600       |
| Sub-head      | `titleLarge`      | 20 / 600       |
| Card title    | `titleMedium`     | 17 / 600       |
| Small title   | `titleSmall`      | 15 / 600       |
| Body          | `bodyLarge`       | 15 / 400       |
| Secondary     | `bodyMedium`      | 14 / 400       |
| Caption       | `bodySmall`       | 12.5 / 400     |

Only headings reach 600–700 weight; body copy stays at 400 — hierarchy comes
from size and colour, never from bolding paragraphs. Money uses
`FontFeature.tabularFigures()` so price columns align.

## Border Radius

| Context             | Value             |
| -------------------- | ----------------- |
| Small / inline (`sm`) | `10`               |
| Medium (`md`)         | `14`               |
| Large (`lg`)          | `18`               |
| Extra large (`xl`)    | `24`               |
| Buttons               | `14` (`AppRadius.button`) |
| Cards / panels        | `18` (`AppRadius.card`)   |
| Inputs                | `14` (`AppRadius.input`)  |
| Pills (filters, status, badges, segmented controls only) | `999` (`AppRadius.pill`) |

Spacing scale (`AppSpacing`): `xs 4 · sm 8 · md 12 · lg 16 · xl 20 · xxl 24 · xxxl 32`. `AppSpacing.page` (20) is the standard horizontal gutter.

## Component Inventory

Hand-built widget library under `mobile/lib/presentation/common/` — no
third-party UI kit. **Reuse these; never build a parallel version of one.**

| Component | Use for |
|---|---|
| `SahayogScaffold` | Every screen. `gradient: true` for top-level screens only |
| `SahayogAppBar` | Screen header with round back button + optional actions |
| `SahayogCircleButton` | Back, notifications, settings. 44pt tap target |
| `SahayogSectionHeader` | "Title ··· View all" above rails and lists |
| `SahayogPrimaryButton` | The one main action. Filled sage |
| `SahayogSecondaryButton` | The quieter half of a pair. Outlined |
| `SahayogDestructiveButton` | Decline, reject, log out. Subtle by default |
| `SahayogTextField` | Forms. Label renders **above** the input |
| `SahayogSearchBar` | Search and live filters |
| `SahayogSegmentedTabs` | Jobs / Pending / Accepted / Completed style filters |
| `SahayogStepProgress` | The 4-step request flow rail |
| `SahayogFilterChips` | Icon + label category filters |
| `SahayogStatusChip` | Any backend status string |
| `SahayogJobCard` | Job / request summary, both sides of the marketplace |
| `SahayogCategoryCard` | Category grid cell (fixed 142pt height) |
| `SahayogServiceCard` | Wide card for home rails |
| `SahayogCategoryChip` | Circular icon + label, home categories rail |
| `SahayogAttachmentGallery` | Read-only row of attachment thumbnails, both sides of the marketplace |
| `AppSurface` | Panels. `SurfaceLevel.flat/subtle/elevated` |
| `SahayogEmptyState` | Never ship a blank screen |
| `SahayogErrorState.forError` | Any failed provider — see States below |
| `SahayogOfflineBanner` | Degraded connectivity, inline not full-screen |
| `SahayogListSkeleton` / `CardGridSkeleton` | Loading a known layout |
| `SettingsGroup` / `SettingsTile` | Grouped settings rows |
| `LazyIndexedStack` | Shell tabs — builds on first visit, then keeps state |

### Not everything is a card

Three surface levels exist for a reason. Inboxes, settings and history are
**flat rows with dividers**. Reserve `SurfaceLevel.elevated` for things that
genuinely float: the nav bar, bottom sheets, the one card a screen leads
with. A page of identical floating cards flattens the hierarchy it's meant
to create.

## Layout Rules

**Phone-first, and enforce it.** The app must survive being opened in a
desktop browser window.

- Shell content is capped by `Responsive.constrain` at **560px** and centred.
- Bars use `Responsive.constrainBar` — a plain `Center` in `bottomNavigationBar` makes it fill the screen and float mid-page.
- Grids use `Responsive.categoryGrid()` (`SliverGridDelegateWithMaxCrossAxisExtent`, 190pt cells, **fixed 142pt height**).

> **Never use `crossAxisCount: 2` with `childAspectRatio`.** That combination
> previously produced giant near-empty category cards: at a 1374px window,
> 2 columns gives 660px-wide cells, and the aspect ratio then forces them
> 574px tall.

**Safe areas:** use `AppSpacing.navBarClearance(context)` as the bottom
padding of any scrollable behind the floating nav — `bottomNavHeight +
MediaQuery.paddingOf(context).bottom + 12`. A fixed constant clips on
notched devices and wastes space on flat ones.

**Text scaling** is clamped to 1.3× in `main.dart`. Any fixed-height
container holding text must still fit at that scale.

**Keyboard:** forms scroll; dialogs with fields need `SingleChildScrollView`;
collapse header content when `MediaQuery.viewInsetsOf(context).bottom > 0`;
set `TextInputAction.next` through a form and `done` on the last field.

## States

Every async surface needs all four. A screen with only a success path is
unfinished.

```dart
asyncValue.when(
  data:    (d) => Content(d),
  loading: () => const SahayogListSkeleton(),
  error:   (e, _) => SahayogErrorState.forError(
    e,
    fallback: 'Unable to load jobs.',
    onRetry: () => ref.invalidate(jobsProvider),
  ),
)
```

`SahayogErrorState.forError` reads the typed `AppFailure` from the data
layer and adapts icon, headline and copy — offline, timeout, server fault
and rejection are different problems with different user actions.

**Never render a raw exception.** `AppFailure.message` is written for a
person; anything that isn't an `AppFailure` is a bug in our code, so it gets
the generic fallback rather than its `toString()`.

**Loading should feel calm.** Skeletons are static unless wrapped in
`SahayogShimmerScope`, which drives all of them from one ticker and honours
reduced-motion. Never give a shimmer box its own `AnimationController`.

## Hard Constraint: No Invented Data

The UI shows only fields the backend actually returns. Design around real
data; if a field doesn't exist, design the empty state or leave the slot
out.

**Currently missing, so do not display:**

| Wanted | Reality |
|---|---|
| Ratings, review counts | No rating field anywhere |
| Price ranges ("From Rs. 500") | `Category` has no price |
| Scheduled date/time on a job | `Job` has no schedule field (see `architecture.md` → Data Model) |
| Message previews, timestamps, unread counts | `ChatMessage` has no `createdAt`; `Conversation` has no unread count |
| Provider/client peer profiles | No `GET /users/{id}` — only `getMe()` |
| Provider online/offline | No availability field |

**Real and safe to use:** job title, description, `offeredAmount`, status,
address, category name/slug, coin balance, genuine distance/ETA from
`GET /jobs/{id}/route`, and — as of the backend's real object-storage
pipeline (`architecture.md` → Storage Model) — an attachment's `url` field,
though no mobile screen renders it yet.

Build the layout so a field can drop in later without a redesign — but
leave the slot empty until the data is real.

## Lifecycle Rules

**Never touch `ref` inside `dispose()`.** The element is already detached
from the provider scope and it throws `Bad state: Using "ref" when a widget
is about to or has been unmounted`, surfacing as a red screen on
back-navigation.

Capture what teardown needs while mounted:

```dart
late final ChatRepository _chatRepository;

@override
void initState() {
  super.initState();
  _chatRepository = ref.read(chatRepositoryProvider);  // safe: mounted, and a read
}

@override
void dispose() {
  _subscription?.cancel();
  _chatRepository.disconnect();   // no ref
  super.dispose();
}
```

Also: guard `setState` with `mounted` after any `await`, and cancel
subscriptions before closing the thing that feeds them.

**A transient error is not a logout.** Only an intentional Log Out or a real
401 (handled centrally by `SessionAwareHttpClient`) signs a user out. A
failed `GET /users/me` or an unreadable token must show a retry, never
`AuthScreen`.

**Provider disposal:** id-keyed `.family` providers are `autoDispose` +
`cacheFor` (`common/provider_cache.dart`) — plain `autoDispose` refetches on
every scroll reversal; no `autoDispose` grows memory for the session.

## Tests

`flutter analyze` must be clean and `flutter test` green before any change
is done. 16 test files as of the last verification pass; guards worth
knowing about specifically:

| File | Guards |
|---|---|
| `device_metrics_test.dart` | Overflow at notched iPhone, small Android, 1.3× text, keyboard-open dialogs |
| `theme_test.dart` | Toggle flips both ways, transition is animated, WCAG AA contrast for every text token in both themes |
| `lifecycle_test.dart` | No `ref` after unmount; transient errors don't log the user out |
| `resilience_test.dart` | Timeouts, offline classification, GET retry, no POST retry |
| `session_expiry_test.dart` / `session_aware_http_client_test.dart` | 401 handling, twice — an integration test and an isolated unit test |

The device-metrics tests earned their place — they caught two real
overflows that reading the code had missed. Add a case there when you add a
fixed-height layout.

Fields are addressed in tests by key (`fieldNamed('Email')`), because the
visible label is a sibling above the input, not a child of it.

## Local Dev Gotchas

**Do not keep the project in an iCloud-synced folder** (Desktop or
Documents with "Desktop & Documents Folders" on). iCloud's file provider
stamps `com.apple.FinderInfo` on directories, and `codesign` then refuses
the Flutter framework with *"resource fork, Finder information, or similar
detritus not allowed"* — which Flutter reports only as `Exited with status
code 255`. If `flutter run -d macos` / `flutter build macos` fails at the
CodeSign step with that message, this is why. Fix at the source — System
Settings → [Apple ID] → iCloud → iCloud Drive → Options → turn off "Desktop
& Documents Folders" — then:

```bash
xattr -cr mobile/build
rm -rf mobile/build
flutter run -d macos
```

Running `xattr -cr` alone without disabling the sync is a workaround that
recurs on the next build, not a fix. iCloud sync can also scatter stray
untracked `"... 2"` files repo-wide if this condition recurs — re-check
`git status` if anything looks duplicated.

**Run on a device with the current LAN IP**, not a hardcoded `localhost` —
`localhost` on a phone means *the phone itself*. `Info.plist` uses
`NSAllowsLocalNetworking` (cleartext to private ranges only) rather than a
pinned IP or `NSAllowsArbitraryLoads`; delete it once the API is served
over HTTPS.

## Known UI Gaps

Not bugs — missing capability. Items 1-3 were closed 2026-09-15 (commit
`78b1e45`) but this list wasn't updated at the time — corrected 2026-09-22
after verifying directly against the live code, not just trusting the
commit message. Remaining items still genuinely open, roughly in priority
order:

1. ~~No message timestamps~~ **Done** — `ChatMessage.createdAt`.
2. ~~No optimistic send~~ **Done** — `chat_screen.dart`'s pending-bubble/WS-echo-swap logic.
3. ~~No pagination~~ **Done** — `job_providers.dart`'s `feedPageSize`/`limit`/`offset`.
4. **No request-flow draft persistence** — leaving mid-flow loses everything.
5. **No refresh on app resume** — nothing listens to `AppLifecycleState`.
6. **No push notifications** — REST polling only.
7. **No ratings** — not in `project-overview.md`'s spec at all (Trust
   Badge + Dual-Handshake are the two trust mechanisms actually
   specified); this line calling it "the core marketplace trust primitive"
   is this doc's own editorial judgment, not a confirmed requirement. No
   `Rating`/`Review` table exists anywhere in the backend. Flag for a
   product decision, not an assumed gap — see `progress-tracker.md`.

~~Location typed as raw lat/lng~~ — done 2026-09-14: GPS + interactive map
picker + address search/autocomplete + reverse geocoding + saved addresses,
via Geoapify. See Location & Maps below.

## Location & Maps

`presentation/location/` — `LocationPickerScreen` (center-pin-on-map,
search, "use my current location", debounced reverse geocode),
`SavedAddressesScreen`, and `location_source_sheet.dart`'s
`showLocationSourceSheet()` (the one shared entry point every
request-location field uses — "search or pick on map" vs. a saved address).
Wired into `CreateRequestScreen`, `EditRequestScreen`, and
`ProfileScreen`'s "My location".

Map tiles: `core/map_tiles.dart`'s `mapTileUrlTemplate()`/`mapAttributionText()`
— Geoapify (carto style) when `GEOAPIFY_API_KEY` is configured at build
time, else plain OpenStreetMap tiles with zero config. Every `FlutterMap`
(the static `SahayogMapCard` and the interactive picker) goes through this
one helper, plus a `RichAttributionWidget` — never a hardcoded tile URL.

Address search/reverse geocoding are **not** called against Geoapify
directly from mobile — they go through the backend's `GET
/geocode/autocomplete` / `GET /geocode/reverse` (`GeocodingRepository`),
which holds the search-capable Geoapify key server-side (`GEOAPIFY_API_KEY`
in `backend/.env`, never sent to the app). Only a separate, lower-stakes
tile-loading key is a build-time mobile secret (see `core/app_config.dart`'s
`geoapifyApiKey` / `run_device.sh`'s `GEOAPIFY_API_KEY`) — and that one is
only as secret as any key compiled into a shipped app ever is: keeping it
out of git (`.env`/`dev.json` are both gitignored) stops it leaking through
this repo, but a release build can still be decompiled or its traffic
inspected to recover it. The mitigation is scope, not secrecy — Geoapify's
own referrer/bundle-ID key restrictions on that key, applied in the
Geoapify dashboard, not in this codebase. This was a deliberate tradeoff,
not an oversight.

GPS/permission handling: `core/location_access.dart`'s `LocationAccess`
(wraps `geolocator`), throwing a typed `LocationAccessException` — kept
separate from `AppFailure` since it's a device-capability failure, not a
server response.
