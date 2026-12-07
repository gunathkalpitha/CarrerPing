import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/data/db/app_database.dart';
import 'package:jobseeker_alert/data/repositories/job_repository.dart';
import 'package:jobseeker_alert/domain/models/job_post.dart';

const accepted = MatchResult(true, 3, ['flutter'], 'match');
const rejected = MatchResult(false, 0, [], 'excluded');
const post = JobPost(
  url: 'https://example.com/flutter',
  title: 'Flutter engineer',
  excerpt: 'Mobile apps',
);
const other = JobPost(
  url: 'https://example.com/other',
  title: 'Other job',
  excerpt: 'Other',
);

void main() {
  late AppDatabase db;
  late JobRepository repo;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = JobRepository(db);
  });
  tearDown(() => db.close());

  test('only new matches create alerts; repeats and reclassification retain history', () async {
    await repo.ingest(
      [post, other],
      (p) => p.url == post.url ? accepted : rejected,
      DateTime.utc(2026),
    );
    await repo.ingest([post], (_) => accepted, DateTime.utc(2026));
    expect(await repo.watchAlerts().first, hasLength(1));
    await repo.reclassify((p) => p.url == post.url ? rejected : accepted);
    final alerts = await repo.watchAlerts().first;
    expect(alerts, hasLength(1));
    expect(alerts.single.title, post.title);
    expect(alerts.single.isRead, isFalse);
  });

  test(
    'opening a job reads its alert; marking all alerts read leaves jobs unread',
    () async {
      await repo.ingest([post, other], (_) => accepted, DateTime.utc(2026));
      final jobs = await repo.allJobs();
      await repo.setRead(jobs.first.id);
      expect(
        (await repo.watchAlerts().first).where((a) => !a.isRead),
        hasLength(1),
      );
      await repo.markAllAlertsRead();
      expect((await repo.watchAlerts().first).every((a) => a.isRead), isTrue);
      expect((await repo.allJobs()).where((j) => !j.isRead), hasLength(1));
    },
  );

  test('clearing jobs also removes associated alerts', () async {
    await repo.ingest([post], (_) => accepted, DateTime.utc(2026));
    await repo.clearJobs();
    expect(await repo.watchAlerts().first, isEmpty);
    expect((await db.select(db.jobAlerts).get()), isEmpty);
  });

  test('version 1 upgrade preserves saved jobs and seeds matched alert read states', () async {
    final dir = await Directory.systemTemp.createTemp('careerping-migration-');
    final file = File('${dir.path}/test.sqlite');
    var legacy = AppDatabase.file(file);
    try {
      final legacyRepo = JobRepository(legacy);
      await legacyRepo.ingest(
        [post, other],
        (_) => accepted,
        DateTime.utc(2026),
      );
      final id = (await legacyRepo.allJobs()).first.id;
      await legacyRepo.setRead(id);
      await legacyRepo.setSaved(id, true);
      await legacy.customStatement('DROP TABLE job_alerts');
      await legacy.customStatement('PRAGMA user_version = 1');
      await legacy.close();
      legacy = AppDatabase.file(file);
      final upgraded = JobRepository(legacy);
      final alerts = await upgraded.watchAlerts().first;
      expect(alerts, hasLength(2));
      expect(alerts.where((a) => a.isRead), hasLength(1));
      expect((await upgraded.job(id))!.isSaved, isTrue);
    } finally {
      await legacy.close();
      for (final suffix in ['', '-journal', '-wal', '-shm']) {
        final artifact = File('${file.path}$suffix');
        if (await artifact.exists()) await artifact.delete();
      }
      await dir.delete();
    }
  });
}
