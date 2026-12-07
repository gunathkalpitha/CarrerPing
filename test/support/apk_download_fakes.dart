import 'dart:async';

import 'package:crypto/crypto.dart';
import 'package:jobseeker_alert/data/download/apk_storage.dart';
import 'package:jobseeker_alert/data/download/apk_transport.dart';
import 'package:jobseeker_alert/data/download/apk_verifier.dart';
import 'package:jobseeker_alert/domain/models/app_update_info.dart';

import 'app_update_fakes.dart';

final apkBytes = List<int>.generate(1024, (i) => i % 256);

AppUpdateInfo downloadInfo({
  String? hash,
  int build = 4,
  Uri? url,
  DateTime? expiresAt,
  String notes = 'A secure update.',
}) => AppUpdateInfo(
  latestVersion: '1.2.0',
  latestBuildNumber: build,
  minimumBuildNumber: 1,
  apkDownloadUrl: url ?? Uri.parse(validUpdateValues()['apk_download_url']!),
  releaseNotes: notes,
  forceUpdate: false,
  updateEnabled: true,
  apkSha256: hash ?? sha256.convert(apkBytes).toString(),
  fetchedAt: updateTestNow,
  expiresAt: expiresAt ?? updateTestNow.add(const Duration(hours: 1)),
);

class MemoryApkFile implements ApkDownloadFile {
  final chunks = <List<int>>[];
  bool deleted = false, finished = false, promoted = false;
  Object? writeError, readError, deleteError, finishError, promoteError;
  void Function()? onWrite;
  void Function()? onPromote;
  @override
  Future<void> write(List<int> bytes) async {
    if (writeError != null) throw writeError!;
    chunks.add(List.of(bytes));
    onWrite?.call();
  }

  @override
  Future<void> finish() async {
    if (finishError != null) throw finishError!;
    finished = true;
  }

  @override
  Stream<List<int>> read() => readError == null
      ? Stream.fromIterable(chunks)
      : Stream.error(readError!);
  @override
  Future<String> promote() async {
    if (promoteError != null) throw promoteError!;
    promoted = true;
    onPromote?.call();
    return '/private/generated/payload.apk';
  }

  @override
  Future<void> delete() async {
    if (deleteError != null) throw deleteError!;
    deleted = true;
    chunks.clear();
  }
}

class MemoryApkStore implements ApkDownloadStore {
  final files = <MemoryApkFile>[];
  Object? createError;
  void Function(MemoryApkFile)? configure;
  @override
  Future<MemoryApkFile> create() async {
    if (createError != null) throw createError!;
    final file = MemoryApkFile();
    configure?.call(file);
    files.add(file);
    return file;
  }
}

ApkResponse apkResponse({
  int status = 200,
  int? length = 1024,
  String? location,
  Stream<List<int>>? body,
  String? encoding,
}) => ApkResponse(
  status: status,
  length: length,
  location: location,
  encoding: encoding,
  body:
      body ??
      Stream.fromIterable([apkBytes.sublist(0, 400), apkBytes.sublist(400)]),
  discard: () async {},
);

class FakeApkTransport implements ApkTransport, ApkTransportSession {
  final requested = <Uri>[];
  final responses = <ApkResponse>[];
  Object? error;
  Completer<ApkResponse>? openGate;
  int sessions = 0, closes = 0;
  @override
  ApkTransportSession create(
    ApkCancellation cancellation,
    Duration connectionTimeout,
  ) {
    sessions++;
    return this;
  }

  @override
  Future<ApkResponse> open(Uri uri) async {
    requested.add(uri);
    if (error != null) throw error!;
    if (openGate != null) return openGate!.future;
    return responses.isEmpty ? apkResponse() : responses.removeAt(0);
  }

  @override
  void close() {
    closes++;
  }
}

class GatedApkVerifier implements ApkVerifier {
  final entered = Completer<void>();
  final release = Completer<void>();
  @override
  Future<String> digest(
    ApkDownloadFile file,
    ApkCancellation cancellation,
    Duration idleTimeout,
    int maximumBytes,
  ) async {
    entered.complete();
    await release.future;
    cancellation.check();
    return Sha256ApkVerifier().digest(
      file,
      cancellation,
      idleTimeout,
      maximumBytes,
    );
  }
}
