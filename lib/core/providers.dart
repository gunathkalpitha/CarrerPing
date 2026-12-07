import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'services.dart';
import '../domain/models/filter_rules.dart';
import 'clock.dart';
import 'app_update_diagnostics.dart';
import '../domain/models/app_update_info.dart';
import '../data/repositories/app_update_repository.dart';
import '../data/sources/app_update_source.dart';
import '../features/app_update/app_update_controller.dart';

final appUpdateClockProvider = Provider<Clock>((ref) => SystemClock());
final appUpdateDiagnosticsProvider = Provider<AppUpdateDiagnostics>(
  (ref) => const AppUpdateDiagnostics(),
);
final appUpdateConfigSourceProvider = Provider<AppUpdateConfigSource>(
  (ref) => FirebaseAppUpdateConfigSource(
    clock: ref.watch(appUpdateClockProvider),
    diagnostics: ref.watch(appUpdateDiagnosticsProvider),
  ),
);
final appUpdatePackageSourceProvider = Provider<AppUpdatePackageSource>(
  (ref) => PackageInfoAppUpdateSource(),
);
final appUpdateRepositoryProvider = Provider<AppUpdateRepository>(
  (ref) => AppUpdateRepository(
    configSource: ref.watch(appUpdateConfigSourceProvider),
    packageSource: ref.watch(appUpdatePackageSourceProvider),
    clock: ref.watch(appUpdateClockProvider),
    diagnostics: ref.watch(appUpdateDiagnosticsProvider),
  ),
);
final appUpdateControllerProvider =
    NotifierProvider<AppUpdateController, AsyncValue<AppUpdateCheckResult?>>(
      AppUpdateController.new,
    );

final servicesProvider = Provider<AppServices>((ref) {
  final services = AppServices();
  ref.onDispose(() {
    services.close();
  });
  return services;
});
final jobsProvider = StreamProvider(
  (ref) => ref.watch(servicesProvider).repo.watchJobs(),
);
final runsProvider = StreamProvider(
  (ref) => ref.watch(servicesProvider).repo.watchRuns(),
);
final alertsProvider = StreamProvider(
  (ref) => ref.watch(servicesProvider).repo.watchAlerts(),
);
final unreadAlertCountProvider = Provider<int>(
  (ref) =>
      ref.watch(alertsProvider).asData?.value.where((a) => !a.isRead).length ??
      0,
);
final lastSuccessProvider = FutureProvider<DateTime?>((ref) async {
  final value = await ref.watch(servicesProvider).repo.value('last.success');
  return DateTime.tryParse(value ?? '');
});
final settingsProvider = FutureProvider<AppSettings>(
  (ref) => ref.watch(servicesProvider).settings.load(),
);

void refreshDatabase(WidgetRef ref) {
  // Background isolates use separate SQLite connections. Re-subscribe when
  // returning to the UI so Drift sees their committed changes.
  ref.invalidate(jobsProvider);
  ref.invalidate(runsProvider);
  ref.invalidate(alertsProvider);
  ref.invalidate(lastSuccessProvider);
}
