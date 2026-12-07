import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/core/app_update_diagnostics.dart';
import 'package:jobseeker_alert/core/providers.dart';
import 'package:jobseeker_alert/data/repositories/app_update_repository.dart';
import 'package:jobseeker_alert/data/sources/app_update_source.dart';
import 'package:jobseeker_alert/domain/models/app_update_info.dart';
import 'package:jobseeker_alert/features/app_update/app_update_smoke_service.dart';

import 'support/app_update_fakes.dart';

void main() {
  late FakeUpdateConfigSource source;
  late UpdateTestClock clock;
  late AppUpdateRepository repository;
  late List<String> lines;
  setUp(() {
    source = FakeUpdateConfigSource();
    clock = UpdateTestClock();
    lines = [];
    repository = AppUpdateRepository(
      configSource: source,
      packageSource: FakeUpdatePackageSource(),
      clock: clock,
      diagnostics: AppUpdateDiagnostics(enabled: true, sink: lines.add),
    );
  });

  test(
    'diagnostics expose decision metadata with a consistent prefix',
    () async {
      source.snapshot = AppUpdateConfigSnapshot(
        values: validUpdateValues({'force_update': 'true'}),
        remoteKeys: validUpdateValues().keys.toSet(),
        fetchedAt: updateTestNow,
        fetchSucceeded: true,
        fetchStatus: 'success',
      );
      await repository.check();
      expect(lines, everyElement(startsWith('[AppUpdate] ')));
      final log = lines.join('\n');
      for (final text in [
        'installed version=1.1.1 build=3',
        'fetch_status=success',
        'last_successful_fetch=${updateTestNow.toIso8601String()}',
        'fresh=true',
        'latest_version=1.2.0 latest_build=4 minimum_build=1',
        'update_enabled=true force_update=true',
        'result=available mandatory=true failure=none',
      ]) {
        expect(log, contains(text));
      }
    },
  );

  test(
    'logs validation reasons without arbitrary config values or secrets',
    () async {
      source.snapshot = updateSnapshot(
        overrides: {
          'apk_download_url': 'https://private:secret@example.com/download.apk',
          'release_notes': 'private release notes',
        },
      );
      expect(
        (await repository.check()).failure,
        AppUpdateFailure.invalidConfiguration,
      );
      expect(lines.join('\n'), contains('validation_failure=Invalid APK URL'));
      expect(lines.join('\n'), isNot(contains('secret')));
      expect(lines.join('\n'), isNot(contains('private')));
      final diagnostics = AppUpdateDiagnostics(enabled: true, sink: lines.add);
      diagnostics.validationFailure('credential: secret');
      diagnostics.snapshot(
        values: validUpdateValues({
          'latest_version': '1.2.3\ncredential: secret',
        }),
        fetchStatus: 'secret',
        fetchedAt: updateTestNow,
        now: updateTestNow,
        maximumAge: const Duration(hours: 1),
        fetchSucceeded: true,
      );
      expect(lines.join('\n'), isNot(contains('secret')));
      expect(lines.join('\n'), contains('latest_version=<invalid>'));
    },
  );

  test('logging is opt-in and a failing sink cannot change results', () async {
    AppUpdateDiagnostics(enabled: false, sink: lines.add).started(forced: true);
    expect(lines, isEmpty);
    final safe = AppUpdateRepository(
      configSource: source,
      packageSource: FakeUpdatePackageSource(),
      clock: clock,
      diagnostics: AppUpdateDiagnostics(
        enabled: true,
        sink: (_) => throw StateError('sink'),
      ),
    );
    expect((await safe.check()).status, AppUpdateCheckStatus.available);
  });

  test('explicit refresh bypasses cooldown only for that check', () async {
    await repository.check();
    await repository.check();
    expect(source.calls, 1);
    await repository.check(debugForceRefresh: true);
    expect(source.calls, 2);
    expect(source.forcedCalls, 1);
    await repository.check();
    expect(source.calls, 2);
  });

  test('concurrent forced checks share one fetch', () async {
    source.gate = Completer<AppUpdateConfigSnapshot>();
    final first = repository.check(debugForceRefresh: true);
    final second = repository.check(debugForceRefresh: true);
    expect(identical(first, second), isTrue);
    source.gate!.complete(updateSnapshot());
    await Future.wait([first, second]);
    expect(source.calls, 1);
    expect(source.forcedCalls, 1);
  });

  test(
    'forced request joins an ordinary in-flight check without duplication',
    () async {
      source.gate = Completer<AppUpdateConfigSnapshot>();
      final first = repository.check();
      final second = repository.check(debugForceRefresh: true);
      expect(identical(first, second), isTrue);
      source.gate!.complete(updateSnapshot());
      await second;
      expect(source.calls, 1);
      expect(source.forcedCalls, 0);
    },
  );

  test('forced refresh preserves freshness and validation rules', () async {
    source.snapshot = updateSnapshot(
      overrides: {'force_update': 'true'},
      fetchedAt: updateTestNow.subtract(const Duration(hours: 2)),
    );
    final stale = await repository.check(debugForceRefresh: true);
    expect(stale.failure, AppUpdateFailure.staleConfiguration);
    expect(stale.isMandatoryAt(clock.now()), isFalse);
    source.snapshot = updateSnapshot(
      overrides: {'apk_sha256': 'invalid', 'force_update': 'true'},
    );
    final invalid = await repository.check(debugForceRefresh: true);
    expect(invalid.failure, AppUpdateFailure.invalidConfiguration);
    expect(invalid.isMandatoryAt(clock.now()), isFalse);
  });

  test(
    'controller debug command passes the refresh through injection',
    () async {
      final container = ProviderContainer(
        overrides: [
          appUpdateRepositoryProvider.overrideWithValue(repository),
          appUpdateClockProvider.overrideWithValue(clock),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(appUpdateControllerProvider.notifier);
      await controller.checkForUpdates();
      await controller.debugRefresh();
      expect(source.calls, 2);
      expect(source.forcedCalls, 1);
      await controller.checkForUpdates();
      expect(source.calls, 2);
    },
  );

  test('VM command requires opt-in and an active app session', () async {
    var calls = 0;
    final session = AppUpdateSmokeSession.attach(
      refresh: () {
        calls++;
        return repository.check(debugForceRefresh: true);
      },
      clock: clock,
    );
    addTearDown(() => session?.dispose());
    final response = await AppUpdateSmokeSession.refreshActive();
    if (appUpdateSmokeTestEnabled) {
      expect(session, isNotNull);
      expect(response['accepted'], isTrue);
      expect(response['result'], 'available');
      expect(response['mandatory'], isFalse);
      expect(calls, 1);
      session!.dispose();
      expect(
        (await AppUpdateSmokeSession.refreshActive())['reason'],
        'app-not-active',
      );
    } else {
      expect(session, isNull);
      expect(response['reason'], 'smoke-test-disabled');
      expect(calls, 0);
    }
  });

  test('disposed VM sessions discard late command results', () async {
    final gate = Completer<AppUpdateCheckResult>();
    final session = AppUpdateSmokeSession.attach(
      refresh: () => gate.future,
      clock: clock,
    );
    final response = AppUpdateSmokeSession.refreshActive();
    session?.dispose();
    gate.complete(
      AppUpdateCheckResult.failed(clock.now(), AppUpdateFailure.network),
    );
    final value = await response;
    expect(value['accepted'], isFalse);
    expect(
      value['reason'],
      appUpdateSmokeTestEnabled ? 'app-not-active' : 'smoke-test-disabled',
    );
  });
}
