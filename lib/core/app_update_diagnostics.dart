import 'package:flutter/foundation.dart';

import '../domain/models/app_update_info.dart';

const appUpdateSmokeTestEnabled =
    kDebugMode &&
    bool.fromEnvironment('APP_UPDATE_SMOKE_TEST', defaultValue: false);

bool debugAppUpdateRefreshAllowed(bool requested) => kDebugMode && requested;

/// Temporary, opt-in diagnostics. Only an allowlist of public update metadata
/// is emitted; never dump Firebase options, templates, URLs or exceptions.
class AppUpdateDiagnostics {
  const AppUpdateDiagnostics({
    this.enabled = appUpdateSmokeTestEnabled,
    this.sink,
  });
  final bool enabled;
  final void Function(String)? sink;

  void _write(String message) {
    if (!kDebugMode || !enabled) return;
    try {
      final line = '[AppUpdate] $message';
      if (sink != null) {
        sink!(line);
      } else {
        debugPrint(line);
      }
    } catch (_) {
      /* Diagnostics cannot affect detection. */
    }
  }

  String _version(String? value) =>
      value != null &&
          value.length <= 100 &&
          !RegExp(r'[\r\n]').hasMatch(value) &&
          RegExp(
            r'^[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?(?:\+[A-Za-z0-9.-]+)?$',
          ).hasMatch(value)
      ? value
      : '<invalid>';
  String _build(String? value) {
    final parsed = value != null && RegExp(r'^[0-9]{1,10}$').hasMatch(value)
        ? int.tryParse(value)
        : null;
    return parsed?.toString() ?? '<invalid>';
  }

  String _bool(String? value) =>
      value == 'true' || value == 'false' ? value! : '<invalid>';

  void installed(InstalledAppVersion app) => _write(
    'installed version=${_version(app.version)} build=${app.buildNumber}',
  );
  void started({required bool forced}) =>
      _write('check started debug_force_refresh=$forced');
  void coalesced() => _write('check coalesced with existing operation');
  void interval({
    required bool restored,
    required Duration productionInterval,
  }) => _write(
    restored
        ? 'Remote Config minimum_fetch_interval restored=${productionInterval.inSeconds}s'
        : 'debug refresh Remote Config minimum_fetch_interval=0s',
  );

  void snapshot({
    required Map<String, String> values,
    required String fetchStatus,
    required DateTime fetchedAt,
    required DateTime now,
    required Duration maximumAge,
    required bool fetchSucceeded,
  }) {
    final status =
        const {
          'success',
          'failure',
          'noFetchYet',
          'throttle',
        }.contains(fetchStatus)
        ? fetchStatus
        : 'unknown';
    final fresh =
        fetchSucceeded &&
        !fetchedAt.isAfter(now) &&
        now.isBefore(fetchedAt.add(maximumAge));
    _write(
      'fetch_status=$status fetch_succeeded=$fetchSucceeded last_successful_fetch=${fetchedAt.toUtc().toIso8601String()} '
      'age_seconds=${now.difference(fetchedAt).inSeconds} fresh=$fresh',
    );
    _write(
      'remote latest_version=${_version(values['latest_version'])} '
      'latest_build=${_build(values['latest_build_number'])} minimum_build=${_build(values['minimum_build_number'])} '
      'update_enabled=${_bool(values['update_enabled'])} force_update=${_bool(values['force_update'])}',
    );
  }

  void fetchUnavailable() => _write(
    'fetch_status=unavailable last_successful_fetch=unknown fresh=false',
  );

  void validationFailure(Object? reason) {
    const allowed = {
      'Invalid build',
      'Invalid boolean',
      'Invalid package metadata',
      'Invalid APK URL',
      'Incomplete remote template',
      'Invalid version',
      'Inconsistent builds',
      'Invalid SHA-256',
    };
    _write(
      'validation_failure=${reason is String && allowed.contains(reason) ? reason : 'Malformed configuration'}',
    );
  }

  void result(
    AppUpdateCheckResult result,
    DateTime now, {
    bool cached = false,
  }) => _write(
    'result=${result.status.name} mandatory=${result.isMandatoryAt(now)} '
    'failure=${result.failure?.name ?? 'none'} cached=$cached',
  );
}
