import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/data/download/apk_download_service.dart';
import 'package:jobseeker_alert/data/download/apk_transport.dart';
import 'package:jobseeker_alert/data/download/apk_verifier.dart';
import 'package:jobseeker_alert/domain/models/apk_download.dart';

import 'support/apk_download_fakes.dart';
import 'support/app_update_fakes.dart';

void main() {
  late FakeApkTransport transport;
  late MemoryApkStore store;
  late UpdateTestClock clock;
  late ApkDownloadService service;
  late List<ApkDownloadState> states;
  var eligible = true;
  ApkDownloadService make({
    ApkDownloadPolicy policy = const ApkDownloadPolicy(),
    ApkVerifier? verifier,
  }) => ApkDownloadService(
    transport: transport,
    store: store,
    verifier: verifier ?? Sha256ApkVerifier(),
    clock: clock,
    isEligible: (_) => eligible,
    policy: policy,
  );
  setUp(() {
    eligible = true;
    transport = FakeApkTransport();
    store = MemoryApkStore();
    clock = UpdateTestClock();
    service = make();
    states = [];
    service.changes.listen(states.add);
  });
  tearDown(() async {
    await service.dispose();
  });

  test('streams bytes, verifies stored SHA-256 and promotes only after verification', () async {
    final result = await service.start(downloadInfo());
    expect(result.phase, ApkDownloadPhase.ready);
    expect(result.verified!.buildNumber, 4);
    expect(result.verified!.sha256, downloadInfo().apkSha256);
    expect(result.verified!.bytes, 1024);
    expect(store.files.single.chunks.length, 2);
    expect(store.files.single.finished, isTrue);
    expect(store.files.single.promoted, isTrue);
    expect(
      states.map((s) => s.phase),
      containsAllInOrder([
        ApkDownloadPhase.downloading,
        ApkDownloadPhase.verifying,
        ApkDownloadPhase.ready,
      ]),
    );
    expect(
      states
          .where((s) => s.phase != ApkDownloadPhase.ready)
          .every((s) => s.verified == null),
      isTrue,
    );
    expect(
      states.any((s) => s.downloadedBytes == 400 && s.progress == 400 / 1024),
      isTrue,
    );
  });
  test('unknown length reports bytes with indeterminate progress', () async {
    transport.responses.add(apkResponse(length: null));
    final result = await service.start(downloadInfo());
    expect(result.phase, ApkDownloadPhase.ready);
    expect(result.totalBytes, isNull);
    expect(result.progress, isNull);
    expect(
      states.any((s) => s.downloadedBytes == 400 && s.totalBytes == null),
      isTrue,
    );
  });
  test('already cancelled waits consume late native failures safely', () async {
    final cancellation = ApkCancellation()..cancel();
    final native = Completer<int>();
    final result = cancellation.wait(native.future, const Duration(seconds: 1));
    native.completeError(const SocketException('late failure'));
    await expectLater(result, throwsA(isA<ApkDownloadCancelled>()));
  });
  test('SHA-256 matches the standard abc vector', () async {
    final file = MemoryApkFile();
    await file.write([97, 98, 99]);
    await file.finish();
    expect(
      await Sha256ApkVerifier().digest(
        file,
        ApkCancellation(),
        const Duration(seconds: 1),
        100,
      ),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });
  test(
    'corruption of stored bytes is caught even when received bytes matched',
    () async {
      store.configure = (file) => file.onWrite = () => file.chunks.last[0] ^= 1;
      expect(
        (await service.start(downloadInfo())).failure,
        ApkDownloadFailure.integrity,
      );
      expect(store.files.single.deleted, isTrue);
      expect(store.files.single.promoted, isFalse);
    },
  );
  test(
    'a stream error after partial bytes cleans up without exposing readiness',
    () async {
      final body = StreamController<List<int>>()
        ..add(apkBytes.sublist(0, 400))
        ..addError(const SocketException('private path'));
      unawaited(body.close());
      transport.responses.add(apkResponse(body: body.stream));
      expect(
        (await service.start(downloadInfo())).failure,
        ApkDownloadFailure.network,
      );
      expect(store.files.single.deleted, isTrue);
    },
  );
  test('a lying Content-Length cannot bypass the hard byte limit', () async {
    await service.dispose();
    service = make(policy: const ApkDownloadPolicy(maximumBytes: 500));
    transport.responses.add(
      apkResponse(length: 1, body: Stream.value(apkBytes)),
    );
    expect(
      (await service.start(downloadInfo())).failure,
      ApkDownloadFailure.tooLarge,
    );
    expect(store.files.single.chunks, isEmpty);
    expect(store.files.single.deleted, isTrue);
  });
  test(
    'expiry during promotion removes the completed file without ready state',
    () async {
      store.configure = (file) =>
          file.onPromote = () =>
              clock.time = updateTestNow.add(const Duration(hours: 2));
      expect(
        (await service.start(downloadInfo())).failure,
        ApkDownloadFailure.invalidUpdate,
      );
      expect(store.files.single.promoted, isTrue);
      expect(store.files.single.deleted, isTrue);
      expect(states.any((s) => s.phase == ApkDownloadPhase.ready), isFalse);
    },
  );
  test(
    'disposal cancels pending connection and cleans up before completing',
    () async {
      transport.openGate = Completer<ApkResponse>();
      final downloading = service.start(downloadInfo());
      await service.changes.firstWhere(
        (s) => s.phase == ApkDownloadPhase.downloading,
      );
      await service.dispose();
      expect((await downloading).phase, ApkDownloadPhase.cancelled);
      expect(store.files.every((file) => file.deleted), isTrue);
    },
  );
  test('mismatched hash deletes the partial without promotion', () async {
    final result = await service.start(
      downloadInfo(hash: List.filled(64, 'b').join()),
    );
    expect(result.failure, ApkDownloadFailure.integrity);
    expect(result.verified, isNull);
    expect(store.files.single.deleted, isTrue);
    expect(store.files.single.promoted, isFalse);
  });
  for (final hash in ['', 'xyz', 'a' * 63, 'g' * 64]) {
    test('invalid checksum is rejected before IO ($hash)', () async {
      expect(
        (await service.start(downloadInfo(hash: hash))).failure,
        ApkDownloadFailure.invalidUpdate,
      );
      expect(store.files, isEmpty);
      expect(transport.requested, isEmpty);
    });
  }
  for (final host in [
    'release-assets.githubusercontent.com',
    'objects.githubusercontent.com',
    'github-releases.githubusercontent.com',
  ]) {
    test('accepts explicit HTTPS GitHub asset host $host', () async {
      transport.responses.add(
        apkResponse(
          status: 302,
          location: 'https://$host/asset?signature=private',
        ),
      );
      expect(
        (await service.start(downloadInfo())).phase,
        ApkDownloadPhase.ready,
      );
      expect(transport.requested.last.host, host);
      expect(transport.requested.length, 2);
    });
  }
  for (final url in [
    'http://release-assets.githubusercontent.com/asset',
    'https://evil.example/asset',
    'https://release-assets.githubusercontent.com.evil.example/asset',
    'https://user:password@release-assets.githubusercontent.com/asset',
    'https://objects.githubusercontent.com:444/asset',
    'https://github.com/evil/repo/releases/download/v1/a.apk',
  ]) {
    test('rejects redirect $url before contacting it', () async {
      transport.responses.add(apkResponse(status: 302, location: url));
      expect(
        (await service.start(downloadInfo())).failure,
        ApkDownloadFailure.invalidUpdate,
      );
      expect(transport.requested.length, 1);
      expect(store.files.single.deleted, isTrue);
    });
  }
  test('rejects untrusted initial URL without IO', () async {
    expect(
      (await service.start(
        downloadInfo(url: Uri.parse('https://evil.example/a.apk')),
      )).failure,
      ApkDownloadFailure.invalidUpdate,
    );
    expect(transport.requested, isEmpty);
  });
  test('redirect loops are bounded', () async {
    transport.responses.addAll(
      List.generate(
        6,
        (_) => apkResponse(
          status: 302,
          location: 'https://release-assets.githubusercontent.com/asset',
        ),
      ),
    );
    expect(
      (await service.start(downloadInfo())).failure,
      ApkDownloadFailure.http,
    );
    expect(transport.requested.length, 6);
  });
  for (final status in [403, 404, 500, 206]) {
    test('HTTP $status is rejected and cleaned', () async {
      transport.responses.add(apkResponse(status: status));
      expect(
        (await service.start(downloadInfo())).failure,
        ApkDownloadFailure.http,
      );
      expect(store.files.single.deleted, isTrue);
    });
  }
  test(
    'network failure is safe and a manual retry starts a fresh file',
    () async {
      transport.error = const SocketException('private URL');
      final failed = await service.start(downloadInfo());
      expect(failed.failure, ApkDownloadFailure.network);
      expect(failed.message, isNot(contains('private URL')));
      expect(store.files.single.deleted, isTrue);
      transport.error = null;
      expect(
        (await service.start(downloadInfo())).phase,
        ApkDownloadPhase.ready,
      );
      expect(store.files, hasLength(2));
    },
  );
  test('connection timeout aborts and deletes partial', () async {
    await service.dispose();
    service = make(
      policy: const ApkDownloadPolicy(
        connectionTimeout: Duration(milliseconds: 10),
      ),
    );
    transport.openGate = Completer<ApkResponse>();
    expect(
      (await service.start(downloadInfo())).failure,
      ApkDownloadFailure.timeout,
    );
    expect(store.files.single.deleted, isTrue);
    expect(transport.closes, 1);
  });
  test('stalled stream times out and closes the transport', () async {
    await service.dispose();
    service = make(
      policy: const ApkDownloadPolicy(idleTimeout: Duration(milliseconds: 10)),
    );
    final body = StreamController<List<int>>();
    transport.responses.add(apkResponse(body: body.stream));
    expect(
      (await service.start(downloadInfo())).failure,
      ApkDownloadFailure.timeout,
    );
    expect(store.files.single.deleted, isTrue);
    expect(transport.closes, 1);
    await body.close();
  });
  test('overall deadline bounds the operation', () async {
    await service.dispose();
    service = make(
      policy: const ApkDownloadPolicy(
        maximumDuration: Duration(milliseconds: 10),
      ),
    );
    transport.openGate = Completer<ApkResponse>();
    expect(
      (await service.start(downloadInfo())).failure,
      ApkDownloadFailure.timeout,
    );
    expect(store.files.single.deleted, isTrue);
  });
  test(
    'cancellation waits for cleanup and permits a safe manual retry',
    () async {
      final body = StreamController<List<int>>()..add(apkBytes.sublist(0, 400));
      transport.responses.add(apkResponse(body: body.stream));
      final progressed = service.changes.firstWhere(
        (s) => s.downloadedBytes == 400,
      );
      final operation = service.start(downloadInfo());
      await progressed;
      service.cancel();
      expect((await operation).phase, ApkDownloadPhase.cancelled);
      expect(store.files.single.deleted, isTrue);
      expect(
        (await service.start(downloadInfo())).phase,
        ApkDownloadPhase.ready,
      );
      await body.close();
    },
  );
  test(
    'duplicate and different-build requests join the existing operation',
    () async {
      transport.openGate = Completer<ApkResponse>();
      final first = service.start(downloadInfo());
      final second = service.start(downloadInfo(build: 5));
      expect(identical(first, second), isTrue);
      transport.openGate!.complete(apkResponse());
      final ready = await first;
      expect(ready.verified!.buildNumber, 4);
      expect(transport.sessions, 1);
    },
  );
  for (final length in <int?>[1024, null]) {
    test('maximum size enforced with length $length', () async {
      await service.dispose();
      service = make(policy: const ApkDownloadPolicy(maximumBytes: 500));
      transport.responses.add(apkResponse(length: length));
      expect(
        (await service.start(downloadInfo())).failure,
        ApkDownloadFailure.tooLarge,
      );
      expect(store.files.single.deleted, isTrue);
      expect(store.files.single.promoted, isFalse);
    });
  }
  test('inaccurate small Content-Length is rejected', () async {
    transport.responses.add(apkResponse(length: 10));
    expect(
      (await service.start(downloadInfo())).failure,
      ApkDownloadFailure.interrupted,
    );
    expect(store.files.single.deleted, isTrue);
  });
  test('truncated connection is rejected', () async {
    transport.responses.add(
      apkResponse(body: Stream.value(apkBytes.sublist(0, 20))),
    );
    expect(
      (await service.start(downloadInfo())).failure,
      ApkDownloadFailure.interrupted,
    );
  });
  for (final stage in ['create', 'write', 'finish', 'read', 'promote']) {
    test('$stage storage failure never exposes a ready APK', () async {
      final error = FileSystemException(
        'private path/no space',
        '',
        const OSError('ENOSPC', 28),
      );
      if (stage == 'create') {
        store.createError = error;
      }
      store.configure = (file) {
        if (stage == 'write') file.writeError = error;
        if (stage == 'finish') file.finishError = error;
        if (stage == 'read') file.readError = error;
        if (stage == 'promote') file.promoteError = error;
      };
      final result = await service.start(downloadInfo());
      expect(result.failure, ApkDownloadFailure.storage);
      expect(result.verified, isNull);
      if (store.files.isNotEmpty) expect(store.files.single.deleted, isTrue);
      expect(result.message, isNot(contains('private path')));
    });
  }
  test('cleanup failure is reported explicitly', () async {
    store.configure = (file) =>
        file.deleteError = const FileSystemException('private path');
    transport.error = const SocketException('offline');
    expect(
      (await service.start(downloadInfo())).failure,
      ApkDownloadFailure.cleanup,
    );
  });
  test('stale or ineligible metadata is rejected before transport', () async {
    expect(
      (await service.start(downloadInfo(expiresAt: updateTestNow))).failure,
      ApkDownloadFailure.invalidUpdate,
    );
    eligible = false;
    expect(
      (await service.start(downloadInfo())).failure,
      ApkDownloadFailure.invalidUpdate,
    );
    expect(transport.sessions, 0);
  });
  test(
    'changed metadata during verification rejects the completed bytes',
    () async {
      final verifier = GatedApkVerifier();
      await service.dispose();
      service = make(verifier: verifier);
      final operation = service.start(downloadInfo());
      await verifier.entered.future;
      eligible = false;
      verifier.release.complete();
      expect((await operation).failure, ApkDownloadFailure.invalidUpdate);
      expect(store.files.single.promoted, isFalse);
      expect(store.files.single.deleted, isTrue);
    },
  );
  test('cancellation during verification cannot promote bytes', () async {
    final verifier = GatedApkVerifier();
    await service.dispose();
    service = make(verifier: verifier);
    final operation = service.start(downloadInfo());
    await verifier.entered.future;
    service.cancel();
    verifier.release.complete();
    expect((await operation).phase, ApkDownloadPhase.cancelled);
    expect(store.files.single.promoted, isFalse);
  });
  test('readiness is revoked immediately on eligibility change', () async {
    await service.start(downloadInfo());
    eligible = false;
    service.revalidate();
    expect(service.state.phase, ApkDownloadPhase.failed);
    expect(service.state.verified, isNull);
    // start joins cleanup instead of creating a competing download.
    await service.start(downloadInfo());
    expect(store.files.single.deleted, isTrue);
  });
  test('ready files are not reused as a cache', () async {
    await service.start(downloadInfo());
    await service.start(downloadInfo());
    expect(transport.sessions, 2);
    expect(store.files.first.deleted, isTrue);
  });
}
