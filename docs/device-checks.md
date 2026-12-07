# Android acceptance checks

Automated checks validate parsing, filtering, transactions, the notification outbox, duplicates, quiet hours, back-off, leases and UI states. They do not prove Android/manufacturer scheduling reliability.

## Emulator checks completed — 7 December 2026

- Release APK installation and clean onboarding on Android API 36.1.
- Successful live REST fetch, seven keyword matches, correct closing dates and read count changing from seven to six after opening a vacancy.
- WorkManager registration with connected-network constraint.
- High-importance `new_jobs` notification channel and grouped summary. Tapping the real summary returned from the detail screen to the selected Matches tab.
- Saved-tab persistence, full on-demand description and application phone buttons.
- Repeat live checks showed `20 fetched · 0 new · 0 matches` after the initial `20 fetched · 20 new · 7 matches`; Android reported no fatal exception during these flows.
- Separate database connections now pass the startup/migration and exclusive-lease regression test. Initial schema creation completes before scheduling, and the worker's first run waits for the selected interval while Home fetches immediately.

The foreground UI refreshes local database state once a minute so it can display a worker's committed rows. This makes no network request and stops when the app leaves the foreground.

Before calling the app production-ready, test on a Pixel/Samsung and, if available, a Xiaomi/Oppo/Vivo:

1. Install, finish onboarding, verify the first fetch, adjust keywords, save a job, open original/application links, restart and confirm persistence.
2. Allow notifications. Match a genuinely new vacancy. Check title/deadline and tap routing with the UI running and terminated. Test the summary for batches over three.
3. Deny permission, fetch a new match, allow permission and check again. Confirm the pending alert delivers without a second job row.
4. Set quiet hours around current **Sri Lanka** time. Verify immediate storage, deferred alerts on the first eligible check and no expired pending alerts.
5. Close the UI without force-stopping; inspect screen-off checks. Reboot and verify work resumes. Force-stop separately; reopening should restore operation.
6. Follow Diagnostics battery help if needed. Record delays during 48 hours. The report targets no duplicate alerts and at most one missed window per six hours; Android does not guarantee this.
7. Measure network/battery use: targets under 50 KB per normal check and under 2% battery per day. Embedded API terms may increase response size; measure before claiming the target.
8. Test offline errors/recovery and offline access to saved jobs/cached descriptions.
9. Change the phone to another time zone. Deadlines and quiet hours should still follow Sri Lanka time.
10. Export and inspect the JSON log. Confirm clearing local vacancies/logs retains rules and seen history and does not re-alert old listings.

Find WorkManager's job in `adb shell dumpsys jobscheduler`; trigger it with `adb shell cmd jobscheduler run -f lk.personal.jobseeker_alert <job-id>`. The in-app Run check now button uses the same pipeline.

Outstanding: physical-device notification routing, manufacturer battery behavior, 48-hour reliability, measured battery/data/storage use, hardware screenshots, and parser snapshots from two more days.
