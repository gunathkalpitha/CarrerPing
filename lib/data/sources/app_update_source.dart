import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../domain/models/app_update_info.dart';
import '../../core/app_update_diagnostics.dart';
import '../../core/clock.dart';

const appUpdateFetchTimeout = Duration(seconds: 10);
const appUpdateFetchInterval = Duration(minutes: 5);
// Trust lifetime is independent of how often the SDK may fetch newer values.
const appUpdateMaximumConfigAge = Duration(hours: 1);
const appUpdateDefaults = <String, Object>{
  'latest_version': '0.0.0',
  'latest_build_number': 1,
  'minimum_build_number': 1,
  'apk_download_url': '',
  'release_notes': '',
  'force_update': false,
  'update_enabled': false,
  'apk_sha256': '',
};

class AppUpdateConfigSnapshot {
  AppUpdateConfigSnapshot({
    required Map<String, String> values,
    required Set<String> remoteKeys,
    required this.fetchedAt,
    required this.fetchSucceeded,
    this.fetchStatus,
  }) : values = Map.unmodifiable(values),
       remoteKeys = Set.unmodifiable(remoteKeys);
  final Map<String, String> values;
  final Set<String> remoteKeys;
  final DateTime fetchedAt;
  final bool fetchSucceeded;
  final String? fetchStatus;
}

abstract class AppUpdateConfigSource {
  Future<AppUpdateConfigSnapshot> fetchAndActivate({
    bool debugForceRefresh = false,
  });
}

class InstalledPackageMetadata {
  const InstalledPackageMetadata({
    required this.packageName,
    required this.version,
    required this.buildNumber,
  });
  final String packageName, version, buildNumber;
}

abstract class AppUpdatePackageSource {
  Future<InstalledPackageMetadata> load();
}

class AppUpdateSourceException implements Exception {
  const AppUpdateSourceException(this.failure);
  final AppUpdateFailure failure;
}

class PackageInfoAppUpdateSource implements AppUpdatePackageSource {
  PackageInfoAppUpdateSource({Future<PackageInfo> Function()? loadPackage})
    : _load = loadPackage ?? PackageInfo.fromPlatform;
  final Future<PackageInfo> Function() _load;
  @override
  Future<InstalledPackageMetadata> load() async {
    final package = await _load();
    return InstalledPackageMetadata(
      packageName: package.packageName,
      version: package.version,
      buildNumber: package.buildNumber,
    );
  }
}

class FirebaseAppUpdateConfigSource implements AppUpdateConfigSource {
  FirebaseAppUpdateConfigSource({
    FirebaseRemoteConfig Function()? remoteConfig,
    Clock? clock,
    this.diagnostics = const AppUpdateDiagnostics(),
  }) : clock = clock ?? SystemClock(),
       _create = remoteConfig ?? (() => FirebaseRemoteConfig.instance);
  final Clock clock;
  final AppUpdateDiagnostics diagnostics;
  final FirebaseRemoteConfig Function() _create;
  FirebaseRemoteConfig? _config;
  Future<void>? _initialization;

  Future<void> _initialize(FirebaseRemoteConfig config) async {
    await config.ensureInitialized();
    await config.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: appUpdateFetchTimeout,
        minimumFetchInterval: appUpdateFetchInterval,
      ),
    );
    // Local defaults only; this never publishes a Firebase template.
    await config.setDefaults(appUpdateDefaults);
  }

  @override
  Future<AppUpdateConfigSnapshot> fetchAndActivate({
    bool debugForceRefresh = false,
  }) async {
    try {
      final config = _config ??= _create();
      try {
        await (_initialization ??= _initialize(config));
      } catch (_) {
        _initialization = null;
        rethrow;
      }
      final forced = debugAppUpdateRefreshAllowed(debugForceRefresh);
      try {
        if (forced) {
          diagnostics.interval(
            restored: false,
            productionInterval: appUpdateFetchInterval,
          );
          await config.setConfigSettings(
            RemoteConfigSettings(
              fetchTimeout: appUpdateFetchTimeout,
              minimumFetchInterval: Duration.zero,
            ),
          );
        }
        // false means "already activated", not a failed fetch.
        await config.fetchAndActivate();
        return _snapshot(config);
      } finally {
        if (forced) {
          try {
            await config.setConfigSettings(
              RemoteConfigSettings(
                fetchTimeout: appUpdateFetchTimeout,
                minimumFetchInterval: appUpdateFetchInterval,
              ),
            );
          } catch (_) {
            // A failed restore must not leave the zero interval in effect
            // for the next ordinary check after the SDK recovers.
            _initialization = null;
            rethrow;
          }
          diagnostics.interval(
            restored: true,
            productionInterval: appUpdateFetchInterval,
          );
        }
      }
    } on FirebaseException catch (error) {
      _logFailedFetch();
      throw AppUpdateSourceException(switch (error.code) {
        'network-error' || 'fetch-client-network' => AppUpdateFailure.network,
        'fetch-timeout' || 'timeout' => AppUpdateFailure.timeout,
        _ => AppUpdateFailure.unavailable,
      });
    } catch (_) {
      _logFailedFetch();
      rethrow;
    }
  }

  AppUpdateConfigSnapshot _snapshot(FirebaseRemoteConfig config) {
    final values = config.getAll();
    return AppUpdateConfigSnapshot(
      values: {
        for (final key in appUpdateDefaults.keys)
          key: values[key]?.asString() ?? '${appUpdateDefaults[key]}',
      },
      remoteKeys: values.entries
          .where((entry) => entry.value.source == ValueSource.valueRemote)
          .map((entry) => entry.key)
          .toSet(),
      fetchedAt: config.lastFetchTime.toUtc(),
      fetchSucceeded: config.lastFetchStatus == RemoteConfigFetchStatus.success,
      fetchStatus: config.lastFetchStatus.name,
    );
  }

  void _logFailedFetch() {
    try {
      final config = _config;
      if (config == null) {
        diagnostics.fetchUnavailable();
        return;
      }
      final snapshot = _snapshot(config);
      diagnostics.snapshot(
        values: snapshot.values,
        fetchStatus: snapshot.fetchStatus ?? 'failure',
        fetchedAt: snapshot.fetchedAt,
        now: clock.now(),
        maximumAge: appUpdateMaximumConfigAge,
        fetchSucceeded: false,
      );
    } catch (_) {
      diagnostics.fetchUnavailable();
    }
  }
}
