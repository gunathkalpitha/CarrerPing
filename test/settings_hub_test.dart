import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:jobseeker_alert/core/appearance.dart';
import 'package:jobseeker_alert/core/providers.dart';
import 'package:jobseeker_alert/core/services.dart';
import 'package:jobseeker_alert/data/db/app_database.dart';
import 'package:jobseeker_alert/data/repositories/settings_repository.dart';
import 'package:jobseeker_alert/domain/models/filter_rules.dart';
import 'package:jobseeker_alert/features/settings/settings_screen.dart';
import 'package:jobseeker_alert/features/settings/preference_editor_screen.dart';
import 'package:jobseeker_alert/features/settings/notification_settings_screen.dart';
import 'package:jobseeker_alert/features/settings/performance_screen.dart';
import 'package:jobseeker_alert/features/settings/theme_screen.dart';
import 'package:jobseeker_alert/notifications/notification_service.dart';

import 'support/app_update_fakes.dart';

class _Services extends Mock implements AppServices {}

class _Notifications extends Mock implements LocalNotificationService {}

class _Settings implements SettingsStore {
  @override
  Future<AppSettings> load() async => const AppSettings();
  @override
  Future<void> save(AppSettings value) async {}
}

class _Appearance implements AppearanceStore {
  ThemeMode value = ThemeMode.system;
  bool fail = false;
  @override
  Future<ThemeMode> load() async => value;
  @override
  Future<void> save(ThemeMode mode) async {
    if (fail) throw StateError('private storage error');
    value = mode;
  }
}

void main() {
  late _Services services;
  late _Notifications notifications;
  late _Appearance appearance;
  setUp(() {
    services = _Services();
    notifications = _Notifications();
    appearance = _Appearance();
    when(() => services.settings).thenReturn(_Settings());
    when(() => services.notifications).thenReturn(notifications);
    when(() => notifications.enabled()).thenAnswer((_) async => false);
  });
  Future<void> mount(
    WidgetTester tester, {
    Widget child = const SettingsScreen(),
    List<RunLog> runs = const [],
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          servicesProvider.overrideWithValue(services),
          appUpdatePackageSourceProvider.overrideWithValue(
            FakeUpdatePackageSource(),
          ),
          appearanceStoreProvider.overrideWithValue(appearance),
          runsProvider.overrideWith((_) => Stream.value(runs)),
        ],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            theme: ThemeData(useMaterial3: true),
            darkTheme: ThemeData(
              useMaterial3: true,
              brightness: Brightness.dark,
            ),
            themeMode:
                ref.watch(appearanceProvider).asData?.value ?? ThemeMode.system,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: child,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapRow(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(
      find.text(text),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'grouped Settings opens working job and schedule destinations without manual update checking',
    (tester) async {
      await mount(tester);
      expect(find.text('Preferences'), findsOneWidget);
      expect(find.text('Check for updates'), findsNothing);
      await tapRow(tester, 'Job preferences');
      expect(find.byType(PreferenceEditorScreen), findsOneWidget);
      expect(find.text('Mobile'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapRow(tester, 'Monitoring schedule');
      expect(
        tester
            .widget<PreferenceEditorScreen>(find.byType(PreferenceEditorScreen))
            .initialSection,
        1,
      );
      expect(find.text('How often?'), findsOneWidget);
      expect(find.byKey(const ValueKey('save-preferences')), findsOneWidget);
    },
  );

  testWidgets(
    'notification permission and Android settings use the existing services',
    (tester) async {
      var allowed = false;
      when(() => notifications.enabled()).thenAnswer((_) async => allowed);
      when(() => notifications.requestPermission()).thenAnswer((_) async {
        allowed = true;
        return true;
      });
      const channel = MethodChannel('jobseeker/settings');
      final methods = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            methods.add(call.method);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await mount(tester);
      await tapRow(tester, 'Notifications');
      expect(find.text('Not allowed by Android'), findsOneWidget);
      await tester.tap(find.text('Allow notifications'));
      await tester.pumpAndSettle();
      expect(find.text('Allowed by Android'), findsOneWidget);
      await tester.tap(find.text('Open Android notification settings'));
      await tester.pumpAndSettle();
      expect(methods, ['notificationSettings']);
      verify(() => notifications.requestPermission()).called(1);
    },
  );

  testWidgets(
    'quiet hours keeps unsaved-change protection and returns to Notifications',
    (tester) async {
      await mount(tester, child: const NotificationSettingsScreen());
      await tester.tap(find.text('Quiet hours'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<PreferenceEditorScreen>(find.byType(PreferenceEditorScreen))
            .initialSection,
        2,
      );
      await tester.ensureVisible(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Keep your changes?'), findsOneWidget);
      await tester.tap(find.text('Discard changes'));
      await tester.pumpAndSettle();
      expect(find.byType(NotificationSettingsScreen), findsOneWidget);
    },
  );

  testWidgets(
    'quiet-hour time controls support small screens with large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mount(
        tester,
        child: const PreferenceEditorScreen(initialSection: 2),
        textScale: 2,
      );
      await tester.scrollUntilVisible(
        find.byType(SwitchListTile),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('From '),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('From ').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'theme selection changes appearance and survives provider recreation',
    (tester) async {
      await mount(tester, child: const ThemeScreen());
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(appearance.value, ThemeMode.dark);
      expect(
        Theme.of(tester.element(find.byType(ThemeScreen))).brightness,
        Brightness.dark,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await mount(tester, child: const ThemeScreen());
      expect(
        Theme.of(tester.element(find.byType(ThemeScreen))).brightness,
        Brightness.dark,
      );
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(appearance.value, ThemeMode.light);
      await tester.tap(find.text('System'));
      await tester.pumpAndSettle();
      expect(appearance.value, ThemeMode.system);
    },
  );

  testWidgets(
    'failed theme save keeps the last persisted mode and reports a safe error',
    (tester) async {
      appearance.fail = true;
      await mount(tester, child: const ThemeScreen());
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(appearance.value, ThemeMode.system);
      expect(
        find.text('Could not save your theme. Please try again.'),
        findsOneWidget,
      );
      expect(find.textContaining('private storage error'), findsNothing);
    },
  );

  testWidgets(
    'Performance uses recorded run metrics and handles no data honestly',
    (tester) async {
      await mount(
        tester,
        child: const PerformanceScreen(),
        runs: [
          RunLog(
            id: 1,
            startedAt: DateTime.now().toUtc(),
            durationMs: 2000,
            fetchedCount: 12,
            newCount: 3,
            matchCount: 2,
            source: 'test',
          ),
        ],
      );
      expect(find.text('2.0 seconds'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.textContaining('not a battery'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await mount(tester, child: const PerformanceScreen());
      expect(find.text('No checks recorded yet.'), findsOneWidget);
    },
  );

  testWidgets('Advanced Performance and About information are reachable', (
    tester,
  ) async {
    await mount(tester);
    await tapRow(tester, 'Performance');
    expect(find.byType(PerformanceScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapRow(tester, 'Application information');
    expect(find.byType(ApplicationInformationScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-app-version')), findsOneWidget);
  });
}
