import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/ui.dart';

class PerformanceScreen extends ConsumerWidget {
  const PerformanceScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Performance')),
    body: SafeArea(
      child: ref
          .watch(runsProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => EmptyState(
              icon: Icons.error_outline,
              title: 'Could not load check activity',
              message: 'Your saved vacancies and preferences are unchanged.',
              action: TextButton(
                onPressed: () => ref.invalidate(runsProvider),
                child: const Text('Try again'),
              ),
            ),
            data: (runs) => ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Recent check activity',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Based on up to 100 recorded checks. This is not a battery, memory or CPU measurement.',
                ),
                if (runs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: Text('No checks recorded yet.'),
                  )
                else ...[
                  ListTile(
                    title: const Text('Recorded checks'),
                    trailing: Text('${runs.length}'),
                  ),
                  ListTile(
                    title: const Text('Latest check'),
                    subtitle: Text(shortTime(runs.first.startedAt)),
                  ),
                  ListTile(
                    title: const Text('Average check duration'),
                    subtitle: Text(
                      '${(runs.fold<int>(0, (sum, run) => sum + run.durationMs) / runs.length / 1000).toStringAsFixed(1)} seconds',
                    ),
                  ),
                  ListTile(
                    title: const Text('Vacancies fetched'),
                    trailing: Text(
                      '${runs.fold<int>(0, (sum, run) => sum + run.fetchedCount)}',
                    ),
                  ),
                  ListTile(
                    title: const Text('Matching vacancies recorded'),
                    trailing: Text(
                      '${runs.fold<int>(0, (sum, run) => sum + run.matchCount)}',
                    ),
                  ),
                  ListTile(
                    title: const Text('Checks needing attention'),
                    trailing: Text(
                      '${runs.where((run) => run.error != null).length}',
                    ),
                  ),
                ],
              ],
            ),
          ),
    ),
  );
}
