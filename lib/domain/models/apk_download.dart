import 'app_update_info.dart';

enum ApkDownloadPhase { idle, downloading, verifying, ready, cancelled, failed }

enum ApkDownloadFailure {
  invalidUpdate,
  busy,
  network,
  http,
  timeout,
  storage,
  integrity,
  tooLarge,
  interrupted,
  cleanup,
}

bool sameApkTarget(AppUpdateInfo a, AppUpdateInfo b) =>
    a.latestBuildNumber == b.latestBuildNumber &&
    a.latestVersion == b.latestVersion &&
    a.minimumBuildNumber == b.minimumBuildNumber &&
    a.forceUpdate == b.forceUpdate &&
    a.updateEnabled == b.updateEnabled &&
    a.apkDownloadUrl == b.apkDownloadUrl &&
    a.apkSha256.toLowerCase() == b.apkSha256.toLowerCase();

class VerifiedApk {
  const VerifiedApk({
    required this.path,
    required this.buildNumber,
    required this.sha256,
    required this.bytes,
  });
  final String path, sha256;
  final int buildNumber, bytes;
}

class ApkDownloadState {
  const ApkDownloadState({
    this.phase = ApkDownloadPhase.idle,
    this.info,
    this.downloadedBytes = 0,
    this.totalBytes,
    this.verified,
    this.failure,
  });
  final ApkDownloadPhase phase;
  final AppUpdateInfo? info;
  final int downloadedBytes;
  final int? totalBytes;
  final VerifiedApk? verified;
  final ApkDownloadFailure? failure;
  bool get busy =>
      phase == ApkDownloadPhase.downloading ||
      phase == ApkDownloadPhase.verifying;
  double? get progress => totalBytes != null && totalBytes! > 0
      ? (downloadedBytes / totalBytes!).clamp(0, 1)
      : null;
  String get message => switch (phase) {
    ApkDownloadPhase.idle => '',
    ApkDownloadPhase.downloading => 'Downloading APK…',
    ApkDownloadPhase.verifying => 'Verifying APK integrity…',
    ApkDownloadPhase.ready => 'APK verified and ready for installation. CareerPing has not been updated yet.',
    ApkDownloadPhase.cancelled =>
      'Download cancelled. You can retry when ready.',
    ApkDownloadPhase.failed => switch (failure) {
      ApkDownloadFailure.invalidUpdate =>
        'This update is no longer eligible. Please check for updates again.',
      ApkDownloadFailure.busy =>
        'Another download owns the temporary files. Please try again later.',
      ApkDownloadFailure.integrity =>
        'APK verification failed. The file was rejected. Please retry.',
      ApkDownloadFailure.tooLarge =>
        'The APK exceeds the permitted download size.',
      ApkDownloadFailure.storage =>
        'Could not save the APK. Check available storage and retry.',
      ApkDownloadFailure.cleanup => 'Could not remove temporary update files. Please restart the app and retry.',
      ApkDownloadFailure.timeout =>
        'The download timed out. Check your connection and retry.',
      ApkDownloadFailure.http =>
        'The release could not be downloaded. Please try again later.',
      _ => 'The download was interrupted. Check your connection and retry.',
    },
  };
}
