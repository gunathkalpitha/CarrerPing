import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'services.dart';
import '../domain/models/filter_rules.dart';
import 'clock.dart';
import 'app_update_diagnostics.dart';
import '../domain/models/app_update_info.dart';
import '../data/repositories/app_update_repository.dart';
import '../data/sources/app_update_source.dart';
import '../features/app_update/app_update_controller.dart';
import '../features/app_update/app_update_presentation.dart';
import '../features/app_update/apk_download_controller.dart';
import '../domain/models/apk_download.dart';
import '../data/download/apk_download_service.dart';
import '../data/download/apk_transport.dart';
import '../data/download/apk_storage.dart';
import '../data/download/apk_verifier.dart';
import '../data/installation/apk_installer.dart';
import '../features/app_update/apk_installation_controller.dart';
import '../domain/models/apk_installation.dart';

final apkInstallerProvider = Provider<ApkInstaller>((ref) {
  final bridge = MethodChannelApkInstaller();
  ref.onDispose(bridge.dispose);
  return bridge;
});
final apkInstallationControllerProvider =
    NotifierProvider<ApkInstallationController, ApkInstallationState>(
      ApkInstallationController.new,
    );

final apkDownloadTransportProvider = Provider<ApkTransport>(
  (ref) => IoApkTransport(),
);
final apkDownloadStoreProvider = Provider<ApkDownloadStore>(
  (ref) => PrivateApkDownloadStore(),
);
final apkDownloadVerifierProvider = Provider<ApkVerifier>(
  (ref) => Sha256ApkVerifier(),
);
final apkDownloadPolicyProvider = Provider<ApkDownloadPolicy>(
  (ref) => const ApkDownloadPolicy(),
);
final apkDownloadServiceProvider = Provider<ApkDownloadService>((ref) {
  final service = ApkDownloadService(
    transport: ref.watch(apkDownloadTransportProvider),
    store: ref.watch(apkDownloadStoreProvider),
    verifier: ref.watch(apkDownloadVerifierProvider),
    clock: ref.watch(appUpdateClockProvider),
    policy: ref.watch(apkDownloadPolicyProvider),
    isEligible: (info) {
      if (!ref.mounted) return false;
      final state = ref.read(appUpdateControllerProvider);
      if (state.isLoading || state is! AsyncData<AppUpdateCheckResult?>) {
        return false;
      }
      final current = eligibleAppUpdate(
        state.value,
        ref.read(appUpdateClockProvider).now(),
      );
      return current != null && sameApkTarget(info, current.info!);
    },
  );
  ref.listen(appUpdateControllerProvider, (_, _) => service.revalidate());
  ref.onDispose(() => unawaited(service.dispose()));
  return service;
});
final apkDownloadControllerProvider =
    NotifierProvider<ApkDownloadController, ApkDownloadState>(
      ApkDownloadController.new,
    );

final appUpdatePresentationSessionProvider =
    Provider<AppUpdatePresentationSession>(
      (ref) => AppUpdatePresentationSession(),
    );
final appUpdateActionProvider = Provider<AppUpdateAction>(
  (ref) => (info) async {
    await ref.read(apkDownloadControllerProvider.notifier).start(info);
    return AppUpdateActionResult.downloadHandled;
  },
);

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
