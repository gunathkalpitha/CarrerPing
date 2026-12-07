/// Version strings are display metadata; Android build numbers decide ordering.
class InstalledAppVersion {
  const InstalledAppVersion({required this.version, required this.buildNumber});
  final String version;
  final int buildNumber;
}

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.latestBuildNumber,
    required this.minimumBuildNumber,
    required this.apkDownloadUrl,
    required this.releaseNotes,
    required this.forceUpdate,
    required this.updateEnabled,
    required this.apkSha256,
    required this.fetchedAt,
    required this.expiresAt,
  });

  final String latestVersion, releaseNotes, apkSha256;
  final int latestBuildNumber, minimumBuildNumber;
  final Uri apkDownloadUrl;
  final bool forceUpdate, updateEnabled;
  final DateTime fetchedAt, expiresAt;

  bool isFreshAt(DateTime now) =>
      !now.isBefore(fetchedAt) && now.isBefore(expiresAt);
}

enum AppUpdateCheckStatus { disabled, available, upToDate, failed }

enum AppUpdateFailure {
  invalidConfiguration,
  invalidInstalledApp,
  staleConfiguration,
  network,
  timeout,
  unavailable,
}

class AppUpdateCheckResult {
  const AppUpdateCheckResult._({
    required this.status,
    required this.checkedAt,
    this.installed,
    this.info,
    this.failure,
  });

  factory AppUpdateCheckResult.disabled(
    DateTime now,
    InstalledAppVersion installed,
  ) => AppUpdateCheckResult._(
    status: AppUpdateCheckStatus.disabled,
    checkedAt: now,
    installed: installed,
  );

  factory AppUpdateCheckResult.success(
    DateTime now,
    InstalledAppVersion installed,
    AppUpdateInfo info,
  ) => AppUpdateCheckResult._(
    status: info.updateEnabled && info.latestBuildNumber > installed.buildNumber
        ? AppUpdateCheckStatus.available
        : AppUpdateCheckStatus.upToDate,
    checkedAt: now,
    installed: installed,
    info: info,
  );

  factory AppUpdateCheckResult.failed(DateTime now, AppUpdateFailure failure) =>
      AppUpdateCheckResult._(
        status: AppUpdateCheckStatus.failed,
        checkedAt: now,
        failure: failure,
      );

  final AppUpdateCheckStatus status;
  final DateTime checkedAt;
  final InstalledAppVersion? installed;
  final AppUpdateInfo? info;
  final AppUpdateFailure? failure;
  bool get isSuccessful => status != AppUpdateCheckStatus.failed;

  /// Consumers must use a current clock, never persist a mandatory decision.
  bool isMandatoryAt(DateTime now) =>
      status == AppUpdateCheckStatus.available &&
      info!.isFreshAt(now) &&
      (info!.forceUpdate || installed!.buildNumber < info!.minimumBuildNumber);
}
