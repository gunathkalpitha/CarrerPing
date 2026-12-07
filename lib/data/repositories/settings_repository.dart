import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/filter_rules.dart';

abstract class SettingsStore {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
}

class SettingsRepository implements SettingsStore {
  // Async API bypasses isolate-local caches used by the legacy preferences API.
  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();
  @override
  Future<AppSettings> load() async {
    final raw = await _prefs.getString('settings.v1');
    return raw == null
        ? const AppSettings()
        : AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> save(AppSettings settings) =>
      _prefs.setString('settings.v1', jsonEncode(settings.toJson()));
}
