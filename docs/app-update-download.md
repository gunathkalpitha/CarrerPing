# Step 06.14 - Secure APK download and SHA-256 verification

**Update now** now invokes a real streaming download through the existing
`appUpdateActionProvider`. The optional dialog shows byte counts, known-length
percentages or indeterminate progress, cancellation, verification, retryable
failure, and verified readiness. Ready means the APK bytes were verified; it
does not mean CareerPing was installed or updated. Step 06.15 now adds an optional
Install update action, FileProvider and app-specific permission flow; see
[secure Android installation](app-update-installation.md). There is no mandatory
enforcement, background worker, persistent resumption or separate debug preview UI.

## Architecture and dependencies

| Layer | Responsibility |
| --- | --- |
| `domain/models/apk_download.dart` | Immutable typed phases/failures, progress, target matching and `VerifiedApk` binding |
| `data/download/apk_transport.dart` | Isolated native HTTP session, cancellable waits and explicit redirect policy |
| `data/download/apk_storage.dart` | App-private temporary attempts, native writes, ownership, bounded cleanup and atomic promotion |
| `data/download/apk_verifier.dart` | Streaming SHA-256 of the actual stored file |
| `data/download/apk_download_service.dart` | One active operation, size/time limits, eligibility checks, cleanup and state transitions |
| `features/app_update/apk_download_controller.dart` | Riverpod state adapter, start/cancel commands and app-scope lifecycle cancellation |
| `features/app_update/apk_download_status.dart` | Progress, file sizes, safe error/ready messages and Cancel download |
| Existing presenter/dialog | Optional navigation, selected-target binding and existing action integration |

`lib/core/providers.dart` composes injectable transport, store, verifier, clock,
policy, service and controller dependencies. The root-scope service owns the
operation and temporary file, independently of a dialog widget's lifetime.
Reading providers still does not fetch or download. Update detection scheduling,
local Remote Config defaults, validation and debug smoke commands are preserved.

The repository exposes its existing tagged GitHub URL validator and reuses the
same build/version/checksum rules at the download boundary. No separate relaxed
download parser is introduced. `crypto ^3.0.8` is now a direct dependency for
standard SHA-256; version 3.0.8 was already present transitively in the lockfile.
No resolved dependency versions were changed. Existing `path_provider` and
`path` supply storage; native `dart:io` supplies streaming transport without
sharing the job sources' Dio interceptors or configuration.

## Download lifecycle and limits

```text
idle -> downloading -> verifying -> ready
                  \-> cancelled / failed -> explicit manual retry
```

1. Reserve the single operation before any await. Duplicate calls share its
   future, including calls requesting another build. A new target never replaces
   an active operation silently.
2. Revalidate enabled/fresh update metadata and the current eligible controller
   result. The selected build, version, URL, checksum, minimum build and force
   flag must match. Neither stale cached results nor loading states qualify.
3. Create a private attempt, stream response chunks directly into the partial
   file with backpressure, and report bytes after successful writes.
4. Reject empty responses, length disagreement and excessive size. Close and
   flush the writer, then enter `verifying` and stream the disk bytes through
   SHA-256. Verification does not trust the network stream's digest alone.
5. Reject a mismatch. Revalidate eligibility, atomically rename the partial
   file in the same directory, and revalidate again after the asynchronous
   rename. Only then publish `VerifiedApk(path, buildNumber, sha256, bytes)`.
6. Failed/cancelled files are deleted before the operation releases its slot.
   Cleanup failure produces an explicit failure and never exposes readiness.

`ApkDownloadPolicy` defaults (injectable through `apkDownloadPolicyProvider`):

| Limit | Default |
| --- | --- |
| Maximum APK bytes | 200 MiB = 209,715,200 bytes |
| Maximum redirects | 5 |
| Connection/response-header timeout per request | 20 seconds |
| Network/read inactivity timeout | 30 seconds |
| Maximum overall operation duration | 15 minutes |

The byte cap is checked against Content-Length and every received chunk before
writing, and again during disk verification. Missing Content-Length is supported;
progress remains indeterminate while bytes accumulate. A dishonest length cannot
bypass the cap. Declared-length disagreement is rejected rather than promoting
a truncated or ambiguous response. There are no automatic retries.

The overall deadline aborts transport and requests cancellation. Outstanding
file-system calls are awaited before cleanup and another operation can start;
they cannot safely be force-cancelled by Dart. A permanently hung OS file call
therefore requires restarting the process rather than overlapping writes.

## Download security

- Initial URLs must match the existing HTTPS tagged-APK path under
  `github.com/gunathkalpitha/CarrerPing/releases/download/<tag>/<asset>.apk`.
  The initial URL cannot contain credentials, query strings, fragments, encoded
  paths or a nonstandard port. Checksum metadata must be exactly 64 hex digits
  before any file or network operation.
- Automatic redirects are disabled. Every redirect, including relative ones,
  is resolved and checked before the next request. Only HTTPS/default port,
  without userinfo or fragments, is accepted. Exact host allowlist:
  `github.com`, `release-assets.githubusercontent.com`,
  `objects.githubusercontent.com`, `github-releases.githubusercontent.com`.
  GitHub-hosted redirects must also pass the repository/tagged-APK validator.
  Signed query strings are permitted on the explicit CDN hosts only.
- The client sends no authorization headers, login credentials or cookies;
  every redirect is a fresh request. No shared interceptors or cookie jar exist.
  CDN signed URLs remain internal and are not logged or shown in error messages.
  TLS uses normal platform certificate verification, with no insecure override.
- Only a full HTTP 200 response is accepted; error/partial statuses and encoded
  bodies other than identity are rejected. HTTP bodies and redirect cleanup
  have bounded waits. Requesting identity bytes avoids transparent decompression
  invalidating file-size accounting.
- All filenames are internal: `attempt-<random>/payload.part` and `payload.apk`.
  Remote path names and Content-Disposition are never used as local paths.
  No external storage permissions are requested.
- Only verified disk bytes become ready. Target changes or detection expiry
  revoke readiness immediately and delete the retained file. Existing ready
  files are never reused by a subsequent start: retry creates a fresh download.
  There is no persistent verified cache or trust in a previous process's file.
- User messages use typed, allowlisted failures. Raw network errors, filesystem
  paths, Firebase options, credentials and signed URLs are not exposed.

GitHub documents release downloads and redirects in its
[release asset API](https://docs.github.com/en/rest/releases/assets). The existing
release workflow already publishes `CarrerPing.apk` and `CarrerPing.apk.sha256`;
it was inspected and left unchanged. This service trusts the validated Remote
Config checksum, not a checksum downloaded from the same CDN during the attempt.

## Storage ownership and cleanup

On Android, `getTemporaryDirectory()` supplies app-private cache storage. A
dedicated `careerping-apk` child contains attempts and `download.lock`. Native
disk tests inject a separate temporary root; production never writes to shared
Downloads or external storage.

The store reserves a Flutter-engine-wide `IsolateNameServer` slot before opening
an exclusive nonblocking OS file lock. Both are held through the active attempt
and retained verified file. The engine gate prevents another isolate/provider
from opening and closing the same process-scoped POSIX lock. The OS lock protects
against other processes. This distinction follows Dart's documented
[file-lock semantics](https://api.dart.dev/dart-io/RandomAccessFile/lock.html).
Download workers or separate Flutter engines are outside this phase's scope.

Abandoned attempts are cleaned only after acquiring ownership. Cleanup validates
that an attempt is a directory strictly inside the dedicated root, deletes only
the two fixed payload names, does not follow directory links, and removes the
now-empty attempt. It never recursively deletes unknown contents or unrelated
paths. A writer/flush failure does not prevent attempting to delete rejected
bytes after closing the writer. If the OS refuses deletion, the user receives
cleanup failure and the next owned attempt tries cleanup again.

Normal scope disposal cancels and deletes the owned file. On abrupt process
termination the OS releases its lock; a later download removes abandoned partial
or completed files before creating a fresh attempt. No attempt is restored as
ready after restart. OS cache eviction can also remove a file: installation
support must later check existence and integrity again immediately before use.

## Dialog, cancellation and retry behavior

- **Update now** starts the real action. Active states disable duplicate taps.
  Progress and messages inherit Material 3 light/dark theme colors. Status is
  outside long scrolling notes; accessibility labels and minimum button targets
  remain present. No message claims installation or an updated application.
- **Cancel download** keeps the optional dialog open. Cancellation closes the
  HTTP session, stops stream consumption, waits for outstanding writes, and
  deletes the attempt. **Retry download** then starts a fresh operation.
- **Later**, Back or barrier dismissal cancels active work and suppresses that
  build for the existing app session. A newer build may still be presented.
- Backgrounding/inactivation cancels the visible active download and withdraws
  the optional dialog without treating it as a user dismissal. Resume uses the
  existing eligibility/check rules. There is no intentional background transfer.
- Ordinary widget rebuilds and presenter remounts do not own or cancel the
  service. A remounted eligible dialog reconnects to the same operation/status.
- A loading, invalid, disabled, failed or changed detection result cancels the
  selected operation; readiness is revoked when no longer eligible. A new remote
  build or changed security metadata replaces the prompt, never the active
  download. The new prompt waits for previous cleanup before enabling its action.
- Force/minimum-build detection remains internal; **Later** is always available.

The legacy `downloadUnavailable` action outcome remains injectable for isolated
presentation tests; it is not the production default. The default action returns
`downloadHandled` and the separate typed download state supplies feedback.

## Automated validation

Tests use injected streams, native temporary files, a controlled loopback server,
and fake Firebase/package metadata. They never depend on live GitHub/Firebase.
Coverage includes streaming, known/unknown progress, a standard SHA-256 vector,
stored-byte corruption, checksum metadata/mismatch, CDN redirects and rejection,
HTTP/connection/body failures, timeouts/deadlines, cancellation, manual retry,
duplicate requests, size limits with missing/dishonest lengths, insufficient
storage and filesystem failures, partial cleanup, same-process/cross-isolate
ownership, stale/changed metadata, expiry during promotion, state readiness,
dialog progress/cancel/retry/verification, remounts and lifecycle/disposal safety.

```powershell
flutter analyze
flutter test
flutter test --dart-define=APP_UPDATE_SMOKE_TEST=true test/app_update_smoke_test.dart test/app_update_source_test.dart test/app_update_lifecycle_test.dart test/app_update_dialog_test.dart test/apk_download_dialog_test.dart
git diff --check
```

Validation on Windows: `flutter analyze` reported **no issues**. The complete
suite passed **299 tests**, with one existing opt-in live-source skip. The
opt-in smoke/source/lifecycle/optional-dialog/download-dialog run passed all
**64 tests**. The complete suite includes **68 new download tests**: 50 service,
5 native storage, 1 controlled native transport and 12 dialog/integration tests.
`git diff --check` passed. No existing tests were skipped or removed by this step;
legacy placeholder presentation tests explicitly inject their original action
while the new integration tests exercise the production download action.

## Remaining limitations

Step 06.15 adds Android installation, a narrow FileProvider and permission handling.
The separate native installation layer rehashes bytes and checks package identity,
build, minimum SDK and signing certificates before handoff. The download layer
continues to establish byte integrity against trusted metadata.
The Remote Config trust boundary and device clock remain prerequisites.

Live Android HTTPS/CDN downloads, Android low-storage conditions and abrupt
process death still need physical-device validation. Automated storage/native
transport checks run on the host OS and inject errors for low-storage scenarios.
There is no persistent resume or background worker. An unexpected CDN hostname
is deliberately rejected until the explicit allowlist is reviewed in code.
Only publicly downloadable assets are supported; no authenticated/private-release
download flow is implemented.
No Firebase Console, app version, signing, CI/CD or existing database logic has
been changed, and no commit, push, release or tag is created by this step.
