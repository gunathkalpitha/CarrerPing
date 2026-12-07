import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/core/clock.dart';
import 'package:jobseeker_alert/core/source_http.dart';
import 'package:jobseeker_alert/data/db/app_database.dart';
import 'package:jobseeker_alert/data/repositories/job_repository.dart';
import 'package:jobseeker_alert/data/sources/site_source.dart';

void main() {
  test(
    'live robots, category discovery and constrained REST query',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = JobRepository(db);
      final http = SourceHttp(repo);
      try {
        final source = SiteJobSource(http, repo, SystemClock());
        final posts = await source.fetchLatest();
        expect(source.name, 'REST API');
        expect(posts, isNotEmpty);
        expect(posts.every((p) => p.categories.contains('it-jobs')), true);
        expect(
          posts.every((p) => p.title.isNotEmpty && p.excerpt.length <= 300),
          true,
        );
        expect(posts.where((p) => p.deadline != null), isNotEmpty);
      } finally {
        http.close();
        await db.close();
      }
    },
    skip: !const bool.fromEnvironment('LIVE_SOURCE'),
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
