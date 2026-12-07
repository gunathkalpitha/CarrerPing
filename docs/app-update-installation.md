# Step 06.15 - Secure Android APK installation

The optional update dialog offers **Install update** after a verified download.
Android always supplies the final installation UI. Opening that UI, receiving an
activity result, or returning to CareerPing never establishes update success.
The existing PackageInfo-based check reads the actual installed version/build on
the next application startup. No persisted success flag is used.

## Architecture

| Component | Responsibility |
| --- | --- |
| `apk_installation.dart` | Typed validation, permission, handoff, returned and failed states and safe messages |
| `apk_installer.dart` | Injectable interface and `careerping/apk_installation` MethodChannel adapter |
| `ApkInstallationController` | Root-scope single-flight coordination, current eligibility, permission return and final confirmation |
| Existing download service | Owned source-file lease while native preparation reads verified bytes |
| `ApkInstallPolicy.kt` | Canonical paths, hashing, package/build/SDK/signing checks and process-wide handoff ownership |
| `AndroidApkInspector.kt` | Fresh PackageManager installed/archive identities and certificate APIs |
| `ApkInstallBridge.kt` | Worker-thread checks/copy, snapshots, Android intents, URI grants, result handling and cleanup |
| `ApkFileProvider` and `apk_install_paths.xml` | Read-only content URI access limited to the private snapshot directory |
| Existing presenter/dialog and installation status | Optional actions, permission explanation, recovery and accessible feedback |

Providers in `lib/core/providers.dart` inject the bridge and coordinator. Reading
them never opens Android settings or an installer. The only dependency added in
this step is test-scoped **JUnit 4.13.2**; FileProvider was already available on
the Android compile classpath. No Flutter/runtime dependency was added. Minimum
SDK **26**, application version, release signing and workflows are unchanged.

## Validation and handoff

1. Installation accepts update metadata, not a user-selected path. It claims
   `VerifiedApk` through the existing download service. Unowned, incomplete,
   different-target or stale downloads cannot enter the normal handoff flow.
2. Enabled/fresh update eligibility and target identity must still agree with
   current detection. Native requests require a positive expected build/size,
   exactly 64 lowercase SHA-256 hex digits and at most **200 MiB**.
3. Native source paths must be canonical completed files inside
   `cacheDir/careerping-apk/attempt-*/payload.apk`. Traversal, relative paths,
   symlink escapes, missing files and arbitrary paths are rejected. Known system
   aliases in the cache root's parent path are resolved safely.
4. Actual file bytes are streamed through SHA-256. PackageManager verifies that
   the archive identifies this installed package, its versionCode exactly equals
   the expected remote build, it is newer than the actual installed build, and
   its minimum SDK is supported by this device.
5. Nonempty **current signing certificate sets must match exactly**. API 28+
   uses the final/current certificate in single-signer history, or the complete
   current signer set for multiple signers. APIs 26-27 use legacy signatures;
   API 33+ uses typed PackageInfoFlags. Missing/unestablished metadata fails
   closed. Shared historical certificates alone do not authorize a rotated key.
6. Native code creates a private read-only snapshot under
   `filesDir/apk-installation/<build>-<sha256>.apk`, using a random partial file,
   64 KiB buffers, fsync and same-directory rename. It rehashes and inspects this
   copy. Existing snapshots are fully checked again before reuse.
7. The source lease can now be released: Android uses the independently owned
   snapshot, not disposable download-cache storage. Before launch native code
   rehashes and inspects it again on its worker executor, then calls Flutter's
   `confirmLaunch` guard for CURRENT foreground/request/target eligibility.
8. Native code checks activity validity, permission, file stamp/size and actual
   installed build again, reserves a process-wide handoff slot, fsyncs an
   ownership marker, and grants a narrow content URI to an exported **system**
   installer activity. Arbitrary third-party intent handlers cannot receive it.

The documented
[ACTION_INSTALL_PACKAGE](https://developer.android.com/reference/android/content/Intent#ACTION_INSTALL_PACKAGE)
compatibility intent uses `EXTRA_RETURN_RESULT`, a `content://` URI, ClipData and
`FLAG_GRANT_READ_URI_PERMISSION`. It remains available for this project's minimum
SDK, though Android deprecated it in API 29 in favor of PackageInstaller sessions.
This foreground flow is deliberately small and always requires Android user
interaction. A missing system handler produces a safe launch failure.

[FileProvider](https://developer.android.com/reference/androidx/core/content/FileProvider)
is non-exported, read-only, and scoped solely to `filesDir/apk-installation/`.
There are no root/external-storage paths, file URIs, write/prefix grants, broad
storage permissions, root access or silent installation privileges.

## Unknown-app permission and optional UI

- The manifest declares `REQUEST_INSTALL_PACKAGES`. **Install update** checks
  `PackageManager.canRequestPackageInstalls()`.
- Missing permission produces an explanation and **Open installation settings**.
  That explicit action opens `ACTION_MANAGE_UNKNOWN_APP_SOURCES` for this app's
  `package:` URI. No automatic/repeated settings launch occurs.
- Resume joins the existing normal update check, preserving cooldowns. It
  revalidates eligibility and snapshot integrity/compatibility and checks the
  actual permission again. Granting it enables **Install update**; another
  explicit tap is required. Denial leaves **Later** available.
- Leaving ordinary validation cancels its launch intent even if the app resumes
  before native work completes. Explicit settings/installer phases have separate
  return handling and retain their files.
- Duplicate requests coalesce or are blocked. **Later**, Back and barrier
  dismissal remain available; mandatory metadata never makes this UI blocking.
- Failures use typed, allowlisted messages without paths, raw exceptions, signed
  URLs or certificate information. **Download again** recovers missing/rejected
  files through the existing download service and never installs automatically.
- Long permission/error text scrolls independently so actions remain reachable
  with large system text, including the tested 200% scale in both themes.

## Ownership and cleanup

The download service pins the owned source while preparation reads it. Detection
can revoke readiness immediately, but deletion is deferred until that lease is
released. A competing download cannot replace a pinned source.

Installer snapshots outlive the dialog, provider scope and download-cache
cleanup. Activity state preserves ownership/result routing across recreation;
it never restores validation or reports success. A process-wide native gate
prevents overlapping settings/installer handoffs from different Activity
instances and excludes active files from cleanup and grant revocation.

An fsynced `.pin` marker means **possibly shared**, never **installed**. A known
completed first handoff can revoke its URI grant and remove its snapshot. A file
already pinned before preparation may belong to an installer surviving process
death, so it is conservatively retained even after a subsequent attempt returns.
No arbitrary timeout deletes such files.

Startup/preparation cleanup only removes known unshared abandoned files or APKs
whose build is obsolete compared with the **actual installed build**; active
handoff files are excluded. Cleanup is limited to the dedicated canonical root,
with no recursive deletion of unknown paths. Each snapshot is capped at 200 MiB;
the native APK snapshot total is capped at **400 MiB** before admitting a new
copy. Unknown historical pins can consume that quota: another copy is refused
rather than deleting an APK the installer might still require.

After process death there is no automatic success/installation restoration. A
new request needs current metadata and a verified owned download; any existing
native copy is rehashed/reinspected. File I/O cannot safely be force-cancelled,
so ownership remains reserved until native work settles. Android independently
applies its own final installation checks before committing a package.

## Automated validation

Tests use injected native bridges, controlled streams/files and fake metadata;
none depend on live Firebase/GitHub. Native JVM tests exercise hashing and paths,
package/build/SDK checks, missing/multiple/rotated signer policy, mutation after
verification and handoff ownership. Flutter tests cover bridge marshaling/error
mapping, final confirmation, permission grant/denial, resume, duplicates,
disposal, source leases, snapshot retention, recovery, actual installed-version
detection on a new scope, and optional accessible UI.

```powershell
flutter analyze
flutter test
flutter test --dart-define=APP_UPDATE_SMOKE_TEST=true test/app_update_smoke_test.dart test/app_update_source_test.dart test/app_update_lifecycle_test.dart test/app_update_dialog_test.dart test/apk_download_dialog_test.dart test/apk_installation_test.dart test/apk_installer_channel_test.dart test/apk_installation_dialog_test.dart
Push-Location android
.\gradlew.bat :app:testDebugUnitTest --console=plain
Pop-Location
flutter build apk --debug
git diff --check
```

Windows validation: analyzer **clean**; full Flutter suite **350 passed**, one
existing opt-in live-source skip; smoke-enabled suite **115 passed**; native JVM
suite **23 passed**, no skips; debug APK **built successfully**;
`git diff --check` **passed**. Existing download assertions now expect the enabled
Install update action instead of the old disabled verified label. The build
still emits the existing Flutter/Kotlin-plugin migration warning.

## Device checks and limitations

- No Android device installation was performed. JVM policy tests do not emulate
  real PackageManager, URI grants or OEM settings. Test those plus cancellation,
  rotation/process death and result delivery on API 26/27, 28+ and 33+ devices or
  emulators before distributing this flow.
- Use an already available newer APK signed with the installed app's current
  certificate. A production APK signed differently from a local debug app is
  deliberately rejected; do not change signing credentials to bypass the check.
- Legitimate key rotation with different current keys is conservatively rejected
  until complete rotation-capability verification is implemented.
- The compatibility installer intent is deprecated; a future PackageInstaller
  session implementation could provide richer tracking. Neither RESULT_OK nor
  opening Android's installer is treated as application update success.
- Unknown historical snapshots can exhaust the bounded quota until safe
  obsolescence is proven. OS storage clearing and whole-device power failure are
  outside application control. Other device/ABI restrictions are finally
  enforced by Android's installer; this bridge explicitly prechecks minimum SDK.
- No mandatory enforcement, background download, separate debug preview,
  production Firebase change, app-version change, signing/workflow change,
  commit, push, tag or release is included.
