import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/core/providers.dart';
import 'package:jobseeker_alert/data/repositories/app_update_repository.dart';
import 'package:jobseeker_alert/data/sources/app_update_source.dart';
import 'package:jobseeker_alert/domain/models/app_update_info.dart';

import 'support/app_update_fakes.dart';

void main() {
  late UpdateTestClock clock;
  late FakeUpdateConfigSource source;
  late FakeUpdatePackageSource package;
  late ProviderContainer container;
  setUp(() {
    clock = UpdateTestClock();
    source = FakeUpdateConfigSource();
    package = FakeUpdatePackageSource();
    container = ProviderContainer(
      overrides: [
        appUpdateClockProvider.overrideWithValue(clock),
        appUpdateConfigSourceProvider.overrideWithValue(source),
        appUpdatePackageSourceProvider.overrideWithValue(package),
        servicesProvider.overrideWith(
          (_) => throw StateError('Update checks must not open job services'),
        ),
      ],
    );
  });
  tearDown(() => container.dispose());

  test('provider reads do not fetch; checking is explicit, coalesced and throttled', () async {
    container.read(appUpdateControllerProvider);
    container.read(appUpdateControllerProvider);
    expect(source.calls, 0);
    source.gate = Completer<AppUpdateConfigSnapshot>();
    final controller = container.read(appUpdateControllerProvider.notifier);
    final first = controller.checkForUpdates(),
        second = controller.checkForUpdates();
    expect(identical(first, second), isTrue);
    expect(container.read(appUpdateControllerProvider).isLoading, isTrue);
    source.gate!.complete(updateSnapshot());
    await first;
    expect(
      container.read(appUpdateControllerProvider).asData!.value!.status,
      AppUpdateCheckStatus.available,
    );
    await controller.checkForUpdates();
    expect(source.calls, 1);
  });
  test('a failed refresh clears previous mandatory state', () async {
    source.snapshot = updateSnapshot(overrides: {'force_update': 'true'});
    final controller = container.read(appUpdateControllerProvider.notifier);
    await controller.checkForUpdates();
    expect(
      container
          .read(appUpdateControllerProvider)
          .asData!
          .value!
          .isMandatoryAt(clock.now()),
      isTrue,
    );
    clock.time = clock.time.add(const Duration(minutes: 6));
    source.error = const AppUpdateSourceException(AppUpdateFailure.network);
    await controller.checkForUpdates();
    final result = container.read(appUpdateControllerProvider).asData!.value!;
    expect(result.status, AppUpdateCheckStatus.failed);
    expect(result.isMandatoryAt(clock.now()), isFalse);
  });
  testWidgets(
    'controller clears expired metadata without starting another fetch',
    (tester) async {
      final shortLivedRepo = AppUpdateRepository(
        configSource: source,
        packageSource: package,
        clock: clock,
        maximumConfigAge: const Duration(seconds: 1),
      );
      final scoped = ProviderContainer(
        overrides: [
          appUpdateClockProvider.overrideWithValue(clock),
          appUpdateRepositoryProvider.overrideWithValue(shortLivedRepo),
        ],
      );
      try {
        source.snapshot = updateSnapshot(overrides: {'force_update': 'true'});
        await scoped
            .read(appUpdateControllerProvider.notifier)
            .checkForUpdates();
        expect(
          scoped
              .read(appUpdateControllerProvider)
              .asData!
              .value!
              .isMandatoryAt(clock.now()),
          isTrue,
        );
        clock.time = clock.time.add(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        final result = scoped.read(appUpdateControllerProvider).asData!.value!;
        expect(result.failure, AppUpdateFailure.staleConfiguration);
        expect(result.info, isNull);
        expect(source.calls, 1);
      } finally {
        scoped.dispose();
      }
    },
  );
  test(
    'disposing the provider while checking ignores the late result',
    () async {
      source.gate = Completer<AppUpdateConfigSnapshot>();
      final pending = container
          .read(appUpdateControllerProvider.notifier)
          .checkForUpdates();
      container.dispose();
      source.gate!.complete(updateSnapshot());
      expect((await pending).status, AppUpdateCheckStatus.available);
    },
  );
}
