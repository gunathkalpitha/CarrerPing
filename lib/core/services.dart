import 'clock.dart';
import 'source_http.dart';
import '../background/check_job.dart';
import '../data/db/app_database.dart';
import '../data/repositories/job_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/sources/site_source.dart';
import '../notifications/notification_service.dart';

class AppServices {
  AppServices() {
    repo = JobRepository(db);
    http = SourceHttp(repo);
    source = SiteJobSource(http, repo, clock);
    check = CheckJob(
      repo: repo,
      settings: settings,
      source: source,
      notifier: notifications,
      clock: clock,
    );
  }
  final db = AppDatabase();
  final SettingsStore settings = SettingsRepository();
  final notifications = LocalNotificationService();
  final Clock clock = SystemClock();
  late final JobRepository repo;
  late final SourceHttp http;
  late final SiteJobSource source;
  late final CheckJob check;
  Future<void> close() async {
    http.close();
    await db.close();
  }
}
