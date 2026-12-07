import 'dart:io';
import 'dart:math';

import 'package:drift/backends.dart';
import 'package:drift/drift.dart';
import 'package:drift/isolate.dart';
import 'package:drift/native.dart';

const sqliteBusyTimeoutMs = 10000;

/// Native lock attempts are short; the rest of the wait yields to Dart/IPC.
class SqliteLockPolicy {
  const SqliteLockPolicy({
    this.deadline = const Duration(seconds: 10),
    this.nativeWait = const Duration(milliseconds: 25),
  });
  final Duration deadline;
  final Duration nativeWait;
}

/// Optional diagnostics emitted on the database isolate, with monotonic times.
class SqliteLockEvent {
  const SqliteLockEvent(
    this.statement,
    this.phase,
    this.attempt,
    this.elapsed,
    this.nativeElapsed,
    this.held,
    this.extendedCode, {
    this.metadata = const {},
  });
  final String statement, phase;
  final int attempt;
  final Duration elapsed, nativeElapsed, held;
  final int? extendedCode;
  final Map<String, Object?> metadata;
}

/// Like NativeDatabase.createInBackground, with control-statement handling
/// inside the native worker, below Drift's transaction and remote executors.
QueryExecutor openNativeConnection(
  File file, {
  SqliteLockPolicy policy = const SqliteLockPolicy(),
  void Function(SqliteLockEvent)? onLockEvent,
}) {
  if (policy.deadline <= Duration.zero ||
      policy.nativeWait <= Duration.zero ||
      policy.nativeWait > policy.deadline) {
    throw ArgumentError('Invalid SQLite lock policy');
  }
  final path = file.absolute.path;
  return DatabaseConnection.delayed(
    Future(() async {
      final isolate = await DriftIsolate.spawn(() {
        final native = NativeDatabase(
          File(path),
          enableMigrations: false,
          setup: (sqlite) {
            sqlite.execute('PRAGMA busy_timeout = $sqliteBusyTimeoutMs');
            sqlite.execute('PRAGMA foreign_keys = ON');
            // Preserve the stored mode: concurrent journal conversion would
            // require a separate exclusive lock before schema initialization.
          },
        );
        return DelegatedDatabase(
          BusyControlDelegate(
            native.delegate,
            policy: policy,
            onEvent: onLockEvent,
          ),
          isSequential: false,
        );
      });
      try {
        return await isolate.connect(singleClientMode: true);
      } catch (_) {
        await isolate.shutdownAll();
        rethrow;
      }
    }),
  );
}

/// Retries only failed BEGIN or the same pending COMMIT. Never retries DML,
/// a migration callback, or a transaction body. Thus committed work is not
/// replayed, and Drift never sees a transient failed transaction executor.
class BusyControlDelegate extends DatabaseDelegate {
  BusyControlDelegate(
    this.inner, {
    this.policy = const SqliteLockPolicy(),
    this.onEvent,
  });
  final DatabaseDelegate inner;
  final SqliteLockPolicy policy;
  final void Function(SqliteLockEvent)? onEvent;
  final Random _jitter = Random();
  Stopwatch? _held;

  @override
  bool get isInTransaction => inner.isInTransaction;
  @override
  set isInTransaction(bool value) => inner.isInTransaction = value;
  @override
  DbVersionDelegate get versionDelegate => inner.versionDelegate;
  @override
  TransactionDelegate get transactionDelegate => inner.transactionDelegate;
  @override
  Future<bool> get isOpen async => await inner.isOpen;
  @override
  Future<void> open(QueryExecutorUser user) async {
    await inner.open(user);
    if (onEvent == null) return;
    try {
      Future<Object?> scalar(String sql) async =>
          (await inner.runSelect(sql, const [])).asMap.single.values.single;
      final metadata = <String, Object?>{
        'busyTimeoutMs': await scalar('PRAGMA busy_timeout'),
        'foreignKeys': await scalar('PRAGMA foreign_keys'),
        'sqliteVersion': await scalar('SELECT sqlite_version()'),
        'sqliteSourceId': await scalar('SELECT sqlite_source_id()'),
        'compileOptions': (await inner.runSelect(
          'PRAGMA compile_options',
          const [],
        )).asMap.map((row) => row.values.single).toList(),
      };
      onEvent!(
        SqliteLockEvent(
          'OPEN',
          'configured',
          0,
          Duration.zero,
          Duration.zero,
          Duration.zero,
          null,
          metadata: metadata,
        ),
      );
    } catch (_) {
      // Diagnostics must not make an otherwise usable connection fail to open.
    }
  }

  @override
  Future<void> close() => inner.close();
  @override
  void notifyDatabaseOpened(OpeningDetails details) =>
      inner.notifyDatabaseOpened(details);
  @override
  Future<QueryResult> runSelect(String sql, List<Object?> args) =>
      inner.runSelect(sql, args);
  @override
  Future<int> runInsert(String sql, List<Object?> args) =>
      inner.runInsert(sql, args);
  @override
  Future<int> runUpdate(String sql, List<Object?> args) =>
      inner.runUpdate(sql, args);
  @override
  Future<void> runBatched(BatchedStatements statements) =>
      inner.runBatched(statements);

  void _report(
    String sql,
    String phase,
    int attempt,
    Stopwatch total,
    Stopwatch native, [
    int? code,
  ]) {
    try {
      onEvent?.call(
        SqliteLockEvent(
          sql,
          phase,
          attempt,
          total.elapsed,
          native.elapsed,
          _held?.elapsed ?? Duration.zero,
          code,
        ),
      );
    } catch (_) {
      // Monitoring cannot change a successful COMMIT into an apparent failure.
    }
  }

  @override
  Future<void> runCustom(String sql, List<Object?> args) async {
    final command = sql.trim().toUpperCase();
    final begin = command == 'BEGIN IMMEDIATE';
    final commit = command == 'COMMIT' || command == 'COMMIT TRANSACTION';
    if (!begin && !commit) {
      await inner.runCustom(sql, args);
      if (command == 'ROLLBACK' || command == 'ROLLBACK TRANSACTION') {
        final clock = Stopwatch();
        _report(sql, 'rolledBack', 1, clock, clock);
        _held = null;
      }
      return;
    }

    final total = Stopwatch()..start();
    var attempt = 0;
    // The configured connection timeout remains 10s outside this operation.
    // A short native window avoids blocking a worker for the whole budget;
    // asynchronous backoff gives lock holders and their IPC time to finish.
    await inner.runCustom(
      'PRAGMA busy_timeout = ${policy.nativeWait.inMilliseconds}',
      const [],
    );
    try {
      while (true) {
        attempt++;
        final native = Stopwatch()..start();
        try {
          await inner.runCustom(sql, args);
          if (begin) _held = Stopwatch()..start();
          _report(
            sql,
            begin ? 'acquired' : 'committed',
            attempt,
            total,
            native,
          );
          if (commit) _held = null;
          return;
        } on SqliteException catch (error) {
          // BUSY_SNAPSHOT requires restarting the transaction, which this
          // layer deliberately does not do. LOCKED and other errors propagate.
          if (error.resultCode != 5 || error.extendedResultCode == 517) rethrow;
          final remaining = policy.deadline - total.elapsed;
          if (remaining <= Duration.zero) {
            _report(
              sql,
              'exhausted',
              attempt,
              total,
              native,
              error.extendedResultCode,
            );
            rethrow;
          }
          _report(
            sql,
            'busy',
            attempt,
            total,
            native,
            error.extendedResultCode,
          );
          final cap = min(32, 1 << min(attempt, 5));
          final delay = Duration(milliseconds: 1 + _jitter.nextInt(cap));
          await Future<void>.delayed(delay < remaining ? delay : remaining);
        }
      }
    } finally {
      await inner.runCustom(
        'PRAGMA busy_timeout = $sqliteBusyTimeoutMs',
        const [],
      );
    }
  }
}
