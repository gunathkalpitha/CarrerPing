import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift/isolate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/data/db/app_database.dart';
import 'package:jobseeker_alert/data/repositories/job_repository.dart';
import 'package:jobseeker_alert/domain/models/job_post.dart';

const _matched = MatchResult(true, 3, ['flutter'], 'match');
const _unmatched = MatchResult(false, 0, [], 'excluded');
const _post = JobPost(
  url: 'https://example.com/flutter',
  title: 'Flutter engineer',
  excerpt: 'Build mobile apps',
);

// Callers have separate Dart globals AND separate native database isolates,
// like the foreground Flutter engine and a WorkManager callback engine.
Future<List<int>> _openFromIsolate(String path, SendPort ready) async {
  final start = ReceivePort();
  ready.send(start.sendPort);
  await start.first;
  start.close();
  final db = AppDatabase.file(File(path));
  try {
    final row = await db
        .customSelect('SELECT COUNT(*) AS n FROM jobs')
        .getSingle();
    return [
      row.read<int>('n'),
      (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
        'user_version',
      ),
      (await db.customSelect('PRAGMA foreign_keys').getSingle()).read<int>(
        'foreign_keys',
      ),
      (await db.select(db.jobAlerts).get()).length,
    ];
  } finally {
    await db.close();
  }
}

class _UpgradeDatabase extends AppDatabase {
  _UpgradeDatabase(super.file, {this.fail = false}) : super.file();
  final bool fail;

  @override
  MigrationStrategy get migration {
    final original = super.migration;
    return MigrationStrategy(
      onCreate: original.onCreate,
      beforeOpen: original.beforeOpen,
      onUpgrade: (m, from, to) async {
        await original.onUpgrade(m, from, to);
        // A non-idempotent audit detects stale-version reruns even though
        // Drift's CREATE TABLE IF NOT EXISTS could otherwise hide them.
        await customStatement(
          "INSERT INTO runtime_values (key, value) VALUES ('migration_count', '1') "
          'ON CONFLICT(key) DO UPDATE SET value = CAST(value AS INTEGER) + 1',
        );
        if (fail) {
          await customStatement("UPDATE jobs SET title = 'partial migration'");
          await customStatement('PRAGMA user_version = 2');
          throw StateError('injected migration failure');
        }
      },
    );
  }
}

class _RawUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 2;
  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  late Directory directory;
  late File file;
  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    directory = await Directory.systemTemp.createTemp('careerping-init-');
    file = File('${directory.path}/test.sqlite');
  });
  tearDown(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = false;
    for (final suffix in ['', '-journal', '-wal', '-shm']) {
      final artifact = File('${file.path}$suffix');
      if (await artifact.exists()) await artifact.delete();
    }
    await directory.delete();
  });

  Future<int> seedVersionOne() async {
    final db = AppDatabase.file(file);
    try {
      final repo = JobRepository(db);
      await repo.ingest(
        [
          _post,
          const JobPost(
            url: 'https://example.com/other',
            title: 'Other vacancy',
            excerpt: '',
          ),
        ],
        (p) => p.url == _post.url ? _matched : _unmatched,
        DateTime.utc(2026, 12, 7),
      );
      final id = (await repo.allJobs())
          .singleWhere((p) => p.url == _post.url)
          .id;
      await repo.setSaved(id, true);
      await repo.setRead(id);
      await repo.put('preserved', 'worker state');
      await db.customStatement('DROP TABLE job_alerts');
      await db.customStatement('PRAGMA user_version = 1');
      return id;
    } finally {
      await db.close();
    }
  }

  test(
    'four independent caller isolates initialize one new database',
    () async {
      final ready = ReceivePort();
      final path = file.path;
      final port = ready.sendPort;
      final started = ready.take(4).cast<SendPort>().toList();
      final results = [
        for (var i = 0; i < 4; i++)
          Isolate.run(() => _openFromIsolate(path, port)),
      ];
      for (final start in await started) {
        start.send(null);
      }
      ready.close();
      expect(await Future.wait(results), List.filled(4, [0, 2, 1, 0]));
    },
  );

  test('concurrent version 1 upgrades run once and preserve data', () async {
    final id = await seedVersionOne();
    final connections = List.generate(4, (_) => _UpgradeDatabase(file));
    try {
      final histories = await Future.wait(
        connections.map((db) => JobRepository(db).watchAlerts().first),
      );
      for (final history in histories) {
        expect(history, hasLength(1));
        expect(history.single.jobId, id);
        expect(history.single.isRead, isTrue);
      }
      final repo = JobRepository(connections.first);
      expect(await repo.value('migration_count'), '1');
      expect(await repo.value('preserved'), 'worker state');
      expect((await repo.job(id))!.isSaved, isTrue);
      expect((await repo.allJobs()), hasLength(2));
      expect(
        await connections.first.select(connections.first.seenUrls).get(),
        hasLength(2),
      );
    } finally {
      await Future.wait(connections.map((db) => db.close()));
    }
  });

  test('failed upgrade rolls back DDL, data and version and permits a later upgrade', () async {
    final id = await seedVersionOne();
    final broken = _UpgradeDatabase(file, fail: true);
    try {
      await expectLater(
        JobRepository(broken).allJobs(),
        throwsA(
          isA<DriftRemoteException>().having(
            (e) => e.remoteCause.toString(),
            'cause',
            contains('injected migration failure'),
          ),
        ),
      );
    } finally {
      await broken.close();
    }
    final raw = NativeDatabase(file, enableMigrations: false);
    try {
      await raw.ensureOpen(_RawUser());
      expect(
        (await raw.runSelect('PRAGMA user_version', [])).single['user_version'],
        1,
      );
      expect(
        await raw.runSelect(
          "SELECT name FROM sqlite_master WHERE name = 'job_alerts'",
          [],
        ),
        isEmpty,
      );
      expect(
        (await raw.runSelect('SELECT title FROM jobs WHERE id = ?', [
          id,
        ])).single['title'],
        _post.title,
      );
      expect(
        await raw.runSelect(
          "SELECT value FROM runtime_values WHERE key = 'migration_count'",
          [],
        ),
        isEmpty,
      );
    } finally {
      await raw.close();
    }
    final recovered = _UpgradeDatabase(file);
    try {
      expect(await JobRepository(recovered).watchAlerts().first, hasLength(1));
      expect(await JobRepository(recovered).value('migration_count'), '1');
      expect((await JobRepository(recovered).job(id))!.isSaved, isTrue);
    } finally {
      await recovered.close();
    }
  });

  test(
    'newer schema is rejected without downgrading or deleting data',
    () async {
      final id = await seedVersionOne();
      final raw = NativeDatabase(file, enableMigrations: false);
      try {
        await raw.ensureOpen(_RawUser());
        await raw.runCustom('PRAGMA user_version = 3');
      } finally {
        await raw.close();
      }
      final db = AppDatabase.file(file);
      try {
        await expectLater(
          JobRepository(db).allJobs(),
          throwsA(
            isA<DriftRemoteException>().having(
              (e) => e.remoteCause.toString(),
              'cause',
              contains('Cannot open database version 3 with schema 2'),
            ),
          ),
        );
      } finally {
        await db.close();
      }
      final inspect = NativeDatabase(file, enableMigrations: false);
      try {
        await inspect.ensureOpen(_RawUser());
        expect(
          (await inspect.runSelect(
            'PRAGMA user_version',
            [],
          )).single['user_version'],
          3,
        );
        expect(
          (await inspect.runSelect('SELECT title FROM jobs WHERE id = ?', [
            id,
          ])).single['title'],
          _post.title,
        );
      } finally {
        await inspect.close();
      }
    },
  );
}
