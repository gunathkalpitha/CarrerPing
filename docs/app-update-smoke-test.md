# Step 06.10 - Live Firebase update detection smoke test

This is temporary, opt-in diagnostic tooling for the existing update service.
The tooling does not publish Remote Config, change the application version,
download or install APKs, or send notifications. Step 06.12 adds an optional
dialog for fresh available updates, including results from an explicit smoke
refresh. No Firebase Console edits are required to observe the currently
published configuration.

## Physical Android device

1. Use an Android test device with internet access and automatic date/time
   enabled. Enable Developer options and USB debugging, connect USB, and accept
   the computer's debugging authorization on the device. Install the usual
   Flutter/Android SDK tooling first.
2. Open PowerShell in the project directory:

   ```powershell
   Set-Location 'E:\Projects\Personal projects\Job_filter'
   flutter devices
   ```

   Copy the Android device ID. In the command below replace `ANDROID_DEVICE_ID`
   with that ID:

   ```powershell
   flutter run --debug -d ANDROID_DEVICE_ID --host-vmservice-port=8181 --dart-define=APP_UPDATE_SMOKE_TEST=true
   ```

   Keep this terminal running and the app open in the foreground. If another
   process occupies port 8181, choose another free port. This installs a debug
   app using existing build configuration. A previously installed app with a
   different signing certificate can prevent installation: use a separate test
   device/profile rather than uninstalling an app containing needed data.
3. Watch this terminal for `[AppUpdate]` lines after startup. Ordinary startup
   and foreground checks retain their normal cooldowns, even in this mode.
   Read the installed version/build from the log; this change does not modify
   `1.1.1+3` in the project. Version comparisons use integer builds.
4. Flutter prints an authenticated **HTTP Dart VM Service** URL, for example
   `http://127.0.0.1:8181/AUTH_CODE=/`. Copy the actual URL, including its auth
   path and trailing slash. Do not copy the DevTools URL or WebSocket URL.
   Treat this local debugging URL as private; do not share it in reports.
5. Open a second PowerShell terminal in the same project directory. Replace
   the example URL below with the actual URL from step 4:

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tool\refresh_app_update.ps1 -VmServiceUrl 'http://127.0.0.1:8181/AUTH_CODE=/'
   ```

   `ExecutionPolicy Bypass` applies to that helper process only. The helper
   accepts only loopback HTTP URLs, retains VM authentication, finds the main
   isolate and calls `ext.careerping.appUpdateRefresh`. It prints only the
   accepted flag, result, mandatory flag, failure and rejection reason.
6. Repeat step 5 to explicitly refresh again immediately. This bypasses the
   one-minute foreground cooldown and temporarily sets the Firebase minimum
   fetch interval to zero for that request. The ten-second fetch timeout and
   normal five-minute interval are restored in `finally`. No expiry/validation
   rules are bypassed. Concurrent requests join the current operation; if a
   normal startup fetch is pending, wait for it to settle before requesting
   a new forced check. Firebase server throttling can still refuse requests.
   Metadata freshness remains one hour. If restoring the production interval
   fails, the next ordinary fetch reapplies production settings before fetching.
   A valid available result can now show the optional update dialog. **Later**,
   Back, or tapping outside suppresses that build for the app session; forcing
   another fetch does not reset dismissal. A newer build remains eligible.
   Fully stop and relaunch the app to test the same build's dialog again.
   **Update now** now starts the Step 06.14 download service. Use it only when
   you intend to download the configured APK; a smoke refresh itself never
   downloads automatically. **Cancel download** cancels and allows manual retry.
   Successful verification reports readiness; it does not install the APK.
   Step 06.15 adds a separate **Install update** action with native checks,
   app-specific permission settings and Android's confirmation UI. Do not tap it
   during a detection-only smoke test. See [installation details](app-update-installation.md).
   Mandatory metadata does not make the dialog blocking in this phase.
7. Stop with `q` in the Flutter terminal. Subsequent normal debug launches
   without the define have no diagnostic logs or registered smoke command:

   ```powershell
   flutter run --debug -d ANDROID_DEVICE_ID
   ```

   A change to a dart-define requires stopping and relaunching, not hot reload.
   Profile and release builds cannot enable the logs or forced-refresh bypass,
   even if the define is supplied. No test control is added to the app UI.

## Logs and expected decisions

Illustrative output for a valid optional update (not a statement about the
currently published Firebase values):

```text
[AppUpdate] check started debug_force_refresh=true
[AppUpdate] installed version=1.1.1 build=3
[AppUpdate] debug refresh Remote Config minimum_fetch_interval=0s
[AppUpdate] Remote Config minimum_fetch_interval restored=300s
[AppUpdate] fetch_status=success fetch_succeeded=true last_successful_fetch=2026-12-08T08:00:00.000Z age_seconds=0 fresh=true
[AppUpdate] remote latest_version=1.2.0 latest_build=4 minimum_build=1 update_enabled=true force_update=false
[AppUpdate] result=available mandatory=false failure=none cached=false
```

Check that installed metadata matches the device, the last-success timestamp
is recent, `fresh=true`, and the decision agrees with the build numbers:

| Published configuration | Expected result |
| --- | --- |
| Successful fresh snapshot, updates disabled | `disabled`, mandatory false |
| Valid enabled snapshot, latest build > installed | `available` |
| Valid enabled snapshot, latest build <= installed | `upToDate`, mandatory false |
| Available update with force true or installed < minimum | `available`, mandatory true |
| Invalid enabled metadata | `failed`, `invalidConfiguration`, mandatory false; validation reason logged |
| Stale/future-dated or unsuccessful snapshot | `failed`, mandatory false |
| Network unavailable, timeout or Firebase unavailable | `failed`, typed failure, mandatory false |

An enabled configuration requires all eight Step 06.9 fields from remote values,
including a tagged HTTPS APK URL under `gunathkalpitha/CarrerPing` and a valid
64-character hexadecimal checksum. The smoke tool does not change or weaken
those checks. Unchanged activation (`fetchAndActivate` returns false) is still
successful if the SDK reports a successful fetch with a fresh timestamp.

On an SDK fetch failure the logs show the SDK status and last-success time when
available, but mark the attempted snapshot `fetch_succeeded=false fresh=false`.
If the service cannot be inspected, they show `fetch_status=unavailable` and an
unknown timestamp. SDK failure status may still reflect the preceding attempt;
the explicit success flag and final result identify the current failed check.
URLs, hashes, release notes, raw exceptions, Firebase options and credentials
are not logged. Malformed metadata is sanitized before logging.

For a reversible network smoke check, disable Wi-Fi/mobile data on the device,
invoke the explicit refresh, observe failure without a mandatory update, then
restore connectivity and invoke again. Cached SDK behavior or server throttling
can affect the exact failure type. Do not change production Firebase parameters
to exercise the other branches; unit tests cover those combinations.

The original Flutter terminal is the primary log viewer. Alternatively, with
Android SDK installed at its usual Windows location, replace the device ID:

```powershell
$adb = Join-Path $env:LOCALAPPDATA 'Android\sdk\platform-tools\adb.exe'
& $adb -s ANDROID_DEVICE_ID logcat -v time 'flutter:I' '*:S' | Select-String '\[AppUpdate\]'
```

If the helper reports extension unavailable, keep the debug app running, check
the opt-in define, use the current VM URL, and ensure port forwarding remains
active. Hot restart may change the URL. A rejected `app-not-active` command
means the associated root widget was disposed. No underlying native call is
cancelled by a Dart timeout: an outstanding check stays reserved until it
settles; restart the debug session if a plugin call never completes.

## Automated verification

```powershell
flutter analyze
flutter test
flutter test --dart-define=APP_UPDATE_SMOKE_TEST=true test/app_update_smoke_test.dart test/app_update_source_test.dart test/app_update_lifecycle_test.dart
git diff --check
```

Tests use injected Firebase/package/clock dependencies and do not contact or
publish to Firebase. The opt-in run additionally exercises registration and the
active/disposed VM command lifecycle. The PowerShell helper has also been checked
against a local Dart VM HTTP service. A physical-device Firebase smoke run still
requires the commands above; unit tests and a local VM probe do not establish
that the device can fetch the currently published configuration.

Local validation on Windows: `flutter analyze` reported no issues; the complete
suite passed 200 tests with one existing opt-in live-source test skipped; the
opt-in smoke/lifecycle/adapter run passed all 21 tests. `git diff --check` passed.
No physical-device Firebase result is claimed by this preparation step.
