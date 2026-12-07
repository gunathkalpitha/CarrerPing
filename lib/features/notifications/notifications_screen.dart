import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../domain/models/job_alert.dart';
import '../detail/detail_screen.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});
  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen>
    with WidgetsBindingObserver {
  bool unreadOnly = false, updating = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.invalidate(alertsProvider);
  }

  Future<void> refresh() async {
    ref.invalidate(alertsProvider);
    await ref.read(alertsProvider.future);
  }

  Future<void> markRead(int jobId) async {
    try {
      await ref.read(servicesProvider).repo.markAlertRead(jobId);
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Could not mark the alert as read. Please try again.',
        );
      }
    }
  }

  Future<void> markAllRead() async {
    setState(() {
      updating = true;
    });
    try {
      await ref.read(servicesProvider).repo.markAllAlertsRead();
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Could not update your alerts. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() {
          updating = false;
        });
      }
    }
  }

  Future<void> openAlert(JobAlert alert) async {
    try {
      await ref.read(servicesProvider).repo.markAlertRead(alert.jobId);
      if (!mounted) return;
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => DetailScreen(id: alert.jobId)));
      if (mounted) refreshDatabase(ref);
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Could not open this alert. Please try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final alerts = ref.watch(alertsProvider);
    final unread = ref.watch(unreadAlertCountProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            key: const ValueKey('mark-all-notifications-read'),
            tooltip: 'Mark all read',
            onPressed: unread == 0 || updating ? null : markAllRead,
            icon: const Icon(Icons.done_all_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SmallLabel('Your opportunities, in one place'),
                  const SizedBox(height: 10),
                  Text(
                    unread == 0
                        ? 'You’re all caught up.'
                        : '$unread unread ${unread == 1 ? 'alert' : 'alerts'}.',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Opening a vacancy marks its alert as read. Read alerts stay in your history.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: false,
                          label: Text('All alerts'),
                          icon: Icon(Icons.notifications_outlined, size: 18),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text('Unread'),
                          icon: Icon(
                            Icons.mark_email_unread_outlined,
                            size: 18,
                          ),
                        ),
                      ],
                      showSelectedIcon: false,
                      selected: {unreadOnly},
                      onSelectionChanged: (values) => setState(() {
                        unreadOnly = values.single;
                      }),
                    ),
                  ),
                ],
              ),
            ),
            if (updating) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: alerts.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => ListView(
                  children: [
                    EmptyState(
                      icon: Icons.error_outline,
                      title: 'Could not load notifications',
                      message: 'Please try refreshing your alerts.',
                      action: OutlinedButton(
                        onPressed: refresh,
                        child: const Text('Try again'),
                      ),
                    ),
                  ],
                ),
                data: (items) {
                  final visible = items
                      .where((alert) => !unreadOnly || !alert.isRead)
                      .toList();
                  return RefreshIndicator(
                    onRefresh: refresh,
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      itemCount: visible.isEmpty ? 1 : visible.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) => visible.isEmpty
                          ? EmptyState(
                              icon: unreadOnly
                                  ? Icons.done_all_rounded
                                  : Icons.notifications_none_rounded,
                              title: unreadOnly
                                  ? 'Nothing unread'
                                  : 'No notifications yet',
                              message: unreadOnly
                                  ? 'You’ve seen all your alerts. New matches will appear here.'
                                  : 'New job matches will appear here, even when phone notifications are off.',
                            )
                          : alertCard(visible[index]),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget alertCard(JobAlert alert) => Card(
    color: alert.isRead
        ? null
        : Theme.of(context).colorScheme.primaryContainer.withValues(alpha: .4),
    child: InkWell(
      key: ValueKey('notification-${alert.jobId}'),
      borderRadius: BorderRadius.circular(22),
      onTap: () => openAlert(alert),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 10, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    alert.isRead
                        ? Icons.notifications_outlined
                        : Icons.notifications_active_outlined,
                    size: 19,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    alert.isRead ? 'Job alert' : 'New job alert',
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  shortTime(alert.createdAt),
                  style: TextStyle(
                    fontSize: 10,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                if (!alert.isRead)
                  IconButton(
                    tooltip: 'Mark alert as read',
                    onPressed: () => markRead(alert.jobId),
                    icon: const Icon(Icons.done, size: 18),
                  )
                else
                  const SizedBox(width: 10),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    alert.title,
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 17,
                      height: 1.3,
                      fontWeight: alert.isRead
                          ? FontWeight.w500
                          : FontWeight.w600,
                    ),
                  ),
                ),
                if (!alert.isRead)
                  Padding(
                    padding: const EdgeInsets.only(top: 7, left: 10, right: 6),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xffc62828),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            DeadlineChip(alert.deadline),
          ],
        ),
      ),
    ),
  );
}
