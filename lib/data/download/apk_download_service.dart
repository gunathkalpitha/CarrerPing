import 'dart:async';
import 'dart:io';

import '../../core/clock.dart';
import '../../domain/models/apk_download.dart';
import '../../domain/models/app_update_info.dart';
import '../repositories/app_update_repository.dart';
import 'apk_storage.dart';
import 'apk_transport.dart';
import 'apk_verifier.dart';

class ApkDownloadPolicy {
  const ApkDownloadPolicy({
    this.maximumBytes = 200 * 1024 * 1024,
    this.maximumRedirects = 5,
    this.connectionTimeout = const Duration(seconds: 20),
    this.idleTimeout = const Duration(seconds: 30),
    this.maximumDuration = const Duration(minutes: 15),
  });
  final int maximumBytes, maximumRedirects;
  final Duration connectionTimeout, idleTimeout, maximumDuration;
}

/// A source-file ownership lease; callers cannot choose a different file.
class OwnedApkLease {
  OwnedApkLease._(this.apk, this._release);
  final VerifiedApk apk;
  final Future<void> Function() _release;
  bool _released = false;
  Future<void> release() async {
    if (_released) return;
    _released = true;
    await _release();
  }
}

/// Single owner for the root app scope. No caching, automatic retry or workers.
class ApkDownloadService {
  ApkDownloadService({
    required this.transport,
    required this.store,
    required this.verifier,
    required this.clock,
    required this.isEligible,
    this.policy = const ApkDownloadPolicy(),
  }) {
    if (policy.maximumBytes <= 0 ||
        policy.maximumRedirects < 0 ||
        policy.connectionTimeout <= Duration.zero ||
        policy.idleTimeout <= Duration.zero ||
        policy.maximumDuration <= Duration.zero) {
      throw ArgumentError('Invalid APK download policy');
    }
  }
  final ApkTransport transport;
  final ApkDownloadStore store;
  final ApkVerifier verifier;
  final Clock clock;
  final bool Function(AppUpdateInfo) isEligible;
  final ApkDownloadPolicy policy;
  final _changes = StreamController<ApkDownloadState>.broadcast(sync: true);
  ApkDownloadState _state = const ApkDownloadState();
  ApkDownloadState get state => _state;
  Stream<ApkDownloadState> get changes => _changes.stream;
  Future<ApkDownloadState>? _pending;
  ApkCancellation? _cancellation;
  ApkDownloadFailure? _abortFailure;
  ApkDownloadFile? _readyFile;
  bool _disposed = false;
  bool _installationPinned = false, _deferredDiscard = false;

  OwnedApkLease acquireInstallationLease(AppUpdateInfo info) {
    if (_pending != null ||
        _installationPinned ||
        !_valid(info) ||
        state.phase != ApkDownloadPhase.ready ||
        _readyFile == null ||
        state.info == null ||
        !sameApkTarget(info, state.info!) ||
        state.verified == null) {
      throw const ApkDownloadException(ApkDownloadFailure.invalidUpdate);
    }
    _installationPinned = true;
    return OwnedApkLease._(state.verified!, () async {
      _installationPinned = false;
      if (_deferredDiscard || _disposed) {
        final completion = Completer<ApkDownloadState>();
        _pending = completion.future;
        try {
          await _discardReady();
        } catch (_) {
          _emit(
            ApkDownloadState(
              phase: ApkDownloadPhase.failed,
              info: info,
              failure: ApkDownloadFailure.cleanup,
            ),
          );
        } finally {
          _pending = null;
          completion.complete(state);
        }
      }
    });
  }

  bool _valid(AppUpdateInfo info) {
    if (_disposed) return false;
    try {
      AppUpdateRepository.validateDownloadInfo(info, clock.now());
      return isEligible(info);
    } catch (_) {
      return false;
    }
  }

  void _emit(ApkDownloadState value) {
    _state = value;
    if (!_disposed) _changes.add(value);
  }

  Future<ApkDownloadState> start(AppUpdateInfo info) {
    if (_pending != null) return _pending!;
    if (_installationPinned) {
      return Future.value(
        ApkDownloadState(
          phase: ApkDownloadPhase.failed,
          info: info,
          failure: ApkDownloadFailure.busy,
        ),
      );
    }
    if (_disposed) return Future.value(_state);
    final completion = Completer<ApkDownloadState>();
    _pending = completion.future;
    _cancellation = ApkCancellation();
    _abortFailure = null;
    unawaited(
      _run(info).then((result) {
        _pending = null;
        _cancellation = null;
        completion.complete(result);
      }),
    );
    return completion.future;
  }

  void cancel() => _cancellation?.cancel();

  /// Called on detection changes. Hide readiness synchronously before cleanup.
  void revalidate() {
    final info = state.info;
    if (info == null || _valid(info)) return;
    if (_pending != null) {
      if (state.phase == ApkDownloadPhase.ready) {
        _emit(
          ApkDownloadState(
            phase: ApkDownloadPhase.failed,
            info: info,
            failure: ApkDownloadFailure.invalidUpdate,
          ),
        );
      }
      _abortFailure = ApkDownloadFailure.invalidUpdate;
      _cancellation?.cancel();
    } else if (state.phase == ApkDownloadPhase.ready) {
      _emit(
        ApkDownloadState(
          phase: ApkDownloadPhase.failed,
          info: info,
          failure: ApkDownloadFailure.invalidUpdate,
        ),
      );
      final completion = Completer<ApkDownloadState>();
      _pending = completion.future;
      unawaited(
        _discardReady().then(
          (_) {
            _pending = null;
            completion.complete(state);
          },
          onError: (Object _, StackTrace _) {
            _emit(
              ApkDownloadState(
                phase: ApkDownloadPhase.failed,
                info: info,
                failure: ApkDownloadFailure.cleanup,
              ),
            );
            _pending = null;
            completion.complete(state);
          },
        ),
      );
    }
  }

  Future<void> _discardReady() async {
    if (_installationPinned) {
      _deferredDiscard = true;
      return;
    }
    final file = _readyFile;
    if (file == null) return;
    await file.delete();
    _readyFile = null;
    _deferredDiscard = false;
  }

  Future<ApkDownloadState> _run(AppUpdateInfo info) async {
    final cancellation = _cancellation!;
    final deadline = Timer(policy.maximumDuration, () {
      _abortFailure = ApkDownloadFailure.timeout;
      cancellation.cancel();
    });
    ApkDownloadFile? file;
    ApkTransportSession? session;
    var downloaded = 0;
    int? total;
    var retained = false;
    ApkDownloadFailure? failure;
    var cancelled = false;
    try {
      await _discardReady();
      if (!_valid(info)) {
        throw const ApkDownloadException(ApkDownloadFailure.invalidUpdate);
      }
      cancellation.check();
      _emit(ApkDownloadState(phase: ApkDownloadPhase.downloading, info: info));
      file = await store.create();
      cancellation.check();
      session = transport.create(cancellation, policy.connectionTimeout);
      var uri = info.apkDownloadUrl;
      ApkResponse response;
      var redirects = 0;
      while (true) {
        const ApkRedirectPolicy().validate(uri);
        response = await cancellation.wait(
          session.open(uri),
          policy.connectionTimeout,
        );
        if (!{301, 302, 303, 307, 308}.contains(response.status)) break;
        final location = response.location;
        await cancellation.wait(response.discard(), policy.idleTimeout);
        if (location == null || ++redirects > policy.maximumRedirects) {
          throw const ApkDownloadException(ApkDownloadFailure.http);
        }
        uri = uri.resolve(location);
      }
      if (response.status != 200 ||
          (response.encoding != null && response.encoding != 'identity')) {
        await cancellation.wait(response.discard(), policy.idleTimeout);
        throw const ApkDownloadException(ApkDownloadFailure.http);
      }
      total = response.length;
      if (total != null && (total < 0 || total > policy.maximumBytes)) {
        await cancellation.wait(response.discard(), policy.idleTimeout);
        throw const ApkDownloadException(ApkDownloadFailure.tooLarge);
      }
      _emit(
        ApkDownloadState(
          phase: ApkDownloadPhase.downloading,
          info: info,
          totalBytes: total,
        ),
      );
      final iterator = StreamIterator(response.body);
      try {
        while (await cancellation.wait(
          iterator.moveNext(),
          policy.idleTimeout,
        )) {
          cancellation.check();
          final chunk = iterator.current;
          if (downloaded + chunk.length > policy.maximumBytes) {
            throw const ApkDownloadException(ApkDownloadFailure.tooLarge);
          }
          if (total != null && downloaded + chunk.length > total) {
            throw const ApkDownloadException(ApkDownloadFailure.interrupted);
          }
          await file.write(chunk); // Backpressure: at most one chunk in flight.
          downloaded += chunk.length;
          cancellation.check();
          _emit(
            ApkDownloadState(
              phase: ApkDownloadPhase.downloading,
              info: info,
              downloadedBytes: downloaded,
              totalBytes: total,
            ),
          );
        }
      } finally {
        await iterator.cancel();
      }
      if (downloaded == 0 || (total != null && total != downloaded)) {
        throw const ApkDownloadException(ApkDownloadFailure.interrupted);
      }
      await file.finish();
      cancellation.check();
      _emit(
        ApkDownloadState(
          phase: ApkDownloadPhase.verifying,
          info: info,
          downloadedBytes: downloaded,
          totalBytes: total,
        ),
      );
      final digest = await verifier.digest(
        file,
        cancellation,
        policy.idleTimeout,
        policy.maximumBytes,
      );
      cancellation.check();
      if (digest.toLowerCase() != info.apkSha256.toLowerCase()) {
        throw const ApkDownloadException(ApkDownloadFailure.integrity);
      }
      if (!_valid(info)) {
        throw const ApkDownloadException(ApkDownloadFailure.invalidUpdate);
      }
      final path = await file.promote();
      cancellation.check();
      if (!_valid(info)) {
        throw const ApkDownloadException(ApkDownloadFailure.invalidUpdate);
      }
      _readyFile = file;
      retained = true;
      _emit(
        ApkDownloadState(
          phase: ApkDownloadPhase.ready,
          info: info,
          downloadedBytes: downloaded,
          totalBytes: total,
          verified: VerifiedApk(
            path: path,
            buildNumber: info.latestBuildNumber,
            sha256: digest.toLowerCase(),
            bytes: downloaded,
          ),
        ),
      );
      cancellation.check();
    } on ApkDownloadCancelled {
      failure = _abortFailure;
      cancelled = failure == null;
    } on ApkDownloadException catch (error) {
      failure = error.failure;
    } on TimeoutException {
      failure = ApkDownloadFailure.timeout;
    } on FileSystemException {
      failure = ApkDownloadFailure.storage;
    } on SocketException {
      failure = ApkDownloadFailure.network;
    } on HttpException {
      failure = ApkDownloadFailure.network;
    } catch (_) {
      failure = ApkDownloadFailure.network;
    } finally {
      deadline.cancel();
      session?.close();
      if (failure != null || cancelled) {
        retained = false;
        _readyFile = null;
      }
      if (!retained && file != null) {
        try {
          await file.delete();
        } catch (_) {
          failure = ApkDownloadFailure.cleanup;
          cancelled = false;
        }
      }
    }
    if (!retained) {
      _emit(
        ApkDownloadState(
          phase: cancelled
              ? ApkDownloadPhase.cancelled
              : ApkDownloadPhase.failed,
          info: info,
          downloadedBytes: downloaded,
          totalBytes: total,
          failure: failure,
        ),
      );
    }
    return state;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    cancel();
    await _pending;
    try {
      await _discardReady();
    } catch (_) {
      /* Next attempt cleans the abandoned private directory. */
    }
    await _changes.close();
  }
}
