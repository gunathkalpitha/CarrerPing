# CareerPing design — version 1.1

The user's three HTML references informed this native Flutter redesign. The application ID and database path are unchanged, preserving previous installations and saved jobs.

## UI

- Warm ivory, deep indigo (`#382477`) and coral (`#D16A56`), with a matching dark theme and readable system status bars.
- Locally bundled Outfit for branding/headings and Hanken Grotesk for body text. Their Open Font License files are included under `assets/fonts/`.
- A generated offline home photo, a hero that scrolls away, pinned vacancy tabs and cleaner cards with real scores and deadlines.
- Separate Match rules / Schedule sections, quick presets, removable keyword chips, searchable technology groups, editable aliases, a persistent Preview/Save bar and protection against losing unsaved edits.
- Preview explains complete draft rules against 20 downloaded posts without sending alerts. Saving reclassifies current jobs, preserves saved/read flags and does not issue new alerts for old posts.

## Settings navigation and About application (Step 06.19.2)

Home now exposes the existing Settings route through a standard gear with the
tooltip/accessibility description `Settings`. Previously this route used a
sliders icon labeled `Your preferences`, making the destination ambiguous.
The route still uses the existing Navigator push/pop flow and refreshes Home
after returning; Settings retains its unsaved-change confirmation and save logic.
Diagnostics remains in the Home app bar. At Step 06.19.2 there was no separate
Performance destination; the grouped Settings hub below adds one. Diagnostics'
initial provider refresh now runs after the first
frame to avoid invalidating watched providers during route construction.

Settings is titled `Settings`. Its scrollable content ends with a themed
`About application` card containing the existing `AppVersionLabel`. It still
loads installed version/build metadata through the cached package_info_plus
adapter, with explicit loading and unavailable states. The card can hold future
application actions without adding a manual update check or placeholder button.
It appears in both Match rules and Schedule views. Preview/Save remains pinned;
the actions and Home check controls stack for larger text, with Settings also
stacking on narrow screens. No preference storage, update logic or timing changed.

Regression coverage checks Home navigation, app-bar/system back handling,
unsaved edits, Diagnostics navigation, dynamic metadata/loading/failures, and
320x640 layouts at 200% text scale in light/dark themes. Physical-device visual
and TalkBack verification remains a follow-up device check.

Validation on Windows: `flutter analyze --no-pub` reported no issues; the complete
`flutter test --no-pub` suite passed 368 tests with one existing opt-in live-source
skip. The focused Home/Settings/version run passed 24 tests, and the opt-in
`APP_UPDATE_SMOKE_TEST=true` update/dialog/download/installation UI run passed
152 tests. `git diff --check` passed. Version remains 1.1.3+5 and Step 06.19.1's
five-minute fetch interval, one-minute foreground cooldown and one-hour metadata
freshness are preserved. No live Firebase configuration was changed.

## Bottom navigation and vacancy summaries

The main screen now uses labeled Material navigation destinations: Home (matching
vacancies and the existing radar summary), Jobs (all non-dismissed vacancies),
Saved (persisted bookmarks, including saved jobs outside the current match rules),
and Settings (opens the existing Settings route). Returning from Settings restores
the previous destination and retains unsaved-change protection. Android Back on
Jobs or Saved first returns to Home. The duplicate top Matches/All new/Saved tabs
have been replaced by these destinations. Search resets on destination changes;
each list retains its own scroll key. Notifications and Diagnostics remain in the
app bar, alongside the existing Settings shortcut.

`VacancyCard` presents stored titles, source hostname, category/skill tags,
deadline or an honest missing-date fallback, match status/score, read status,
posting time (or first-seen time), bookmarks and a View vacancy action. The source
hostname is explicitly labeled as a source, since there is no stored employer
field. No illustrative company names or vacancy data are added. Save/unsave uses
the existing repository; card and View vacancy taps use the existing detail route.
Swipe save/dismiss/undo and pull-to-refresh remain available. Layouts use the
current theme and wrapping content for small screens and larger text.

Validation on Windows: the complete Flutter suite passed 374 tests with one
existing opt-in live-source skip; analysis and `git diff --check` passed. New
coverage includes actual SQLite save/unsave and Saved-list updates, Settings
return navigation, search reset, Android Back, card actions, missing/expired
metadata and 200% text layouts in light and dark themes. Physical-device visual
verification of this navigation/card redesign remains outstanding. No schema,
application version, release workflow or update timing changes were made.

## Grouped Settings hub

Settings now groups working destinations under Preferences (Job preferences,
Notifications and Monitoring schedule), Appearance (Theme), Advanced (Diagnostics
and Performance), and About (Application information). The dynamic installed
version remains in the footer and information screen. Manual Check for updates
is intentionally deferred, with no placeholder action. The application version
has not changed to match illustrative reference text.

The original editor moved to `preference_editor_screen.dart`; its load/save,
validation, preview, reclassification, scheduling and dirty-back guard are reused.
Job preferences and schedule open the corresponding editor section. Notifications
shows Android permission state, requests permission through the existing service,
opens Android settings through the existing platform channel, refreshes on resume,
and opens the same editor for quiet hours. Time controls stack for small screens
and larger text.

Theme supports System/Light/Dark through an injectable Riverpod controller and
the existing SharedPreferencesAsync dependency. Its separate
`appearance.theme.v1` key avoids rewriting job preferences or background-worker
settings. A failed save leaves the previous appearance intact. The root app uses
the persisted selection with its existing light/dark themes. Performance is a
read-only summary of up to 100 recorded checks, durations, fetched/matched counts
and errors; it makes no battery, memory, CPU or scheduling-guarantee claims.

Final grouped-Settings validation on Windows: all 382 Flutter tests passed, with
one existing opt-in live-source skip. The eight feature-specific tests passed,
including notification permission/channel calls, quiet-hour discard handling,
small-screen time controls, theme persistence/failure handling, real run metrics
and navigation. Analysis and `git diff --check` passed. Android permission panels,
TalkBack and visual appearance still require physical-device verification. No
application version, Firebase parameters, update timing, workflows or dependencies
were changed, and no commits or releases were created.

## Job preference matching

Categories AND roles/keywords AND technologies must pass. Each populated block supports Any (OR) or All (AND). Technology aliases always use OR within their group and score only once. Empty category/technology selections impose no constraint; select at least one role or technology. Matching uses title and the stored excerpt.

Custom background checks support 15–240 minutes, selected days and optional active hours in Sri Lanka time. Overnight windows belong to their starting day. Manual checks bypass days/active hours but retain quiet-hour and source back-off behavior. Android controls actual timing.

Legacy preferences retain their original OR behavior, all days and unrestricted active hours. The rename resets no saved jobs or settings.

## Generated cover

Tool: built-in `image_gen`; no CLI/API key. Final project asset: `assets/images/careerping-cover.png`. The original generation is preserved; the app uses a workspace copy.

Final prompt:

> Use case: photorealistic-natural. Asset type: CareerPing Android app home cover photograph. Create a polished wide editorial photograph of a calm contemporary software professional's workspace, cropped as a mobile banner. A slim open laptop with a softly blurred abstract screen, a tasteful small plant, a coral ceramic cup and a closed ivory notebook sit on a clean desk near daylight. Deep indigo and muted violet tones with warm ivory highlights and a very restrained coral accent. Composition supports white app text over the left half: leave that half quiet, dark and uncluttered; place the photographic desk scene on the right. Wide horizontal composition, about 2.4:1, premium natural photography, realistic materials, soft lighting, quietly optimistic, suitable for a career app. No people, no text, no letters, no logos, no watermarks, no UI mockup, no floating icons or neon effects.

## Verification

72 automated tests pass; static analysis is clean. Release APKs build for ARM64, ARMv7 and x86-64. Emulator checks cover upgrading with saved data, the new branding, category AND controls, technology search/selection and rule previews. The 48-hour real-phone battery/background acceptance test remains outstanding.
