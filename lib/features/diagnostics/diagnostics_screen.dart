import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/clock.dart';
import '../../core/design.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../data/db/app_database.dart';
import '../../domain/filter/check_schedule.dart';
import '../../domain/models/filter_rules.dart';

class DiagnosticsScreen extends ConsumerStatefulWidget {
  const DiagnosticsScreen({super.key});
  @override
  ConsumerState<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends ConsumerState<DiagnosticsScreen>
    with WidgetsBindingObserver {
  bool checking = false;
  String active = 'Not checked', nextAllowed = '', scheduleError = '';
  DateTime? lastSuccess;
  bool? alerts;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) refreshDatabase(ref);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      load();
      refreshDatabase(ref);
    }
  }

  Future<void> load() async {
    try {
      final services = ref.read(servicesProvider);
      final source = await services.repo.value('active.source');
      final success = await services.repo.value('last.success');
      final backoff = await services.repo.value('next.allowed');
      final schedule = await services.repo.value('schedule.error');
      final enabled = await services.notifications.enabled();
      if (mounted) {
        setState(() {
          active = source ?? 'Not checked';
          lastSuccess = DateTime.tryParse(success ?? '');
          nextAllowed = backoff ?? '';
          scheduleError = schedule ?? '';
          alerts = enabled;
        });
      }
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Diagnostics could not refresh. Try a manual check.',
        );
      }
    }
  }

  Future<void> check() async {
    setState(() {
      checking = true;
    });
    try {
      final result = await ref.read(servicesProvider).check.run(manual: true);
      if (mounted) showMessage(context, result.message);
      await load();
    } catch (e) {
      if (mounted) showMessage(context, 'Check failed: $e');
    } finally {
      if (mounted) {
        refreshDatabase(ref);
        setState(() {
          checking = false;
        });
      }
    }
  }

  Future<void> platformSettings(String method) async {
    try {
      await const MethodChannel('jobseeker/settings')
          .invokeMethod<void>(method);
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Android settings could not be opened. Open this app’s settings manually.',
        );
      }
    }
  }

  Future<void> export() async {
    try {
      final rows = await ref.read(servicesProvider).repo.logs();
      final content = const JsonEncoder.withIndent('  ').convert({
        'app': 'CareerPing',
        'source': active,
        'runs': rows
            .map(
              (r) => {
                'startedAt': r.startedAt.toUtc().toIso8601String(),
                'durationMs': r.durationMs,
                'fetched': r.fetchedCount,
                'new': r.newCount,
                'matches': r.matchCount,
                'source': r.source,
                'error': r.error,
              },
            )
            .toList(),
      });
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(utf8.encode(content), mimeType: 'application/json'),
          ],
          fileNameOverrides: ['careerping-diagnostics.json'],
        ),
      );
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'The log could not be exported. Please try again.',
        );
      }
    }
  }

  Future<void> clear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear vacancies and history?'),
        content: const Text(
          'This removes saved jobs, cached descriptions, notifications and check logs. Preferences and seen-post history stay, so old posts do not alert again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep my data'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear local data'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(servicesProvider).repo.clearJobs();
      if (mounted) {
        refreshDatabase(ref);
        showMessage(context, 'Vacancies and logs cleared.');
      }
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Data could not be cleared. Please try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final runs = ref.watch(runsProvider);
    final settings =
        ref.watch(settingsProvider).asData?.value ?? const AppSettings();
    final scheduled = isCheckAllowed(settings, DateTime.now().toUtc());
    final backoff = DateTime.tryParse(nextAllowed);
    final coolingDown =
        backoff != null && backoff.isAfter(DateTime.now().toUtc());
    final overdue =
        scheduled &&
        lastSuccess != null &&
        DateTime.now().toUtc().difference(lastSuccess!) >=
            staleCheckThreshold(settings);
    final needsAttention =
        coolingDown || overdue || scheduleError.isNotEmpty || alerts == false;
    final status = needsAttention
        ? 'A little attention needed'
        : lastSuccess == null
        ? 'Ready for its first check'
        : scheduled
        ? 'Your radar is running'
        : 'Resting until your next window';
    final statusColor = needsAttention
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Diagnostics'),
        actions: [
          IconButton(
            tooltip: 'Export run log',
            onPressed: export,
            icon: const Icon(Icons.ios_share_outlined, size: 22),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            const SmallLabel('A clear view behind the scenes'),
            const SizedBox(height: 10),
            Text(
              'Keep your radar running.',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer
                    .withValues(alpha: .4),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        needsAttention
                            ? Icons.info_outline
                            : Icons.check_circle_outline,
                        color: statusColor,
                        size: 23,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          status,
                          style: TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  infoRow(Icons.cloud_done_outlined, 'Active source', active),
                  infoRow(
                    Icons.schedule_outlined,
                    'Last successful check',
                    shortTime(lastSuccess),
                  ),
                  infoRow(
                    Icons.notifications_outlined,
                    'Notifications',
                    alerts == null
                        ? 'Checking…'
                        : alerts!
                        ? 'Allowed'
                        : 'Turn on in Android settings',
                  ),
                  infoRow(
                    Icons.update,
                    'Your schedule',
                    scheduleDescription(settings),
                  ),
                  if (coolingDown)
                    infoRow(
                      Icons.pause_circle_outline,
                      'Source cooling down',
                      'Until ${clockLabel(colombo(backoff).hour * 60 + colombo(backoff).minute)} SLT',
                    ),
                  if (scheduleError.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Scheduler needs attention',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text(
                        'Show details',
                        style: TextStyle(fontSize: 12),
                      ),
                      children: [
                        SelectableText(
                          scheduleError,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: checking ? null : check,
                      icon: Icon(
                        checking ? Icons.hourglass_empty : Icons.refresh,
                      ),
                      label: Text(checking ? 'Checking…' : 'Run check now'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            PreferenceSection(
              title: 'Background & battery',
              subtitle: 'Give CareerPing room to do its thing.',
              icon: Icons.battery_saver_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Allow background activity and keep CareerPing out of sleeping apps. Some phones also need autostart enabled.',
                    style: TextStyle(fontSize: 13, height: 1.6),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => platformSettings('batterySettings'),
                      icon: const Icon(Icons.battery_saver_outlined, size: 18),
                      label: const Text('Open battery settings'),
                    ),
                  ),
                  if (alerts == false)
                    TextButton.icon(
                      onPressed: () => platformSettings('notificationSettings'),
                      icon: const Icon(Icons.notifications_outlined, size: 18),
                      label: const Text('Allow notifications'),
                    ),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text(
                      'Help for my phone',
                      style: TextStyle(fontSize: 13),
                    ),
                    children: const [
                      Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Samsung: remove CareerPing from sleeping apps.\n\nXiaomi, Oppo, Vivo or Huawei: allow autostart, allow background activity, and lock the app in recents if available.\n\nAndroid may delay checks in battery saver or Doze. Force-stopping the app stops work until you open it again.',
                          style: TextStyle(fontSize: 12, height: 1.6),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Recent checks',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton.icon(
                  onPressed: export,
                  icon: const Icon(Icons.file_download_outlined, size: 16),
                  label: const Text('Export'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            runs.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => const Text('Check history could not be loaded.'),
              data: (rows) => rows.isEmpty
                  ? const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text('Your first check will appear here.'),
                      ),
                    )
                  : Column(children: rows.map(runCard).toList()),
            ),
            const SizedBox(height: 20),
            Card(
              child: ExpansionTile(
                title: const Text('Privacy & local data'),
                subtitle: const Text(
                  'On your phone. Under your control.',
                  style: TextStyle(fontSize: 12),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                children: [
                  const Text(
                    'No account, analytics or AI requests. Preferences and vacancies stay on this phone. Android backup is disabled.',
                    style: TextStyle(fontSize: 12, height: 1.6),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: clear,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Clear vacancies and run logs'),
                  ),
                  TextButton(
                    onPressed: () => openLink(
                      context,
                      'https://jobseeker.lk/terms-conditions/',
                    ),
                    child: const Text('Read source terms'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget infoRow(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 15),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  Widget runCard(RunLog run) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color:
                        (run.error == null
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.error)
                            .withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    run.source == 'Schedule paused'
                        ? Icons.pause
                        : run.error == null
                        ? Icons.check
                        : Icons.priority_high,
                    size: 16,
                    color: run.error == null
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.error,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    shortTime(run.startedAt),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                Text(
                  '${(run.durationMs / 1000).toStringAsFixed(1)}s',
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                metric('${run.fetchedCount}', 'checked'),
                metric('${run.newCount}', 'new'),
                metric('${run.matchCount}', 'matches'),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              run.source,
              style: TextStyle(
                fontSize: 10,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (run.error != null)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  'What happened?',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
                children: [
                  SelectableText(
                    run.error!,
                    style: const TextStyle(fontSize: 11, height: 1.5),
                  ),
                ],
              ),
          ],
        ),
      ),
    ),
  );
  Widget metric(String value, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text.rich(
      TextSpan(
        text: '$value ',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11),
        children: [
          TextSpan(
            text: label,
            style: const TextStyle(fontWeight: FontWeight.w400),
          ),
        ],
      ),
    ),
  );
}
