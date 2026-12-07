import '../core/clock.dart';
import '../core/source_http.dart';
import '../data/repositories/job_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/sources/job_source.dart';
import '../domain/filter/keyword_scorer.dart';
import '../domain/filter/relevance_scorer.dart';
import '../domain/filter/check_schedule.dart';
import '../notifications/notification_service.dart';

class CheckResult {
  const CheckResult(this.message, {this.error = false});
  final String message;
  final bool error;
}

class CheckJob {
  CheckJob({
    required this.repo,
    required this.settings,
    required this.source,
    required this.notifier,
    required this.clock,
    RelevanceScorer? scorer,
  }) : scorer = scorer ?? KeywordScorer();
  final JobRepository repo;
  final SettingsStore settings;
  final JobSource source;
  final NotificationService notifier;
  final Clock clock;
  final RelevanceScorer scorer;

  Future<CheckResult> run({bool manual = false}) async {
    final started = clock.now();
    final lease = await repo.acquireLease(started);
    if (lease == null) {
      return const CheckResult('A check is already running.');
    }
    final timer = Stopwatch()..start();
    var fetched = 0, fresh = 0, matches = 0;
    String? error;
    var message = '';
    var schedulePaused = false;
    try {
      var rules = await settings.load();
      if (!rules.onboarded) {
        return const CheckResult('Finish setup to enable checks.');
      }
      if (!manual && !isCheckAllowed(rules, clock.now())) {
        schedulePaused = true;
        return const CheckResult(
          'Scheduled checks are paused outside your selected days or hours.',
        );
      }
      // Drain the durable outbox even during a network outage or back-off.
      Future<void> flush() async {
        if (isQuiet(rules, clock.now())) return;
        final today = colomboDay(clock.now());
        final pending = await repo.pending();
        final expired = pending.where(
          (j) => j.deadline != null && j.deadline!.isBefore(today),
        );
        await repo.markNotified(expired.map((j) => j.id));
        final available = pending
            .where((j) => j.deadline == null || !j.deadline!.isBefore(today))
            .toList();
        if (available.isNotEmpty && await notifier.send(available)) {
          await repo.markNotified(available.map((j) => j.id));
        }
      }

      try {
        await flush();
      } catch (e) {
        error = 'Notification delivery: $e';
      }
      final nextAllowed = DateTime.tryParse(
        await repo.value('next.allowed') ?? '',
      );
      if (nextAllowed != null && nextAllowed.isAfter(clock.now())) {
        message =
            'Source cooling down until ${colombo(nextAllowed).toIso8601String().substring(11, 16)} (Sri Lanka time).';
        error = message;
      } else {
        final posts = await source.fetchLatest(categorySlugs: rules.categories);
        fetched = posts.length;
        // A user can edit preferences during a network request.
        rules = await settings.load();
        final counts = await repo.ingest(
          posts,
          (p) => scorer.score(p, rules, clock.now()),
          clock.now(),
        );
        fresh = counts.fresh;
        matches = counts.matches;
        await source.commit();
        await repo.put('backoff.minutes', '0');
        await repo.put('next.allowed', '');
        await repo.put('last.success', clock.now().toIso8601String());
        try {
          await flush();
        } catch (e) {
          error = 'Notification delivery: $e';
        }
        message = '$fresh new vacancies · $matches matches';
      }
      await repo.cleanup(clock.now());
    } catch (e) {
      error = e.toString();
      message = error;
      if (e is SourceException && e.blocked) {
        await repo.deferSource(
          clock.now(),
          interval: (await settings.load()).interval,
          retryAfter: e.retryAfter,
        );
      }
    } finally {
      try {
        await repo.log(
          started: started,
          duration: timer.elapsedMilliseconds,
          fetched: fetched,
          fresh: fresh,
          matches: matches,
          source: schedulePaused ? 'Schedule paused' : source.name,
          error: error,
        );
      } finally {
        await repo.releaseLease(lease);
      }
    }
    return CheckResult(message, error: error != null);
  }
}
