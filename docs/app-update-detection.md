# Step 06.9 — App update detection

The foreground app starts a non-blocking update check after its first frame and
on resume. The existing startup future, job services, database, WorkManager and
notification flows are unchanged. Detection remains separate from presentation.
Step 06.12 adds an optional dialog and Step 06.14 adds explicitly requested APK
downloads with integrity verification. Detection never downloads automatically;
Step 06.15 separately offers user-requested Android installation after native
checks. Detection itself performs no installation, FCM or configuration publishing.

## Layers and injection

- `AppUpdateInfo`, `InstalledAppVersion` and `AppUpdateCheckResult` are immutable
  domain values. The domain does not depend on Firebase or platform plugins.
- `FirebaseAppUpdateConfigSource` lazily resolves Firebase, initializes its
  local settings/defaults once, and calls `fetchAndActivate`. It preserves
  value-source, last-success timestamp and fetch-status metadata. A false
  activation result means unchanged values, not a failed fetch.
- `PackageInfoAppUpdateSource` reads the installed package through the existing
  `package_info_plus` dependency; the installed version/build is not hardcoded.
- `AppUpdateRepository` validates snapshots, compares builds, coalesces requests
  and returns typed outcomes. Config source, package source, clock and timings
  are injectable. It has no dependency on job services or SQLite.
- `AppUpdateController` exposes Riverpod idle/loading/result state and retires
  expired metadata. Disposed providers ignore late completions.
- All providers are composed in `lib/core/providers.dart`. Reading a provider
  does not fetch. `lib/app.dart` explicitly triggers lifecycle checks.

`package_info_plus` was already present when implementation began. No additional
dependencies or application-version changes were needed.

## Remote Config contract

| Parameter | Type | Local default | Enabled-update validation |
| --- | --- | --- | --- |
| `latest_version` | String | `0.0.0` | SemVer-style major.minor.patch, optional prerelease/build metadata |
| `latest_build_number` | Number | `1` | Positive integer, at most 2147483647 |
| `minimum_build_number` | Number | `1` | Positive integer, at most latest build |
| `apk_download_url` | String | Empty | HTTPS tagged APK asset in the expected repository |
| `release_notes` | String | Empty | Explicit remote string; empty is permitted |
| `force_update` | Boolean | `false` | Strict true/false |
| `update_enabled` | Boolean | `false` | Strict true/false; false disables detection |
| `apk_sha256` | String | Empty | Exactly 64 hexadecimal characters; normalized to lowercase |

For enabled updates all eight fields must come from remote values, so an
incomplete server template cannot silently combine with local defaults. Build
strings are parsed strictly; fractional, negative, zero and overflowing values
are rejected. Installed metadata must identify `lk.personal.jobseeker_alert`.

Trusted URL shape:

```text
https://github.com/gunathkalpitha/CarrerPing/releases/download/<tag>/<asset>.apk
```

Credentials, query strings, fragments, encoded paths, other hosts/repositories,
non-HTTPS URLs, nonstandard ports and floating `releases/latest` links are
rejected. Owner/repository spelling is canonical and case-sensitive. Tags and
asset names use ASCII letters, digits, dots, underscores, plus signs and hyphens.
The trust boundary is in code, not another remotely supplied parameter.

## Decisions and freshness

An update is available only when updates are enabled and latest build is strictly
greater than installed build. Display versions never determine ordering.
An available update is mandatory only when `force_update` is true or installed
build is below minimum build. Equal/newer installed builds never require updating.

Outcomes are `disabled`, `available`, `upToDate` or `failed`, with `isSuccessful`
and typed failure reasons. Riverpod additionally distinguishes idle and checking.
Invalid/unavailable metadata, failed fetches and timeouts return failure without
exposing an actionable update. No previous mandatory result is used as fallback
after a failed refresh.

Firebase fetch timeout is 10 seconds; its minimum fetch interval is five minutes.
The complete check has a 20-second timeout. Completed attempts have a one-minute
foreground cooldown, including failures, to prevent resume/rebuild request storms.
Concurrent callers share one result future.

Step 06.19.1 reduces latency without changing the trust lifetime:

| Setting | Location | Previous | Current |
| --- | --- | --- | --- |
| SDK minimum fetch interval | `app_update_source.dart`: `appUpdateFetchInterval` | 60 minutes | 5 minutes |
| Foreground cooldown | `app_update_repository.dart`: `checkInterval` | 5 minutes | 1 minute |
| Maximum metadata age | `app_update_source.dart`: `appUpdateMaximumConfigAge`, used by repository `maximumConfigAge` | 1 hour (previously coupled to fetch interval) | 1 hour (independent constant) |
| Firebase fetch timeout | `app_update_source.dart`: `appUpdateFetchTimeout` | 10 seconds | 10 seconds |
| Overall operation timeout | `app_update_repository.dart`: `checkTimeout` | 20 seconds | 20 seconds |

Startup and resume still initiate non-blocking checks. Repeated lifecycle events
join an in-flight check or reuse its completed result until the one-minute
cooldown ends. The Firebase SDK separately enforces its five-minute interval;
calling the adapter once per minute does not force a network fetch each time.
Failures and throttled checks retain the same cooldown and never fall back to
an old mandatory decision. No periodic/background polling, manual check button,
FCM, Settings navigation change or installation feedback change is introduced.

Five minutes is a minimum fetch interval, not a detection deadline. A successful
network check still needs a startup/resume event after the SDK cache expires.
An app left continuously in the foreground does not poll; offline devices and
server-side throttling can delay detection longer. Existing one-hour metadata
freshness checks, dialog suppression, optional behavior and secure download/APK
installation validation remain unchanged. These are local client settings, not
changes to production Remote Config values or the release workflow.

Step 06.10 adds opt-in debug diagnostics and an explicit local VM-service refresh
command. That command temporarily bypasses the two cooldowns while preserving
timeouts, single-flight checks, validation and freshness. Normal production
checks retain the settings above. See [physical-device smoke instructions](app-update-smoke-test.md).

A successful SDK snapshot is fresh for at most one hour from last successful
fetch; epoch, expired and future timestamps are rejected. Recent SDK-cached
snapshots are allowed within that window, even when activation reports unchanged.
The controller clears metadata at expiry without fetching, and consumers must
evaluate mandatory state using the current clock:

```dart
final state = ref.watch(appUpdateControllerProvider);
final result = state.asData?.value;
final mandatory = result?.isMandatoryAt(
  ref.read(appUpdateClockProvider).now(),
) ?? false;
```

Do not persist a mandatory boolean or hold an old result as an enforcement rule.
The expiry timer does not extend a decision's lifetime if the wall clock moves
back. Timestamp validation still relies on the device clock being reasonable.

A Dart timeout cannot cancel a native platform-channel operation. After timeout,
the failed result returns promptly, but its single-flight reservation remains
until the native operation settles. Late values are discarded, never promoted
into a mandatory result. A permanently hung plugin call therefore requires an
app restart rather than spawning overlapping fetches.

## Validation and next step

Step 06.19.1 validation on Windows: 132 targeted update tests, 363 full-suite
tests (one existing opt-in live-source skip), and 152 tests with
`APP_UPDATE_SMOKE_TEST=true` passed. `flutter analyze` and `git diff --check`
passed. Coverage includes the 60-second cooldown boundary, rapid lifecycle
transitions, concurrent checks, network failures, Firebase throttling, unchanged
one-hour freshness, optional dialogs, and debug interval restoration/recovery.
These injected tests do not measure physical-device Firebase detection latency.
The new client timing policy takes effect after building and installing it.

Tests cover build ordering, disabled/forced/minimum updates, malformed metadata,
repository URL restrictions, checksum format, stale/failed snapshots, unavailable
services, timeouts, concurrent calls, cooldowns, expiry and provider disposal.
Firebase and PackageInfo adapters are tested with injected dependencies. An app
lifecycle test holds a check pending while onboarding remains usable, checks
pause/resume coalescing and verifies the optional dialog and session dismissal.

Original Step 06.9 validation: 83 update-specific tests passed. The complete suite
passed with 188 tests and one existing opt-in live-source skip. `flutter analyze`
and `git diff --check` passed. No live Remote Config fetch was needed by tests.

No Firebase Console values or release assets were changed. Live Firebase/device
verification remains a smoke test with an explicitly prepared template. This
detection service validates SHA-256 metadata format; Step 06.14 separately verifies
downloaded bytes. APK signature/installation handling belongs to a later step.

Step 06.12 implements the optional prompt, rechecks freshness before acting, and
keeps mandatory detection internal without blocking the user. See
[optional update dialog](optional-app-update-dialog.md) for architecture,
session behavior, validation and remaining work.
