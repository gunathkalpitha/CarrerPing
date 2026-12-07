import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:drift/backends.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/data/db/app_database.dart';
import 'package:jobseeker_alert/data/db/native_connection.dart';
import 'package:jobseeker_alert/data/repositories/job_repository.dart';

class _RawUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 2;
  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

class _ScriptedDelegate extends Fake implements DatabaseDelegate {
  final calls = <String>[];
  int busyBegins = 0, busyCommits = 0;
  int? errorCode;
  @override
  Future<void> runCustom(String sql, List<Object?> args) async {
    calls.add(sql);
    if (sql == 'BEGIN IMMEDIATE' && busyBegins-- > 0 ||
        sql == 'COMMIT TRANSACTION' && busyCommits-- > 0) {
      throw SqliteException(
        extendedResultCode: 5,
        message: 'busy',
        causingStatement: sql,
      );
    }
    if (errorCode != null && sql == 'BEGIN IMMEDIATE') {
      throw SqliteException(
        extendedResultCode: errorCode!,
        message: 'injected',
        causingStatement: sql,
      );
    }
  }
}

void main() {
  test(
    'only control statements retry; successful body work is executed once',
    () async {
      final raw = _ScriptedDelegate()
        ..busyBegins = 3
        ..busyCommits = 2;
      final events = <SqliteLockEvent>[];
      final delegate = BusyControlDelegate(raw, onEvent: events.add);
      await delegate.runCustom('BEGIN IMMEDIATE', []);
      await delegate.runCustom('INSERT INTO counter VALUES (1)', []);
      await delegate.runCustom('COMMIT TRANSACTION', []);
      expect(raw.calls.where((s) => s.startsWith('INSERT')), hasLength(1));
      expect(raw.calls.where((s) => s == 'BEGIN IMMEDIATE'), hasLength(4));
      expect(raw.calls.where((s) => s == 'COMMIT TRANSACTION'), hasLength(3));
      expect(raw.calls.last, 'PRAGMA busy_timeout = 10000');
      expect(events.where((e) => e.phase == 'committed'), hasLength(1));
      expect(events.where((e) => e.phase == 'busy'), hasLength(5));
    },
  );

  for (final code in [6, 19, 517]) {
    test('non-retryable SQLite code $code propagates without replay', () async {
      final raw = _ScriptedDelegate()..errorCode = code;
      final delegate = BusyControlDelegate(raw);
      await expectLater(
        delegate.runCustom('BEGIN IMMEDIATE', []),
        throwsA(
          isA<SqliteException>().having(
            (e) => e.extendedResultCode,
            'code',
            code,
          ),
        ),
      );
      expect(raw.calls.where((s) => s == 'BEGIN IMMEDIATE'), hasLength(1));
      expect(raw.calls.last, 'PRAGMA busy_timeout = 10000');
    });
  }

  late Directory directory;
  late File file;
  final connections = <AppDatabase>[];
  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    directory = await Directory.systemTemp.createTemp('careerping-retry-');
    file = File('${directory.path}/test.sqlite');
  });
  tearDown(() async {
    await Future.wait(connections.map((db) => db.close()));
    connections.clear();
    for (final suffix in ['', '-journal', '-wal', '-shm']) {
      final artifact = File('${file.path}$suffix');
      if (await artifact.exists()) await artifact.delete();
    }
    await directory.delete();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = false;
  });

  AppDatabase open({
    SqliteLockPolicy policy = const SqliteLockPolicy(),
    SendPort? events,
  }) {
    final db = AppDatabase.file(
      file,
      lockPolicy: policy,
      onLockEvent: events?.send,
    );
    connections.add(db);
    return db;
  }

  for (final mode in ['delete', 'wal']) {
    test(
      '$mode BEGIN retries yield to the lock holder without replaying the body',
      () async {
        final raw = NativeDatabase(file, enableMigrations: false);
        await raw.ensureOpen(_RawUser());
        await raw.runSelect('PRAGMA journal_mode = $mode', []);
        await raw.close();
        final entered = Completer<void>(),
            release = Completer<void>(),
            committed = Completer<void>();
        final events = ReceivePort();
        final observed = <SqliteLockEvent>[];
        final subscription = events.cast<SqliteLockEvent>().listen((event) {
          observed.add(event);
          if (event.phase == 'busy' &&
              event.statement == 'BEGIN IMMEDIATE' &&
              !release.isCompleted) {
            release.complete();
          }
          if (event.phase == 'committed' && !committed.isCompleted) {
            committed.complete();
          }
        });
        try {
          final holder = open(), contender = open(events: events.sendPort);
          await holder.customSelect('SELECT 1').getSingle();
          await contender.customSelect('SELECT 1').getSingle();
          // Ignore initialization events. No delay decides when to release:
          // the native contender explicitly reports its first SQLITE_BUSY.
          observed.clear();
          final held = holder.transaction(() async {
            await JobRepository(holder).put('held', '1');
            entered.complete();
            await release.future;
          });
          await entered.future;
          var bodies = 0;
          final write = contender.transaction(() async {
            bodies++;
            await JobRepository(contender).log(
              started: DateTime.utc(2026),
              duration: 1,
              fetched: 1,
              fresh: 1,
              matches: 1,
              source: 'retry',
            );
          });
          await Future.wait([held, write]);
          await committed.future;
          expect(bodies, 1);
          expect(await JobRepository(contender).logs(), hasLength(1));
          expect(
            observed.where(
              (e) => e.phase == 'busy' && e.statement == 'BEGIN IMMEDIATE',
            ),
            isNotEmpty,
          );
          expect(
            observed.where((e) => e.phase == 'acquired' && e.attempt > 1),
            isNotEmpty,
          );
          expect(
            (await contender.customSelect('PRAGMA busy_timeout').getSingle())
                .read<int>('timeout'),
            10000,
          );
        } finally {
          if (!release.isCompleted) release.complete();
          await subscription.cancel();
          events.close();
        }
      },
    );
  }

  test(
    'rollback-journal COMMIT retries the same transaction and commits one row',
    () async {
      final events = ReceivePort();
      final writer = open(events: events.sendPort);
      await writer.customSelect('SELECT 1').getSingle();
      final reader = NativeDatabase(file, enableMigrations: false);
      await reader.ensureOpen(_RawUser());
      await reader.runCustom('BEGIN DEFERRED');
      await reader.runSelect('SELECT * FROM run_logs', []);
      final readerReleased = Completer<void>();
      var busyCommits = 0, bodies = 0;
      final subscription = events.cast<SqliteLockEvent>().listen((event) async {
        if (event.phase == 'busy' &&
            event.statement.startsWith('COMMIT') &&
            busyCommits++ == 0) {
          try {
            await reader.runCustom('ROLLBACK');
            readerReleased.complete();
          } catch (e, s) {
            readerReleased.completeError(e, s);
          }
        }
      });
      try {
        await writer.transaction(() async {
          bodies++;
          await JobRepository(writer).log(
            started: DateTime.utc(2026),
            duration: 1,
            fetched: 1,
            fresh: 1,
            matches: 1,
            source: 'commit retry',
          );
        });
        await readerReleased.future;
        expect(bodies, 1);
        expect(busyCommits, greaterThan(0));
        expect(await JobRepository(writer).logs(), hasLength(1));
      } finally {
        await subscription.cancel();
        events.close();
        await reader.close();
      }
    },
  );

  test('BEGIN deadline is bounded and a subsequent transaction can use the same connection', () async {
    final holder = open();
    final contender = open(
      policy: const SqliteLockPolicy(
        deadline: Duration(milliseconds: 100),
        nativeWait: Duration(milliseconds: 5),
      ),
    );
    await holder.customSelect('SELECT 1').getSingle();
    await contender.customSelect('SELECT 1').getSingle();
    final entered = Completer<void>(), release = Completer<void>();
    final held = holder.transaction(() async {
      await JobRepository(holder).put('held', '1');
      entered.complete();
      await release.future;
    });
    await entered.future;
    final timer = Stopwatch()..start();
    try {
      await expectLater(
        JobRepository(contender).put('not-committed', '1'),
        throwsA(
          predicate<Object>((e) => e.toString().contains('database is locked')),
        ),
      );
      expect(
        timer.elapsed,
        greaterThanOrEqualTo(const Duration(milliseconds: 100)),
      );
      expect(timer.elapsed, lessThan(const Duration(seconds: 3)));
    } finally {
      release.complete();
      await held;
    }
    expect(await JobRepository(contender).value('not-committed'), isNull);
    await JobRepository(contender).put('later', '1');
    expect(await JobRepository(contender).value('later'), '1');
  });

  test('native settings are verified before schema initialization', () async {
    final events = ReceivePort();
    final configured = Completer<SqliteLockEvent>();
    final subscription = events.cast<SqliteLockEvent>().listen((event) {
      if (event.phase == 'configured' && !configured.isCompleted) {
        configured.complete(event);
      }
    });
    try {
      final db = open(events: events.sendPort);
      await db.customSelect('SELECT 1').getSingle();
      final info = await configured.future;
      expect(info.metadata['busyTimeoutMs'], 10000);
      expect(info.metadata['foreignKeys'], 1);
      expect(info.metadata['sqliteVersion'], isA<String>());
      expect(info.metadata['compileOptions'], isNotEmpty);
    } finally {
      await subscription.cancel();
      events.close();
    }
  });

  test('COMMIT exhaustion rolls back partial writes and the connection remains usable', () async {
    final writer = open(
      policy: const SqliteLockPolicy(
        deadline: Duration(milliseconds: 100),
        nativeWait: Duration(milliseconds: 5),
      ),
    );
    await writer.customSelect('SELECT 1').getSingle();
    final reader = NativeDatabase(file, enableMigrations: false);
    await reader.ensureOpen(_RawUser());
    await reader.runCustom('BEGIN DEFERRED');
    await reader.runSelect('SELECT * FROM run_logs', []);
    var bodies = 0;
    try {
      await expectLater(
        writer.transaction(() async {
          bodies++;
          await JobRepository(writer).log(
            started: DateTime.utc(2026),
            duration: 1,
            fetched: 1,
            fresh: 1,
            matches: 1,
            source: 'must roll back',
          );
        }),
        throwsA(
          predicate<Object>((e) => e.toString().contains('database is locked')),
        ),
      );
      expect(bodies, 1);
    } finally {
      await reader.runCustom('ROLLBACK');
      await reader.close();
    }
    expect(await JobRepository(writer).logs(), isEmpty);
    await JobRepository(writer).put('usable', '1');
    expect(await JobRepository(writer).value('usable'), '1');
  });

  test('failed initialization releases resources and a fresh connection initializes safely', () async {
    final raw = NativeDatabase(file, enableMigrations: false);
    await raw.ensureOpen(_RawUser());
    await raw.runCustom('BEGIN IMMEDIATE');
    final blocked = open(
      policy: const SqliteLockPolicy(
        deadline: Duration(milliseconds: 100),
        nativeWait: Duration(milliseconds: 5),
      ),
    );
    try {
      await expectLater(
        blocked.customSelect('SELECT 1').getSingle(),
        throwsA(
          predicate<Object>((e) => e.toString().contains('database is locked')),
        ),
      );
      await blocked.close();
      connections.remove(blocked);
    } finally {
      await raw.runCustom('ROLLBACK');
      await raw.close();
    }
    final recovered = open();
    expect(await JobRepository(recovered).allJobs(), isEmpty);
    expect(
      (await recovered.customSelect('PRAGMA user_version').getSingle())
          .read<int>('user_version'),
      2,
    );
  });
}
