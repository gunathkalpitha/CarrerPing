import 'dart:async';

import 'package:crypto/crypto.dart';

import '../../domain/models/apk_download.dart';
import 'apk_storage.dart';
import 'apk_transport.dart';

abstract interface class ApkVerifier {
  Future<String> digest(
    ApkDownloadFile file,
    ApkCancellation cancellation,
    Duration idleTimeout,
    int maximumBytes,
  );
}

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

/// Hash the stored bytes, not merely the bytes received from the network.
class Sha256ApkVerifier implements ApkVerifier {
  @override
  Future<String> digest(
    ApkDownloadFile file,
    ApkCancellation cancellation,
    Duration idleTimeout,
    int maximumBytes,
  ) async {
    final result = _DigestSink();
    final sink = sha256.startChunkedConversion(result);
    final iterator = StreamIterator(file.read());
    var size = 0;
    try {
      while (await cancellation.wait(iterator.moveNext(), idleTimeout)) {
        cancellation.check();
        size += iterator.current.length;
        if (size > maximumBytes) {
          throw const ApkDownloadException(ApkDownloadFailure.tooLarge);
        }
        sink.add(iterator.current);
      }
      sink.close();
      return result.value!.toString();
    } finally {
      await iterator.cancel();
    }
  }
}
