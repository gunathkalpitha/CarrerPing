# SQLite concurrency

The UI and WorkManager callback create separate AppServices instances. Both
resolve the application-support jobseeker.sqlite path, open it through the same
native factory, and close their own background database isolate when finished.
They do not share a Dart mutex, connection, or stream invalidation mechanism.

## Failure analysis

The original CREATE TABLE failure came from independent Drift executors reading
the old user_version and running schema callbacks independently. The existing
SerializedSchema interceptor addresses this by taking SQLite's write reservation
before rechecking user_version. Creation/upgrades and the final version write
commit together. A failed migration rolls back schema changes and data backfills.
Native automatic migrations remain disabled for this factory to prevent a later,
unprotected version write. Schema version 2 and the version-1 backfill are unchanged.

The lease failure happened after initialization, at the autocommit seed INSERT.
The old implementation performed an INSERT OR IGNORE followed by a conditional
UPDATE. That UPDATE prevented multiple winners, but the preceding INSERT still
contended for the database writer. Schema serialization did not cover these
ordinary writes. The 10-second busy_timeout was already configured; a timeout
alone is not a locking protocol. The supplied SQLITE_BUSY stack does not establish
whether the timeout elapsed or SQLite declined to wait to avoid lock escalation.
This distinction was not established by those original stacks. The subsequent
Linux investigation below measures the remaining failure directly.

### Linux reproduction and measured root cause

The unchanged c65eebe revision reproduced four failures under Ubuntu 24.04/WSL2,
on a native Linux filesystem, using the same Flutter 3.47.7 / Dart 3.13.5 revision
as CI. Failures included schema initialization, mixed writes in both journal
modes, and concurrent backoff updates. All failed at BEGIN IMMEDIATE.

A timed stress probe captured failed BEGIN requests after 129, 136 and 160 ms,
despite native busy_timeout = 10000. A trace showed one connection requesting
COMMIT at 149 ms, a contender failing BEGIN at 164 ms, and that COMMIT finishing
at 172 ms. These are early SQLITE_BUSY responses, not ten-second expirations.
A separate controlled 100 ms lock hold succeeded after a 129 ms wait on Linux
and 116 ms on Windows, proving the busy handler is installed and effective for
ordinary contention. It does not guarantee that every lock attempt will wait.

Both environments loaded the package's SQLite 3.54.1 native asset, with source
ID 555e07ef33f69a0957d24d8e555b702464a131d6f1607f4c3c1e4551e8e6ca76.
Both report THREADSAFE=1 and OMIT_SHARED_CACHE. Linux reports MUTEX_PTHREADS and
clang-14.0.6; Windows reports MUTEX_W32 and msvc-1952. Linux /proc/self/maps
confirmed build/native_assets/linux/libsqlite3.so was loaded, rather than the
Ubuntu system SQLite library. There is no SQLite source-version mismatch.

The remaining application defect was assuming a single BEGIN IMMEDIATE would
always wait until its configured timeout. A valid early SQLITE_BUSY escaped
through Drift's failed transaction opening, even though the schema and lease
operations themselves were atomic. The evidence establishes this early-BUSY
behavior; it does not justify claiming a specific SQLite internal branch or a
particular POSIX errno that was not captured. SQLite explicitly permits bypassing
the busy handler to avoid deadlock: https://sqlite.org/c3ref/busy_handler.html.

## Write protocol

All repository mutations now use Drift transactions, which the pinned native
backend starts with BEGIN IMMEDIATE. The writer is reserved before statements
read data they will modify. Reclassification, ingest, cleanup and read-state
updates retain their existing transaction boundaries. Backoff reads and both
metadata writes now share a transaction. Nested repository calls use savepoints.
These transactions contain database work only, never HTTP or notification calls.

### Bounded native control-statement retries

The native factory now uses DriftIsolate.spawn with a forwarding DatabaseDelegate
around NativeDatabase. This retains an independent worker/connection per caller,
single-client shutdown, native statement caching, and the existing serialized
schema/version protocol. Handling is below Drift's transaction executors and IPC,
where SqliteException codes remain structured and a transient failed BEGIN has
not yet poisoned a transaction executor or initialization attempt.

Only BEGIN IMMEDIATE and the same pending COMMIT are eligible for retries:

- Each native call temporarily uses a 25 ms busy window.
- SQLITE_BUSY waits asynchronously with bounded exponential backoff and jitter.
- A monotonic ten-second budget bounds each control-statement wait. A final
  native call and OS scheduling can cause a small deadline overrun.
- The connection's ordinary busy_timeout = 10000 is restored in finally.
- DML, batches, migration callbacks and transaction bodies are never replayed.
- COMMIT retries remain inside the same transaction; a busy COMMIT has not
  committed. Exhaustion propagates to Drift, which rolls back partial work.
- SQLITE_LOCKED, constraints, BUSY_SNAPSHOT and non-SQLite failures propagate
  without retries. An exhausted BEGIN can be followed by another transaction
  on an already-open connection; failed initialization is closed and reopened.

Optional SqliteLockEvent diagnostics report native settings before migration,
SQLite version/compile options, attempt counts, native-call time, acquisition
time, held-transaction time and cleanup events. Diagnostic callback exceptions
cannot turn a successful commit into an apparent failure. No observer is enabled
by default, and the UI/WorkManager call sites need no changes.

Lease acquisition is one conditional UPSERT in an immediate transaction:

- Missing row: insert the acquisition's expiry and random ownership token.
- Existing expired row: replace it atomically.
- Existing active row: change nothing and return no lease.

The row remains unique by its existing primary key. Each worker run keeps the
handle returned by acquireLease and releases only if the stored token matches.
An expired run cannot clear a newer run's lease, even if both use one repository.
The leading expiry remains numeric, so older numeric lease values and '0' remain
readable without a schema migration. The acquire/release boolean compatibility
API remains available for sequential callers; the pipeline uses explicit handles.

## Connection settings and WAL

Every production native connection sets busy_timeout = 10000 and foreign_keys = ON
before opening/migration queries. The temporary per-control-statement native
window described above is verified separately; the original independent-connection
tests still assert the restored 10000 setting, without weakening their assertions.

Production opens preserve the stored journal mode. WAL permits readers alongside
a writer, but still allows only one writer. Repeatedly requesting a DELETE-to-WAL
conversion during connection setup would introduce an exclusive-lock race outside
the migration transaction; journal mode cannot be changed inside that transaction.
The app therefore retains SQLite's default rollback journal for existing/default
files and also supports files already configured for WAL. The same stress tests
exercise both modes, with WAL selected once before any competing connection opens.
No correctness guarantee depends on switching journal modes.

## Regression coverage and limits

The original concurrency test and four migration regressions remain unchanged.
New tests cover connection settings, eight-connection lease elections over twenty
rounds, six simultaneous caller isolates, concurrent ingest/metadata/flags/log
writes, stale releases, older numeric leases and concurrent backoff updates.
Connection/write tests run with both rollback-journal and WAL files.

New retry regressions force real lock contention using message/completer gates,
rather than sleeps to make a race pass. They verify BEGIN retries in DELETE/WAL,
blocked COMMIT without duplicate rows or callback replay, bounded exhaustion,
rollback after COMMIT failure, connection reuse, pre-migration native settings,
failed-opening cleanup, and propagation of non-retryable errors.

Full test suites currently pass on Linux and Windows: 105 passed, zero failures,
one existing opt-in live-source skip each. Analysis is clean on both platforms.

Final repeated validation completed on 7 December 2026:

| Environment | Repeated concurrency runs | Targeted test executions | Full suite | Analysis |
| --- | ---: | ---: | --- | --- |
| Ubuntu 24.04 / WSL2, native Linux filesystem | 30/30 passed | 810 | 105 passed, 1 existing skip | Clean |
| Windows | 30/30 passed | 810 | 105 passed, 1 existing skip | Clean |

Each run executes all four regression files (27 tests). Existing tests and their
concurrency levels are unchanged. Tests assert exact row counts, unique URLs,
saved/read state, atomic migration/backfill, and exactly one active lease owner.

An instrumented post-fix probe retained 120 distinct writes in each mode:

| Platform / journal | Maximum acquisition | Maximum transaction held | Exhausted budgets |
| --- | ---: | ---: | ---: |
| Linux / DELETE | 1,538 ms | 887 ms | 0 |
| Linux / WAL | 347 ms | 32 ms | 0 |
| Windows / DELETE | 327 ms | 91 ms | 0 |
| Windows / WAL | 153 ms | 30 ms | 0 |

These are diagnostic samples under concurrent validation load, not latency SLAs.

Run the same regression files on each platform using its own Flutter SDK and
package/native-asset cache. The Linux validation uses a project copy on the WSL
native filesystem, not the Windows drive or Windows-compiled engine artifacts:

```sh
flutter analyze
flutter test
for run in $(seq 1 30); do
  flutter test test/database_concurrency_test.dart \
    test/database_initialization_test.dart \
    test/database_write_concurrency_test.dart \
    test/sqlite_busy_retry_test.dart > "sqlite-concurrency-$run.log" 2>&1 || exit 1
done
```

Lock waiting is bounded: another writer or rollback-journal reader that holds a
lock too long can still cause a legitimate timeout. Bounded retries handle only
safe native control boundaries; no whole-operation replay or isolate-local mutex
is used for correctness. Future direct SQL
mutations outside JobRepository must follow the same immediate-transaction rule.
The five-minute lease has no renewal/fencing mechanism for external side effects;
a run that outlives its lease may overlap its successor, although its late release
cannot clear the successor's lease. WorkManager/device scheduling and OS delivery
remain separate concerns from database locking.
