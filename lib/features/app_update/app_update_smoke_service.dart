import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import '../../core/app_update_diagnostics.dart';
import '../../core/clock.dart';
import '../../domain/models/app_update_info.dart';

/// Temporary VM-service command; never registered in release/profile builds.
class AppUpdateSmokeSession {
  AppUpdateSmokeSession._(this._refresh, this._clock);
  static const method = 'ext.careerping.appUpdateRefresh';
  static bool _registered = false;
  static AppUpdateSmokeSession? _active;
  final Future<AppUpdateCheckResult> Function() _refresh;
  final Clock _clock;

  static AppUpdateSmokeSession? attach({
    required Future<AppUpdateCheckResult> Function() refresh,
    required Clock clock,
  }) {
    if (!kDebugMode || !appUpdateSmokeTestEnabled) return null;
    final session = AppUpdateSmokeSession._(refresh, clock);
    _active = session;
    if (!_registered) {
      developer.registerExtension(
        method,
        (_, _) async => _response(await refreshActive()),
      );
      _registered = true;
    }
    return session;
  }

  static Future<Map<String, Object?>> refreshActive() async {
    if (!kDebugMode || !appUpdateSmokeTestEnabled) {
      return {'accepted': false, 'reason': 'smoke-test-disabled'};
    }
    final current = _active;
    if (current == null) {
      return {'accepted': false, 'reason': 'app-not-active'};
    }
    try {
      final result = await current._refresh();
      if (!identical(_active, current)) {
        return {'accepted': false, 'reason': 'app-not-active'};
      }
      return {
        'accepted': true,
        'result': result.status.name,
        'mandatory': result.isMandatoryAt(current._clock.now()),
        'failure': result.failure?.name,
      };
    } catch (_) {
      return {'accepted': false, 'reason': 'check-unavailable'};
    }
  }

  static developer.ServiceExtensionResponse _response(
    Map<String, Object?> value,
  ) => developer.ServiceExtensionResponse.result(jsonEncode(value));

  void dispose() {
    if (identical(_active, this)) _active = null;
  }
}
