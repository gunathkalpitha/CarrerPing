import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:jobseeker_alert/background/check_job.dart';
import 'package:jobseeker_alert/core/providers.dart';
import 'package:jobseeker_alert/core/services.dart';
import 'package:jobseeker_alert/core/clock.dart';
import 'package:jobseeker_alert/domain/models/filter_rules.dart' as rules;
import 'package:jobseeker_alert/domain/models/job_alert.dart';
import 'package:jobseeker_alert/core/design.dart';
import 'package:jobseeker_alert/features/settings/preference_widgets.dart';
import 'package:jobseeker_alert/data/db/app_database.dart';
import 'package:jobseeker_alert/data/repositories/job_repository.dart';
import 'package:jobseeker_alert/data/repositories/settings_repository.dart';
import 'package:jobseeker_alert/domain/models/filter_rules.dart';
import 'package:jobseeker_alert/features/home/home_screen.dart';
import 'package:jobseeker_alert/features/onboarding/onboarding_screen.dart';
import 'package:jobseeker_alert/features/settings/settings_screen.dart';
import 'package:jobseeker_alert/features/settings/preference_editor_screen.dart';
import 'package:jobseeker_alert/features/diagnostics/diagnostics_screen.dart';
import 'package:jobseeker_alert/notifications/notification_service.dart';

class MockServices extends Mock implements AppServices {}

class MockCheck extends Mock implements CheckJob {}

class MockNotifications extends Mock implements LocalNotificationService {}

class MockRepo extends Mock implements JobRepository {}

class FakeSettings implements SettingsStore {
  int saves = 0;
  @override
  Future<AppSettings> load() async => const AppSettings();
  @override
  Future<void> save(AppSettings value) async {
    saves++;
  }
}

void main() {
  late MockServices services;
  late MockRepo repo;
  setUp(() {
    services = MockServices();
    repo = MockRepo();
    final check = MockCheck(), notifications = MockNotifications();
    when(() => services.check).thenReturn(check);
    when(() => check.run()).thenAnswer((_) async => const CheckResult('0 new'));
    when(() => check.run(manual: true))
        .thenAnswer((_) async => const CheckResult('0 new'));
    when(() => check.run(manual: false))
        .thenAnswer((_) async => const CheckResult('0 new'));
    when(() => services.notifications).thenReturn(notifications);
    when(() => notifications.enabled()).thenAnswer((_) async => true);
    when(() => services.settings).thenReturn(FakeSettings());
    when(() => services.repo).thenReturn(repo);
    when(() => services.clock).thenReturn(SystemClock());
    when(() => repo.value('last.success')).thenAnswer((_) async => null);
    when(() => repo.watchAlerts())
        .thenAnswer((_) => Stream.value(<JobAlert>[]));
  });
  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    List<StoredJob> jobs = const [],
    List<JobAlert> alerts = const [],
    Stream<List<JobAlert>>? alertStream,
    Brightness brightness = Brightness.light,
    double textScale = 1,
    bool liveJobs = false,
  }) async {
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          servicesProvider.overrideWithValue(services),
          jobsProvider.overrideWith(
            (_) => liveJobs ? services.repo.watchJobs() : Stream.value(jobs),
          ),
          alertsProvider.overrideWith(
            (_) => alertStream ?? Stream.value(alerts),
          ),
          runsProvider.overrideWith((_) => Stream.value(<RunLog>[])),
        ],
        child: MaterialApp(
          theme: ThemeData(useMaterial3: true, brightness: brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Home Settings gear is visible, labeled, and returns to Home', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, const HomeScreen());
    expect(find.byTooltip('Settings').hitTestable(), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-settings')),
        matching: find.byIcon(Icons.settings_outlined),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .getSemantics(find.byKey(const ValueKey('home-settings')))
          .getSemanticsData()
          .tooltip,
      'Settings',
    );
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.byTooltip('Settings').hitTestable(), findsOneWidget);
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home Settings preserves unsaved changes confirmation', (
    tester,
  ) async {
    final settings = FakeSettings();
    when(() => services.settings).thenReturn(settings);
    await pump(tester, const HomeScreen());
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Job preferences'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mobile'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Keep your changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.byType(PreferenceEditorScreen), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('save-preferences')))
          .onPressed,
      isNotNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard changes'));
    await tester.pumpAndSettle();
    expect(find.byType(PreferenceEditorScreen), findsNothing);
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Settings').hitTestable(), findsOneWidget);
    expect(settings.saves, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Home Diagnostics navigation and existing controls remain available',
    (tester) async {
      when(() => repo.value(any())).thenAnswer((_) async => null);
      await pump(tester, const HomeScreen());
      await tester.tap(find.byTooltip('Diagnostics'));
      await tester.pumpAndSettle();
      expect(find.byType(DiagnosticsScreen), findsOneWidget);
      expect(find.byTooltip('Export run log'), findsOneWidget);
      expect(find.text('Run check now'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byTooltip('Diagnostics').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Settings').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      '${brightness.name} small Android Home and Settings support large text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await pump(
          tester,
          const HomeScreen(),
          brightness: brightness,
          textScale: 2,
        );
        expect(find.byTooltip('Settings').hitTestable(), findsOneWidget);
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('about-application')),
          400,
          maxScrolls: 80,
          scrollable: find
              .descendant(
                of: find.byType(SettingsScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(find.text('About application').hitTestable(), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const ValueKey('settings-app-version')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('settings-app-version')).hitTestable(),
          findsOneWidget,
        );
        expect(find.text('Application information'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'bell shows unread count and opens inbox without marking alerts read',
    (tester) async {
      final alerts = [
        JobAlert(
          jobId: 1,
          title: 'New Flutter vacancy',
          excerpt: '',
          url: 'https://example.com',
          createdAt: DateTime.utc(2026),
          isRead: false,
        ),
      ];
      await pump(tester, const HomeScreen(), alerts: alerts);
      final badge = tester.widget<Badge>(
        find.byKey(const ValueKey('notification-badge')),
      );
      expect(badge.isLabelVisible, isTrue);
      expect((badge.label as Text).data, '1');
      await tester.tap(find.byKey(const ValueKey('notification-bell')));
      await tester.pumpAndSettle();
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('New Flutter vacancy'), findsOneWidget);
      verifyNever(() => repo.markAlertRead(1));
      verifyNever(() => repo.markAllAlertsRead());
    },
  );
  testWidgets('bell hides zero badge and caps displayed count at 99+', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CareerPingWordmark(
            onNotifications: () {},
            unreadNotifications: 0,
          ),
        ),
      ),
    );
    expect(
      tester
          .widget<Badge>(find.byKey(const ValueKey('notification-badge')))
          .isLabelVisible,
      isFalse,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CareerPingWordmark(
            onNotifications: () {},
            unreadNotifications: 105,
          ),
        ),
      ),
    );
    expect(
      (tester
                  .widget<Badge>(
                    find.byKey(const ValueKey('notification-badge')),
                  )
                  .label
              as Text)
          .data,
      '99+',
    );
  });
  testWidgets('mark all read clears the home badge when returning from inbox', (
    tester,
  ) async {
    final controller = StreamController<List<JobAlert>>.broadcast();
    final unread = JobAlert(
      jobId: 1,
      title: 'Unread vacancy',
      excerpt: '',
      url: 'https://example.com',
      createdAt: DateTime.utc(2026),
      isRead: false,
    );
    var current = [unread];
    final stream = Stream<List<JobAlert>>.multi((sink) {
      sink.add(current);
      final subscription = controller.stream.listen(sink.add);
      sink.onCancel = subscription.cancel;
    });
    when(() => repo.markAllAlertsRead()).thenAnswer((_) async {
      current = [
        JobAlert(
          jobId: unread.jobId,
          title: unread.title,
          excerpt: unread.excerpt,
          url: unread.url,
          createdAt: unread.createdAt,
          isRead: true,
        ),
      ];
      controller.add(current);
    });
    await pump(tester, const HomeScreen(), alertStream: stream);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('notification-bell')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mark-all-notifications-read')));
    await tester.pumpAndSettle();
    expect(find.textContaining('all caught up'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Badge>(find.byKey(const ValueKey('notification-badge')))
          .isLabelVisible,
      isFalse,
    );
    verify(() => repo.markAllAlertsRead()).called(1);
    await tester.pumpWidget(const SizedBox.shrink());
    await controller.close();
  });
  testWidgets('home empty state and saved tab are usable', (tester) async {
    await pump(tester, const HomeScreen());
    expect(find.text('Your next match is out there'), findsOneWidget);
    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(find.text('Keep the possibilities'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'bottom navigation reads persisted Saved jobs, saves and unsaves, and preserves Settings back handling',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final realRepo = JobRepository(db);
      addTearDown(db.close);
      when(() => services.repo).thenReturn(realRepo);
      final now = DateTime.now().toUtc();
      await db
          .into(db.jobs)
          .insert(
            JobsCompanion.insert(
              url: 'https://jobseeker.lk/flutter/',
              title: 'Flutter developer',
              excerpt: 'Build mobile apps',
              categories: '["internship"]',
              firstSeenAt: now,
              matchedTerms: '["flutter"]',
              score: 3,
              isMatch: true,
            ),
          );
      await db
          .into(db.jobs)
          .insert(
            JobsCompanion.insert(
              url: 'https://jobseeker.lk/design/',
              title: 'Saved designer',
              excerpt: 'Design apps',
              categories: '[]',
              firstSeenAt: now,
              matchedTerms: '[]',
              score: 0,
              isMatch: false,
              isSaved: const Value(true),
            ),
          );
      await pump(tester, const HomeScreen(), liveJobs: true);
      expect(find.text('Flutter developer'), findsOneWidget);
      expect(find.text('Saved designer'), findsNothing);
      await tester.tap(find.text('Jobs'));
      await tester.pumpAndSettle();
      expect(find.text('All vacancies'), findsOneWidget);
      expect(find.text('Flutter developer'), findsOneWidget);
      expect(find.text('Saved designer'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Save vacancy'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Save vacancy'));
      await tester.pumpAndSettle();
      expect((await realRepo.job(1))!.isSaved, isTrue);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('vacancy-search-1')),
        -350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(
        find.byKey(const ValueKey('vacancy-search-1')),
        'Flutter',
      );
      await tester.pumpAndSettle();
      expect(find.text('Saved designer'), findsNothing);
      await tester.tap(find.text('Saved'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<NavigationBar>(
              find.byKey(const ValueKey('main-navigation')),
            )
            .selectedIndex,
        2,
      );
      expect(find.text('Saved vacancies'), findsOneWidget);
      expect(find.text('Flutter developer'), findsOneWidget);
      expect(find.text('Saved designer'), findsOneWidget);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<NavigationBar>(
              find.byKey(const ValueKey('main-navigation')),
            )
            .selectedIndex,
        2,
      );
      await tester.ensureVisible(find.byTooltip('Unsave').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Unsave').first);
      await tester.pumpAndSettle();
      expect(
        (await realRepo.allJobs()).where((job) => job.isSaved),
        hasLength(1),
      );
      expect(find.byTooltip('Unsave'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<NavigationBar>(
              find.byKey(const ValueKey('main-navigation')),
            )
            .selectedIndex,
        0,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      // Drift defers query-stream cancellation to the next event-loop turn.
      await tester.pumpAndSettle();
      await db.close();
    },
  );
  testWidgets('home renders real stored rows and saves via repository', (
    tester,
  ) async {
    final row = StoredJob(
      id: 1,
      url: 'https://jobseeker.lk/flutter/',
      title: 'Flutter engineer',
      excerpt: 'Build mobile apps',
      categories: '["it-jobs"]',
      firstSeenAt: DateTime.now().toUtc(),
      matchedTerms: '["flutter"]',
      score: 3,
      isMatch: true,
      isRead: false,
      isSaved: false,
      isDismissed: false,
      notified: true,
    );
    when(() => repo.setSaved(1, true)).thenAnswer((_) async {});
    await pump(tester, const HomeScreen(), jobs: [row]);
    expect(find.text('Flutter engineer'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Save vacancy'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save vacancy'));
    await tester.pumpAndSettle();
    verify(() => repo.setSaved(1, true)).called(1);
    expect(tester.takeException(), isNull);
  });
  testWidgets('onboarding lets the user edit starter keywords', (tester) async {
    await pump(
      tester,
      OnboardingScreen(initial: const AppSettings(), onFinish: () {}),
    );
    expect(find.text('What are you looking for?'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'flutter, QA');
    expect(find.text('flutter, QA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('settings loads persisted rules and keeps edits in the field', (
    tester,
  ) async {
    await pump(tester, const PreferenceEditorScreen());
    expect(find.text('Make it yours.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('role-input')),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.byKey(const ValueKey('role-input')),
      'python, flutter',
    );
    expect(find.text('python, flutter'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('category AND selection changes the full-rule preview', (
    tester,
  ) async {
    StoredJob row(int id, String categories) => StoredJob(
      id: id,
      url: 'https://jobseeker.lk/$id/',
      title: 'Software engineer intern $id',
      excerpt: '',
      categories: categories,
      firstSeenAt: DateTime.now().toUtc(),
      matchedTerms: '[]',
      score: 0,
      isMatch: false,
      isRead: false,
      isSaved: false,
      isDismissed: false,
      notified: false,
    );
    when(() => repo.allJobs()).thenAnswer(
      (_) async => [row(1, '["it-jobs"]'), row(2, '["it-jobs","internship"]')],
    );
    await pump(tester, const PreferenceEditorScreen());
    final control = find.byKey(const ValueKey('category-mode'));
    await tester.scrollUntilVisible(
      find.descendant(of: control, matching: find.text('All · AND')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: control, matching: find.text('All · AND')),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Internship'));
    await tester.tap(find.text('Internship'));
    await tester.pumpAndSettle();
    expect(tester.widget<MatchModeControl>(control).value, rules.MatchMode.all);
    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
    expect(
      find.text('1 of 2 recent vacancies fit these rules.'),
      findsOneWidget,
    );
  });
  testWidgets('technology dropdown adds a ready-made alias group', (
    tester,
  ) async {
    await pump(tester, const PreferenceEditorScreen());
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('technology-picker')),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    final input = find
        .descendant(
          of: find.byKey(const ValueKey('technology-picker')),
          matching: find.byType(TextField),
        )
        .first;
    await tester.ensureVisible(input);
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byKey(const ValueKey('technology-picker')),
            matching: find.byIcon(Icons.arrow_drop_down),
          )
          .hitTestable()
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flutter / Dart').hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit Flutter / Dart aliases'), findsOneWidget);
    expect(find.byKey(const ValueKey('technology-mode')), findsOneWidget);
    expect(find.text('flutter · dart'), findsOneWidget);
  });
  testWidgets('custom schedule rejects intervals below Android minimum', (
    tester,
  ) async {
    await pump(tester, const PreferenceEditorScreen());
    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Custom'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('custom-interval')));
    await tester.enterText(find.byKey(const ValueKey('custom-interval')), '14');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-preferences')));
    await tester.pumpAndSettle();
    expect(
      find.text('Choose an interval between 15 and 240 minutes.'),
      findsOneWidget,
    );
  });
  testWidgets('home shows stream errors with a readable message', (
    tester,
  ) async {
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          servicesProvider.overrideWithValue(services),
          jobsProvider.overrideWith(
            (_) => Stream.error(Exception('Storage unavailable')),
          ),
          runsProvider.overrideWith((_) => Stream.value(<RunLog>[])),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load vacancies'), findsOneWidget);
    expect(find.textContaining('Storage unavailable'), findsOneWidget);
  });
  testWidgets('save remains above the on-screen keyboard', (tester) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetViewInsets);
    await pump(tester, const PreferenceEditorScreen());
    final keyboardTop =
        (tester.view.physicalSize.height - tester.view.viewInsets.bottom) /
        tester.view.devicePixelRatio;
    final saveBottom = tester
        .getBottomRight(find.byKey(const ValueKey('save-preferences')))
        .dy;
    expect(saveBottom, lessThanOrEqualTo(keyboardTop));
    expect(tester.takeException(), isNull);
  });
}
