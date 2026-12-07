import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/core/providers.dart';
import 'package:jobseeker_alert/data/installation/apk_installer.dart';
import 'package:jobseeker_alert/data/sources/app_update_source.dart';
import 'package:jobseeker_alert/domain/models/apk_installation.dart';
import 'package:jobseeker_alert/domain/models/app_update_info.dart';

import 'support/apk_download_fakes.dart';
import 'support/apk_installation_fakes.dart';
import 'support/app_update_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;
  late MemoryApkStore store;
  late FakeApkInstaller native;
  late InstallationTestUpdates updates;
  setUp(() {
    store = MemoryApkStore();
    native = FakeApkInstaller();
    container = ProviderContainer(
      overrides: [
        appUpdateClockProvider.overrideWithValue(UpdateTestClock()),
        appUpdateControllerProvider.overrideWith(InstallationTestUpdates.new),
        apkDownloadTransportProvider.overrideWithValue(FakeApkTransport()),
        apkDownloadStoreProvider.overrideWithValue(store),
        apkInstallerProvider.overrideWithValue(native),
      ],
    );
    updates = container.read(
      appUpdateControllerProvider.notifier,
    ) as InstallationTestUpdates;
  });
  tearDown(() => container.dispose());
  Future<void> ready() async {
    await container.read(apkDownloadServiceProvider).start(downloadInfo());
  }

  test(
    'only an owned successfully verified APK is passed to native installation',
    () async {
      await ready();
      final controller = container.read(
        apkInstallationControllerProvider.notifier,
      );
      final result = await controller.install(downloadInfo());
      expect(result.phase, ApkInstallationPhase.installerOpened);
      expect(native.received!.buildNumber, 4);
      expect(native.received!.sha256, downloadInfo().apkSha256);
      expect(native.validations, 1);
      expect(native.launches, 1);
      expect(result.message, contains('has not confirmed an update'));
    },
  );
  test('an unowned APK cannot be installed', () async {
    final result = await container
        .read(apkInstallationControllerProvider.notifier)
        .install(downloadInfo());
    expect(result.failure, ApkInstallationFailure.invalidOwnedApk);
    expect(native.prepares, 0);
    expect(native.launches, 0);
  });
  for (final failure in [
    ApkInstallationFailure.packageMismatch,
    ApkInstallationFailure.versionMismatch,
    ApkInstallationFailure.downgrade,
    ApkInstallationFailure.signerMismatch,
    ApkInstallationFailure.integrity,
    ApkInstallationFailure.invalidFile,
    ApkInstallationFailure.pathRejected,
  ]) {
    test('native $failure prevents installer launch', () async {
      await ready();
      native.validationError = ApkInstallationException(failure);
      final result = await container
          .read(apkInstallationControllerProvider.notifier)
          .install(downloadInfo());
      expect(result.phase, ApkInstallationPhase.failed);
      expect(result.failure, failure);
      expect(native.launches, 0);
    });
  }
  test(
    'missing permission explains the requirement without opening settings',
    () async {
      await ready();
      native.granted = false;
      final result = await container
          .read(apkInstallationControllerProvider.notifier)
          .install(downloadInfo());
      expect(result.phase, ApkInstallationPhase.permissionRequired);
      expect(result.message, contains('Installation is optional'));
      expect(native.settings, 0);
      expect(native.launches, 0);
    },
  );
  test('settings opens explicitly, grant is rechecked and installer never auto-launches', () async {
    await ready();
    native.granted = false;
    final controller = container.read(
      apkInstallationControllerProvider.notifier,
    );
    await controller.install(downloadInfo());
    await controller.openSettings();
    expect(native.settings, 1);
    await controller.openSettings();
    expect(native.settings, 1);
    native.granted = true;
    expect(
      (await controller.resume()).phase,
      ApkInstallationPhase.permissionReady,
    );
    expect(updates.checks, 1);
    expect(native.validations, 2);
    expect(native.launches, 0);
    await controller.install(downloadInfo());
    expect(native.launches, 1);
  });
  test(
    'denial after returning from settings remains optional and retryable',
    () async {
      await ready();
      native.granted = false;
      final controller = container.read(
        apkInstallationControllerProvider.notifier,
      );
      await controller.install(downloadInfo());
      await controller.openSettings();
      final denied = await controller.resume();
      expect(denied.phase, ApkInstallationPhase.permissionRequired);
      expect(denied.failure, ApkInstallationFailure.permissionDenied);
      expect(denied.message, contains('Permission was not enabled'));
      expect(native.launches, 0);
      expect(native.settings, 1);
    },
  );
  test('unavailable settings is handled without a forced retry', () async {
    await ready();
    native.granted = false;
    native.settingsError = const ApkInstallationException(
      ApkInstallationFailure.settingsUnavailable,
    );
    final controller = container.read(
      apkInstallationControllerProvider.notifier,
    );
    await controller.install(downloadInfo());
    expect(
      (await controller.openSettings()).failure,
      ApkInstallationFailure.settingsUnavailable,
    );
    expect(native.launches, 0);
  });
  test('stale target after settings prevents installation', () async {
    await ready();
    native.granted = false;
    final controller = container.read(
      apkInstallationControllerProvider.notifier,
    );
    await controller.install(downloadInfo());
    await controller.openSettings();
    updates.publish(
      AsyncData(
        AppUpdateCheckResult.disabled(
          updateTestNow,
          const InstalledAppVersion(version: '1.1.1', buildNumber: 3),
        ),
      ),
    );
    native.granted = true;
    expect((await controller.resume()).failure, ApkInstallationFailure.stale);
    expect(native.launches, 0);
  });
  test(
    'final native callback rejects metadata changed after validation',
    () async {
      await ready();
      native.beforeLaunch = () => updates.publish(const AsyncLoading());
      final result = await container
          .read(apkInstallationControllerProvider.notifier)
          .install(downloadInfo());
      expect(result.failure, ApkInstallationFailure.stale);
      expect(native.launches, 0);
    },
  );
  test(
    'duplicate installation requests coalesce and cannot reopen the installer',
    () async {
      await ready();
      native.prepareGate = Completer<String>();
      final controller = container.read(
        apkInstallationControllerProvider.notifier,
      );
      final first = controller.install(downloadInfo()),
          second = controller.install(downloadInfo());
      expect(identical(first, second), isTrue);
      native.prepareGate!.complete('ticket');
      await first;
      await controller.install(downloadInfo());
      expect(native.prepares, 1);
      expect(native.launches, 1);
    },
  );
  test('leaving validation cancels launch intent even if the app resumes before it completes', () async {
    await ready();
    native.prepareGate = Completer<String>();
    final controller = container.read(
      apkInstallationControllerProvider.notifier,
    );
    final pending = controller.install(downloadInfo());
    await Future<void>.delayed(Duration.zero);
    controller.didChangeAppLifecycleState(AppLifecycleState.inactive);
    controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
    native.prepareGate!.complete('ticket');
    expect((await pending).failure, ApkInstallationFailure.stale);
    expect(native.launches, 0);
    await controller.install(downloadInfo());
    expect(native.launches, 1);
  });
  test(
    'installer launch failure remains a failure rather than success',
    () async {
      await ready();
      native.launchError = const ApkInstallationException(
        ApkInstallationFailure.installerUnavailable,
      );
      final result = await container
          .read(apkInstallationControllerProvider.notifier)
          .install(downloadInfo());
      expect(result.failure, ApkInstallationFailure.installerUnavailable);
      expect(native.launches, 0);
    },
  );
  test(
    'installer cancellation/return reports no installation success',
    () async {
      await ready();
      final controller = container.read(
        apkInstallationControllerProvider.notifier,
      );
      await controller.install(downloadInfo());
      native.phase = 'returned';
      final result = await controller.resume();
      expect(result.phase, ApkInstallationPhase.returned);
      expect(result.message, contains('You can keep using CareerPing'));
      expect(result.message, contains('actual installed version'));
      expect(controller.hasPreparedApk, isFalse);
    },
  );
  test(
    'source file lease prevents cleanup while native preparation is reading it',
    () async {
      await ready();
      native.prepareGate = Completer<String>();
      final controller = container.read(
        apkInstallationControllerProvider.notifier,
      );
      final operation = controller.install(downloadInfo());
      await Future<void>.delayed(Duration.zero);
      expect(native.prepares, 1);
      updates.publish(const AsyncLoading());
      await Future<void>.delayed(Duration.zero);
      expect(store.files.single.deleted, isFalse);
      native.prepareGate!.complete('ticket');
      expect((await operation).failure, ApkInstallationFailure.stale);
      expect(store.files.single.deleted, isTrue);
      expect(native.launches, 0);
    },
  );
  test('the native snapshot survives download cleanup and app scope disposal during handoff', () async {
    await ready();
    final controller = container.read(
      apkInstallationControllerProvider.notifier,
    );
    await controller.install(downloadInfo());
    updates.publish(const AsyncLoading());
    await Future<void>.delayed(Duration.zero);
    expect(store.files.single.deleted, isTrue);
    expect(native.snapshotRetained, isTrue);
    container.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(native.abandons, 0);
    expect(native.snapshotRetained, isTrue);
  });
  test('disposal during native validation makes the final launch guard fail closed', () async {
    await ready();
    native.prepareGate = Completer<String>();
    final operation = container
        .read(apkInstallationControllerProvider.notifier)
        .install(downloadInfo());
    await Future<void>.delayed(Duration.zero);
    container.dispose();
    native.prepareGate!.complete('ticket');
    expect((await operation).failure, ApkInstallationFailure.stale);
    expect(native.launches, 0);
  });
  test('fresh installed package metadata after restart decides whether an update remains', () async {
    final source = FakeUpdateConfigSource();
    final installed = FakeUpdatePackageSource();
    final first = ProviderContainer(
      overrides: [
        appUpdateClockProvider.overrideWithValue(UpdateTestClock()),
        appUpdateConfigSourceProvider.overrideWithValue(source),
        appUpdatePackageSourceProvider.overrideWithValue(installed),
      ],
    );
    expect(
      (await first.read(appUpdateControllerProvider.notifier).checkForUpdates())
          .status,
      AppUpdateCheckStatus.available,
    );
    first.dispose();
    installed.metadata = const InstalledPackageMetadata(
      packageName: 'lk.personal.jobseeker_alert',
      version: '1.2.0',
      buildNumber: '4',
    );
    final restarted = ProviderContainer(
      overrides: [
        appUpdateClockProvider.overrideWithValue(UpdateTestClock()),
        appUpdateConfigSourceProvider.overrideWithValue(source),
        appUpdatePackageSourceProvider.overrideWithValue(installed),
      ],
    );
    try {
      final result = await restarted
          .read(appUpdateControllerProvider.notifier)
          .checkForUpdates();
      expect(result.status, AppUpdateCheckStatus.upToDate);
      expect(result.installed!.buildNumber, 4);
    } finally {
      restarted.dispose();
    }
  });
}
