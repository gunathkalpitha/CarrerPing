import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';

import '../../core/providers.dart';
import '../../data/download/apk_download_service.dart';
import '../../domain/models/apk_download.dart';
import '../../domain/models/app_update_info.dart';

class ApkDownloadController extends Notifier<ApkDownloadState>
    with WidgetsBindingObserver {
  late ApkDownloadService _service;
  @override
  ApkDownloadState build() {
    _service = ref.watch(apkDownloadServiceProvider);
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));
    final subscription = _service.changes.listen((value) {
      if (ref.mounted) state = value;
    });
    ref.onDispose(subscription.cancel);
    return _service.state;
  }

  Future<ApkDownloadState> start(AppUpdateInfo info) {
    final operation = _service.start(info);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      _service.cancel();
    }
    return operation;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // App-scoped ownership survives the dialog/presenter being unmounted.
    if (state != AppLifecycleState.resumed) _service.cancel();
  }

  void cancel() => _service.cancel();
}
