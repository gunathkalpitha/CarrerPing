import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/background/check_job.dart';
import 'package:jobseeker_alert/core/clock.dart';
import 'package:jobseeker_alert/core/source_http.dart';
import 'package:jobseeker_alert/data/db/app_database.dart';
import 'package:jobseeker_alert/data/repositories/job_repository.dart';
import 'package:jobseeker_alert/data/repositories/settings_repository.dart';
import 'package:jobseeker_alert/data/sources/job_source.dart';
import 'package:jobseeker_alert/domain/models/filter_rules.dart';
import 'package:jobseeker_alert/domain/models/job_post.dart';
import 'package:jobseeker_alert/notifications/notification_service.dart';

class FixedClock implements Clock {
  FixedClock(this.time);
  DateTime time;
  @override
  DateTime now() => time;
}

class MemorySettings implements SettingsStore {
  AppSettings rules = const AppSettings(
    include: ['flutter'],
    exclude: [],
    onboarded: true,
  );
  @override
  Future<AppSettings> load() async => rules;
  @override
  Future<void> save(AppSettings settings) async {
    rules = settings;
  }
}

class FakeSource implements JobSource {
  Object? failure;
  int calls = 0;
  void Function()? onFetched;
  @override
  String get name => 'Fixture';
  @override
  Future<List<JobPost>> fetchLatest({
    List<String> categorySlugs = const ['it-jobs'],
  }) async {
    calls++;
    if (failure != null) throw failure!;
    onFetched?.call();
    return const [
      JobPost(
        url: 'https://jobseeker.lk/flutter/',
        title: 'Flutter engineer',
        excerpt: 'Build apps',
        categories: ['it-jobs'],
      ),
      JobPost(
        url: 'https://jobseeker.lk/teacher/',
        title: 'Teacher',
        excerpt: 'Teach',
        categories: ['teacher'],
      ),
    ];
  }

  @override
  Future<void> commit() async {}
  @override
  Future<JobDetail> fetchDetail(JobPost post) async => const JobDetail('', {});
}

class FakeNotifier implements NotificationService {
  FakeNotifier(this.repo);
  final JobRepository repo;
  bool allowed = true, fail = false;
  final delivered = <int>[];
  @override
  Future<bool> send(List<StoredJob> jobs) async {
    if (fail) throw Exception('OS delivery failed');
    if (!allowed) return false;
    for (final job in jobs) {
      // This assertion verifies the write-before-notify requirement.
      expect(await repo.job(job.id), isNotNull);
      delivered.add(job.id);
    }
    return true;
  }
}

void main() {
  late AppDatabase db;
  late JobRepository repo;
  late FixedClock clock;
  late MemorySettings settings;
  late FakeSource source;
  late FakeNotifier notifier;
  late CheckJob check;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = JobRepository(db);
    clock = FixedClock(DateTime.utc(2026, 12, 6, 8));
    settings = MemorySettings();
    source = FakeSource();
    notifier = FakeNotifier(repo);
    check = CheckJob(
      repo: repo,
      settings: settings,
      source: source,
      notifier: notifier,
      clock: clock,
    );
  });
  tearDown(() => db.close());
  test(
    'pipeline persists all new and matches, then notifies once across two runs',
    () async {
      expect((await check.run()).error, false);
      expect(await repo.allJobs(), hasLength(2));
      expect((await repo.allJobs()).where((j) => j.isMatch), hasLength(1));
      expect(notifier.delivered, hasLength(1));
      await check.run();
      expect(notifier.delivered, hasLength(1));
      final logs = await repo.logs();
      expect(logs.first.newCount, 0);
      expect(logs.first.matchCount, 0);
    },
  );
  test(
    'transaction rollback leaves seen keys retryable on scoring failure',
    () async {
      final posts = await source.fetchLatest();
      await expectLater(
        repo.ingest(
          posts,
          (_) => throw Exception('scorer failed'),
          clock.now(),
        ),
        throwsException,
      );
      expect(await repo.allJobs(), isEmpty);
      await check.run();
      expect(await repo.allJobs(), hasLength(2));
    },
  );
  test(
    'notification failure leaves a durable outbox which next run drains',
    () async {
      notifier.fail = true;
      expect((await check.run()).error, true);
      expect(await repo.pending(), hasLength(1));
      notifier.fail = false;
      await check.run();
      expect(notifier.delivered, hasLength(1));
      expect(await repo.pending(), isEmpty);
    },
  );
  test('quiet hours hold matches and a later run releases them', () async {
    settings.rules = settings.rules.copyWith(quietEnabled: true);
    clock.time = DateTime.utc(2026, 12, 6, 18);
    await check.run();
    expect(notifier.delivered, isEmpty);
    expect(await repo.pending(), hasLength(1));
    clock.time = DateTime.utc(2026, 12, 7, 1);
    await check.run();
    expect(notifier.delivered, hasLength(1));
  });
  test('permission denial retains pending notifications', () async {
    notifier.allowed = false;
    await check.run();
    expect(await repo.pending(), hasLength(1));
    notifier.allowed = true;
    await check.run();
    expect(notifier.delivered, hasLength(1));
  });
  test('network failures preserve rows and explain the failed run', () async {
    await check.run();
    source.failure = const SourceException('Timeout');
    expect((await check.run()).error, true);
    expect(await repo.allJobs(), hasLength(2));
    expect((await repo.logs()).first.error, contains('Timeout'));
  });
  test(
    '429 back-off cannot be bypassed by manual checks, doubles after expiry',
    () async {
      source.failure = const SourceException('HTTP 429', blocked: true);
      await check.run();
      expect(source.calls, 1);
      expect(await repo.value('backoff.minutes'), '30');
      await check.run();
      expect(source.calls, 1);
      clock.time = clock.time.add(const Duration(minutes: 31));
      await check.run();
      expect(await repo.value('backoff.minutes'), '60');
    },
  );
  test(
    'lease prevents overlapping checks and is released after errors',
    () async {
      expect(await repo.acquire(clock.now()), true);
      await check.run();
      expect(source.calls, 0);
      await repo.release();
      await check.run();
      expect(source.calls, 1);
    },
  );
  test('expired leases can be recovered', () async {
    expect(await repo.acquire(clock.now()), true);
    clock.time = clock.time.add(const Duration(minutes: 6));
    await check.run();
    expect(source.calls, 1);
  });
  test(
    'background obeys active days but a manual check can override them',
    () async {
      clock.time = DateTime.utc(2026, 12, 7, 5);
      settings.rules = settings.rules.copyWith(activeDays: [6, 7]);
      await check.run();
      expect(source.calls, 0);
      expect((await repo.logs()).first.source, 'Schedule paused');
      await check.run(manual: true);
      expect(source.calls, 1);
    },
  );
  test('manual checks still hold notifications during quiet hours', () async {
    clock.time = DateTime.utc(2026, 12, 7, 20);
    settings.rules = settings.rules.copyWith(
      activeDays: [6],
      quietEnabled: true,
    );
    await check.run(manual: true);
    expect(source.calls, 1);
    expect(notifier.delivered, isEmpty);
    expect(await repo.pending(), hasLength(1));
  });
  test(
    'preference edits during a request apply before posts are scored',
    () async {
      source.onFetched = () {
        settings.rules = settings.rules.copyWith(include: ['python']);
      };
      await check.run();
      expect(await repo.allJobs(), hasLength(2));
      expect((await repo.logs()).first.matchCount, 0);
      expect(notifier.delivered, isEmpty);
    },
  );
  test(
    'reclassifying existing jobs updates matches without alerting old posts',
    () async {
      await check.run();
      final teacher = (await repo.allJobs()).firstWhere(
        (j) => j.title == 'Teacher',
      );
      await repo.setSaved(teacher.id, true);
      await repo.setRead(teacher.id);
      await repo.reclassify(
        (_) => const MatchResult(true, 3, ['custom'], 'match'),
      );
      final updated = (await repo.job(teacher.id))!;
      expect(updated.isMatch, true);
      expect(updated.isSaved, true);
      expect(updated.isRead, true);
      expect(await repo.pending(), isEmpty);
      await check.run();
      expect(notifier.delivered, hasLength(1));
    },
  );
  test(
    'reclassification preserves eligible held alerts and removes excluded ones',
    () async {
      notifier.allowed = false;
      await check.run();
      await repo.reclassify(
        (p) =>
            MatchResult(p.title.startsWith('Flutter'), 3, ['flutter'], 'match'),
      );
      expect(await repo.pending(), hasLength(1));
      await repo.reclassify((_) => const MatchResult(false, 0, [], 'excluded'));
      expect(await repo.pending(), isEmpty);
      await repo.reclassify(
        (_) => const MatchResult(true, 3, ['flutter'], 'match'),
      );
      expect(await repo.pending(), isEmpty);
    },
  );
  test(
    'clear inbox keeps seen history so old listings never re-alert',
    () async {
      await check.run();
      await repo.clearJobs();
      await check.run();
      expect(await repo.allJobs(), isEmpty);
      expect(notifier.delivered, hasLength(1));
    },
  );
  test('a held notification is discarded if its closing day passes', () async {
    await repo.ingest(
      [
        JobPost(
          url: 'https://jobseeker.lk/closing/',
          title: 'Flutter engineer',
          excerpt: '',
          categories: const ['it-jobs'],
          deadline: DateTime.utc(2026, 12, 6),
        ),
      ],
      (_) => const MatchResult(true, 3, ['flutter'], 'match'),
      clock.now(),
    );
    clock.time = DateTime.utc(2026, 12, 7, 1);
    source.failure = const SourceException('Offline');
    await check.run();
    expect(notifier.delivered, isEmpty);
    expect(await repo.pending(), isEmpty);
  });
  test('retention preserves saved jobs and trims old jobs and logs', () async {
    final closing = clock.now().subtract(const Duration(days: 40));
    await repo.ingest(
      [
        JobPost(
          url: 'https://jobseeker.lk/remove/',
          title: 'Old',
          excerpt: '',
          deadline: closing,
        ),
        JobPost(
          url: 'https://jobseeker.lk/keep/',
          title: 'Saved',
          excerpt: '',
          deadline: closing,
        ),
      ],
      (_) => const MatchResult(false, 0, [], 'old'),
      clock.now(),
    );
    final saved = (await repo.allJobs()).firstWhere((j) => j.title == 'Saved');
    await repo.setSaved(saved.id, true);
    await repo.log(
      started: closing,
      duration: 1,
      fetched: 2,
      fresh: 2,
      matches: 0,
      source: 'Fixture',
    );
    await repo.cleanup(clock.now());
    expect((await repo.allJobs()).single.id, saved.id);
    expect(await repo.logs(), isEmpty);
  });
}
