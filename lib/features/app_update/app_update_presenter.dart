import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../domain/models/app_update_info.dart';
import 'app_update_dialog.dart';
import 'app_update_presentation.dart';
import '../../domain/models/apk_download.dart';
import '../../domain/models/apk_installation.dart';

class _PresentedUpdate {
  _PresentedUpdate(this.info, this.navigator);
  final AppUpdateInfo info;
  int get build => info.latestBuildNumber;
  final NavigatorState navigator;
  late DialogRoute<void> route;
  bool withdrawn = false;
}

/// Coordinates an optional route without changing detection or fetch scheduling.
class AppUpdatePresenter extends ConsumerStatefulWidget {
  const AppUpdatePresenter({
    super.key,
    required this.navigatorKey,
    required this.child,
  });
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  ConsumerState<AppUpdatePresenter> createState() => _AppUpdatePresenterState();
}

class _AppUpdatePresenterState extends ConsumerState<AppUpdatePresenter>
    with WidgetsBindingObserver {
  late AppUpdatePresentationSession _session;
  _PresentedUpdate? _presented;
  bool _scheduled = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    _session = ref.read(appUpdatePresentationSessionProvider);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    // Paused applications do not produce frames, so do not defer withdrawal
    // until a post-frame callback that may only run on the next resume.
    if (!_foreground) {
      _withdraw();
    }
    _schedule();
  }

  void _schedule() {
    if (!mounted || _scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) _reconcile();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  AppUpdateCheckResult? _eligible() {
    if (!_foreground) return null;
    final state = ref.read(appUpdateControllerProvider);
    // Loading/refreshing values never qualify, including retained previous data.
    if (state.isLoading || state is! AsyncData<AppUpdateCheckResult?>) {
      return null;
    }
    return eligibleAppUpdate(
      state.value,
      ref.read(appUpdateClockProvider).now(),
    );
  }

  void _reconcile() {
    final result = _eligible();
    final build = result?.info?.latestBuildNumber;
    final current = _presented;
    if (current != null) {
      if (build != current.build ||
          !sameApkTarget(result!.info!, current.info)) {
        _withdraw();
      }
      return;
    }
    if (result == null || _session.isSuppressed(build!)) return;
    final navigator = widget.navigatorKey.currentState;
    if (navigator == null || !navigator.mounted || navigator.overlay == null) {
      return;
    }
    final presentation = _PresentedUpdate(result.info!, navigator);
    if (!_session.claim(presentation)) return;
    _presented = presentation;
    presentation.route = DialogRoute<void>(
      context: navigator.context,
      barrierDismissible: true,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final download = ref.watch(apkDownloadControllerProvider);
          final installation = ref.watch(apkInstallationControllerProvider);
          final selectedInstallation =
              installation.info != null &&
                  sameApkTarget(installation.info!, result.info!)
              ? installation
              : const ApkInstallationState();
          final selectedDownload =
              download.info != null &&
                  sameApkTarget(download.info!, result.info!)
              ? download
              : const ApkDownloadState();
          return AppUpdateDialog(
            installation: selectedInstallation,
            preparedForInstallation:
                selectedInstallation.info != null &&
                ref
                    .read(apkInstallationControllerProvider.notifier)
                    .hasPreparedApk,
            onInstall: () => unawaited(
              this.ref
                  .read(apkInstallationControllerProvider.notifier)
                  .install(result.info!),
            ),
            onInstallationSettings: () => unawaited(
              this.ref
                  .read(apkInstallationControllerProvider.notifier)
                  .openSettings(),
            ),
            onDownloadAgain: () => unawaited(
              this.ref
                  .read(apkInstallationControllerProvider.notifier)
                  .downloadAgain(result.info!),
            ),
            download: selectedDownload,
            otherDownloadBusy:
                download.busy &&
                selectedDownload.phase == ApkDownloadPhase.idle,
            onCancelDownload: () =>
                ref.read(apkDownloadControllerProvider.notifier).cancel(),
            installed: result.installed!,
            info: result.info!,
            onLater: () {
              if (presentation.route.isCurrent) navigator.pop();
            },
            onUpdate: () => _update(presentation),
          );
        },
      ),
    );
    unawaited(
      navigator.push(presentation.route).whenComplete(() {
        if (!presentation.withdrawn) {
          _session.suppress(presentation.build);
          if (mounted) {
            ref.read(apkDownloadControllerProvider.notifier).cancel();
            ref.read(apkInstallationControllerProvider.notifier).dismiss();
          }
        }
        _session.release(presentation);
        if (identical(_presented, presentation)) _presented = null;
        if (mounted) _schedule();
      }),
    );
  }

  Future<String> _update(_PresentedUpdate presentation) async {
    if (!mounted || !identical(_presented, presentation)) {
      return 'This update is no longer available.';
    }
    final current = _eligible();
    if (current == null ||
        !sameApkTarget(current.info!, presentation.info) ||
        !presentation.route.isCurrent) {
      _schedule();
      return 'This update is no longer available. Please check again later.';
    }
    try {
      final outcome = await ref.read(appUpdateActionProvider)(current.info!);
      return switch (outcome) {
        AppUpdateActionResult.downloadUnavailable => 'Downloading is not yet available. You can continue using CareerPing.',
        AppUpdateActionResult.downloadHandled => '',
      };
    } catch (_) {
      return 'Could not start the update. Please try again later.';
    }
  }

  void _withdraw({bool disposing = false}) {
    final presentation = _presented;
    if (presentation == null) return;
    _presented = null;
    presentation.withdrawn = true;
    void remove() {
      if (presentation.navigator.mounted && presentation.route.isActive) {
        presentation.navigator.removeRoute(presentation.route);
      }
      _session.release(presentation);
      if (mounted) _schedule();
    }

    if (disposing) {
      WidgetsBinding.instance.addPostFrameCallback((_) => remove());
    } else {
      remove();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _withdraw(disposing: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(appUpdateControllerProvider, (_, _) => _schedule());
    _schedule();
    return widget.child;
  }
}
