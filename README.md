# Auth-Katalog

A Flutter client for `https://dummyjson.com`, built around the part that is
usually got wrong: **secure token storage, a dio interceptor that refreshes the
session exactly once under concurrency, and async state that never lies to the
user.**

Verified on Flutter 3.47.1 / Dart 3.13.1, running on a physical Android 16
device (API 36).

> UI copy is in Indonesian on purpose — prices are rendered in Rupiah, so the
> interface is written for that audience. Everything in the codebase (comments,
> identifiers, logs, tests) is English.

## Screens

| Catalog | Search (debounced) | No result |
| :---: | :---: | :---: |
| ![Catalog](docs/screenshots/home.png) | ![Search](docs/screenshots/search.png) | ![Empty result](docs/screenshots/empty-search.png) |
| Collapsing header with the profile from `/auth/me`, pinned search, discount and stock state per row | One settled keystroke, one request — note `Sisa 1` on the low-stock row | A successful response with no rows is an empty state, not an error and not a blank screen |

| Detail | Product info | Reviews |
| :---: | :---: | :---: |
| ![Detail](docs/screenshots/detail.png) | ![Product info](docs/screenshots/detail-specs.png) | ![Reviews](docs/screenshots/detail-reviews.png) |
| Swipeable gallery from the `images` array, rating, tags, price | `sku`, `warranty`, `shipping`, `returnPolicy`, `minimumOrderQuantity`, `weight`, `dimensions` | The `reviews` array the API returns, with reviewer initials |

| Offline | Logout |
| :---: | :---: |
| ![Offline](docs/screenshots/offline.png) | ![Logout](docs/screenshots/logout.png) |
| Two independent failures, two independent recoveries: the profile header retries on its own, the catalog body says *offline* rather than "something went wrong" | Confirmation before the tokens are wiped |

Captured on the device the app was verified on; the OS status bar is cropped out
of every shot. The offline screen was produced by pointing `baseUrl` at an
unresolvable host, which fails through exactly the same `NetworkFailure` path as
a real dropped connection.

---

## Running it

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # freezed + json models
flutter run

flutter analyze     # clean
flutter test        # 49 passing
```

Test account: `emilys` / `emilyspass`.

### Seeing the refresh actually happen

Login requests `expiresInMins: 1`, so the access token dies after a minute.
Leave the app open for longer than that and **pull to refresh** on Home.

Pull-to-refresh deliberately reloads the profile as well as the catalog:
`/auth/me` is the only genuinely protected endpoint here — dummyjson serves
`/products` without a token — so it is the only thing that can produce the
`401` the interceptor exists to handle. Without that, there would be no way to
trigger the recovery path by hand.

Debug builds print the trace to `flutter run` / `adb logcat`. This is real
output captured from the device, not an illustration:

```
[http] --> GET /products (bearer M8pO6o)
[http] --> GET /auth/me  (bearer M8pO6o)
[http] <-- 200 /products
[auth] 401 on /auth/me -> refreshing (single-flight)
[http] --> POST /auth/refresh
[http] <-- 200 /auth/refresh
[auth] replaying /auth/me with the refreshed token
[http] --> GET /auth/me  (bearer qQ_9UQ)      <-- different token
[http] <-- 200 /auth/me
```

The screen never flashes back to login, and the secure storage entry changes on
disk. Only the last six characters of the header are logged, never the JWT.

---

## Single-flight refresh

Two classes carry the weight:

| Class | File | Responsibility |
| --- | --- | --- |
| `AuthInterceptor` | `lib/core/network/auth_interceptor.dart` | attach the token, detect `401`, replay the request |
| `TokenRefresher` | `lib/core/network/token_refresher.dart` | guarantee `POST /auth/refresh` runs **once** |

```mermaid
sequenceDiagram
    participant A as request A
    participant B as request B
    participant C as request C
    participant R as TokenRefresher
    participant S as dummyjson

    A->>S: GET /auth/me (expired)
    B->>S: GET /products (expired)
    C->>S: GET /products/1 (expired)
    S-->>A: 401
    S-->>B: 401
    S-->>C: 401
    A->>R: refresh(stale: T1)
    R->>S: POST /auth/refresh
    B->>R: refresh(stale: T1)
    Note over R,B: same Future returned, no HTTP
    C->>R: refresh(stale: T1)
    Note over R,C: same Future returned, no HTTP
    S-->>R: 200 {T2}
    R-->>A: T2
    R-->>B: T2
    R-->>C: T2
    A->>S: replay with T2
    B->>S: replay with T2
    C->>S: replay with T2
```

### Why it cannot race

1. **The future is published before the first `await`.** `refresh()` checks
   `_inFlight`, creates a `Completer` and assigns it **synchronously**, before
   any suspension point. Dart is single-threaded, so nothing can interleave
   between the check and the assignment. No mutex needed — the language gives
   the guarantee for free, as long as you don't `await` in the middle of it.

2. **Late arrivals share the same object.** Callers two through N get the
   identical `Future`, so they succeed or fail together with the first.

3. **Stale-token guard.** The window people usually miss is the request whose
   error handler runs *after* a refresh already finished. Each caller passes the
   access token its failed request used. If storage holds something different,
   the session was already rotated by someone else, so we return the stored
   tokens without touching the network. This is what keeps the call count at one
   regardless of how the event loop happens to schedule the handlers.

4. **Replay is marked.** `RequestOptions.extra` carries a `retried` flag. If the
   replay also comes back `401`, the error propagates instead of triggering a
   second refresh.

5. **Refresh runs on a separate client.** `TokenRefresher` uses the Dio instance
   *without* `AuthInterceptor`, so a failing `/auth/refresh` can never recurse
   into another refresh.

### Why not `QueuedInterceptor`

`QueuedInterceptorsWrapper` is the usual shortcut: it serialises every request
through the interceptor, which does make refresh run once. But it achieves that
by removing request parallelism from the entire app — the race is hidden, not
solved, and every unrelated call pays for it. Concurrency belongs in one place,
which is the shared future inside `TokenRefresher`.

### When refresh fails

* `400/401/403` from `/auth/refresh` → `SessionExpiredException` → storage
  cleared → `AuthController.onSessionExpired()` → the gate returns to login.
* Anything transient (timeout, no connectivity, `5xx`) → **the session is kept**
  and the original error surfaces as a retryable UI state. A flaky network is
  not a reason to log someone out.

### The test that proves it

`test/core/network/single_flight_refresh_test.dart` wires the real production
objects over a fake transport, fires **three concurrent protected requests** in
a `401` state, and asserts:

* `/auth/refresh` was called **exactly once**;
* all three requests were replayed and returned `200`;
* the first attempt carried the old token, the replay carried the new one;
* the rotated pair was persisted once, and nobody was logged out.

Plus: ten parallel `refresh()` callers collapsing into one request, a `401`
arriving after a refresh completed, a rejected refresh token, a `500` during
refresh, and a replay that still fails.

```bash
flutter test test/core/network/single_flight_refresh_test.dart   # 9 cases
```

---

## Architecture

```
lib/
├── core/                    # cross-feature, knows nothing about feature UI
│   ├── auth/                # AuthTokens, TokenStorage contract, keystore impl
│   ├── config/              # base url, page size, debounce, display FX rate
│   ├── error/               # sealed AppFailure + DioException translation
│   ├── network/             # dio factory, AuthInterceptor, TokenRefresher
│   ├── utils/               # PriceFormatter
│   └── widgets/             # loading / empty / error+retry, AsyncStateView
├── di/providers.dart        # all infrastructure wiring, all overridable
├── features/
│   ├── auth/{data,presentation}
│   └── catalog/{data,presentation}
└── routing/auth_gate.dart   # splash / login / home from session state
```

The rule that holds everything together: **no widget ever touches `Dio` or a
JSON map.** Widgets read providers; parsing happens only in `fromJson`, called
only by repositories.

### State ownership

| Provider | Type | Why it is its own thing |
| --- | --- | --- |
| `authControllerProvider` | `AsyncNotifier<AuthStatus>` | single source of truth for "is there a session". `build()` is async because reading the keystore is — that initial `AsyncLoading` *is* the splash that makes auto-login look instant instead of flashing a login form |
| `loginControllerProvider` | `AsyncNotifier<void>` | split from `AuthController` so a wrong password shows an error under the form rather than turning session state into an error and blanking the app shell |
| `profileProvider` | `FutureProvider` | a failing `/auth/me` must not log anyone out, so it owns its own lifecycle |
| `catalogControllerProvider` | `AsyncNotifier<CatalogState>` | the first page lives in `AsyncValue`; pagination state lives *inside* the data, so a failed "load more" keeps the list that is already on screen |
| `searchQueryProvider` | `Notifier<String>` | holds the **settled** term. Debounce sits in the controller, not the widget: one settled value equals one request, and it is testable without pumping a widget tree |

Riverpod 3 retries failing providers automatically; that is switched off via
`ProviderScope(retry: ...)`. In this app the retry decision belongs to the user
(the "Coba Lagi" button) and to the interceptor, not to the framework.

### Models — freezed + json_serializable

* correct `copyWith` for list state without hand-written boilerplate;
* value equality, which keeps Riverpod from rebuilding on identical state and
  lets tests compare objects directly;
* compiler-enforced immutability;
* null-safe parsing: fields only `/auth/me` returns are nullable, collections
  get `@Default`, so one model handles both the login and profile payloads.

Generated sources are committed so the project runs straight after
`flutter pub get`.

### Token storage

`flutter_secure_storage` — Keychain on iOS, Tink AES-GCM over Keystore on
Android. Not `SharedPreferences`, which is plaintext and readable from a backup
or a rooted device. Verified on device by reading the prefs file directly: the
values are ciphertext.

A small in-memory cache sits in front of the plugin, because the interceptor
touches the token on *every* request and each read would otherwise be a platform
channel round trip. It is always write-through, and concurrent cold reads are
collapsed into one call, so the keystore stays the source of truth.

Pinned to `flutter_secure_storage` **10.3.1** rather than 11.x: v11 requires
`compileSdk 37`, which is above what AGP 9.1 supports, so 10.x keeps the project
buildable on a stock Flutter install.

### Money path

dummyjson prices are USD (`9.99`). Rendering that as "Rp9,99" would never
exercise a thousand separator at all, so prices are converted with one explicit,
documented rate (`AppConfig.usdToIdrRate`), formatted with
`NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0)` →
`Rp159.840`, and drawn with `FontFeature.tabularFigures()` so digits line up
between rows. The original USD price stays visible on the detail screen, so the
conversion is transparent rather than a quiet lie about the currency.

**One number, and it is the API's.** `price` is the only price shown. An early
version also rendered `price × (1 - discountPercentage/100)` as a struck-through
"was/now" pair — it looked like real commerce, but dummyjson never documents
whether the discount is already baked into `price`, so that second figure was
invented from an undocumented relationship. It was removed, along with the model
getters that produced it. `discountPercentage` is surfaced as what it verifiably
is: a badge on the card and a "Diskon tercatat" row on the detail screen.

### Interface

Design tokens live in `core/theme/app_theme.dart` — radii, spacing, the brand
gradient — so no widget re-guesses a corner radius.

Two decisions worth naming:

* **Skeletons, not spinners.** `core/widgets/skeleton.dart` is a hand-rolled
  shimmer (one `AnimatedBuilder` and a sliding gradient shader, no package). It
  matters because a skeleton holds the layout the real content will occupy, so
  nothing jumps when data lands.
* **The header gradient uses fixed brand colours, not `scheme.primary`.** In a
  dark scheme the primary role is a *light* tone, which turned the header into a
  pale block with dark text inside an otherwise dark app. A branded header is one
  of the few places where the same colour in both themes is the correct answer.

The detail screen renders what the API actually returns: the `images` array as a
swipeable gallery with page dots, plus `sku`, `warrantyInformation`,
`shippingInformation`, `returnPolicy`, `minimumOrderQuantity`, `weight`,
`dimensions` and the `reviews` list. An earlier version modelled none of that
and re-displayed the thumbnail instead — data was being fetched and thrown away.

### Errors worth telling apart

`AppFailure` is sealed: `NetworkFailure`, `ServerFailure`,
`InvalidCredentialsFailure`, `SessionExpiredFailure`, `UnknownFailure`. Every
`DioException` is translated in exactly one place, so screens can distinguish
"you are offline" from "the server is broken", and `switch` over failures is
exhaustive by construction.

---

## Testing

```bash
flutter test    # 49 passing
```

| File | Covers |
| --- | --- |
| `core/network/single_flight_refresh_test.dart` | concurrency, refresh failure modes, header handling (9 cases) |
| `features/auth/auth_repository_test.dart` | login success/failure, offline vs `500`, `expiresInMins` actually sent, logout |
| `features/catalog/catalog_controller_test.dart` | first page, pagination, failed load-more, search, empty state, debounce |
| `core/utils/price_formatter_test.dart` | Rupiah formatting and conversion |
| `core/auth/secure_token_storage_test.dart` | keystore wrapper: half-written pair, cache hits, concurrent cold reads collapsing, write-through, clear |
| `features/catalog/product_model_test.dart` | parsing the full vs minimal product payload, gallery fallback, reviewer initials |
| `widget/login_screen_test.dart` | form validation, readable errors, session flip on success |

Coverage is **70%** overall, but the distribution is the point:

| | |
| --- | --- |
| `auth_repository.dart` · `price_formatter.dart` · `secure_token_storage.dart` | 100% |
| `token_refresher.dart` | 93% |
| `auth_interceptor.dart` | 92% |
| `catalog_controller.dart` | 91% |
| whole core layer (`core/` + `data/`) | 80% |
| `dio_factory.dart` | 0% — a debug-only logger |

The auth layer carries the weight of this test, so that is where the tests are.
`flutter test --coverage` reproduces the numbers.

No mocking package. The transport is replaced by a ~90-line `FakeHttpAdapter`
that records every request, which makes "how many times was `/auth/refresh`
called" a direct property of the fake instead of something expressed through a
mock library's matcher DSL. It snapshots each request rather than holding the
live `RequestOptions`, because the interceptor replays the *same* options object
— keeping a reference would make the first attempt appear to carry the new
token, and the test would pass for the wrong reason.

---

## Verified on device

Beyond the unit tests, every acceptance criterion was exercised on a physical
handset (OPPO CPH2859, Android 16 / API 36):

| Checked | How | Result |
| --- | --- | --- |
| Login | fill the form, submit | lands on Home, `/auth/me` renders |
| Storage is secure | `run-as` + read `shared_prefs/FlutterSecureStorage.xml` | Tink-encrypted values, no plaintext |
| Auto-login | force-stop, reopen | straight to Home, no `POST /auth/login` in the trace |
| **Transparent refresh** | idle > 1 min, pull to refresh | `401` → one `/auth/refresh` → replay with a new token, no re-login |
| Logout | button → dialog → confirm | zero token entries left, back to login |
| Logout sticks | force-stop, reopen | still on login, no protected calls |
| Money path | card and detail | `Rp159.840`, `Rp2.079.840` |

---

## Requirement coverage

| Part | Status | Notes |
| --- | --- | --- |
| 1 · Login + secure storage | ✅ | `expiresInMins: 1`, auto-login on relaunch, login errors shown in the form |
| 2 · Interceptor + single-flight | ✅ | plus the concurrent-401 unit test, and verified on device |
| 3 · Home (profile + catalog) | ✅ | infinite scroll, 400 ms search debounce, pull-to-refresh, loading/empty/error+retry everywhere |
| 4 · Detail | ✅ | hero image, title, description, Rupiah price, rating, discount |
| 5 · Logout | ✅ | confirmation dialog → storage wiped → back to login |
| 6 · Architecture & models | ✅ | data/presentation split, freezed + json_serializable, no API calls in widgets |
| Bonus | ✅ | offline vs server error, dark theme, widget tests, transitions, GitHub Actions CI |

---

## How this was built

Built with Claude Code in a directed session; the full account of the workflow,
what the tooling got wrong, and how it was caught is in
[`AI_USAGE.md`](AI_USAGE.md).

## Time spent

4 hours 20 minutes, 12:30 to 16:50 in one sitting:

| | |
| --- | --- |
| 30 min | probing the live API and project setup |
| 70 min | auth, interceptor, single-flight refresher |
| 35 min | the single-flight tests |
| 45 min | catalog, search, detail |
| 25 min | UI states and the money path |
| 55 min | Android setup, on-device verification, CI, docs |

The last block is larger than it looks like it should be, and that is the
honest part: getting it onto a handset is where five real defects turned up,
every one of them after `analyze` was clean and the whole suite was green.

---

## With more time

1. **Offline cache (Isar/Drift).** Offline is currently only an error message;
   the last successful page should stay readable, marked as cached.
2. **Refresh proactively.** The JWT carries `exp`, so the token could be rotated
   ~30 seconds before it dies, making `401` the fallback path rather than the
   normal one. Same `TokenRefresher` infrastructure, just a different trigger.
3. **Declarative navigation (go_router).** `Navigator.push` is fine for two
   screens, but deep-linking to `/product/:id` needs an auth-aware router.
4. **Integration test** that genuinely waits out the one-minute token, so the
   "transparent refresh" claim is asserted by CI and not only by hand.
5. **Backoff and telemetry** around repeated refresh failures — how often the
   refresh path fires is worth knowing in production.
6. **A real FX rate** (endpoint plus cache) instead of a display constant, if
   Rupiah prices ever need to be accurate rather than a formatting demo.
