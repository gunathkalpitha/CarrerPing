import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../data/download/apk_download_service.dart';
import '../../data/installation/apk_installer.dart';
import '../../data/repositories/app_update_repository.dart';
import '../../domain/models/apk_installation.dart';
import '../../domain/models/app_update_info.dart';
import '../../domain/models/apk_download.dart';

class ApkInstallationController extends Notifier<ApkInstallationState>
    with WidgetsBindingObserver {
  late ApkInstaller _installer;
  late ApkDownloadService _downloads;
  String? _ticket;
  AppUpdateInfo? _target;
  Future<ApkInstallationState>? _pending;
  bool _foreground = true, _dismissed = false, _disposed = false;
  ApkInstallationPhase _phase = ApkInstallationPhase.idle;

  @override
  ApkInstallationState build() {
    // These root-scoped owners are fixed for this coordinator's lifetime.
    // Widget rebuilds must not reset an external installation handoff.
    _installer = ref.read(apkInstallerProvider);
    _downloads = ref.read(apkDownloadServiceProvider);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _installer.setLaunchGuard(
      (token) =>
          !_disposed &&
          !_dismissed &&
          _foreground &&
          _phase == ApkInstallationPhase.validating &&
          token == _ticket &&
          _eligible(_target),
    );
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() {
      _disposed = true;
      _installer.setLaunchGuard(null);
      WidgetsBinding.instance.removeObserver(this);
      unawaited(_cleanupAfterPending());
    });
    return const ApkInstallationState();
  }

  bool _eligible(AppUpdateInfo? info) {
    if (_disposed || !ref.mounted || info == null) return false;
    try {
      AppUpdateRepository.validateDownloadInfo(
        info,
        ref.read(appUpdateClockProvider).now(),
      );
      return _downloads.isEligible(info);
    } catch (_) {
      return false;
    }
  }

  void _requireEligible() {
    if (!_foreground || _dismissed || !_eligible(_target)) {
      throw const ApkInstallationException(ApkInstallationFailure.stale);
    }
  }

  ApkInstallationState _publish(
    ApkInstallationPhase phase, [
    ApkInstallationFailure? failure,
  ]) {
    _phase = phase;
    final result = ApkInstallationState(
      phase: phase,
      info: _target,
      failure: failure,
    );
    if (!_disposed && ref.mounted) state = result;
    return result;
  }

  Future<ApkInstallationState> _single(
    Future<ApkInstallationState> Function() action,
  ) {
    if (_pending != null) return _pending!;
    final completion = Completer<ApkInstallationState>();
    _pending = completion.future;
    unawaited(() async {
      try {
        completion.complete(await action());
      } on ApkInstallationException catch (error) {
        completion.complete(
          _publish(ApkInstallationPhase.failed, error.failure),
        );
      } catch (_) {
        completion.complete(
          _publish(
            ApkInstallationPhase.failed,
            ApkInstallationFailure.installerUnavailable,
          ),
        );
      } finally {
        _pending = null;
      }
    }());
    return completion.future;
  }

  Future<ApkInstallationState> install(AppUpdateInfo info) {
    if (_pending != null) return _pending!;
    if (_phase == ApkInstallationPhase.installerOpened ||
        _phase == ApkInstallationPhase.settingsOpened) {
      return Future.value(state);
    }
    return _single(() async {
      _dismissed = false;
      if (_ticket != null &&
          (_target == null || !sameApkTarget(_target!, info))) {
        await _installer.abandon(_ticket!);
        _ticket = null;
      }
      _target = info;
      _requireEligible();
      _publish(ApkInstallationPhase.validating);
      if (_ticket == null) {
        OwnedApkLease lease;
        try {
          lease = _downloads.acquireInstallationLease(info);
        } catch (_) {
          throw const ApkInstallationException(
            ApkInstallationFailure.invalidOwnedApk,
          );
        }
        try {
          _ticket = await _installer.prepare(lease.apk);
        } finally {
          await lease.release();
        }
      }
      _requireEligible();
      if (!await _installer.canInstall()) {
        return _publish(ApkInstallationPhase.permissionRequired);
      }
      await _installer.validate(_ticket!);
      _requireEligible();
      await _installer.launch(
        _ticket!,
      ); // Native asks the guard after rehashing.
      return _publish(ApkInstallationPhase.installerOpened);
    });
  }

  Future<ApkInstallationState> openSettings() {
    if (_pending != null) return _pending!;
    if (_phase != ApkInstallationPhase.permissionRequired || _ticket == null) {
      return Future.value(state);
    }
    return _single(() async {
      _requireEligible();
      _publish(ApkInstallationPhase.validating);
      await _installer.validate(_ticket!);
      _requireEligible();
      _publish(ApkInstallationPhase.settingsOpened);
      await _installer.openSettings(_ticket!);
      return state;
    });
  }

  Future<ApkInstallationState> resume() {
    if (_pending != null) return _pending!;
    if (_ticket == null ||
        !{
          ApkInstallationPhase.settingsOpened,
          ApkInstallationPhase.installerOpened,
        }.contains(_phase)) {
      return Future.value(state);
    }
    final wasSettings = _phase == ApkInstallationPhase.settingsOpened;
    return _single(() async {
      if (wasSettings) {
        _publish(ApkInstallationPhase.validating);
        // Join the app's normal lifecycle check, including its normal cooldown.
        await ref.read(appUpdateControllerProvider.notifier).checkForUpdates();
        _requireEligible();
        await _installer.validate(_ticket!);
        _requireEligible();
        if (await _installer.canInstall()) {
          return _publish(ApkInstallationPhase.permissionReady);
        }
        return _publish(
          ApkInstallationPhase.permissionRequired,
          ApkInstallationFailure.permissionDenied,
        );
      }
      final status = await _installer.status(_ticket!);
      if (status == 'returned') {
        _ticket = null;
        return _publish(ApkInstallationPhase.returned);
      }
      return state; // Opened is not a successful install.
    });
  }

  bool get hasPreparedApk => _ticket != null;
  Future<ApkInstallationState> downloadAgain(AppUpdateInfo info) {
    if (_pending != null) return _pending!;
    if (_phase == ApkInstallationPhase.installerOpened ||
        _phase == ApkInstallationPhase.settingsOpened) {
      return Future.value(state);
    }
    return _single(() async {
      _dismissed = false;
      _target = info;
      _requireEligible();
      _publish(ApkInstallationPhase.validating);
      final token = _ticket;
      if (token != null) await _installer.abandon(token);
      _ticket = null;
      // start() discards the previous ready file and always downloads afresh.
      await _downloads.start(info);
      return _publish(ApkInstallationPhase.idle);
    });
  }

  void dismiss() {
    if (_phase == ApkInstallationPhase.installerOpened ||
        _phase == ApkInstallationPhase.settingsOpened) {
      return;
    }
    _dismissed = true;
    unawaited(_cleanupAfterPending());
  }

  Future<void> _cleanupAfterPending() async {
    await _pending;
    if (_phase == ApkInstallationPhase.installerOpened ||
        _phase == ApkInstallationPhase.settingsOpened) {
      return;
    }
    final token = _ticket;
    _ticket = null;
    if (token != null) {
      try {
        await _installer.abandon(token);
      } catch (_) {}
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground && _phase == ApkInstallationPhase.validating) {
      // Do not surprise the user with an installer after leaving a check in
      // progress. Explicit settings/installer handoffs have their own phases.
      _dismissed = true;
    }
    if (_foreground && !_disposed) unawaited(resume());
  }
}
