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
This distinction requires the runner's extended error/timing diagnostics; neither
can honestly be inferred from that stack alone.

## Write protocol

All repository mutations now use Drift transactions, which the pinned native
backend starts with BEGIN IMMEDIATE. The writer is reserved before statements
read data they will modify. Reclassification, ingest, cleanup and read-state
updates retain their existing transaction boundaries. Backoff reads and both
metadata writes now share a transaction. Nested repository calls use savepoints.
These transactions contain database work only, never HTTP or notification calls.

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
before opening/migration queries. Independent-connection tests verify both settings.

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

Lock waiting is bounded: another writer or rollback-journal reader that holds a
lock too long can still cause a legitimate timeout. No application retries,
arbitrary sleeps or isolate-local mutexes hide that error. Future direct SQL
mutations outside JobRepository must follow the same immediate-transaction rule.
The five-minute lease has no renewal/fencing mechanism for external side effects;
a run that outlives its lease may overlap its successor, although its late release
cannot clear the successor's lease. WorkManager/device scheduling and OS delivery
remain separate concerns from database locking.
