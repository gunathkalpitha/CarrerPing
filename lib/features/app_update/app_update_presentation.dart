import '../../domain/models/app_update_info.dart';

/// Presentation eligibility uses validated detection results, never raw config.
AppUpdateCheckResult? eligibleAppUpdate(
  AppUpdateCheckResult? result,
  DateTime now,
) {
  final info = result?.info;
  final installed = result?.installed;
  if (result?.status != AppUpdateCheckStatus.available ||
      info == null ||
      installed == null ||
      !info.updateEnabled ||
      !info.isFreshAt(now) ||
      info.latestBuildNumber <= installed.buildNumber) {
    return null;
  }
  return result;
}

/// Lives in the root ProviderScope, not in a screen or persistent storage.
class AppUpdatePresentationSession {
  final Set<int> _dismissed = {};
  Object? _owner;
  bool isSuppressed(int build) => _dismissed.contains(build);
  void suppress(int build) => _dismissed.add(build);
  bool claim(Object owner) {
    if (_owner != null) return false;
    _owner = owner;
    return true;
  }

  void release(Object owner) {
    if (identical(_owner, owner)) _owner = null;
  }
}

enum AppUpdateActionResult { downloadUnavailable, downloadHandled }

typedef AppUpdateAction = Future<AppUpdateActionResult> Function(
  AppUpdateInfo info,
);
