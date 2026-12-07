import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/app_update_diagnostics.dart';
import '../../core/providers.dart';
import '../../data/repositories/app_update_repository.dart';
import '../../domain/models/app_update_info.dart';

class AppUpdateController extends Notifier<AsyncValue<AppUpdateCheckResult?>> {
  late AppUpdateRepository _repository;
  late Clock _clock;
  late AppUpdateDiagnostics _diagnostics;
  Timer? _expiry;
  Future<AppUpdateCheckResult>? _pending;
  int _generation = 0;

  @override
  AsyncValue<AppUpdateCheckResult?> build() {
    _repository = ref.watch(appUpdateRepositoryProvider);
    _clock = ref.watch(appUpdateClockProvider);
    _diagnostics = ref.watch(appUpdateDiagnosticsProvider);
    _pending = null;
    _expiry?.cancel();
    _generation++;
    ref.onDispose(() {
      _generation++;
      _expiry?.cancel();
    });
    // Reading/watching this provider never performs a network request.
    return const AsyncData(null);
  }

  Future<AppUpdateCheckResult> checkForUpdates({
    bool debugForceRefresh = false,
  }) {
    final pending = _pending;
    if (pending != null) {
      _diagnostics.coalesced();
      return pending;
    }
    _expiry?.cancel();
    state = const AsyncLoading();
    return _pending = _check(_generation, debugForceRefresh: debugForceRefresh);
  }

  /// Release/profile builds treat this as an ordinary, throttled check.
  Future<AppUpdateCheckResult> debugRefresh() =>
      checkForUpdates(debugForceRefresh: true);

  Future<AppUpdateCheckResult> _check(
    int generation, {
    required bool debugForceRefresh,
  }) async {
    try {
      final result = await _repository.check(
        debugForceRefresh: debugForceRefresh,
      );
      if (ref.mounted && generation == _generation) _apply(result, generation);
      return result;
    } catch (_) {
      final result = AppUpdateCheckResult.failed(
        _clock.now(),
        AppUpdateFailure.unavailable,
      );
      if (ref.mounted && generation == _generation) _apply(result, generation);
      _diagnostics.result(result, _clock.now());
      return result;
    } finally {
      if (generation == _generation) _pending = null;
    }
  }

  void _apply(AppUpdateCheckResult result, int generation) {
    final info = result.info;
    if (info != null && !info.isFreshAt(_clock.now())) {
      final expired = AppUpdateCheckResult.failed(
        _clock.now(),
        AppUpdateFailure.staleConfiguration,
      );
      state = AsyncData(expired);
      _diagnostics.result(expired, _clock.now());
      return;
    }
    state = AsyncData(result);
    if (info != null) {
      _expiry = Timer(info.expiresAt.difference(_clock.now()), () {
        if (ref.mounted && generation == _generation) {
          // Do not extend a decision's lifetime if the wall clock moved back.
          state = AsyncData(
            AppUpdateCheckResult.failed(
              _clock.now(),
              AppUpdateFailure.staleConfiguration,
            ),
          );
          _diagnostics.result(state.asData!.value!, _clock.now());
        }
      });
    }
  }
}
