import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models/job_post.dart';
import '../../domain/models/job_alert.dart';
import '../db/app_database.dart';

class JobRepository {
  JobRepository(this.db);
  final AppDatabase db;
  Stream<List<JobAlert>> watchAlerts() {
    final query =
        db.select(db.jobAlerts).join([
          innerJoin(db.jobs, db.jobs.id.equalsExp(db.jobAlerts.jobId)),
        ])..orderBy([
          OrderingTerm.desc(db.jobAlerts.createdAt),
          OrderingTerm.desc(db.jobAlerts.jobId),
        ]);
    return query.watch().map(
      (rows) => rows.map((row) {
        final alert = row.readTable(db.jobAlerts);
        final job = row.readTable(db.jobs);
        return JobAlert(
          jobId: job.id,
          title: job.title,
          excerpt: job.excerpt,
          url: job.url,
          createdAt: alert.createdAt,
          deadline: job.deadline,
          isRead: alert.isRead,
        );
      }).toList(),
    );
  }

  Future<void> markAlertRead(int jobId) =>
      (db.update(db.jobAlerts)..where((a) => a.jobId.equals(jobId))).write(
        const JobAlertsCompanion(isRead: Value(true)),
      );

  Future<void> markAllAlertsRead() =>
      (db.update(db.jobAlerts)..where((a) => a.isRead.not())).write(
        const JobAlertsCompanion(isRead: Value(true)),
      );
  static JobPost toPost(StoredJob row) => JobPost(
    url: row.url,
    title: row.title,
    excerpt: row.excerpt,
    categories: List<String>.from(jsonDecode(row.categories) as List),
    postedAt: row.postedAt,
    deadline: row.deadline,
    sourceId: row.sourceId,
  );

  Future<void> reclassify(MatchResult Function(JobPost) score) =>
      db.transaction(() async {
        for (final row in await allJobs()) {
          final result = score(toPost(row));
          await (db.update(db.jobs)..where((j) => j.id.equals(row.id))).write(
            JobsCompanion(
              isMatch: Value(result.accepted),
              score: Value(result.score),
              matchedTerms: Value(jsonEncode(result.terms)),
              // Reclassifying an old post updates the list, never creates a new alert.
              notified: Value(row.notified || !row.isMatch || !result.accepted),
            ),
          );
        }
      });
  Stream<List<StoredJob>> watchJobs() => (db.select(
    db.jobs,
  )..orderBy([(j) => OrderingTerm.desc(j.firstSeenAt)])).watch();
  Stream<List<RunLog>> watchRuns() =>
      (db.select(db.runLogs)
            ..orderBy([(r) => OrderingTerm.desc(r.id)])
            ..limit(100))
          .watch();
  Future<StoredJob?> job(int id) =>
      (db.select(db.jobs)..where((j) => j.id.equals(id))).getSingleOrNull();
  Future<List<StoredJob>> allJobs() => (db.select(
    db.jobs,
  )..orderBy([(j) => OrderingTerm.desc(j.firstSeenAt)])).get();
  Future<List<RunLog>> logs() =>
      (db.select(db.runLogs)..orderBy([(r) => OrderingTerm.desc(r.id)])).get();
  Future<void> setRead(int id) => db.transaction(() async {
    await (db.update(db.jobs)..where((j) => j.id.equals(id))).write(
      const JobsCompanion(isRead: Value(true)),
    );
    await markAlertRead(id);
  });
  Future<void> setSaved(int id, bool value) =>
      (db.update(db.jobs)..where((j) => j.id.equals(id))).write(
        JobsCompanion(isSaved: Value(value), isDismissed: const Value(false)),
      );
  Future<void> dismiss(int id, bool value) =>
      (db.update(db.jobs)..where((j) => j.id.equals(id))).write(
        JobsCompanion(isDismissed: Value(value)),
      );
  Future<void> cacheDetail(int id, JobDetail detail) =>
      (db.update(db.jobs)..where((j) => j.id.equals(id))).write(
        JobsCompanion(
          bodyCache: Value(detail.body),
          applyLinks: Value(jsonEncode(detail.links)),
        ),
      );

  // A transaction commits seen keys, all-new rows and the notification outbox
  // together. A write failure rolls all three back, so a retry loses no jobs.
  Future<({int fresh, int matches})> ingest(
    List<JobPost> posts,
    MatchResult Function(JobPost) score,
    DateTime now,
  ) => db.transaction(() async {
    var fresh = 0, matches = 0;
    for (final post in posts) {
      final inserted = await db
          .into(db.seenUrls)
          .insert(
            SeenUrlsCompanion.insert(url: post.url, firstSeenAt: now),
            mode: InsertMode.insertOrIgnore,
          );
      // sqlite last_insert_rowid is not an indicator for INSERT OR IGNORE.
      final changes = await db
          .customSelect('SELECT changes() AS n')
          .getSingle();
      if (changes.read<int>('n') == 0) continue;
      assert(inserted >= 0);
      final result = score(post);
      final jobId = await db
          .into(db.jobs)
          .insert(
            JobsCompanion.insert(
              url: post.url,
              title: post.title,
              excerpt: post.excerpt,
              categories: jsonEncode(post.categories),
              sourceId: Value(post.sourceId),
              postedAt: Value(post.postedAt),
              deadline: Value(post.deadline),
              firstSeenAt: now,
              matchedTerms: jsonEncode(result.terms),
              score: result.score,
              isMatch: result.accepted,
            ),
            mode: InsertMode.insertOrIgnore,
          );
      final jobChanges = await db
          .customSelect('SELECT changes() AS n')
          .getSingle();
      if (result.accepted && jobChanges.read<int>('n') > 0) {
        // The in-app inbox and OS outbox are committed with the job. This is
        // independent of phone notification permission, quiet hours and later
        // preference reclassification; one event per newly matched job.
        await db
            .into(db.jobAlerts)
            .insert(
              JobAlertsCompanion.insert(jobId: Value(jobId), createdAt: now),
              mode: InsertMode.insertOrIgnore,
            );
      }
      fresh++;
      if (result.accepted) matches++;
    }
    return (fresh: fresh, matches: matches);
  });
  Future<List<StoredJob>> pending() => (db.select(
    db.jobs,
  )..where((j) => j.isMatch & j.notified.not() & j.isDismissed.not())).get();
  Future<void> markNotified(Iterable<int> ids) =>
      (db.update(db.jobs)..where((j) => j.id.isIn(ids))).write(
        const JobsCompanion(notified: Value(true)),
      );
  Future<void> log({
    required DateTime started,
    required int duration,
    required int fetched,
    required int fresh,
    required int matches,
    required String source,
    String? error,
  }) => db
      .into(db.runLogs)
      .insert(
        RunLogsCompanion.insert(
          startedAt: started,
          durationMs: duration,
          fetchedCount: fetched,
          newCount: fresh,
          matchCount: matches,
          source: source,
          error: Value(error),
        ),
      );
  Future<String?> value(String key) async => (await (db.select(
    db.runtimeValues,
  )..where((v) => v.key.equals(key))).getSingleOrNull())?.value;
  Future<void> put(String key, String value) => db
      .into(db.runtimeValues)
      .insertOnConflictUpdate(
        RuntimeValuesCompanion.insert(key: key, value: value),
      );

  // Cross-isolate lease: SQLite serializes this conditional UPDATE atomically.
  Future<bool> acquire(DateTime now) async {
    await db.customStatement(
      "INSERT OR IGNORE INTO runtime_values (key,value) VALUES ('check_lease','0')",
    );
    return await db.customUpdate(
          "UPDATE runtime_values SET value = ? WHERE key = 'check_lease' AND CAST(value AS INTEGER) < ?",
          variables: [
            Variable<String>(
              '${now.add(const Duration(minutes: 5)).millisecondsSinceEpoch}',
            ),
            Variable<int>(now.millisecondsSinceEpoch),
          ],
        ) >
        0;
  }

  Future<void> release() => put('check_lease', '0');

  Future<void> deferSource(
    DateTime now, {
    int interval = 15,
    Duration? retryAfter,
  }) async {
    final previous = int.tryParse(await value('backoff.minutes') ?? '0') ?? 0;
    final minutes = (previous == 0 ? interval * 2 : previous * 2).clamp(
      15,
      120,
    );
    final delay = retryAfter != null && retryAfter > Duration(minutes: minutes)
        ? retryAfter
        : Duration(minutes: minutes);
    await put('backoff.minutes', '$minutes');
    await put('next.allowed', now.add(delay).toIso8601String());
  }

  Future<void> cleanup(DateTime now) => db.transaction(() async {
    await (db.delete(db.jobs)..where(
          (j) =>
              j.isSaved.not() &
              ((j.deadline.isNotNull() &
                      j.deadline.isSmallerThanValue(
                        now.subtract(const Duration(days: 31)),
                      )) |
                  (j.deadline.isNull() &
                      j.firstSeenAt.isSmallerThanValue(
                        now.subtract(const Duration(days: 90)),
                      ))),
        ))
        .go();
    await (db.delete(db.seenUrls)..where(
          (s) => s.firstSeenAt.isSmallerThanValue(
            now.subtract(const Duration(days: 90)),
          ),
        ))
        .go();
    await (db.delete(db.runLogs)..where(
          (r) => r.startedAt.isSmallerThanValue(
            now.subtract(const Duration(days: 30)),
          ),
        ))
        .go();
  });
  Future<void> clearJobs() => db.transaction(() async {
    await db.delete(db.jobs).go();
    // Keep seen keys: clearing the inbox must not re-alert for old listings.
    await db.delete(db.runLogs).go();
  });
}
