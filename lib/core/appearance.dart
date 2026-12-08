import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class AppearanceStore {
  Future<ThemeMode> load();
  Future<void> save(ThemeMode mode);
}

class LocalAppearanceStore implements AppearanceStore {
  final _preferences = SharedPreferencesAsync();
  @override
  Future<ThemeMode> load() async {
    final value = await _preferences.getString('appearance.theme.v1');
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => ThemeMode.system,
    );
  }

  @override
  Future<void> save(ThemeMode mode) =>
      _preferences.setString('appearance.theme.v1', mode.name);
}

final appearanceStoreProvider = Provider<AppearanceStore>(
  (ref) => LocalAppearanceStore(),
);
final appearanceProvider =
    AsyncNotifierProvider<AppearanceController, ThemeMode>(
      AppearanceController.new,
    );

class AppearanceController extends AsyncNotifier<ThemeMode> {
  @override
  Future<ThemeMode> build() async {
    try {
      return await ref.watch(appearanceStoreProvider).load();
    } catch (_) {
      // Keep the app usable when local platform storage is unavailable.
      return ThemeMode.system;
    }
  }

  Future<void> select(ThemeMode mode) async {
    await future;
    await ref.read(appearanceStoreProvider).save(mode);
    if (ref.mounted) state = AsyncData(mode);
  }
}
