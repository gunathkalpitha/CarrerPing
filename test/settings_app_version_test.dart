import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:jobseeker_alert/core/providers.dart';
import 'package:jobseeker_alert/core/services.dart';
import 'package:jobseeker_alert/data/repositories/settings_repository.dart';
import 'package:jobseeker_alert/data/sources/app_update_source.dart';
import 'package:jobseeker_alert/domain/models/filter_rules.dart';
import 'package:jobseeker_alert/features/settings/app_version_label.dart';
import 'package:jobseeker_alert/features/settings/settings_screen.dart';

import 'support/app_update_fakes.dart';

class _Services extends Mock implements AppServices {}

class _Settings implements SettingsStore {
  @override
  Future<AppSettings> load() async => const AppSettings();
  @override
  Future<void> save(AppSettings value) async {}
}

class _PendingPackage implements AppUpdatePackageSource {
  final completion = Completer<InstalledPackageMetadata>();
  @override
  Future<InstalledPackageMetadata> load() => completion.future;
}

void main() {
  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'CareerPing',
      packageName: 'lk.personal.jobseeker_alert',
      version: '1.1.3',
      buildNumber: '5',
      buildSignature: 'test',
    );
  });

  Future<void> mount(
    WidgetTester tester, {
    AppUpdatePackageSource? source,
    Brightness brightness = Brightness.light,
    Widget child = const SettingsScreen(),
  }) async {
    final services = _Services();
    when(() => services.settings).thenReturn(_Settings());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          servicesProvider.overrideWithValue(services),
          if (source != null)
            appUpdatePackageSourceProvider.overrideWithValue(source),
        ],
        child: MaterialApp(
          theme: ThemeData(
            useMaterial3: true,
            colorSchemeSeed: const Color(0xff382477),
            brightness: brightness,
          ),
          home: child is SettingsScreen ? child : Scaffold(body: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (child is SettingsScreen) {
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('about-application')),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }
  }

  testWidgets(
    'Settings About application section displays installed PackageInfo',
    (tester) async {
      await mount(tester);
      final label = find.byKey(const ValueKey('settings-app-version'));
      expect(find.text('CareerPing v1.1.3 (Build 5)'), findsOneWidget);
      expect(find.text('About application'), findsOneWidget);
      expect(find.text('Installed application version'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('about-application')),
          matching: label,
        ),
        findsOneWidget,
      );
      expect(label.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      '${brightness.name} About section displays dynamic metadata and caches it during edits',
      (tester) async {
        final source = FakeUpdatePackageSource()
          ..metadata = const InstalledPackageMetadata(
            packageName: 'lk.personal.jobseeker_alert',
            version: '9.8.7',
            buildNumber: '42',
          );
        await mount(tester, source: source, brightness: brightness);
        expect(find.text('CareerPing v9.8.7 (Build 42)'), findsOneWidget);
        final label = find.byKey(const ValueKey('settings-app-version'));
        final theme = Theme.of(tester.element(label));
        expect(
          tester.widget<Text>(label).style!.color,
          theme.colorScheme.onSurfaceVariant,
        );
        await tester.scrollUntilVisible(
          find.text('Application information'),
          -500,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Application information'));
        await tester.pumpAndSettle();
        expect(find.text('CareerPing v9.8.7 (Build 42)'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('about-application')),
          500,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('CareerPing v9.8.7 (Build 42)'), findsOneWidget);
        expect(source.calls, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'loading metadata does not block preferences or display a fabricated version',
    (tester) async {
      final source = _PendingPackage();
      await mount(tester, source: source);
      expect(find.text('CareerPing · Loading version…'), findsOneWidget);
      expect(find.text('Application information'), findsOneWidget);
      source.completion.complete(
        const InstalledPackageMetadata(
          packageName: 'lk.personal.jobseeker_alert',
          version: '2.0.1',
          buildNumber: '19',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('CareerPing v2.0.1 (Build 19)'), findsOneWidget);
    },
  );
  testWidgets(
    'package lookup errors leave Settings usable and hide raw platform errors',
    (tester) async {
      final source = FakeUpdatePackageSource()
        ..error = StateError('private platform error');
      await mount(tester, source: source);
      expect(find.text('CareerPing · Version unavailable'), findsOneWidget);
      expect(find.textContaining('private platform error'), findsNothing);
      expect(find.text('Application information'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('missing package version has an honest fallback', (tester) async {
    final source = FakeUpdatePackageSource()
      ..metadata = const InstalledPackageMetadata(
        packageName: 'lk.personal.jobseeker_alert',
        version: '',
        buildNumber: '',
      );
    await mount(tester, source: source);
    expect(find.text('CareerPing · Version unavailable'), findsOneWidget);
  });
  testWidgets('late metadata after disposal is ignored safely', (tester) async {
    final source = _PendingPackage();
    await mount(tester, source: source, child: const AppVersionLabel());
    await tester.pumpWidget(const SizedBox());
    source.completion.complete(
      const InstalledPackageMetadata(
        packageName: 'lk.personal.jobseeker_alert',
        version: '3.0.0',
        buildNumber: '20',
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
