import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/data/db/app_database.dart';
import 'package:jobseeker_alert/data/repositories/job_repository.dart';
import 'package:jobseeker_alert/domain/models/job_post.dart';

final _now = DateTime.utc(2026, 12, 7);
const _matched = MatchResult(true, 3, ['flutter'], 'match');

class _RawUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 2;
  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

Future<bool> _isolatedAcquire(String path, SendPort ready) async {
  final db = AppDatabase.file(File(path));
  final start = ReceivePort();
  try {
    await db.customSelect('SELECT 1').getSingle();
    ready.send(start.sendPort);
    await start.first;
    return await JobRepository(db).acquire(_now);
  } finally {
    start.close();
    await db.close();
  }
}

void main() {
  late Directory directory;
  late File file;
  final connections = <AppDatabase>[];
  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    directory = await Directory.systemTemp.createTemp('careerping-writes-');
    file = File('${directory.path}/test.sqlite');
  });
  tearDown(() async {
    await Future.wait(connections.map((db) => db.close()));
    connections.clear();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = false;
    for (final suffix in ['', '-journal', '-wal', '-shm']) {
      final artifact = File('${file.path}$suffix');
      if (await artifact.exists()) await artifact.delete();
    }
    await directory.delete();
  });

  AppDatabase open() {
    final db = AppDatabase.file(file);
    connections.add(db);
    return db;
  }

  Future<void> setJournal(String journal) async {
    // Journal conversion is performed ONCE, before opening other connections.
    // Production opens preserve the stored mode instead of racing conversions.
    final raw = NativeDatabase(file, enableMigrations: false);
    try {
      await raw.ensureOpen(_RawUser());
      final result = await raw.runSelect('PRAGMA journal_mode = $journal', []);
      expect(result.single['journal_mode'], journal);
    } finally {
      await raw.close();
    }
  }

  for (final journal in ['delete', 'wal']) {
    group(journal, () {
      setUp(() => setJournal(journal));

      test('every independent connection retains timeout, foreign keys and journal mode', () async {
        final databases = List.generate(4, (_) => open());
        await Future.wait(
          databases.map((db) async {
            expect(
              (await db.customSelect('PRAGMA busy_timeout').getSingle())
                  .read<int>('timeout'),
              10000,
            );
            expect(
              (await db.customSelect('PRAGMA foreign_keys').getSingle())
                  .read<int>('foreign_keys'),
              1,
            );
            expect(
              (await db.customSelect('PRAGMA journal_mode').getSingle())
                  .read<String>('journal_mode'),
              journal,
            );
            await JobRepository(db).put('connection-check', 'ok');
            expect(
              (await db.customSelect('PRAGMA busy_timeout').getSingle())
                  .read<int>('timeout'),
              10000,
            );
          }),
        );
      });

      test(
        'eight connections elect exactly one lease owner over twenty rounds',
        () async {
          final repos = List.generate(8, (_) => JobRepository(open()));
          for (var round = 0; round < 20; round++) {
            final leases = await Future.wait(
              repos.map((repo) => repo.acquireLease(_now)),
            );
            expect(
              leases.whereType<CheckLease>(),
              hasLength(1),
              reason: 'round $round',
            );
            expect(
              await Future.wait(repos.map((repo) => repo.acquire(_now))),
              everyElement(isFalse),
            );
            final winner = leases.indexWhere((lease) => lease != null);
            await repos[winner].releaseLease(leases[winner]!);
          }
        },
      );

      test(
        'independent caller isolates elect exactly one active owner',
        () async {
          final ready = ReceivePort();
          final path = file.path;
          final port = ready.sendPort;
          final started = ready.take(6).cast<SendPort>().toList();
          final results = [
            for (var i = 0; i < 6; i++)
              Isolate.run(() => _isolatedAcquire(path, port)),
          ];
          for (final start in await started) {
            start.send(null);
          }
          ready.close();
          expect(
            (await Future.wait(results)).where((won) => won),
            hasLength(1),
          );
        },
      );

      test(
        'concurrent ingest, runtime updates, flags and logs lose no writes',
        () async {
          final repos = List.generate(4, (_) => JobRepository(open()));
          const shared = JobPost(
            url: 'https://example.com/shared',
            title: 'Shared Flutter job',
            excerpt: '',
          );
          final results = await Future.wait(
            List.generate(repos.length, (writer) async {
              final repo = repos[writer];
              var fresh = 0;
              for (var i = 0; i < 12; i++) {
                final post = JobPost(
                  url: 'https://example.com/$writer/$i',
                  title: 'Flutter $writer/$i',
                  excerpt: '',
                );
                fresh += (await repo.ingest(
                  [shared, post],
                  (_) => _matched,
                  _now,
                )).fresh;
                await repo.put('writer-$writer-$i', '$i');
                final id = (await repo.allJobs())
                    .singleWhere((job) => job.url == post.url)
                    .id;
                await repo.setSaved(id, true);
                await repo.setRead(id);
                await repo.log(
                  started: _now,
                  duration: 1,
                  fetched: 2,
                  fresh: 1,
                  matches: 1,
                  source: 'writer-$writer',
                );
              }
              return fresh;
            }),
          );
          expect(results.reduce((a, b) => a + b), 49);
          final db = repos.first.db;
          final jobs = await repos.first.allJobs();
          expect(jobs, hasLength(49));
          expect(jobs.where((job) => job.isSaved && job.isRead), hasLength(48));
          expect(await db.select(db.seenUrls).get(), hasLength(49));
          expect(await db.select(db.jobAlerts).get(), hasLength(49));
          expect(await db.select(db.runtimeValues).get(), hasLength(48));
          expect(await repos.first.logs(), hasLength(48));
        },
      );
    });
  }

  test('expired and losing owners cannot release a newer lease, including on the same repository', () async {
    final repo = JobRepository(open());
    final other = JobRepository(open());
    final old = (await repo.acquireLease(_now))!;
    expect(await other.acquire(_now), isFalse);
    await other.release();
    expect(await other.acquire(_now), isFalse);
    final later = _now.add(const Duration(minutes: 5));
    final renewed = (await repo.acquireLease(later))!;
    await repo.releaseLease(old);
    expect(await other.acquire(later), isFalse);
    await repo.releaseLease(renewed);
    expect(await other.acquire(later), isTrue);
    await other.release();
  });

  test('numeric lease values from older installations remain valid', () async {
    final repo = JobRepository(open());
    await repo.put(
      'check_lease',
      '${_now.add(const Duration(minutes: 5)).millisecondsSinceEpoch}',
    );
    expect(await repo.acquire(_now), isFalse);
    expect(await repo.acquire(_now.add(const Duration(minutes: 5))), isTrue);
    await repo.release();
    expect(await repo.value('check_lease'), '0');
  });

  test(
    'concurrent backoff updates serialize the read and both writes',
    () async {
      final repos = List.generate(4, (_) => JobRepository(open()));
      await Future.wait(repos.map((repo) => repo.deferSource(_now)));
      expect(await repos.first.value('backoff.minutes'), '120');
      expect(
        await repos.first.value('next.allowed'),
        _now.add(const Duration(minutes: 120)).toIso8601String(),
      );
    },
  );
}
