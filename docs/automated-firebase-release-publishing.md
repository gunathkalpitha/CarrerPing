# Step 06.17.12 - Automated optional-update publishing

The existing signed build and GitHub Release jobs are preserved. A separate
`publish-firebase-config` job runs only after **both** succeed, and only for
version-tag **push** events in `gunathkalpitha/CarrerPing`, repository ID
`1487030465`, owner ID `190949794`. Branch pushes, PRs and workflow_dispatch never
publish Firebase configuration. The checked-in version remains **1.1.2+4**.

## Release architecture

1. Check out the tag with persisted Git credentials disabled; download the signed
   APK artifact from the same workflow run. Existing signing secrets/jobs remain
   untouched.
2. Run the standard-library Python publisher's offline tests.
3. Before Google authentication, validate pubspec `version: name+build`, an exact
   `v<version>` tag, positive 32-bit build, and a publicly accessible stable release.
   Prerelease version names, draft/prerelease releases, unpublished releases,
   missing/duplicate/unuploaded assets and changed repository IDs are rejected.
4. Download `CarrerPing.apk` and `CarrerPing.apk.sha256` without credentials. HTTPS
   redirects use an exact GitHub/CDN allowlist. Stream the APK (maximum 200 MiB),
   compare its SHA-256 with both the checksum asset and the original signed build
   artifact, then inspect package/version/build with the runner's Android SDK
   `aapt2 dump badging`. Expected package: `lk.personal.jobseeker_alert`.
5. Authenticate through the pinned Google auth action using WIF; obtain a
   900-second service-account access token scoped to `firebase.remoteconfig`.
   No JSON private key, credential file or exported global Google environment
   is used. The token is masked by the action and provided only to the publishing
   process through its environment.
6. GET the current client Remote Config template and ETag; produce a deep-copied
   proposal, validate it with `validate_only=true`, PUT with the original ETag,
   then GET again and verify saved values and preserved minimum build.

New checkout, download-artifact and auth steps use commit SHAs resolved from the
official repositories' v5/v5/v3 tag refs during implementation. Existing action
versions in the established build/release jobs were not changed. Ubuntu runners
already provide Python and Android build-tools; the script fails if `aapt2` is
unavailable rather than downloading an unverified inspector.

## WIF configuration and required manual verification

Configured identifiers (not secrets):

```text
Project: carrerping (1032271107108)
Provider: projects/1032271107108/locations/global/workloadIdentityPools/careerping-github/providers/github
Service account: careerping-release-publisher@carrerping.iam.gserviceaccount.com
```

Before the first production run, an administrator must verify:

- Remote Config, Security Token Service and IAM Service Account Credentials APIs
  are enabled (`firebaseremoteconfig.googleapis.com`, `sts.googleapis.com`,
  `iamcredentials.googleapis.com`). IAM API is needed for WIF setup/management.
- The service account has the supplied **Firebase Remote Config Admin** role.
  Only Remote Config read/update access is needed; do not grant Owner/Editor.
- The federated principal has `roles/iam.workloadIdentityUser` on that service
  account. With `attribute.repository_id` mapped from the OIDC claim, a matching
  principal set is:

  ```text
  principalSet://iam.googleapis.com/projects/1032271107108/locations/global/workloadIdentityPools/careerping-github/attribute.repository_id/1487030465
  ```

  Use the actual configured attribute mapping; this implementation does not
  create or change IAM bindings.
- Provider conditions enforce the immutable repository/owner IDs, expected
  repository name, push event, version-tag ref and exact release workflow path.
  Workflow code and Python also guard the supplied context. No branch/PR/manual
  workflow identity should be able to impersonate the account.
- Protect version-tag creation/movement and review changes to release.yml and
  publisher scripts. Anyone allowed to publish a trusted release tag can run
  trusted release code; WIF is not a substitute for repository governance.
- Keep existing Android signing secrets unchanged. No new GitHub secret is
  required for Firebase authentication.

Only this new job has `id-token: write`, plus `contents: read`. Existing release
job contents-write permission stays scoped to that existing job. Action tokens,
authorization headers and credential material are not printed, summarized or
uploaded. Local implementation never authenticated to or queried production
Firebase, and the supplied IAM/provider setup has **not** been live-verified.

## Parameter mapping and preservation

| Parameter | Published value | Type |
| --- | --- | --- |
| latest_version | pubspec version name | STRING |
| latest_build_number | pubspec build number | NUMBER |
| apk_download_url | Canonical tagged `gunathkalpitha/CarrerPing` release APK URL | STRING |
| apk_sha256 | Verified published/trusted-build SHA-256 | STRING |
| release_notes | HTML/Markdown controls stripped, plain text, at most 4,000 characters | STRING |
| update_enabled | `true` | BOOLEAN |
| force_update | `false` | BOOLEAN |
| minimum_build_number | **Unchanged** | Preserved |

REST values are strings, with explicit valueType metadata. Existing explicit
incompatible parameter types fail validation. Unrelated parameters, groups,
conditions, descriptions and template metadata are copied without reconstruction;
update fields already in groups remain there. Server-owned template version/time
metadata naturally changes when Firebase creates a new template version.

`minimum_build_number` must already have a literal positive value no greater than
the release build. It is never raised/lowered automatically. Existing minimum
policy still applies; this publisher introduces no additional mandatory policy
and always sets force_update false.

Conditional update values, conditional minimums and managed/nonliteral update
values fail closed, including conditions that appear harmless. They could
override the deployed defaults. Remove/review such overrides manually before
enabling automation. Unrelated conditional values remain untouched.

## Concurrency, retry and failure recovery

The production publishing job uses one concurrency group with cancellation of
running jobs disabled. GitHub's compatible default queue can replace a pending
job; if the newest release's waiting job was replaced/cancelled, rerun that job.
Queue order is never trusted for safety.

Every write uses the fetched **specific ETag**, never `If-Match: *`. Conflicts
(409/412), transient failures and ambiguous PUT outcomes get at most three full
fetch/revalidate/re-plan attempts with bounded backoff. An older build cannot
overwrite a newer Firebase build even if jobs arrive out of order. A matching
already-published release performs no write. Same-build different checksum,
version, notes, URL or policy is rejected as a conflict. Thus rerunning an old job
also cannot silently undo an emergency disable for that same build.

Network requests have 30-second socket timeouts; APK transfers also have a
180-second deadline, five-redirect bound and size cap. JSON responses are limited
to 2 MiB, checksums to 1 KiB, APK inspection to 60 seconds and the job to 15
minutes. Asset failures can be retried by rerunning the job. No permanent token
refresh loop exists; expired/denied Google credentials fail the job safely.

On failure, GitHub Releases and tags are retained. The job summary shows safe
status/error codes, validated version/build and checksum. It never dumps an API
error body or template. A post-publish verification failure can mean a write
already happened; inspect the current template before retrying. No automatic
rollback overwrites later operator changes.

Recovery: fix the failed stage (assets, IAM, parameter types/conditions or service
availability), then **rerun the failed Firebase job** on the original successful
tag-push run. Avoid rerunning publish-release merely to retry Firebase: the
existing GitHub release job intentionally creates a release and may reject an
already-existing release. For conflicting same-build metadata, reconcile the
approved metadata manually or use a future legitimate higher-build release;
never add a force/wildcard bypass.

## Emergency disable

In Firebase Console, set `update_enabled=false` and `force_update=false`, review
conditions that could override them, and publish. Cancel/pause pending publisher
runs while handling the incident. The app observes this on its next successful
fetch, subject to its existing cache interval. A same-build rerun now conflicts
rather than re-enabling updates; a **future higher-build** publication explicitly
sets enabled true again, so resolve/review the incident before that release.
Do not raise minimum_build_number as an emergency disable mechanism.

## Offline tests, dry-run and release acceptance

```powershell
python -m unittest discover -s tool/tests -v
flutter analyze
flutter test
git diff --check
```

Offline dry-run requires only JSON fixtures, never Google credentials:

```powershell
python tool/publish_firebase_config.py dry-run --metadata release-fixture.json --template template-fixture.json
```

The metadata fixture has `version`, integer `build`, matching `tag`, 64-hex
`sha256`, sanitized `notes` and canonical `apk_url`; the template fixture uses
the Remote Config REST shape and an existing minimum_build_number. The tests
contain deterministic examples. Dry-run never creates Http or invokes validate,
publish or authentication against Firebase.

For authorized end-to-end acceptance **later**: review this change, verify IAM
and tag rules, select a future approved version/build, complete normal release
review, and push its matching tag. Observe all three jobs, inspect the public
assets and Firebase job summary, then verify saved values in Console and use
CareerPing's existing smoke flow on a device. Re-run only the Firebase job to
confirm idempotency; branch/PR/workflow_dispatch runs must skip it. Use isolated
test infrastructure for destructive/conflict fault injection, not production.

Implementation did not bump the version, create a tag/release, publish Firebase,
generate keys, change signing, commit or push. Live WIF/API success remains
unproven until an authorized workflow run. Unit tests inject APIs/APK inspectors;
actual runner `aapt2` and production API behavior still need that end-to-end run.

Local validation: **29 Python tests passed**, both existing/new workflows passed
**actionlint 1.7.12**, `flutter analyze` found **no issues**, the complete Flutter
suite passed **350 tests** with one existing opt-in live-source skip, and
`git diff --check` passed. Tests cover preflight failures, template preservation,
optional policy, stale/conflicting/idempotent builds, concurrent edits/releases,
bounded retries, ambiguous commits, post-write verification and offline dry-run.

Reference: [Firebase ETag publishing and validation](https://firebase.google.com/docs/remote-config/automate-rc),
[WIF auth action](https://github.com/google-github-actions/auth), and
[GitHub concurrency behavior](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency).
