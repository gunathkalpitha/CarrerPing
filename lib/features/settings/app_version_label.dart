import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../data/sources/app_update_source.dart';

// The existing package source uses PackageInfo.fromPlatform. Cache this local
// lookup in the app scope rather than creating a future on every settings edit.
final _installedPackageProvider = FutureProvider<InstalledPackageMetadata>(
  (ref) => ref.watch(appUpdatePackageSourceProvider).load(),
);

class AppVersionLabel extends ConsumerWidget {
  const AppVersionLabel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final package = ref.watch(_installedPackageProvider);
    final label = package.when(
      data: (value) =>
          value.version.trim().isEmpty || value.buildNumber.trim().isEmpty
          ? 'CareerPing · Version unavailable'
          : 'CareerPing v${value.version} (Build ${value.buildNumber})',
      loading: () => 'CareerPing · Loading version…',
      error: (_, _) => 'CareerPing · Version unavailable',
    );
    final theme = Theme.of(context);
    return Text(
      label,
      key: const ValueKey('settings-app-version'),
      textAlign: TextAlign.center,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
