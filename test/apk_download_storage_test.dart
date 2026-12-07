import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/data/download/apk_storage.dart';
import 'package:jobseeker_alert/data/download/apk_transport.dart';
import 'package:jobseeker_alert/data/download/apk_verifier.dart';
import 'package:path/path.dart' as p;

import 'support/apk_download_fakes.dart';

void main() {
  late Directory temporary;
  late PrivateApkDownloadStore store;
  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('careerping-apk-test-');
    store = PrivateApkDownloadStore(temporaryDirectory: () async => temporary);
  });
  tearDown(() async {
    // Only the uniquely-created test directory is eligible for recursive cleanup.
    expect(
      p.isWithin(Directory.systemTemp.absolute.path, temporary.absolute.path),
      isTrue,
    );
    expect(p.basename(temporary.path), startsWith('careerping-apk-test-'));
    await temporary.delete(recursive: true);
  });
  test(
    'native partial is private, streamed, hashed and atomically renamed',
    () async {
      final file = await store.create();
      try {
        await file.write(apkBytes.sublist(0, 300));
        await file.write(apkBytes.sublist(300));
        await file.finish();
        final digest = await Sha256ApkVerifier().digest(
          file,
          ApkCancellation(),
          const Duration(seconds: 1),
          2048,
        );
        expect(digest, sha256.convert(apkBytes).toString());
        final path = await file.promote();
        expect(p.isWithin(temporary.path, path), isTrue);
        expect(p.basename(path), 'payload.apk');
        expect(await File(path).readAsBytes(), apkBytes);
        expect(
          await File(p.join(p.dirname(path), 'payload.part')).exists(),
          isFalse,
        );
      } finally {
        await file.delete();
      }
      expect(
        await Directory(p.join(temporary.path, 'careerping-apk'))
            .list()
            .where((e) => e is Directory)
            .length,
        0,
      );
    },
  );
  test(
    'cleanup removes abandoned owned files but preserves unrelated paths',
    () async {
      final root = Directory(p.join(temporary.path, 'careerping-apk'));
      final abandoned = Directory(p.join(root.path, 'attempt-abandoned'));
      await abandoned.create(recursive: true);
      await File(p.join(abandoned.path, 'payload.part')).writeAsBytes([1, 2]);
      final unrelated = File(p.join(root.path, 'keep.txt'));
      await unrelated.writeAsString('keep');
      final file = await store.create();
      try {
        expect(await abandoned.exists(), isFalse);
        expect(await unrelated.readAsString(), 'keep');
      } finally {
        await file.delete();
      }
    },
  );
  test(
    'cleanup cannot delete an active download owned by another store',
    () async {
      final first = await store.create();
      try {
        await first.write(apkBytes);
        final other = PrivateApkDownloadStore(
          temporaryDirectory: () async => temporary,
        );
        await expectLater(
          other.create(),
          throwsA(
            isA<ApkDownloadException>().having(
              (e) => e.failure.name,
              'failure',
              'busy',
            ),
          ),
        );
        await first.finish();
        expect(
          await Sha256ApkVerifier().digest(
            first,
            ApkCancellation(),
            const Duration(seconds: 1),
            2048,
          ),
          sha256.convert(apkBytes).toString(),
        );
      } finally {
        await first.delete();
      }
      final retry = await store.create();
      await retry.delete();
    },
  );
  test('another isolate cannot acquire or clean the active attempt', () async {
    final first = await store.create();
    try {
      final temporaryPath = temporary.path;
      final result = await Isolate.run(() async {
        final other = PrivateApkDownloadStore(
          temporaryDirectory: () async => Directory(temporaryPath),
        );
        try {
          final file = await other.create();
          await file.delete();
          return 'acquired';
        } on ApkDownloadException catch (error) {
          return error.failure.name;
        }
      });
      expect(result, 'busy');
      await first.write(apkBytes);
      await first.finish();
      expect(
        await Sha256ApkVerifier().digest(
          first,
          ApkCancellation(),
          const Duration(seconds: 1),
          2048,
        ),
        sha256.convert(apkBytes).toString(),
      );
    } finally {
      await first.delete();
    }
  });
  test('unexpected files in owned-looking directories are never recursively deleted', () async {
    final attempt = Directory(
      p.join(temporary.path, 'careerping-apk', 'attempt-foreign'),
    );
    await attempt.create(recursive: true);
    final keep = File(p.join(attempt.path, 'unexpected.txt'));
    await keep.writeAsString('keep');
    await expectLater(store.create(), throwsA(isA<FileSystemException>()));
    expect(await keep.readAsString(), 'keep');
  });
}
