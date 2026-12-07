# CareerPing

Personal Android vacancy alerts from **jobseeker.lk**, implemented in Flutter. Android 8.0+; no account, backend, analytics, ads, WhatsApp access or enabled AI provider.

## Run

Built with Flutter 3.47.7 / Dart 3.13.5, Android compile SDK 36 and NDK 27.0.12077973. Notification and platform plugin versions are pinned to compatible versions so the build can use these installed tools. SQLite 3 native assets are provided by the current sqlite3 package; the deprecated sqlite3_flutter_libs shim is unnecessary. Install Android Studio's SDK and accept SDK licenses yourself if prompted.

```powershell
flutter pub get
flutter run
```

Connect an Android phone with USB debugging enabled, or start an Android emulator. To create an installable development APK:

```powershell
flutter build apk --debug
```

Output: `build/app/outputs/flutter-apk/app-debug.apk`. This is a debug-signed build for personal sideloading. Distribution requires your own signing configuration and source-owner permission.

Smaller release APKs have also been built successfully:

```powershell
flutter build apk --release --split-per-abi
```

| File in `build/app/outputs/flutter-apk/` | Device | Size |
| --- | --- | --- |
| `app-arm64-v8a-release.apk` | Most modern Android phones | About 25 MB |
| `app-armeabi-v7a-release.apk` | Older 32-bit ARM phones | About 23 MB |
| `app-x86_64-release.apk` | Android x86 emulator | About 27 MB |

These release builds currently use the local development signing key for personal installation. Use your own signing setup before any distribution. Kotlin incremental compilation is disabled to support Windows projects and Pub caches on different drives.

The release app was smoke-tested on the Android 36.1 emulator: a clean install and setup fetched real posts, produced seven matches with the starter rules, displayed a grouped notification, opened Matches when tapped, saved a vacancy, and loaded its full description with contact buttons. Screenshots: [Home](docs/screenshots/home.png), [Onboarding](docs/screenshots/onboarding.png), [Detail](docs/screenshots/detail.png).

## First use

1. Edit starter keywords and optionally allow notifications during onboarding.
2. Home checks the source and shows **Matches**, **All new**, and **Saved**. Pull down or use refresh to check manually.
3. Tap a vacancy for its description and application links; bookmark or swipe right to save. Swipe left to dismiss; the snackbar can undo dismissal.
4. Preferences separates **Match rules** and **Schedule**. Choose category AND/OR logic, role chips and technology groups from a searchable dropdown. Preview results before saving. Saving refreshes current matches while keeping saved/read flags and preventing fresh alerts for previously seen posts.
5. Schedule supports 15/30/60-minute presets, custom 15–240-minute intervals, selected days, active windows and quiet hours in Sri Lanka time. Manual checks bypass active days/hours but still respect quiet hours and source back-off.
6. Diagnostics shows radar health, source, last check, schedule, run counts and expandable errors. Export a JSON log or open Android battery/notification settings.

Default includes: `software engineer, flutter, react, intern`. Default excludes: `senior, sales, teacher`. Default category: IT Jobs. Existing installations keep their settings and saved jobs when upgrading. Rule previews use the latest 20 locally fetched posts and never send alerts.

Version 1.1 adds the CareerPing wordmark in locally bundled Outfit, Hanken Grotesk body text, ivory/indigo/coral light and dark themes, a generated offline cover, a hero that scrolls away, pinned vacancy tabs and guided preferences. See [design and image provenance](docs/careerping-design.md). Updated screens: [Home](docs/screenshots/careerping-home.png), [Preferences](docs/screenshots/careerping-preferences.png), [Technologies](docs/screenshots/careerping-technologies.png).

## Implementation

Version 1.1.1 makes the home bell open a persistent notification inbox. Its red badge counts unread in-app job alerts, hides at zero and displays 99+ for larger counts. The inbox offers All alerts / Unread filters, individual read actions and Mark all read. Opening a vacancy marks its alert read; opening the inbox alone does not. Alerts are recorded even during quiet hours or when Android notifications are disabled. Schema version 2 preserves existing jobs, settings and saved items and seeds alert history from existing matches and their read states. Later preference changes do not generate alerts for historical jobs.

- **Fetching:** REST first; RSS and CoverNews HTML fallback, remembered between checks. Category IDs are discovered once; REST combines selected categories in one request for 20 posts. Normal checks fetch one listing page. Initial discovery and weekly robots refresh require extra requests. A detail screen fetches one HTML page on demand.
- **Network:** clear app User-Agent, conditional requests where supported, 15-second connect / 30-second total request limits, bounded 2 MB streamed responses, at most two retries for transport/server failures. HTTP 403/429/challenges stop fallback and trigger persisted back-off. No crawl pagination.
- **Rules:** categories AND roles/keywords AND technologies must pass. Within each block choose Any (OR) or All (AND). Aliases within a technology group use OR and score once; selecting a keyword again as its technology does not double-count it. Title=3 and excerpt=1. Exclusions and Colombo closing dates apply. Unknown dates remain eligible. Matching uses titles and the stored post preview, not full detail pages.
- **Storage:** Drift SQLite with unique URLs, versioned schema, read/save/dismiss flags, all fetched posts, run logs, persistent source state and a notification outbox. Settings use uncached `SharedPreferencesAsync` across isolates. Android backup is disabled.
- **Reliability:** transactional ingest writes seen keys and jobs/outbox together. A SQLite lease prevents overlapping runs. Failed notifications stay pending; stable Android IDs replace notifications after a crash/retry. OS delivery and SQLite acknowledgement cannot be atomic, so exactly-once audible delivery across a crash is not guaranteed.
- **Background:** one WorkManager task, connected-network constraint, update policy, independent services in the callback isolate. Android controls timing. Quiet hours release pending alerts during the first eligible check; expired pending jobs are discarded. More than three matches produce one summary.
- **Retention:** keep saved jobs; remove unsaved jobs more than 30 full days after closing, unknown-deadline jobs after 90 days, seen keys after 90 days, and logs after 30 days. Cache bounded plain text, never images. Storage/data/battery targets need device measurement.

The optional AI interface remains disabled. There are no provider keys or third-party AI requests.

## Tests

```powershell
flutter analyze
flutter test --concurrency=1
# Optional live-source check; makes a few site requests.
flutter test test/live_source_test.dart --dart-define=LIVE_SOURCE=true
# Regenerate Drift code after schema changes.
dart run build_runner build
```

Verified during implementation: static analysis is clean and 79 automated tests pass, including notification inbox persistence and read states, badge/navigation, database migration, category/technology AND rules, custom scheduling, upgrade defaults, reclassification, dropdown interaction and rule previews. The notification inbox, unread badge and Mark all read were verified on an emulator upgrade with existing saved jobs and settings preserved. See the [notification screen](docs/screenshots/careerping-notifications.png). Release APK builds, the live-source smoke test and earlier emulator flows have also been verified. Fixtures captured on 6 December 2026 cover API, RSS, three listing contexts and a full post. Captures from three different days and the 48-hour real-phone checks remain acceptance tasks.

If Windows deletes Flutter's system temporary test compiler folder, use a local temporary directory:

```powershell
New-Item -ItemType Directory -Force .tmp | Out-Null
$env:TEMP = Join-Path (Get-Location) '.tmp'
$env:TMP = $env:TEMP
flutter test --concurrency=1
```

See [source verification](docs/source-verification.md) and [device acceptance checks](docs/device-checks.md).


