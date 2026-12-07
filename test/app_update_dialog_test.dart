import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/core/providers.dart';
import 'package:jobseeker_alert/data/repositories/app_update_repository.dart';
import 'package:jobseeker_alert/domain/models/app_update_info.dart';
import 'package:jobseeker_alert/features/app_update/app_update_controller.dart';
import 'package:jobseeker_alert/features/app_update/app_update_dialog.dart';
import 'package:jobseeker_alert/features/app_update/app_update_presentation.dart';
import 'package:jobseeker_alert/features/app_update/app_update_presenter.dart';

import 'support/app_update_fakes.dart';

class _Controller extends AppUpdateController {
  @override
  AsyncValue<AppUpdateCheckResult?> build() => const AsyncData(null);
  void publish(AsyncValue<AppUpdateCheckResult?> value) => state = value;
}

AppUpdateCheckResult available({
  int build = 4,
  bool mandatory = false,
  DateTime? expiresAt,
  String notes = 'Faster searches.\nImproved job alerts.',
}) {
  return AppUpdateCheckResult.success(
    updateTestNow,
    const InstalledAppVersion(version: '1.1.1', buildNumber: 3),
    AppUpdateInfo(
      latestVersion: '1.2.0',
      latestBuildNumber: build,
      minimumBuildNumber: mandatory ? 4 : 1,
      apkDownloadUrl: Uri.parse(validUpdateValues()['apk_download_url']!),
      releaseNotes: notes,
      forceUpdate: mandatory,
      updateEnabled: true,
      apkSha256: validUpdateValues()['apk_sha256']!,
      fetchedAt: updateTestNow,
      expiresAt: expiresAt ?? updateTestNow.add(const Duration(hours: 1)),
    ),
  );
}

void main() {
  late ProviderContainer container;
  late _Controller controller;
  late UpdateTestClock clock;
  late GlobalKey<NavigatorState> navigator;
  setUp(() {
    clock = UpdateTestClock();
    navigator = GlobalKey<NavigatorState>();
    container = ProviderContainer(
      overrides: [
        appUpdateClockProvider.overrideWithValue(clock),
        appUpdateControllerProvider.overrideWith(_Controller.new),
        // Preserve the injected placeholder contract tests; production now downloads.
        appUpdateActionProvider.overrideWithValue(
          (_) async => AppUpdateActionResult.downloadUnavailable,
        ),
      ],
    );
    controller =
        container.read(appUpdateControllerProvider.notifier) as _Controller;
  });
  tearDown(() => container.dispose());

  Future<void> mount(
    WidgetTester tester, {
    Brightness brightness = Brightness.light,
    double textScale = 1,
    bool presenter = true,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: navigator,
          theme: ThemeData(
            useMaterial3: true,
            brightness: brightness,
            colorSchemeSeed: const Color(0xff382477),
            fontFamily: 'HankenGrotesk',
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: presenter
              ? AppUpdatePresenter(
                  navigatorKey: navigator,
                  child: const Scaffold(body: Text('CareerPing home')),
                )
              : const Scaffold(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> show(WidgetTester tester, [AppUpdateCheckResult? value]) async {
    controller.publish(AsyncData(value ?? available()));
    await tester.pumpAndSettle();
  }

  void injectAction(AppUpdateAction action) {
    container.dispose();
    container = ProviderContainer(
      overrides: [
        appUpdateClockProvider.overrideWithValue(clock),
        appUpdateControllerProvider.overrideWith(_Controller.new),
        appUpdateActionProvider.overrideWithValue(action),
      ],
    );
    controller =
        container.read(appUpdateControllerProvider.notifier) as _Controller;
  }

  testWidgets('preloaded result waits for navigator readiness', (tester) async {
    controller.publish(AsyncData(available()));
    await mount(tester);
    expect(find.byType(AppUpdateDialog), findsOneWidget);
  });

  testWidgets('newer available build replaces the visible update route', (
    tester,
  ) async {
    await mount(tester);
    await show(tester);
    await show(tester, available(build: 5));
    expect(find.byType(AppUpdateDialog), findsOneWidget);
    expect(find.text('Latest version: 1.2.0 (build 5)'), findsOneWidget);
  });

  testWidgets(
    'real repository and controller expiry withdraw the dialog without fetching',
    (tester) async {
      container.dispose();
      final source = FakeUpdateConfigSource();
      container = ProviderContainer(
        overrides: [
          appUpdateClockProvider.overrideWithValue(clock),
          appUpdateRepositoryProvider.overrideWithValue(
            AppUpdateRepository(
              configSource: source,
              packageSource: FakeUpdatePackageSource(),
              clock: clock,
              maximumConfigAge: const Duration(seconds: 1),
            ),
          ),
        ],
      );
      await container
          .read(appUpdateControllerProvider.notifier)
          .checkForUpdates();
      await mount(tester);
      expect(find.byType(AppUpdateDialog), findsOneWidget);
      clock.time = updateTestNow.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byType(AppUpdateDialog), findsNothing);
      expect(source.calls, 1);
      expect(
        container.read(appUpdateControllerProvider).asData!.value!.failure,
        AppUpdateFailure.staleConfiguration,
      );
    },
  );

  testWidgets('retained data during refresh does not qualify', (tester) async {
    var first = true;
    final gate = Completer<AppUpdateCheckResult>();
    final refreshing = FutureProvider<AppUpdateCheckResult>((ref) {
      if (first) {
        first = false;
        return available();
      }
      return gate.future;
    });
    final subscription = container.listen(refreshing, (_, _) {});
    await container.read(refreshing.future);
    container.invalidate(refreshing);
    final retained = container.read(refreshing);
    expect(retained.isLoading, isTrue);
    expect(retained.hasValue, isTrue);
    controller.publish(retained);
    await mount(tester);
    expect(find.byType(AppUpdateDialog), findsNothing);
    gate.complete(available());
    await container.read(refreshing.future);
    subscription.close();
  });

  testWidgets(
    'action completion after dialog dismissal and disposal is ignored safely',
    (tester) async {
      final gate = Completer<AppUpdateActionResult>();
      injectAction((_) => gate.future);
      await mount(tester);
      await show(tester);
      await tester.tap(find.text('Update now'));
      await tester.pump();
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      gate.complete(AppUpdateActionResult.downloadUnavailable);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('action failures show a safe message and keep Later available', (
    tester,
  ) async {
    injectAction((_) async => throw StateError('private transport error'));
    await mount(tester);
    await show(tester);
    await tester.tap(find.text('Update now'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not start the update. Please try again later.'),
      findsOneWidget,
    );
    expect(find.textContaining('private transport'), findsNothing);
    expect(find.text('Later'), findsOneWidget);
  });

  testWidgets(
    'disposing the presenter preserves an unrelated route above the dialog',
    (tester) async {
      await mount(tester);
      await show(tester);
      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Another screen')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await mount(tester, presenter: false);
      expect(find.text('Another screen'), findsOneWidget);
      expect(find.byType(AppUpdateDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'optional dialog displays versions and plain-text release notes',
    (tester) async {
      await mount(tester);
      await show(tester);
      expect(find.byType(AppUpdateDialog), findsOneWidget);
      expect(find.text('Update available'), findsOneWidget);
      expect(find.text('Current version: 1.1.1 (build 3)'), findsOneWidget);
      expect(find.text('Latest version: 1.2.0 (build 4)'), findsOneWidget);
      expect(
        find.text('Faster searches.\nImproved job alerts.'),
        findsOneWidget,
      );
      expect(find.text('Update now'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
    },
  );

  testWidgets(
    'Later suppresses the same build across rebuild and presenter remount',
    (tester) async {
      await mount(tester);
      await show(tester);
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      await show(tester);
      await mount(tester, presenter: false);
      await mount(tester);
      expect(find.byType(AppUpdateDialog), findsNothing);
      await show(tester, available(build: 5));
      expect(find.byType(AppUpdateDialog), findsOneWidget);
      expect(find.text('Latest version: 1.2.0 (build 5)'), findsOneWidget);
    },
  );

  for (final dismissal in ['barrier', 'back']) {
    testWidgets('$dismissal dismissal suppresses that build for this session', (
      tester,
    ) async {
      await mount(tester);
      await show(tester);
      if (dismissal == 'barrier') {
        await tester.tapAt(const Offset(5, 5));
      } else {
        await tester.binding.handlePopRoute();
      }
      await tester.pumpAndSettle();
      expect(find.byType(AppUpdateDialog), findsNothing);
      await show(tester);
      expect(find.byType(AppUpdateDialog), findsNothing);
    });
  }

  testWidgets('concurrent emissions and rebuilds do not stack dialogs', (
    tester,
  ) async {
    await mount(tester);
    controller.publish(AsyncData(available()));
    controller.publish(AsyncData(available()));
    await tester.pumpAndSettle();
    await mount(tester);
    await show(tester);
    expect(find.byType(AppUpdateDialog), findsOneWidget);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.byType(AppUpdateDialog), findsNothing);
  });

  testWidgets(
    'Update now clearly reports unavailable downloads without closing dialog',
    (tester) async {
      await mount(tester);
      await show(tester);
      await tester.tap(find.text('Update now'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Downloading is not yet available. You can continue using CareerPing.',
        ),
        findsOneWidget,
      );
      expect(find.byType(AppUpdateDialog), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
    },
  );

  testWidgets(
    'injected Update now action is single-flight and receives fresh metadata',
    (tester) async {
      final gate = Completer<AppUpdateActionResult>();
      final received = <AppUpdateInfo>[];
      container.dispose();
      container = ProviderContainer(
        overrides: [
          appUpdateClockProvider.overrideWithValue(clock),
          appUpdateControllerProvider.overrideWith(_Controller.new),
          appUpdateActionProvider.overrideWithValue((info) {
            received.add(info);
            return gate.future;
          }),
        ],
      );
      controller =
          container.read(appUpdateControllerProvider.notifier) as _Controller;
      await mount(tester);
      await show(tester);
      await tester.tap(find.text('Update now'));
      await tester.pump();
      expect(received.single.latestBuildNumber, 4);
      expect(find.text('Please wait…'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      gate.complete(AppUpdateActionResult.downloadUnavailable);
      await tester.pumpAndSettle();
      expect(received, hasLength(1));
    },
  );

  testWidgets(
    'Update now revalidates freshness even before an expiry timer fires',
    (tester) async {
      var calls = 0;
      // Override action in a separate scope to keep production dependencies injectable.
      container.dispose();
      container = ProviderContainer(
        overrides: [
          appUpdateClockProvider.overrideWithValue(clock),
          appUpdateControllerProvider.overrideWith(_Controller.new),
          appUpdateActionProvider.overrideWithValue((_) async {
            calls++;
            return AppUpdateActionResult.downloadUnavailable;
          }),
        ],
      );
      controller =
          container.read(appUpdateControllerProvider.notifier) as _Controller;
      await mount(tester);
      await show(tester);
      clock.time = updateTestNow.add(const Duration(hours: 2));
      await tester.tap(find.text('Update now'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.byType(AppUpdateDialog), findsNothing);
    },
  );

  for (final entry in <String, AsyncValue<AppUpdateCheckResult?>>{
    'idle': const AsyncData(null),
    'loading': const AsyncLoading(),
    'failed': AsyncData(
      AppUpdateCheckResult.failed(updateTestNow, AppUpdateFailure.network),
    ),
    'invalid': AsyncData(
      AppUpdateCheckResult.failed(
        updateTestNow,
        AppUpdateFailure.invalidConfiguration,
      ),
    ),
    'stale failure': AsyncData(
      AppUpdateCheckResult.failed(
        updateTestNow,
        AppUpdateFailure.staleConfiguration,
      ),
    ),
    'stale available': AsyncData(available(expiresAt: updateTestNow)),
    'disabled': AsyncData(
      AppUpdateCheckResult.disabled(
        updateTestNow,
        const InstalledAppVersion(version: '1.1.1', buildNumber: 3),
      ),
    ),
    'up to date': AsyncData(available(build: 3)),
    'newer installed': AsyncData(available(build: 2)),
    'provider error': AsyncError(StateError('failure'), StackTrace.empty),
  }.entries) {
    testWidgets('${entry.key} does not present an update dialog', (
      tester,
    ) async {
      controller.publish(entry.value);
      await mount(tester);
      expect(find.byType(AppUpdateDialog), findsNothing);
    });
  }

  testWidgets('loading withdraws the dialog without dismissing the build', (
    tester,
  ) async {
    await mount(tester);
    await show(tester);
    controller.publish(const AsyncLoading());
    await tester.pumpAndSettle();
    expect(find.byType(AppUpdateDialog), findsNothing);
    await show(tester);
    expect(find.byType(AppUpdateDialog), findsOneWidget);
  });

  testWidgets('mandatory metadata stays optional and dismissible', (
    tester,
  ) async {
    final result = available(mandatory: true);
    expect(result.isMandatoryAt(clock.now()), isTrue);
    await mount(tester);
    await show(tester, result);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.text('CareerPing home'), findsOneWidget);
    expect(find.byType(AppUpdateDialog), findsNothing);
    expect(result.isMandatoryAt(clock.now()), isTrue);
  });

  testWidgets(
    'background withdraws dialog; resume presents only while still eligible',
    (tester) async {
      await mount(tester);
      await show(tester);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        if (state == AppLifecycleState.inactive) await tester.pumpAndSettle();
      }
      await tester.pumpAndSettle();
      expect(find.byType(AppUpdateDialog), findsNothing);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(find.byType(AppUpdateDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'disposal removes only the update route and ignores late actions',
    (tester) async {
      await mount(tester);
      await show(tester);
      await mount(tester, presenter: false);
      expect(find.byType(AppUpdateDialog), findsNothing);
      expect(tester.takeException(), isNull);
      await mount(tester);
      expect(find.byType(AppUpdateDialog), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      '${brightness.name} theme supports large text and long release notes',
      (tester) async {
        tester.view.physicalSize = const Size(400, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await mount(tester, brightness: brightness, textScale: 2);
        await show(
          tester,
          available(
            notes: List.filled(60, 'Accessible release notes.').join('\n'),
          ),
        );
        expect(find.byType(AppUpdateDialog), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Update now'));
        await tester.pumpAndSettle();
        final message = find.text(
          'Downloading is not yet available. You can continue using CareerPing.',
        );
        expect(message, findsOneWidget);
        expect(tester.getRect(message).bottom, lessThanOrEqualTo(700));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Later'));
        await tester.tap(find.text('Later'));
        await tester.pumpAndSettle();
        expect(find.byType(AppUpdateDialog), findsNothing);
      },
    );
  }
}
