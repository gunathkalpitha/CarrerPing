import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/core/providers.dart';
import 'package:jobseeker_alert/data/installation/apk_installer.dart';
import 'package:jobseeker_alert/domain/models/apk_installation.dart';
import 'package:jobseeker_alert/features/app_update/app_update_dialog.dart';
import 'package:jobseeker_alert/features/app_update/app_update_presenter.dart';

import 'support/apk_download_fakes.dart';
import 'support/apk_installation_fakes.dart';
import 'support/app_update_fakes.dart';

void main() {
  late ProviderContainer container;
  late FakeApkInstaller native;
  Future<void> flush(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }
  }

  Future<void> settle(WidgetTester tester) async {
    await flush(tester);
    await tester.pumpAndSettle();
  }

  setUp(() {
    native = FakeApkInstaller();
    container = ProviderContainer(
      overrides: [
        appUpdateClockProvider.overrideWithValue(UpdateTestClock()),
        appUpdateControllerProvider.overrideWith(InstallationTestUpdates.new),
        apkDownloadTransportProvider.overrideWithValue(FakeApkTransport()),
        apkDownloadStoreProvider.overrideWithValue(MemoryApkStore()),
        apkInstallerProvider.overrideWithValue(native),
      ],
    );
  });
  tearDown(() => container.dispose());
  Future<void> ready(
    WidgetTester tester, {
    bool dark = false,
    double textScale = 1,
  }) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: navigator,
          theme: ThemeData(
            useMaterial3: true,
            brightness: dark ? Brightness.dark : Brightness.light,
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: AppUpdatePresenter(
            navigatorKey: navigator,
            child: const Scaffold(body: Text('Home')),
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Update now'));
    await settle(tester);
    expect(find.text('Install update'), findsOneWidget);
  }

  testWidgets(
    'verified download exposes Install update and launch never claims success',
    (tester) async {
      await ready(tester);
      await tester.tap(find.text('Install update'));
      await settle(tester);
      expect(native.launches, 1);
      expect(
        find.textContaining('has not confirmed an update'),
        findsOneWidget,
      );
      expect(find.text('Later'), findsOneWidget);
      await tester.tap(find.text('Later'));
      await settle(tester);
      expect(find.byType(AppUpdateDialog), findsNothing);
      expect(native.snapshotRetained, isTrue);
    },
  );
  testWidgets(
    'permission explanation is followed by explicit settings and explicit installation',
    (tester) async {
      native.granted = false;
      await ready(tester);
      await tester.tap(find.text('Install update'));
      await settle(tester);
      expect(find.textContaining('Installation is optional'), findsOneWidget);
      expect(native.settings, 0);
      await tester.tap(find.text('Open installation settings'));
      await settle(tester);
      expect(native.settings, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await settle(tester);
      expect(find.byType(AppUpdateDialog), findsNothing);
      native.granted = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      expect(
        find.textContaining('Installation permission is enabled'),
        findsOneWidget,
      );
      expect(native.launches, 0);
      await tester.tap(find.text('Install update'));
      await settle(tester);
      expect(native.launches, 1);
    },
  );
  testWidgets('permission denied on return keeps Later available', (
    tester,
  ) async {
    native.granted = false;
    await ready(tester);
    await tester.tap(find.text('Install update'));
    await settle(tester);
    await tester.tap(find.text('Open installation settings'));
    await settle(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await settle(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(find.textContaining('Permission was not enabled'), findsOneWidget);
    expect(native.launches, 0);
    expect(native.settings, 1);
    await tester.tap(find.text('Later'));
    await settle(tester);
    expect(find.text('Home'), findsOneWidget);
  });
  testWidgets('signature errors stay optional and expose no native details', (
    tester,
  ) async {
    native.validationError = const ApkInstallationException(
      ApkInstallationFailure.signerMismatch,
    );
    await ready(tester);
    await tester.tap(find.text('Install update'));
    await settle(tester);
    expect(
      find.textContaining('signing certificate is incompatible'),
      findsOneWidget,
    );
    expect(native.launches, 0);
    await tester.tap(find.text('Later'));
    await settle(tester);
    expect(find.byType(AppUpdateDialog), findsNothing);
  });
  testWidgets(
    'duplicate taps and disposal during validation cannot launch an installer',
    (tester) async {
      native.prepareGate = Completer<String>();
      await ready(tester);
      await tester.tap(find.text('Install update'));
      await flush(tester);
      expect(find.textContaining('Checking APK integrity'), findsOneWidget);
      final operation = container
          .read(apkInstallationControllerProvider.notifier)
          .install(downloadInfo());
      expect(native.prepares, 1);
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      native.prepareGate!.complete('ticket');
      await settle(tester);
      expect((await operation).failure, ApkInstallationFailure.stale);
      expect(native.launches, 0);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('a rejected APK can be downloaded again without installing it', (
    tester,
  ) async {
    native.validationError = const ApkInstallationException(
      ApkInstallationFailure.invalidFile,
    );
    await ready(tester);
    await tester.tap(find.text('Install update'));
    await settle(tester);
    expect(find.text('Download again'), findsOneWidget);
    native.validationError = null;
    await tester.tap(find.text('Download again'));
    await settle(tester);
    expect(find.text('Install update'), findsOneWidget);
    expect(native.launches, 0);
    expect(container.read(apkDownloadControllerProvider).verified, isNotNull);
  });
  for (final dark in [false, true]) {
    testWidgets('permission UI supports large text, dark=$dark', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      native.granted = false;
      await ready(tester, dark: dark, textScale: 2);
      await tester.tap(find.text('Install update'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Later'));
      await tester.tap(find.text('Later'));
      await settle(tester);
      expect(find.byType(AppUpdateDialog), findsNothing);
    });
  }
}
