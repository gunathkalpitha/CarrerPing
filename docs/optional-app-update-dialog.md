# Step 06.12 - Optional app update dialog

The foreground app now presents an optional update dialog after successful
startup when the existing update controller holds a validated, fresh available
update. Onboarding and home use the same presentation coordinator. Startup errors
and loading screens do not show the prompt. No additional Firebase fetch is
triggered by building or presenting the dialog.

## Behavior

- The dialog shows the installed and latest display versions with build numbers,
  the Remote Config release notes, **Update now** and **Later**. Empty notes have
  a clear fallback. Notes render as plain text, never HTML or executable links.
- Material 3 theme colors, inherited CareerPing typography and 22-pixel rounded
  corners match the current design. Notes scroll; actions stay accessible.
  Buttons have at least 48-pixel targets. System text scaling is respected and
  action messages are exposed as live regions, outside the scrolling notes.
- Only a non-loading successful `available` result with enabled updates, a
  strictly newer build and currently fresh metadata is eligible. Disabled,
  up-to-date, failed, malformed, stale, idle, loading (including retained data)
  and provider-error states do not present a dialog.
- There is one dialog ownership slot in the root ProviderScope. Post-frame
  scheduling coalesces state changes and waits for the root navigator. Rebuilds,
  duplicate results and concurrent checks cannot stack prompts. A newer remote
  build can replace a visible older prompt.
- **Later**, system Back and barrier dismissal suppress that build for the
  current app session. The dismissal set survives screen/presenter remounts but
  is never persisted to disk. Newer builds remain eligible. Restarting the app
  starts a new session; hot reload preserves the current one.
- Backgrounding withdraws the route without treating it as a dismissal. Resume
  only presents eligible results after existing lifecycle detection behavior.
  Loading, failed refreshes, disabled configuration, expiry and disposal also
  withdraw the route. Only the owned dialog route is removed; unrelated routes
  are preserved.
- Mandatory metadata still computes correctly in the domain, but every prompt
  is optional: **Later**, Back and barrier dismissal remain enabled. There is no
  mandatory block, intercepted navigation or forced installation.

## Separation of responsibilities

- `app_update_presentation.dart` contains presentation eligibility, the in-memory
  session and the typed injectable update action contract.
- `AppUpdateDialog` renders metadata and handles local button busy/message state.
  It does not fetch, validate raw Remote Config or download anything.
- `AppUpdatePresenter` listens to the existing controller, coordinates navigator
  ownership and lifecycle, withdraws invalid prompts and revalidates eligibility
  immediately before invoking the action. It uses the latest eligible metadata
  for the displayed build, never an old captured mandatory flag.
- `appUpdatePresentationSessionProvider` owns session state;
  `appUpdateActionProvider` supplies the future download integration point. The
  original Step 06.12 placeholder returned `downloadUnavailable`, yielding:
  "Downloading is not yet available. You can continue using CareerPing."
  Step 06.14 replaces that default with the real streaming download service;
  see [APK download and verification](app-update-download.md). The legacy outcome
  remains injectable for presentation tests. Action exceptions produce a safe retry
  message without exposing raw errors. Repeated taps during an action are
  ignored, and completion after dialog disposal does not update dead widgets.
- `CareerPingApp` adds the presenter only once startup data is ready. Existing
  update models, repository validation, fetch intervals, expiry logic and
  debug-only smoke commands remain unchanged.

## Verification

Widget tests cover metadata rendering, plain-text notes, dismissal methods,
session remount suppression, newer builds, duplicates, preloaded results before
navigator readiness, loading with retained data, all ineligible outcomes,
optional handling of mandatory metadata, action injection/failure/single-flight,
freshness checks at tap time, background/resume, route ownership and late action
completion after disposal. Large text (200%) and long notes are checked in light
and dark themes, including visibility of the unavailable-download message.

Integration-level widget tests also use the real repository/controller with
injected sources to verify expiry withdraws the dialog without fetching, and
exercise the full app startup, database/settings/notification initialization,
concurrent lifecycle checks, optional dialog dismissal and suppression on resume.
No live Firebase service or device is used by these tests.

Run:

```powershell
flutter analyze
flutter test
flutter test --dart-define=APP_UPDATE_SMOKE_TEST=true test/app_update_dialog_test.dart test/app_update_smoke_test.dart test/app_update_lifecycle_test.dart
git diff --check
```

Original Step 06.12 validation on Windows: `flutter analyze` reported no issues. The complete suite
passed **231 tests**, with one existing opt-in live-source test skipped. The
dialog/application-lifecycle run passed **32 tests**; the opt-in debug
smoke/dialog/lifecycle run passed **42 tests**. `git diff --check` passed.
The earlier lifecycle test retains its initialization, coalescing and cooldown
assertions and now additionally verifies presentation and dismissal suppression.

## Limitations and next step

Step 06.14 now implements downloading and verification of actual APK bytes.
Step 06.15 adds optional [Android installation and permission handling](app-update-installation.md).
Mandatory update enforcement remains absent.
The checksum format and trusted GitHub URL are still validated by detection. Session suppression is
local to the root ProviderScope/application process and does not survive a full
restart. Native checks remain subject to existing timeout/platform-call limits.
UI eligibility trusts the repository's validated typed result; presentation does
not duplicate the Remote Config parser. Device clock accuracy remains necessary
for freshness checks.

No Firebase Console parameters, app version, signing files,
database logic or workflows are changed. Physical Android testing with actual
Remote Config remains manual; follow [the smoke guide](app-update-smoke-test.md).
The download service now supplies progress, cancellation, retry and byte-integrity
checks behind the injected action. Verified downloads now offer Install update.
