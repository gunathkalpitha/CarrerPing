import 'dart:async';

import '../../core/clock.dart';
import '../../core/app_update_diagnostics.dart';
import '../../domain/models/app_update_info.dart';
import '../sources/app_update_source.dart';

class AppUpdateRepository {
  AppUpdateRepository({
    required this.configSource,
    required this.packageSource,
    required this.clock,
    this.checkTimeout = const Duration(seconds: 20),
    this.maximumConfigAge = appUpdateMaximumConfigAge,
    this.checkInterval = const Duration(minutes: 1),
    this.diagnostics = const AppUpdateDiagnostics(),
  }) {
    if (checkTimeout <= Duration.zero ||
        maximumConfigAge <= Duration.zero ||
        checkInterval.isNegative) {
      throw ArgumentError('Invalid update check timing');
    }
  }
  final AppUpdateConfigSource configSource;
  final AppUpdatePackageSource packageSource;
  final Clock clock;
  final AppUpdateDiagnostics diagnostics;
  final Duration checkTimeout, maximumConfigAge, checkInterval;
  Future<AppUpdateCheckResult>? _pending;
  AppUpdateCheckResult? _last;

  static const applicationId = 'lk.personal.jobseeker_alert';
  static const repositoryOwner = 'gunathkalpitha';
  static const repositoryName = 'CarrerPing';
  static const _maxBuild = 2147483647;
  static final _digits = RegExp(r'^[0-9]+$');
  static final _sha256 = RegExp(r'^[a-fA-F0-9]{64}$');
  static final _version = RegExp(
    r'^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(?:-[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$',
  );

  Future<AppUpdateCheckResult> check({bool debugForceRefresh = false}) {
    final forced = debugAppUpdateRefreshAllowed(debugForceRefresh);
    final pending = _pending;
    if (pending != null) {
      diagnostics.coalesced();
      return pending;
    }
    final now = clock.now();
    final last = _last;
    if (!forced &&
        last != null &&
        !now.isBefore(last.checkedAt) &&
        now.difference(last.checkedAt) < checkInterval &&
        (last.info == null || last.info!.isFreshAt(now))) {
      diagnostics.result(last, now, cached: true);
      return Future.value(last);
    }
    final completer = Completer<AppUpdateCheckResult>();
    _pending = completer.future;
    diagnostics.started(forced: forced);
    unawaited(_run(completer, forced: forced));
    return completer.future;
  }

  Future<void> _run(
    Completer<AppUpdateCheckResult> completer, {
    required bool forced,
  }) async {
    final operation = _checkOnce(forced: forced);
    var timedOut = false;
    try {
      final result = await operation.timeout(
        checkTimeout,
        onTimeout: () {
          timedOut = true;
          return AppUpdateCheckResult.failed(
            clock.now(),
            AppUpdateFailure.timeout,
          );
        },
      );
      _last = result;
      diagnostics.result(result, clock.now());
      if (!timedOut) _pending = null;
      completer.complete(result);
    } finally {
      // A Dart timeout cannot cancel a platform-channel call. Keep the flight
      // reserved until it settles, discard late results, and never overlap it.
      if (timedOut) {
        await operation;
        _pending = null;
      }
    }
  }

  static int _build(String? value) {
    if (value == null || !_digits.hasMatch(value)) {
      throw const FormatException('Invalid build');
    }
    final number = int.tryParse(value);
    if (number == null || number <= 0 || number > _maxBuild) {
      throw const FormatException('Invalid build');
    }
    return number;
  }

  bool _boolean(String? value) => switch (value) {
    'true' => true,
    'false' => false,
    _ => throw const FormatException('Invalid boolean'),
  };

  static bool _validVersion(String version) {
    if (!_version.hasMatch(version)) return false;
    // SemVer numeric pre-release identifiers cannot contain leading zeroes.
    final pre = version.split('+').first.split('-').skip(1).join('-');
    return pre.isEmpty ||
        pre
            .split('.')
            .every(
              (part) =>
                  !_digits.hasMatch(part) ||
                  part.length == 1 ||
                  !part.startsWith('0'),
            );
  }

  static Uri validateApkUrl(String? value) {
    final uri = Uri.tryParse(value ?? '');
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'github.com' ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.hasPort && uri.port != 443) ||
        uri.toString().contains('%')) {
      throw const FormatException('Invalid APK URL');
    }
    final parts = uri.pathSegments;
    final safePart = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._+-]*$');
    if (parts.length != 6 ||
        parts[0] != repositoryOwner ||
        parts[1] != repositoryName ||
        parts[2] != 'releases' ||
        parts[3] != 'download' ||
        !safePart.hasMatch(parts[4]) ||
        !safePart.hasMatch(parts[5]) ||
        !parts[5].toLowerCase().endsWith('.apk')) {
      throw const FormatException('Invalid APK URL');
    }
    return uri;
  }

  /// Reuses the detection trust boundary at the download boundary.
  static void validateDownloadInfo(AppUpdateInfo info, DateTime now) {
    if (!info.updateEnabled ||
        !info.isFreshAt(now) ||
        !_validVersion(info.latestVersion)) {
      throw const FormatException('Invalid version');
    }
    final latest = _build('${info.latestBuildNumber}');
    final minimum = _build('${info.minimumBuildNumber}');
    if (minimum > latest) throw const FormatException('Inconsistent builds');
    validateApkUrl(info.apkDownloadUrl.toString());
    if (!_sha256.hasMatch(info.apkSha256)) {
      throw const FormatException('Invalid SHA-256');
    }
  }

  Future<AppUpdateCheckResult> _checkOnce({required bool forced}) async {
    try {
      final package = await packageSource.load();
      late InstalledAppVersion installed;
      try {
        if (package.packageName != applicationId ||
            !_validVersion(package.version)) {
          throw const FormatException('Invalid package metadata');
        }
        installed = InstalledAppVersion(
          version: package.version,
          buildNumber: _build(package.buildNumber),
        );
        diagnostics.installed(installed);
      } on FormatException catch (error) {
        diagnostics.validationFailure(error.message);
        return AppUpdateCheckResult.failed(
          clock.now(),
          AppUpdateFailure.invalidInstalledApp,
        );
      }
      final snapshot = await configSource.fetchAndActivate(
        debugForceRefresh: forced,
      );
      final now = clock.now();
      final values = snapshot.values;
      final fetchedAt = snapshot.fetchedAt.toUtc();
      diagnostics.snapshot(
        values: values,
        fetchStatus:
            snapshot.fetchStatus ??
            (snapshot.fetchSucceeded ? 'success' : 'failure'),
        fetchedAt: fetchedAt,
        now: now,
        maximumAge: maximumConfigAge,
        fetchSucceeded: snapshot.fetchSucceeded,
      );
      if (!snapshot.fetchSucceeded ||
          fetchedAt.isAfter(now) ||
          !now.isBefore(fetchedAt.add(maximumConfigAge))) {
        return AppUpdateCheckResult.failed(
          now,
          AppUpdateFailure.staleConfiguration,
        );
      }
      if (!_boolean(values['update_enabled'])) {
        return AppUpdateCheckResult.disabled(now, installed);
      }
      // Enabled updates must come from one remote template, not a mixture of
      // server values and defaults silently supplied for missing fields.
      if (!snapshot.remoteKeys.containsAll(appUpdateDefaults.keys) ||
          !values.keys.toSet().containsAll(appUpdateDefaults.keys)) {
        throw const FormatException('Incomplete remote template');
      }
      final latestVersion = values['latest_version']!;
      if (!_validVersion(latestVersion)) {
        throw const FormatException('Invalid version');
      }
      final latest = _build(values['latest_build_number']);
      final minimum = _build(values['minimum_build_number']);
      if (minimum > latest) throw const FormatException('Inconsistent builds');
      final url = validateApkUrl(values['apk_download_url']);
      final hash = values['apk_sha256']!;
      if (!_sha256.hasMatch(hash)) {
        throw const FormatException('Invalid SHA-256');
      }
      final info = AppUpdateInfo(
        latestVersion: latestVersion,
        latestBuildNumber: latest,
        minimumBuildNumber: minimum,
        apkDownloadUrl: url,
        releaseNotes: values['release_notes']!,
        forceUpdate: _boolean(values['force_update']),
        updateEnabled: true,
        apkSha256: hash.toLowerCase(),
        fetchedAt: fetchedAt,
        expiresAt: fetchedAt.add(maximumConfigAge),
      );
      return AppUpdateCheckResult.success(now, installed, info);
    } on FormatException catch (error) {
      diagnostics.validationFailure(error.message);
      return AppUpdateCheckResult.failed(
        clock.now(),
        AppUpdateFailure.invalidConfiguration,
      );
    } on TimeoutException {
      return AppUpdateCheckResult.failed(clock.now(), AppUpdateFailure.timeout);
    } on AppUpdateSourceException catch (error) {
      return AppUpdateCheckResult.failed(clock.now(), error.failure);
    } catch (_) {
      return AppUpdateCheckResult.failed(
        clock.now(),
        AppUpdateFailure.unavailable,
      );
    }
  }
}
