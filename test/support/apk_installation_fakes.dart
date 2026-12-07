import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobseeker_alert/data/installation/apk_installer.dart';
import 'package:jobseeker_alert/domain/models/apk_download.dart';
import 'package:jobseeker_alert/domain/models/apk_installation.dart';
import 'package:jobseeker_alert/domain/models/app_update_info.dart';
import 'package:jobseeker_alert/features/app_update/app_update_controller.dart';

import 'apk_download_fakes.dart';
import 'app_update_fakes.dart';

class InstallationTestUpdates extends AppUpdateController {
  int checks = 0;
  @override
  AsyncValue<AppUpdateCheckResult?> build() => AsyncData(
    AppUpdateCheckResult.success(
      updateTestNow,
      const InstalledAppVersion(version: '1.1.1', buildNumber: 3),
      downloadInfo(),
    ),
  );
  void publish(AsyncValue<AppUpdateCheckResult?> value) => state = value;
  @override
  Future<AppUpdateCheckResult> checkForUpdates({
    bool debugForceRefresh = false,
  }) async {
    checks++;
    return state.asData!.value!;
  }
}

class FakeApkInstaller implements ApkInstaller {
  bool granted = true, snapshotRetained = false;
  int prepares = 0, validations = 0, launches = 0, settings = 0, abandons = 0;
  String phase = 'prepared';
  VerifiedApk? received;
  bool Function(String)? guard;
  void Function()? beforeLaunch;
  Object? prepareError, validationError, launchError, settingsError;
  Completer<String>? prepareGate;
  @override
  void setLaunchGuard(bool Function(String token)? value) => guard = value;
  @override
  Future<String> prepare(VerifiedApk apk) async {
    prepares++;
    received = apk;
    if (prepareError != null) throw prepareError!;
    final ticket = prepareGate == null ? 'ticket' : await prepareGate!.future;
    snapshotRetained = true;
    phase = 'prepared';
    return ticket;
  }

  @override
  Future<void> validate(String token) async {
    validations++;
    if (validationError != null) throw validationError!;
  }

  @override
  Future<bool> canInstall() async => granted;
  @override
  Future<void> openSettings(String token) async {
    if (settingsError != null) throw settingsError!;
    settings++;
    phase = 'settings';
  }

  @override
  Future<void> launch(String token) async {
    beforeLaunch?.call();
    if (guard?.call(token) != true) {
      throw const ApkInstallationException(ApkInstallationFailure.stale);
    }
    if (launchError != null) throw launchError!;
    launches++;
    phase = 'launched';
  }

  @override
  Future<String> status(String token) async => phase;
  @override
  Future<void> abandon(String token) async {
    abandons++;
    if (phase != 'launched' && phase != 'settings') snapshotRetained = false;
  }
}
