import 'app_update_info.dart';

enum ApkInstallationPhase {
  idle,
  validating,
  permissionRequired,
  settingsOpened,
  permissionReady,
  installerOpened,
  returned,
  failed,
}

enum ApkInstallationFailure {
  invalidOwnedApk,
  invalidFile,
  pathRejected,
  integrity,
  packageMismatch,
  versionMismatch,
  downgrade,
  signerMismatch,
  incompatible,
  permissionDenied,
  settingsUnavailable,
  installerUnavailable,
  stale,
  busy,
  unsupported,
  storage,
}

class ApkInstallationState {
  const ApkInstallationState({
    this.phase = ApkInstallationPhase.idle,
    this.info,
    this.failure,
  });
  final ApkInstallationPhase phase;
  final AppUpdateInfo? info;
  final ApkInstallationFailure? failure;
  bool get busy => phase == ApkInstallationPhase.validating;
  bool get external =>
      phase == ApkInstallationPhase.settingsOpened ||
      phase == ApkInstallationPhase.installerOpened;
  String get message => switch (phase) {
    ApkInstallationPhase.idle => '',
    ApkInstallationPhase.validating =>
      'Checking APK integrity and Android compatibility…',
    ApkInstallationPhase.permissionRequired =>
      '${failure == ApkInstallationFailure.permissionDenied ? 'Permission was not enabled. ' : ''}Android needs permission to install updates from CareerPing. Open its app-specific settings, then return here. Installation is optional.',
    ApkInstallationPhase.settingsOpened =>
      'Return from Android settings to recheck installation permission.',
    ApkInstallationPhase.permissionReady =>
      'Installation permission is enabled. Tap Install update when ready.',
    ApkInstallationPhase.installerOpened => 'The Android installer was opened. Complete or cancel installation there. CareerPing has not confirmed an update.',
    ApkInstallationPhase.returned => 'The Android installer was closed. You can keep using CareerPing. The actual installed version is checked on the next app startup.',
    ApkInstallationPhase.failed => switch (failure) {
      ApkInstallationFailure.signerMismatch => 'The APK signing certificate is incompatible with this installed app. Installation was blocked.',
      ApkInstallationFailure.packageMismatch => 'This APK belongs to a different application. Installation was blocked.',
      ApkInstallationFailure.versionMismatch ||
      ApkInstallationFailure.downgrade ||
      ApkInstallationFailure.incompatible => 'The APK build is incompatible or is not newer than this app. Installation was blocked.',
      ApkInstallationFailure.integrity => 'The APK changed or failed verification. Download it again before installing.',
      ApkInstallationFailure.permissionDenied => 'Installation permission is not enabled. You can enable it in settings or continue using CareerPing.',
      ApkInstallationFailure.settingsUnavailable => 'Android installation settings could not be opened. You can try again later.',
      ApkInstallationFailure.stale =>
        'This update is no longer eligible. Please check for updates again.',
      ApkInstallationFailure.busy =>
        'Another installation request is already active.',
      ApkInstallationFailure.unsupported =>
        'APK installation is available only on supported Android devices.',
      ApkInstallationFailure.installerUnavailable => 'The Android installer could not be opened. You can keep using CareerPing.',
      ApkInstallationFailure.storage =>
        'Could not prepare the APK. Check available storage and try again.',
      _ => 'The APK is unavailable or could not be validated. Please download it again.',
    },
  };
}
