import 'dart:async';

import 'package:jobseeker_alert/core/clock.dart';
import 'package:jobseeker_alert/data/sources/app_update_source.dart';

final updateTestNow = DateTime.utc(2026, 12, 8, 8);

class UpdateTestClock implements Clock {
  UpdateTestClock([DateTime? now]) : time = now ?? updateTestNow;
  DateTime time;
  @override
  DateTime now() => time;
}

Map<String, String> validUpdateValues([
  Map<String, String> overrides = const {},
]) => {
  'latest_version': '1.2.0',
  'latest_build_number': '4',
  'minimum_build_number': '1',
  'apk_download_url': 'https://github.com/gunathkalpitha/CarrerPing/releases/download/v1.2.0/CarrerPing.apk',
  'release_notes': 'Bug fixes and improvements.',
  'force_update': 'false',
  'update_enabled': 'true',
  'apk_sha256': List.filled(64, 'a').join(),
  ...overrides,
};

AppUpdateConfigSnapshot updateSnapshot({
  Map<String, String> overrides = const {},
  DateTime? fetchedAt,
  bool succeeded = true,
  Set<String>? remoteKeys,
}) {
  final values = validUpdateValues(overrides);
  return AppUpdateConfigSnapshot(
    values: values,
    remoteKeys: remoteKeys ?? values.keys.toSet(),
    fetchedAt: fetchedAt ?? updateTestNow,
    fetchSucceeded: succeeded,
  );
}

class FakeUpdateConfigSource implements AppUpdateConfigSource {
  FakeUpdateConfigSource() : snapshot = updateSnapshot();
  int calls = 0;
  int forcedCalls = 0;
  Object? error;
  Completer<AppUpdateConfigSnapshot>? gate;
  AppUpdateConfigSnapshot snapshot;
  @override
  Future<AppUpdateConfigSnapshot> fetchAndActivate({
    bool debugForceRefresh = false,
  }) async {
    calls++;
    if (debugForceRefresh) forcedCalls++;
    if (error != null) throw error!;
    return gate == null ? snapshot : await gate!.future;
  }
}

class FakeUpdatePackageSource implements AppUpdatePackageSource {
  int calls = 0;
  Object? error;
  InstalledPackageMetadata metadata = const InstalledPackageMetadata(
    packageName: 'lk.personal.jobseeker_alert',
    version: '1.1.1',
    buildNumber: '3',
  );
  @override
  Future<InstalledPackageMetadata> load() async {
    calls++;
    if (error != null) throw error!;
    return metadata;
  }
}
