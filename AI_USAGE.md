# How this was built

I used **Claude Code (Claude Opus 5)** to build this project. Disclosing that
here because I would rather be judged on how I direct and verify a tool than on
a pretence about how the code appeared.

## The short version

The opening prompt was the take-home brief, pasted verbatim. From there it was
a directed session: I set the goals, made the calls on trade-offs, and — this is
the part that mattered — insisted the thing be proven on real hardware rather
than accepted because it looked correct.

## Workflow

1. **Contract first.** Before any code, the live API was probed with `curl` —
   `/auth/login`, `/auth/refresh`, `/auth/me`, `/products`, plus the failure
   shapes (`400 Invalid credentials`, `401 Access Token is required`,
   `403 Invalid refresh token`). The error mapping in `failure_mapper.dart`
   follows what the server actually returns, not what the docs imply.
2. **Implementation**, reviewed decision by decision as it went.
3. **`flutter analyze` + `flutter test`** on every change.
4. **Build, install and drive the app on a physical device** (OPPO CPH2859,
   Android 16), including reading the encrypted prefs file with `run-as` and
   capturing the HTTP trace from `logcat`.

Step 4 is where the interesting failures were. Everything below passed
`analyze` and the whole test suite before it was caught.

## What only surfaced by running it

| Defect | Why the tests missed it |
| --- | --- |
| `INTERNET` permission only in the debug/profile manifests — a release build would have shipped with no network at all | `flutter create` default; unit tests never touch a manifest |
| Pull-to-refresh reloaded only the catalog. `/products` is not actually protected on dummyjson, so `/auth/me` was the sole endpoint that could return `401` — and nothing re-triggered it. The headline feature was **undemonstrable at runtime** | the single-flight test drives the interceptor directly, so it never needed a UI affordance |
| Interceptor ordering was backwards — the logger was registered before `AuthInterceptor`, so the trace never saw the `Authorization` header it was supposed to evidence | logging is invisible to assertions |
| The HTTP logger used `dart:developer`, which only reaches DevTools. The README told a reviewer to verify via `flutter run`, where nothing would ever appear | no test reads logs |
| `flutter_secure_storage` 11 requires `compileSdk 37`, above what AGP 9.1 supports — and the installed platform is named `android-37.0`, so `android-37` cannot resolve at all. Pinned to 10.3.1 | Gradle never runs in `flutter test` |
| The header gradient used `scheme.primary`. In a dark scheme that role is a *light* tone, so the header rendered as a pale block with dark text inside a dark app | no test asserts on colour |
| `filledButtonTheme` carried `minimumSize: Size.fromHeight(54)`, and `Size.fromHeight` means width **infinity** — every filled button in the app demanded full width, which pushed dialog actions onto their own line | widget tests find buttons by key, not by layout |
| The list rendered `price × (1 - discountPercentage/100)` as a discounted price. dummyjson documents no relationship between those two fields, so that number was invented | the tests asserted the arithmetic, which was never the problem |

There was also one moment worth recording: an on-device refresh appeared to
fail, and the tentative read was "possible bug". Rather than ship that
conclusion, the logging was fixed first — and the trace showed the code was
fine; the synthetic `adb input swipe` had simply released below
`RefreshIndicator`'s trigger threshold. The lesson I took from it is the one I
would apply on a team: don't escalate a suspicion into a diagnosis before the
instrument is trustworthy.

## What I can answer for

The design decisions are documented with their reasoning in `README.md` and in
the commit messages — why the refresher publishes its future before the first
`await`, why a plain `Interceptor` instead of `QueuedInterceptor`, why the stale
token is passed into `refresh()`, why login state is split from session state,
why prices are converted rather than displayed raw. Ask me about any line of it.

## On the tests

They are not decoration. The single-flight test wires the real `AuthInterceptor`
and `TokenRefresher` over a fake transport and asserts the call count directly —
including the detail that each request is snapshotted, because the interceptor
replays the same `RequestOptions` object and holding a reference would make the
test pass for the wrong reason.
