import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:jobseeker_alert/app.dart';
import 'package:jobseeker_alert/core/providers.dart';
import 'package:jobseeker_alert/core/services.dart';
import 'package:jobseeker_alert/data/db/app_database.dart';
import 'package:jobseeker_alert/data/repositories/settings_repository.dart';
import 'package:jobseeker_alert/data/sources/app_update_source.dart';
import 'package:jobseeker_alert/domain/models/filter_rules.dart';
import 'package:jobseeker_alert/features/onboarding/onboarding_screen.dart';
import 'package:jobseeker_alert/notifications/notification_service.dart';

import 'support/app_update_fakes.dart';

class _Services extends Mock implements AppServices {}

class _Notifications extends Mock implements LocalNotificationService {}

class _Settings implements SettingsStore {
  @override
  Future<AppSettings> load() async => const AppSettings();
  @override
  Future<void> save(AppSettings settings) async {}
}

void main() {
  testWidgets(
    'startup stays usable during update fetch; resume checks coalesce and respect the cooldown',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final services = _Services(), notifications = _Notifications();
      final source = FakeUpdateConfigSource()
        ..gate = Completer<AppUpdateConfigSnapshot>();
      final clock = UpdateTestClock();
      when(() => services.db).thenReturn(db);
      when(() => services.notifications).thenReturn(notifications);
      when(() => services.settings).thenReturn(_Settings());
      when(() => notifications.initialize(onTap: any(named: 'onTap')))
          .thenAnswer((_) async {});
      when(() => notifications.launchPayload()).thenAnswer((_) async => null);
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              servicesProvider.overrideWithValue(services),
              appUpdateClockProvider.overrideWithValue(clock),
              appUpdateConfigSourceProvider.overrideWithValue(source),
              appUpdatePackageSourceProvider.overrideWithValue(
                FakeUpdatePackageSource(),
              ),
            ],
            child: const CareerPingApp(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(OnboardingScreen), findsOneWidget);
        expect(source.calls, 1);
        Future<void> resumeRepeatedly(int count) async {
          for (var i = 0; i < count; i++) {
            for (final state in [
              AppLifecycleState.inactive,
              AppLifecycleState.hidden,
              AppLifecycleState.paused,
              AppLifecycleState.hidden,
              AppLifecycleState.inactive,
              AppLifecycleState.resumed,
            ]) {
              tester.binding.handleAppLifecycleStateChanged(state);
            }
          }
          await tester.pumpAndSettle();
        }

        await resumeRepeatedly(20);
        expect(source.calls, 1);
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pumpAndSettle();
        expect(source.calls, 1);
        source.gate!.complete(
          updateSnapshot(overrides: {'force_update': 'true'}),
        );
        await tester.pumpAndSettle();
        tester.binding.scheduleFrame();
        await tester.pumpAndSettle();
        expect(source.calls, 1);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Later'), findsOneWidget);
        await tester.tap(find.text('Later'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        clock.time = clock.time.add(const Duration(seconds: 59));
        await resumeRepeatedly(20);
        expect(source.calls, 1);
        expect(find.byType(AlertDialog), findsNothing);
        clock.time = clock.time.add(const Duration(seconds: 1));
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pumpAndSettle();
        expect(source.calls, 2);
        await resumeRepeatedly(20);
        expect(source.calls, 2);
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        if (!source.gate!.isCompleted) source.gate!.complete(updateSnapshot());
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await db.close();
      }
    },
  );
}
