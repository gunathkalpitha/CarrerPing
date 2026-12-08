import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:jobseeker_alert/data/sources/app_update_source.dart';
import 'package:jobseeker_alert/domain/models/app_update_info.dart';
import 'package:jobseeker_alert/core/app_update_diagnostics.dart';

import 'support/app_update_fakes.dart';

class MockRemoteConfig extends Mock implements FirebaseRemoteConfig {}

class TestRemoteValue extends RemoteConfigValue {
  TestRemoteValue(String value, ValueSource source)
    : super(utf8.encode(value), source);
}

void main() {
  late MockRemoteConfig config;
  late FirebaseAppUpdateConfigSource source;
  setUpAll(
    () => registerFallbackValue(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: const Duration(minutes: 5),
      ),
    ),
  );
  setUp(() {
    config = MockRemoteConfig();
    source = FirebaseAppUpdateConfigSource(remoteConfig: () => config);
    when(() => config.ensureInitialized()).thenAnswer((_) async {});
    when(() => config.setConfigSettings(any())).thenAnswer((_) async {});
    when(() => config.setDefaults(appUpdateDefaults)).thenAnswer((_) async {});
    when(() => config.fetchAndActivate()).thenAnswer((_) async => false);
    when(() => config.lastFetchTime).thenReturn(updateTestNow);
    when(() => config.lastFetchStatus)
        .thenReturn(RemoteConfigFetchStatus.success);
    when(() => config.getAll()).thenReturn({
      for (final entry in validUpdateValues().entries)
        entry.key: TestRemoteValue(entry.value, ValueSource.valueRemote),
    });
  });

  test('sets safe local defaults and fetch settings once; false activation is still successful', () async {
    final first = await source.fetchAndActivate();
    await source.fetchAndActivate();
    expect(first.fetchSucceeded, isTrue);
    expect(first.remoteKeys, containsAll(appUpdateDefaults.keys));
    expect(appUpdateDefaults['update_enabled'], isFalse);
    expect(appUpdateDefaults['force_update'], isFalse);
    verify(() => config.ensureInitialized()).called(1);
    verify(() => config.setDefaults(appUpdateDefaults)).called(1);
    final settings =
        verify(() => config.setConfigSettings(captureAny())).captured.single
            as RemoteConfigSettings;
    expect(settings.fetchTimeout, const Duration(seconds: 10));
    expect(settings.minimumFetchInterval, const Duration(minutes: 5));
    verify(() => config.fetchAndActivate()).called(2);
  });
  test(
    'preserves remote/default source metadata and safely fills absent defaults',
    () async {
      when(() => config.getAll()).thenReturn({
        'update_enabled': TestRemoteValue('false', ValueSource.valueDefault),
      });
      final result = await source.fetchAndActivate();
      expect(result.values['update_enabled'], 'false');
      expect(result.values['apk_download_url'], '');
      expect(result.remoteKeys, isEmpty);
      expect(
        () => result.values['update_enabled'] = 'true',
        throwsUnsupportedError,
      );
    },
  );
  test('does not treat a failed SDK status as a successful fetch', () async {
    when(() => config.lastFetchStatus)
        .thenReturn(RemoteConfigFetchStatus.failure);
    expect((await source.fetchAndActivate()).fetchSucceeded, isFalse);
  });
  test(
    'debug refresh temporarily bypasses SDK interval and restores settings',
    () async {
      await source.fetchAndActivate(debugForceRefresh: true);
      await source.fetchAndActivate();
      final settings = verify(() => config.setConfigSettings(captureAny()))
          .captured
          .cast<RemoteConfigSettings>();
      expect(settings.map((s) => s.minimumFetchInterval), [
        const Duration(minutes: 5),
        Duration.zero,
        const Duration(minutes: 5),
      ]);
      expect(
        settings.map((s) => s.fetchTimeout),
        everyElement(const Duration(seconds: 10)),
      );
      verify(() => config.fetchAndActivate()).called(2);
    },
  );
  test('failed forced fetch still restores the normal interval', () async {
    when(() => config.fetchAndActivate()).thenThrow(
      FirebaseException(
        plugin: 'firebase_remote_config',
        code: 'network-error',
      ),
    );
    await expectLater(
      source.fetchAndActivate(debugForceRefresh: true),
      throwsA(
        isA<AppUpdateSourceException>().having(
          (e) => e.failure,
          'failure',
          AppUpdateFailure.network,
        ),
      ),
    );
    final settings = verify(() => config.setConfigSettings(captureAny()))
        .captured
        .cast<RemoteConfigSettings>();
    expect(settings.last.minimumFetchInterval, const Duration(minutes: 5));
    expect(settings.length, 3);
  });
  test('throttled debug fetch restores five minutes and reports the actual interval', () async {
    final lines = <String>[];
    source = FirebaseAppUpdateConfigSource(
      remoteConfig: () => config,
      diagnostics: AppUpdateDiagnostics(enabled: true, sink: lines.add),
    );
    when(() => config.lastFetchStatus)
        .thenReturn(RemoteConfigFetchStatus.throttle);
    when(() => config.fetchAndActivate()).thenThrow(
      FirebaseException(plugin: 'firebase_remote_config', code: 'throttled'),
    );
    await expectLater(
      source.fetchAndActivate(debugForceRefresh: true),
      throwsA(
        isA<AppUpdateSourceException>().having(
          (e) => e.failure,
          'failure',
          AppUpdateFailure.unavailable,
        ),
      ),
    );
    final settings = verify(() => config.setConfigSettings(captureAny()))
        .captured
        .cast<RemoteConfigSettings>();
    expect(settings.map((s) => s.minimumFetchInterval), [
      const Duration(minutes: 5),
      Duration.zero,
      const Duration(minutes: 5),
    ]);
    expect(lines.join('\n'), contains('restored=300s'));
    expect(lines.join('\n'), contains('fetch_status=throttle'));
    expect(lines.join('\n'), contains('fresh=false'));
  });
  test('a failed override restore reapplies production settings before another fetch', () async {
    var settingCalls = 0;
    when(() => config.setConfigSettings(any())).thenAnswer((_) async {
      settingCalls++;
      if (settingCalls == 3) {
        throw FirebaseException(
          plugin: 'firebase_remote_config',
          code: 'unavailable',
        );
      }
    });
    await expectLater(
      source.fetchAndActivate(debugForceRefresh: true),
      throwsA(isA<AppUpdateSourceException>()),
    );
    await source.fetchAndActivate();
    final settings = verify(() => config.setConfigSettings(captureAny()))
        .captured
        .cast<RemoteConfigSettings>();
    expect(settings.map((s) => s.minimumFetchInterval), [
      const Duration(minutes: 5),
      Duration.zero,
      const Duration(minutes: 5),
      const Duration(minutes: 5),
    ]);
    verify(() => config.ensureInitialized()).called(2);
    verify(() => config.fetchAndActivate()).called(2);
  });
  test(
    'SDK throttling status is never accepted as a successful snapshot',
    () async {
      when(() => config.lastFetchStatus)
          .thenReturn(RemoteConfigFetchStatus.throttle);
      expect((await source.fetchAndActivate()).fetchSucceeded, isFalse);
    },
  );
  for (final entry in {
    'network-error': AppUpdateFailure.network,
    'fetch-timeout': AppUpdateFailure.timeout,
    'throttled': AppUpdateFailure.unavailable,
  }.entries) {
    test('maps Firebase error ${entry.key}', () async {
      when(() => config.fetchAndActivate()).thenThrow(
        FirebaseException(plugin: 'firebase_remote_config', code: entry.key),
      );
      await expectLater(
        source.fetchAndActivate(),
        throwsA(
          isA<AppUpdateSourceException>().having(
            (e) => e.failure,
            'failure',
            entry.value,
          ),
        ),
      );
    });
  }
  test('instance resolution is lazy when Firebase is unavailable', () {
    var resolved = false;
    FirebaseAppUpdateConfigSource(
      remoteConfig: () {
        resolved = true;
        throw StateError('No Firebase');
      },
    );
    expect(resolved, isFalse);
  });
  test(
    'maps platform package information without a hardcoded installed version',
    () async {
      final packages = PackageInfoAppUpdateSource(
        loadPackage: () async => PackageInfo(
          appName: 'CareerPing',
          packageName: 'lk.personal.jobseeker_alert',
          version: '2.3.4',
          buildNumber: '123',
        ),
      );
      final result = await packages.load();
      expect(result.version, '2.3.4');
      expect(result.buildNumber, '123');
      expect(result.packageName, 'lk.personal.jobseeker_alert');
    },
  );
}
