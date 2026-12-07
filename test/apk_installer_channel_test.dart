import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/data/installation/apk_installer.dart';
import 'package:jobseeker_alert/domain/models/apk_download.dart';
import 'package:jobseeker_alert/domain/models/apk_installation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('careerping/test_installation');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const apk = VerifiedApk(
    path: '/private/attempt/payload.apk',
    buildNumber: 4,
    sha256: 'metadata',
    bytes: 10,
  );
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('owned artifact metadata is sent once; subsequent commands use only the ticket', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'prepare' => 'opaque-ticket',
        'canInstall' => true,
        'status' => {'phase': 'returned'},
        _ => null,
      };
    });
    final bridge = MethodChannelApkInstaller(channel: channel, supported: true);
    addTearDown(bridge.dispose);
    final token = await bridge.prepare(apk);
    expect(calls.first.arguments, {
      'path': apk.path,
      'build': 4,
      'sha256': 'metadata',
      'bytes': 10,
    });
    await bridge.validate(token);
    expect(await bridge.canInstall(), isTrue);
    await bridge.openSettings(token);
    await bridge.launch(token);
    expect(await bridge.status(token), 'returned');
    await bridge.abandon(token);
    for (final call in calls.skip(1).where((c) => c.method != 'canInstall')) {
      expect(call.arguments, {'token': 'opaque-ticket'});
    }
  });
  for (final failure in ApkInstallationFailure.values) {
    test(
      'native ${failure.name} maps to a typed failure without raw details',
      () async {
        messenger.setMockMethodCallHandler(
          channel,
          (_) async => throw PlatformException(
            code: failure.name,
            message: 'private path/signature/raw exception',
          ),
        );
        final bridge = MethodChannelApkInstaller(
          channel: channel,
          supported: true,
        );
        addTearDown(bridge.dispose);
        await expectLater(
          bridge.prepare(apk),
          throwsA(
            isA<ApkInstallationException>().having(
              (e) => e.failure,
              'failure',
              failure,
            ),
          ),
        );
        expect(
          ApkInstallationState(
            phase: ApkInstallationPhase.failed,
            failure: failure,
          ).message,
          isNot(contains('private path')),
        );
      },
    );
  }
  test(
    'native final confirmation uses the live launch guard and fails closed',
    () async {
      const codec = StandardMethodCodec();
      final bridge = MethodChannelApkInstaller(
        channel: channel,
        supported: true,
      );
      addTearDown(bridge.dispose);
      Future<dynamic> confirm(Object token) async {
        final response = await messenger.handlePlatformMessage(
          channel.name,
          codec.encodeMethodCall(MethodCall('confirmLaunch', token)),
          null,
        );
        return codec.decodeEnvelope(response!);
      }

      expect(await confirm('ticket'), isFalse);
      bridge.setLaunchGuard((token) => token == 'ticket');
      expect(await confirm('ticket'), isTrue);
      expect(await confirm('other'), isFalse);
      expect(await confirm(42), isFalse);
      bridge.setLaunchGuard(null);
      expect(await confirm('ticket'), isFalse);
    },
  );
  test('unsupported platforms fail without invoking native', () async {
    var called = false;
    messenger.setMockMethodCallHandler(channel, (_) async {
      called = true;
      return 'ticket';
    });
    final bridge = MethodChannelApkInstaller(
      channel: channel,
      supported: false,
    );
    await expectLater(
      bridge.prepare(apk),
      throwsA(
        isA<ApkInstallationException>().having(
          (e) => e.failure,
          'failure',
          ApkInstallationFailure.unsupported,
        ),
      ),
    );
    expect(called, isFalse);
  });
  test('a missing platform implementation fails safely', () async {
    final bridge = MethodChannelApkInstaller(channel: channel, supported: true);
    addTearDown(bridge.dispose);
    await expectLater(
      bridge.canInstall(),
      throwsA(
        isA<ApkInstallationException>().having(
          (e) => e.failure,
          'failure',
          ApkInstallationFailure.unsupported,
        ),
      ),
    );
  });
}
