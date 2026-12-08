import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/data/repositories/app_update_repository.dart';
import 'package:jobseeker_alert/data/sources/app_update_source.dart';
import 'package:jobseeker_alert/domain/models/app_update_info.dart';

import 'support/app_update_fakes.dart';

void main() {
  late UpdateTestClock clock;
  late FakeUpdateConfigSource source;
  late FakeUpdatePackageSource package;
  late AppUpdateRepository repo;
  setUp(() {
    clock = UpdateTestClock();
    source = FakeUpdateConfigSource();
    package = FakeUpdatePackageSource();
    repo = AppUpdateRepository(
      configSource: source,
      packageSource: package,
      clock: clock,
    );
  });

  for (final entry in {
    '4': AppUpdateCheckStatus.available,
    '3': AppUpdateCheckStatus.upToDate,
    '2': AppUpdateCheckStatus.upToDate,
  }.entries) {
    test('latest build ${entry.key} compares to installed build 3', () async {
      source.snapshot = updateSnapshot(
        overrides: {'latest_build_number': entry.key},
      );
      final result = await repo.check();
      expect(result.status, entry.value);
      expect(result.installed!.buildNumber, 3);
      expect(result.isSuccessful, isTrue);
      expect(result.isMandatoryAt(clock.now()), isFalse);
    });
  }
  test('build numbers take precedence over display version ordering', () async {
    source.snapshot = updateSnapshot(overrides: {'latest_version': '0.1.0'});
    expect((await repo.check()).status, AppUpdateCheckStatus.available);
  });
  test('disabled updates ignore unused malformed metadata', () async {
    source.snapshot = updateSnapshot(
      overrides: {
        'update_enabled': 'false',
        'latest_build_number': 'invalid',
        'force_update': 'true',
        'apk_sha256': '',
      },
      remoteKeys: {},
    );
    final result = await repo.check();
    expect(result.status, AppUpdateCheckStatus.disabled);
    expect(result.info, isNull);
    expect(result.isMandatoryAt(clock.now()), isFalse);
  });
  test('force_update makes an available fresh update mandatory', () async {
    source.snapshot = updateSnapshot(overrides: {'force_update': 'true'});
    expect((await repo.check()).isMandatoryAt(clock.now()), isTrue);
  });
  test('force_update does not offer an already installed build', () async {
    source.snapshot = updateSnapshot(
      overrides: {'force_update': 'true', 'latest_build_number': '3'},
    );
    final result = await repo.check();
    expect(result.status, AppUpdateCheckStatus.upToDate);
    expect(result.isMandatoryAt(clock.now()), isFalse);
  });
  for (final minimum in ['3', '4']) {
    test(
      'minimum build $minimum is enforced strictly below the minimum',
      () async {
        source.snapshot = updateSnapshot(
          overrides: {'minimum_build_number': minimum},
        );
        expect((await repo.check()).isMandatoryAt(clock.now()), minimum == '4');
      },
    );
  }
  for (final key in ['latest_build_number', 'minimum_build_number']) {
    for (final value in ['0', '-1', '3.5', '4.0', 'abc', '', '2147483648']) {
      test('rejects $key=$value', () async {
        source.snapshot = updateSnapshot(
          overrides: {key: value, 'force_update': 'true'},
        );
        final result = await repo.check();
        expect(result.failure, AppUpdateFailure.invalidConfiguration);
        expect(result.info, isNull);
        expect(result.isMandatoryAt(clock.now()), isFalse);
      });
    }
  }
  test('minimum cannot exceed latest build', () async {
    source.snapshot = updateSnapshot(overrides: {'minimum_build_number': '5'});
    expect((await repo.check()).failure, AppUpdateFailure.invalidConfiguration);
  });
  for (final version in ['', 'latest', 'v1.2.0', '1.2', '01.2.3', '1.2.3-01']) {
    test('rejects malformed version $version', () async {
      source.snapshot = updateSnapshot(overrides: {'latest_version': version});
      expect(
        (await repo.check()).failure,
        AppUpdateFailure.invalidConfiguration,
      );
    });
  }
  test('accepts valid pre-release version metadata', () async {
    source.snapshot = updateSnapshot(
      overrides: {'latest_version': '1.2.0-beta.1+build.4'},
    );
    expect((await repo.check()).status, AppUpdateCheckStatus.available);
  });
  for (final url in [
    'http://github.com/gunathkalpitha/CarrerPing/releases/download/v1.2.0/CarrerPing.apk',
    'https://github.com.evil.test/gunathkalpitha/CarrerPing/releases/download/v1.2.0/CarrerPing.apk',
    'https://github.com/other/CarrerPing/releases/download/v1.2.0/CarrerPing.apk',
    'https://github.com/gunathkalpitha/other/releases/download/v1.2.0/CarrerPing.apk',
    'https://user:password@github.com/gunathkalpitha/CarrerPing/releases/download/v1.2.0/CarrerPing.apk',
    'https://github.com/gunathkalpitha/CarrerPing/releases/download/v1.2.0/CarrerPing.apk?redirect=other',
    'https://github.com/gunathkalpitha/CarrerPing/releases/download/v1.2.0/CarrerPing.apk#other',
    'https://github.com:444/gunathkalpitha/CarrerPing/releases/download/v1.2.0/CarrerPing.apk',
    'https://github.com/gunathkalpitha/CarrerPing/releases/download/v1.2.0/CarrerPing.zip',
    'https://github.com/gunathkalpitha/CarrerPing/releases/latest/download/CarrerPing.apk',
    'https://github.com/gunathkalpitha/CarrerPing/releases/download/v1%2Fother/CarrerPing.apk',
    '/local/file.apk',
  ]) {
    test('rejects untrusted or unpinned APK URL $url', () async {
      source.snapshot = updateSnapshot(overrides: {'apk_download_url': url});
      expect(
        (await repo.check()).failure,
        AppUpdateFailure.invalidConfiguration,
      );
    });
  }
  for (final hash in [
    '',
    List.filled(63, 'a').join(),
    List.filled(65, 'a').join(),
    List.filled(64, 'g').join(),
  ]) {
    test('rejects invalid checksum length=${hash.length}', () async {
      source.snapshot = updateSnapshot(overrides: {'apk_sha256': hash});
      expect(
        (await repo.check()).failure,
        AppUpdateFailure.invalidConfiguration,
      );
    });
  }
  test('normalizes a valid uppercase SHA-256', () async {
    source.snapshot = updateSnapshot(
      overrides: {'apk_sha256': List.filled(64, 'A').join()},
    );
    expect((await repo.check()).info!.apkSha256, List.filled(64, 'a').join());
  });
  for (final key in ['update_enabled', 'force_update']) {
    test('rejects invalid boolean $key', () async {
      source.snapshot = updateSnapshot(overrides: {key: 'maybe'});
      expect(
        (await repo.check()).failure,
        AppUpdateFailure.invalidConfiguration,
      );
    });
  }
  test(
    'does not mix enabled remote metadata with default parameters',
    () async {
      source.snapshot = updateSnapshot(remoteKeys: {'update_enabled'});
      expect(
        (await repo.check()).failure,
        AppUpdateFailure.invalidConfiguration,
      );
    },
  );
  for (final fetchedAt in [
    updateTestNow.subtract(const Duration(hours: 1)),
    DateTime.utc(1970),
    updateTestNow.add(const Duration(minutes: 1)),
  ]) {
    test(
      'never enforces stale or future-dated configuration $fetchedAt',
      () async {
        source.snapshot = updateSnapshot(
          fetchedAt: fetchedAt,
          overrides: {'force_update': 'true'},
        );
        final result = await repo.check();
        expect(result.failure, AppUpdateFailure.staleConfiguration);
        expect(result.isMandatoryAt(clock.now()), isFalse);
      },
    );
  }
  test(
    'an unsuccessful SDK fetch cannot reuse mandatory activated metadata',
    () async {
      source.snapshot = updateSnapshot(
        succeeded: false,
        overrides: {'force_update': 'true'},
      );
      expect((await repo.check()).failure, AppUpdateFailure.staleConfiguration);
    },
  );
  test(
    'mandatory decision expires even if a consumer retains an old result',
    () async {
      source.snapshot = updateSnapshot(overrides: {'force_update': 'true'});
      final result = await repo.check();
      expect(result.isMandatoryAt(clock.now()), isTrue);
      clock.time = clock.time.add(const Duration(hours: 1));
      expect(result.isMandatoryAt(clock.now()), isFalse);
    },
  );
  for (final failure in [
    AppUpdateFailure.network,
    AppUpdateFailure.timeout,
    AppUpdateFailure.unavailable,
  ]) {
    test('returns typed failed result for $failure', () async {
      source.error = AppUpdateSourceException(failure);
      final result = await repo.check();
      expect(result.failure, failure);
      expect(result.isSuccessful, isFalse);
      expect(result.info, isNull);
    });
  }
  test('unexpected service failures fail open', () async {
    source.error = StateError('service missing');
    expect((await repo.check()).failure, AppUpdateFailure.unavailable);
  });
  test('a failed refresh clears a previous mandatory decision', () async {
    source.snapshot = updateSnapshot(overrides: {'force_update': 'true'});
    expect((await repo.check()).isMandatoryAt(clock.now()), isTrue);
    clock.time = clock.time.add(const Duration(minutes: 6));
    source.error = const AppUpdateSourceException(AppUpdateFailure.network);
    expect((await repo.check()).isMandatoryAt(clock.now()), isFalse);
  });
  for (final build in ['0', '-1', '3.5', 'abc']) {
    test('rejects invalid installed build $build', () async {
      package.metadata = InstalledPackageMetadata(
        packageName: AppUpdateRepository.applicationId,
        version: '1.1.1',
        buildNumber: build,
      );
      expect(
        (await repo.check()).failure,
        AppUpdateFailure.invalidInstalledApp,
      );
      expect(source.calls, 0);
    });
  }
  test('rejects package identity mismatch', () async {
    package.metadata = const InstalledPackageMetadata(
      packageName: 'another.app',
      version: '1.1.1',
      buildNumber: '3',
    );
    expect((await repo.check()).failure, AppUpdateFailure.invalidInstalledApp);
  });

  test(
    'unavailable package metadata fails without fetching Remote Config',
    () async {
      package.error = StateError('Platform metadata unavailable');
      expect((await repo.check()).failure, AppUpdateFailure.unavailable);
      expect(source.calls, 0);
    },
  );
  test(
    'an incomplete snapshot cannot satisfy remote-field provenance',
    () async {
      final values = validUpdateValues()..remove('apk_sha256');
      source.snapshot = AppUpdateConfigSnapshot(
        values: values,
        remoteKeys: appUpdateDefaults.keys.toSet(),
        fetchedAt: clock.now(),
        fetchSucceeded: true,
      );
      expect(
        (await repo.check()).failure,
        AppUpdateFailure.invalidConfiguration,
      );
    },
  );
  test(
    'coalesces concurrent requests and throttles completed checks',
    () async {
      source.gate = Completer<AppUpdateConfigSnapshot>();
      final first = repo.check(), second = repo.check();
      expect(identical(first, second), isTrue);
      source.gate!.complete(updateSnapshot());
      await Future.wait([first, second]);
      await repo.check();
      expect(source.calls, 1);
      expect(package.calls, 1);
      clock.time = clock.time.add(const Duration(seconds: 59));
      await repo.check();
      expect(source.calls, 1);
      clock.time = clock.time.add(const Duration(seconds: 1));
      await repo.check();
      expect(source.calls, 2);
    },
  );
  test(
    'fetch interval, foreground cooldown and freshness are independent',
    () async {
      expect(appUpdateFetchInterval, const Duration(minutes: 5));
      expect(repo.checkInterval, const Duration(minutes: 1));
      expect(repo.maximumConfigAge, const Duration(hours: 1));
      expect(appUpdateFetchTimeout, const Duration(seconds: 10));
      expect(repo.checkTimeout, const Duration(seconds: 20));
      source.snapshot = updateSnapshot(
        fetchedAt: updateTestNow.subtract(const Duration(minutes: 30)),
      );
      final result = await repo.check();
      expect(result.status, AppUpdateCheckStatus.available);
      expect(
        result.info!.expiresAt,
        updateTestNow.add(const Duration(minutes: 30)),
      );
    },
  );
  for (final failure in [
    AppUpdateFailure.network,
    AppUpdateFailure.unavailable,
  ]) {
    test('failed $failure checks retain the one-minute cooldown', () async {
      source.error = AppUpdateSourceException(failure);
      expect((await repo.check()).failure, failure);
      clock.time = clock.time.add(const Duration(seconds: 59));
      await Future.wait(List.generate(20, (_) => repo.check()));
      expect(source.calls, 1);
      clock.time = clock.time.add(const Duration(seconds: 1));
      expect((await repo.check()).failure, failure);
      expect(source.calls, 2);
    });
  }
  testWidgets(
    'timeout remains single-flight until the underlying call settles; late mandatory result is discarded',
    (tester) async {
      source.gate = Completer<AppUpdateConfigSnapshot>();
      repo = AppUpdateRepository(
        configSource: source,
        packageSource: package,
        clock: clock,
        checkTimeout: const Duration(seconds: 1),
      );
      final first = repo.check();
      await tester.pump(const Duration(seconds: 1));
      expect((await first).failure, AppUpdateFailure.timeout);
      expect(identical(repo.check(), first), isTrue);
      source.gate!.complete(
        updateSnapshot(overrides: {'force_update': 'true'}),
      );
      await tester.pump();
      final result = await repo.check();
      expect(result.failure, AppUpdateFailure.timeout);
      expect(result.isMandatoryAt(clock.now()), isFalse);
      expect(source.calls, 1);
    },
  );
}
