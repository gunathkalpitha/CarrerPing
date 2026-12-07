import 'dart:async';
import 'dart:io';

import '../../domain/models/apk_download.dart';
import '../repositories/app_update_repository.dart';

class ApkDownloadException implements Exception {
  const ApkDownloadException(this.failure);
  final ApkDownloadFailure failure;
}

class ApkDownloadCancelled implements Exception {
  const ApkDownloadCancelled();
}

class ApkCancellation {
  final _cancelled = Completer<void>();
  final _listeners = <void Function()>{};
  bool get isCancelled => _cancelled.isCompleted;
  Future<void> get whenCancelled => _cancelled.future;
  void cancel() {
    if (isCancelled) return;
    _cancelled.complete();
    for (final listener in _listeners.toList()) {
      listener();
    }
  }

  void check() {
    if (isCancelled) throw const ApkDownloadCancelled();
  }

  Future<T> wait<T>(Future<T> operation, Duration timeout) async {
    if (isCancelled) {
      unawaited(
        operation.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      );
      throw const ApkDownloadCancelled();
    }
    final interrupted = Completer<T>();
    void interrupt() => interrupted.completeError(const ApkDownloadCancelled());
    _listeners.add(interrupt);
    // Attach handlers even if cancellation preceded this call: the supplied
    // native future has already started and may still fail after cancellation.
    final result = Future.any<T>([operation, interrupted.future]);
    try {
      return await result.timeout(timeout);
    } finally {
      _listeners.remove(interrupt);
    }
  }
}

class ApkResponse {
  const ApkResponse({
    required this.status,
    required this.body,
    required this.discard,
    this.length,
    this.location,
    this.encoding,
  });
  final int status;
  final Stream<List<int>> body;
  final Future<void> Function() discard;
  final int? length;
  final String? location, encoding;
}

abstract interface class ApkTransportSession {
  Future<ApkResponse> open(Uri uri);
  void close();
}

abstract interface class ApkTransport {
  ApkTransportSession create(
    ApkCancellation cancellation,
    Duration connectionTimeout,
  );
}

/// No shared Dio interceptors, cookie jar, credentials or automatic redirects.
class IoApkTransport implements ApkTransport {
  @override
  ApkTransportSession create(
    ApkCancellation cancellation,
    Duration connectionTimeout,
  ) => _IoSession(cancellation, connectionTimeout);
}

class _IoSession implements ApkTransportSession {
  _IoSession(ApkCancellation cancellation, Duration timeout) {
    _client.connectionTimeout = timeout;
    _client.autoUncompress = false;
    unawaited(cancellation.whenCancelled.then((_) => close()));
  }
  final _client = HttpClient();
  @override
  Future<ApkResponse> open(Uri uri) async {
    final request = await _client.getUrl(uri);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.acceptHeader, 'application/octet-stream');
    request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
    final response = await request.close();
    return ApkResponse(
      status: response.statusCode,
      body: response,
      length: response.contentLength < 0 ? null : response.contentLength,
      location: response.headers.value(HttpHeaders.locationHeader),
      encoding: response.headers.value(HttpHeaders.contentEncodingHeader),
      discard: () => response.listen((_) {}).cancel(),
    );
  }

  @override
  void close() => _client.close(force: true);
}

class ApkRedirectPolicy {
  const ApkRedirectPolicy();
  static const hosts = {
    'github.com',
    'release-assets.githubusercontent.com',
    'objects.githubusercontent.com',
    'github-releases.githubusercontent.com',
  };
  void validate(Uri uri) {
    if (uri.scheme != 'https' ||
        !hosts.contains(uri.host) ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment ||
        (uri.hasPort && uri.port != 443)) {
      throw const ApkDownloadException(ApkDownloadFailure.invalidUpdate);
    }
    if (uri.host == 'github.com') {
      try {
        AppUpdateRepository.validateApkUrl(uri.toString());
      } on FormatException {
        throw const ApkDownloadException(ApkDownloadFailure.invalidUpdate);
      }
    }
  }
}
