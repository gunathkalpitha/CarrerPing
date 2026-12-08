import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/appearance.dart';
import '../../core/ui.dart';

class ThemeScreen extends ConsumerStatefulWidget {
  const ThemeScreen({super.key});
  @override
  ConsumerState<ThemeScreen> createState() => _ThemeScreenState();
}

class _ThemeScreenState extends ConsumerState<ThemeScreen> {
  bool saving = false;
  Future<void> select(ThemeMode mode) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await ref.read(appearanceProvider.notifier).select(mode);
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Could not save your theme. Please try again.');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(appearanceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Theme')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Choose how CareerPing looks. System follows your device appearance.',
            ),
            const SizedBox(height: 16),
            if (appearance.isLoading) const LinearProgressIndicator(),
            for (final mode in ThemeMode.values)
              ListTile(
                title: Text(switch (mode) {
                  ThemeMode.system => 'System',
                  ThemeMode.light => 'Light',
                  ThemeMode.dark => 'Dark',
                }),
                leading: Icon(switch (mode) {
                  ThemeMode.system => Icons.brightness_auto_outlined,
                  ThemeMode.light => Icons.light_mode_outlined,
                  ThemeMode.dark => Icons.dark_mode_outlined,
                }),
                selected: appearance.asData?.value == mode,
                trailing: appearance.asData?.value == mode
                    ? const Icon(Icons.check)
                    : null,
                enabled: !saving && !appearance.isLoading,
                onTap: () => select(mode),
              ),
          ],
        ),
      ),
    );
  }
}
