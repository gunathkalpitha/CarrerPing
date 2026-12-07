import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/core/providers.dart';
import 'package:jobseeker_alert/domain/models/apk_download.dart';
import 'package:jobseeker_alert/domain/models/app_update_info.dart';
import 'package:jobseeker_alert/features/app_update/app_update_controller.dart';
import 'package:jobseeker_alert/features/app_update/app_update_dialog.dart';
import 'package:jobseeker_alert/features/app_update/app_update_presenter.dart';

import 'support/apk_download_fakes.dart';
import 'support/app_update_fakes.dart';

class _UpdateController extends AppUpdateController {
  @override
  AsyncValue<AppUpdateCheckResult?> build() => const AsyncData(null);
  void publish(AppUpdateInfo info) => state = AsyncData(
    AppUpdateCheckResult.success(
      updateTestNow,
      const InstalledAppVersion(version: '1.1.1', buildNumber: 3),
      info,
    ),
  );
}

void main() {
  // SDK stream cancellation can complete through a cached root-zone Future.
  // Yield real async work as well as frames, like native file IO would require.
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

  late ProviderContainer container;
  late GlobalKey<NavigatorState> navigator;
  late FakeApkTransport transport;
  late MemoryApkStore store;
  late _UpdateController updates;
  setUp(() {
    navigator = GlobalKey<NavigatorState>();
    transport = FakeApkTransport();
    store = MemoryApkStore();
    container = ProviderContainer(
      overrides: [
        appUpdateClockProvider.overrideWithValue(UpdateTestClock()),
        appUpdateControllerProvider.overrideWith(_UpdateController.new),
        apkDownloadTransportProvider.overrideWithValue(transport),
        apkDownloadStoreProvider.overrideWithValue(store),
      ],
    );
    updates = container.read(
      appUpdateControllerProvider.notifier,
    ) as _UpdateController;
    updates.publish(downloadInfo());
  });
  tearDown(() => container.dispose());

  Future<void> mount(
    WidgetTester tester, {
    bool presenter = true,
    bool dark = false,
    double textScale = 1,
  }) async {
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
          home: presenter
              ? AppUpdatePresenter(
                  navigatorKey: navigator,
                  child: const Scaffold(body: Text('Home')),
                )
              : const Scaffold(),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets(
    'default action streams and verifies an APK without claiming installation',
    (tester) async {
      await mount(tester);
      await tester.tap(find.text('Update now'));
      await settle(tester);
      // Include service and UI state if asynchronous presentation regresses.
      expect(
        find.text('Install update'),
        findsOneWidget,
        reason:
            'service=${container.read(apkDownloadServiceProvider).state.phase} '
            'controller=${container.read(apkDownloadControllerProvider).phase} '
            'labels=${tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).join('|')}',
      );
      expect(
        find.text(
          'APK verified and ready for installation. CareerPing has not been updated yet.',
        ),
        findsOneWidget,
      );
      expect(
        container.read(apkDownloadControllerProvider).verified!.buildNumber,
        4,
      );
      expect(find.text('Later'), findsOneWidget);
      expect(transport.sessions, 1);
    },
  );
  testWidgets(
    'changed remote build cancels the old download instead of silently switching',
    (tester) async {
      final body = StreamController<List<int>>()..add(apkBytes.sublist(0, 400));
      transport.responses.add(apkResponse(body: body.stream));
      await mount(tester);
      await tester.tap(find.text('Update now'));
      await tester.pump(const Duration(milliseconds: 40));
      updates.publish(downloadInfo(build: 5));
      await settle(tester);
      expect(store.files.single.deleted, isTrue);
      expect(transport.sessions, 1);
      expect(find.text('Latest version: 1.2.0 (build 5)'), findsOneWidget);
      expect(find.text('Install update'), findsNothing);
      expect(find.text('Update now'), findsOneWidget);
      unawaited(body.close());
    },
  );
  testWidgets(
    'background cancellation remains active while the presenter is absent',
    (tester) async {
      final body = StreamController<List<int>>()..add(apkBytes.sublist(0, 400));
      transport.responses.add(apkResponse(body: body.stream));
      await mount(tester);
      await tester.tap(find.text('Update now'));
      await tester.pump(const Duration(milliseconds: 40));
      await mount(tester, presenter: false);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await settle(tester);
      expect(
        container.read(apkDownloadControllerProvider).phase,
        ApkDownloadPhase.cancelled,
      );
      expect(store.files.single.deleted, isTrue);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      unawaited(body.close());
    },
  );
  for (final dark in [false, true]) {
    testWidgets(
      'download status supports 200 percent text and long notes, dark=$dark',
      (tester) async {
        tester.view.physicalSize = const Size(400, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        updates.publish(
          downloadInfo(
            notes: List.filled(60, 'Improved CareerPing.').join('\n'),
          ),
        );
        final body = StreamController<List<int>>()
          ..add(apkBytes.sublist(0, 400));
        transport.responses.add(apkResponse(body: body.stream));
        await mount(tester, dark: dark, textScale: 2);
        await tester.tap(find.text('Update now'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(find.text('Cancel download'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Cancel download'));
        await settle(tester);
        expect(find.text('Retry download'), findsOneWidget);
        expect(tester.takeException(), isNull);
        unawaited(body.close());
      },
    );
  }
  for (final length in <int?>[1024, null]) {
    testWidgets('progress with length $length, cancellation and manual retry', (
      tester,
    ) async {
      final body = StreamController<List<int>>()..add(apkBytes.sublist(0, 400));
      transport.responses.add(apkResponse(length: length, body: body.stream));
      await mount(tester);
      await tester.tap(find.text('Update now'));
      await tester.pump(const Duration(milliseconds: 40));
      final indicator = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(indicator.value, length == null ? null : 400 / 1024);
      expect(
        find.text(length == null ? '400 B downloaded' : '400 B / 1.0 KB (39%)'),
        findsOneWidget,
      );
      expect(find.text('Cancel download'), findsOneWidget);
      await tester.tap(find.text('Cancel download'));
      await settle(tester);
      expect(
        find.text('Download cancelled. You can retry when ready.'),
        findsOneWidget,
      );
      expect(store.files.single.deleted, isTrue);
      await tester.tap(find.text('Retry download'));
      await settle(tester);
      expect(find.text('Install update'), findsOneWidget);
      expect(transport.sessions, 2);
      unawaited(body.close());
    });
  }
  testWidgets(
    'verification is visible and readiness is revoked on changed metadata',
    (tester) async {
      final verifier = GatedApkVerifier();
      container.dispose();
      container = ProviderContainer(
        overrides: [
          appUpdateClockProvider.overrideWithValue(UpdateTestClock()),
          appUpdateControllerProvider.overrideWith(_UpdateController.new),
          apkDownloadTransportProvider.overrideWithValue(transport),
          apkDownloadStoreProvider.overrideWithValue(store),
          apkDownloadVerifierProvider.overrideWithValue(verifier),
        ],
      );
      updates = container.read(
        appUpdateControllerProvider.notifier,
      ) as _UpdateController;
      updates.publish(downloadInfo());
      await mount(tester, dark: true);
      await tester.tap(find.text('Update now'));
      await tester.pump(const Duration(milliseconds: 40));
      await flush(tester);
      expect(find.text('Verifying APK integrity…'), findsOneWidget);
      expect(container.read(apkDownloadControllerProvider).verified, isNull);
      verifier.release.complete();
      await settle(tester);
      expect(find.text('Install update'), findsOneWidget);
      updates.publish(downloadInfo(build: 5));
      await settle(tester);
      expect(find.text('Install update'), findsNothing);
      expect(container.read(apkDownloadControllerProvider).verified, isNull);
      expect(store.files.single.deleted, isTrue);
      expect(find.text('Latest version: 1.2.0 (build 5)'), findsOneWidget);
    },
  );
  testWidgets('failures are retryable and do not reveal transport exceptions', (
    tester,
  ) async {
    transport.error = StateError('secret signed URL');
    await mount(tester);
    await tester.tap(find.text('Update now'));
    await settle(tester);
    expect(
      find.text(
        'The download was interrupted. Check your connection and retry.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('secret signed URL'), findsNothing);
    transport.error = null;
    await tester.tap(find.text('Retry download'));
    await settle(tester);
    expect(find.text('Install update'), findsOneWidget);
  });
  testWidgets('dismissal cancels active work and suppresses the same build', (
    tester,
  ) async {
    final body = StreamController<List<int>>()..add(apkBytes.sublist(0, 400));
    transport.responses.add(apkResponse(body: body.stream));
    await mount(tester);
    await tester.tap(find.text('Update now'));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(find.text('Later'));
    await settle(tester);
    expect(find.byType(AppUpdateDialog), findsNothing);
    expect(
      container.read(apkDownloadControllerProvider).phase,
      ApkDownloadPhase.cancelled,
    );
    expect(store.files.single.deleted, isTrue);
    updates.publish(downloadInfo());
    await settle(tester);
    expect(find.byType(AppUpdateDialog), findsNothing);
    unawaited(body.close());
  });
  testWidgets(
    'presenter remount preserves active ownership and does not duplicate downloads',
    (tester) async {
      final body = StreamController<List<int>>()..add(apkBytes.sublist(0, 400));
      transport.responses.add(apkResponse(body: body.stream));
      await mount(tester);
      await tester.tap(find.text('Update now'));
      await tester.pump(const Duration(milliseconds: 40));
      final service = container.read(apkDownloadServiceProvider);
      await mount(tester, presenter: false); // no active progress animation
      // Remount has an active progress animation, so use bounded pumps.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            navigatorKey: navigator,
            home: AppUpdatePresenter(
              navigatorKey: navigator,
              child: const Scaffold(body: Text('Home')),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Cancel download'), findsOneWidget);
      expect(
        identical(container.read(apkDownloadServiceProvider), service),
        isTrue,
      );
      expect(transport.sessions, 1);
      body.add(apkBytes.sublist(400));
      unawaited(body.close());
      await settle(tester);
      expect(find.text('Install update'), findsOneWidget);
    },
  );
  testWidgets(
    'backgrounding cancels safely and provider disposal cannot update dead widgets',
    (tester) async {
      final body = StreamController<List<int>>()..add(apkBytes.sublist(0, 400));
      transport.responses.add(apkResponse(body: body.stream));
      await mount(tester);
      await tester.tap(find.text('Update now'));
      await tester.pump(const Duration(milliseconds: 40));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await settle(tester);
      expect(
        container.read(apkDownloadControllerProvider).phase,
        ApkDownloadPhase.cancelled,
      );
      expect(store.files.single.deleted, isTrue);
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      expect(tester.takeException(), isNull);
      unawaited(body.close());
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    },
  );
}
