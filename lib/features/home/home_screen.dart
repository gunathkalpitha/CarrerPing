import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../data/db/app_database.dart';
import '../../domain/filter/check_schedule.dart';
import '../../domain/models/filter_rules.dart';
import '../detail/detail_screen.dart';
import '../diagnostics/diagnostics_screen.dart';
import '../settings/settings_screen.dart';
import '../notifications/notifications_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  bool checking = false;
  Timer? databaseRefresh;
  String query = '';
  bool? notificationsAllowed;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    startDatabaseRefresh();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      check(manual: false);
      checkPermission();
    });
  }

  @override
  void dispose() {
    databaseRefresh?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void startDatabaseRefresh() {
    databaseRefresh?.cancel();
    databaseRefresh = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) refreshDatabase(ref);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshDatabase(ref);
      checkPermission();
      startDatabaseRefresh();
    } else {
      databaseRefresh?.cancel();
    }
  }

  Future<void> checkPermission() async {
    try {
      final result = await ref.read(servicesProvider).notifications.enabled();
      if (mounted) {
        setState(() {
          notificationsAllowed = result;
        });
      }
    } catch (_) {
      /* Diagnostics exposes permission state. */
    }
  }

  Future<void> check({bool manual = true}) async {
    if (checking) return;
    setState(() {
      checking = true;
    });
    try {
      final result = await ref.read(servicesProvider).check.run(manual: manual);
      if (mounted && result.error) {
        showMessage(
          context,
          'Your check needs attention. Open Diagnostics for details.',
        );
      }
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Could not check right now. Try again or open Diagnostics.',
        );
      }
    } finally {
      if (mounted) {
        refreshDatabase(ref);
        setState(() {
          checking = false;
        });
      }
    }
  }

  Future<void> openSettings() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
    if (mounted) {
      ref.invalidate(settingsProvider);
      refreshDatabase(ref);
    }
  }

  Future<void> openNotifications() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    if (mounted) refreshDatabase(ref);
  }

  void diagnostics() =>
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const DiagnosticsScreen()));
  @override
  Widget build(BuildContext context) {
    final jobs = ref.watch(jobsProvider);
    final items = jobs.asData?.value ?? <StoredJob>[];
    final runs = ref.watch(runsProvider).asData?.value ?? <RunLog>[];
    final settings =
        ref.watch(settingsProvider).asData?.value ?? const AppSettings();
    final lastSuccess = ref.watch(lastSuccessProvider).asData?.value;
    final scheduled = isCheckAllowed(settings, DateTime.now().toUtc());
    final stale =
        lastSuccess == null ||
        DateTime.now().toUtc().difference(lastSuccess) >=
            staleCheckThreshold(settings);
    final unread = items
        .where((j) => j.isMatch && !j.isRead && !j.isDismissed)
        .length;
    final matching = items.where((j) => j.isMatch && !j.isDismissed).toList();
    final all = items.where((j) => !j.isDismissed).toList();
    final saved = items.where((j) => j.isSaved).toList();
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: CareerPingWordmark(
            onNotifications: openNotifications,
            unreadNotifications: ref.watch(unreadAlertCountProvider),
          ),
          titleSpacing: 20,
          actions: [
            IconButton(
              tooltip: 'Diagnostics',
              onPressed: diagnostics,
              icon: const Icon(Icons.monitor_heart_outlined, size: 23),
            ),
            IconButton(
              tooltip: 'Your preferences',
              onPressed: openSettings,
              icon: const Icon(Icons.tune_rounded, size: 23),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: NestedScrollView(
            headerSliverBuilder: (context, scrolled) => [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                      child: hero(unread, settings, lastSuccess, scheduled),
                    ),
                    if (notificationsAllowed == false)
                      banner(
                        'Notifications are off. Your matches are still here.',
                        Icons.notifications_off_outlined,
                      ),
                    if (stale && scheduled && !checking)
                      banner(
                        lastSuccess == null
                            ? 'Your radar is ready for its first check.'
                            : 'Your last successful check is overdue. Visit Diagnostics for help.',
                        Icons.info_outline,
                      ),
                    if (runs.firstOrNull?.error != null && !checking)
                      banner(
                        'The last check needs attention. View Diagnostics.',
                        Icons.error_outline,
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: TextField(
                        onChanged: (value) => setState(() {
                          query = value;
                        }),
                        decoration: InputDecoration(
                          hintText: 'Find a role, skill or keyword',
                          prefixIcon: const Icon(Icons.search_rounded),
                          fillColor: Theme.of(context).colorScheme.surface,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _TabsHeader(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest
                          .withValues(alpha: .55),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: TabBar(
                      dividerColor: Colors.transparent,
                      indicatorSize: TabBarIndicatorSize.tab,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 3),
                      labelStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                      unselectedLabelColor: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant,
                      indicator: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .035),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      tabs: [
                        countTab('Matches', matching.length),
                        countTab('All new', all.length),
                        countTab('Saved', saved.length),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            body: jobs.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ListView(
                children: [
                  EmptyState(
                    icon: Icons.error_outline,
                    title: 'Could not load vacancies',
                    message: '$e',
                  ),
                ],
              ),
              data: (_) => TabBarView(
                children: [list(matching, 0), list(all, 1), list(saved, 2)],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget countTab(String label, int count) => Tab(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        if (count > 0) ...[
          const SizedBox(width: 5),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 10,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    ),
  );
  Widget hero(
    int unread,
    AppSettings settings,
    DateTime? lastSuccess,
    bool scheduled,
  ) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/images/careerping-cover.png',
            fit: BoxFit.cover,
            alignment: Alignment.centerRight,
            errorBuilder: (_, _, _) => const ColoredBox(color: careerIndigo),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xf02c205d),
                  Color(0xa6372862),
                  Color(0x30372862),
                ],
                stops: [0, .6, 1],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'YOUR NEXT CHAPTER',
                      style: TextStyle(
                        color: Color(0xffe2d9ff),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.8,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xc02c205d),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text(
                      scheduled
                          ? 'Every ${settings.interval}m'
                          : 'Schedule paused',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                unread == 0
                    ? 'Your next chapter.\nOne ping away.'
                    : '$unread unread ${unread == 1 ? 'match' : 'matches'}.\nYour next move.',
                style: const TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 27,
                  height: 1.16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  letterSpacing: -.6,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                settings.categories.isEmpty
                    ? 'Opportunities, filtered for you.'
                    : 'Curated for ${settings.categories.take(2).map(categoryLabel).join(' · ')}',
                style: const TextStyle(
                  color: Color(0xffe1d8ef),
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Icon(
                    Icons.schedule,
                    color: Color(0xffe1d8ef),
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      checking
                          ? 'Checking opportunities…'
                          : 'Checked ${shortTime(lastSuccess).toLowerCase()}',
                      style: const TextStyle(
                        color: Color(0xffe1d8ef),
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Semantics(
                    button: true,
                    label: 'Check now',
                    child: FilledButton.icon(
                      onPressed: checking ? null : check,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: careerIndigo,
                        disabledBackgroundColor: Colors.white.withValues(
                          alpha: .25,
                        ),
                        minimumSize: const Size(48, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      icon: Icon(
                        checking
                            ? Icons.hourglass_empty
                            : Icons.refresh_rounded,
                        size: 16,
                      ),
                      label: const Text(
                        'Check now',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
  Widget banner(String text, IconData icon) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
    child: InkWell(
      onTap: diagnostics,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondaryContainer
              .withValues(alpha: .45),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 17),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(fontSize: 11, height: 1.4),
              ),
            ),
            const Icon(Icons.chevron_right, size: 17),
          ],
        ),
      ),
    ),
  );
  Widget list(List<StoredJob> items, int tab) {
    final filtered = items
        .where(
          (j) => '${j.title} ${j.excerpt}'.toLowerCase().contains(
            query.toLowerCase(),
          ),
        )
        .toList();
    return RefreshIndicator(
      onRefresh: check,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        itemCount: filtered.isEmpty ? 1 : filtered.length,
        itemBuilder: (context, i) {
          if (filtered.isEmpty) {
            return EmptyState(
              icon: tab == 2 ? Icons.bookmark_border : Icons.travel_explore,
              title: query.isNotEmpty
                  ? 'No search results'
                  : tab == 2
                  ? 'Keep the possibilities'
                  : tab == 0
                  ? 'Your next match is out there'
                  : 'A fresh start',
              message: query.isNotEmpty
                  ? 'Try a different title or keyword.'
                  : tab == 2
                  ? 'Save a vacancy to find it here later.'
                  : tab == 0
                  ? 'Pull down to check, or preview your preferences to find the right balance.'
                  : 'Pull down to discover recent posts from your selected categories.',
              action: tab == 0
                  ? OutlinedButton(
                      onPressed: openSettings,
                      child: const Text('Tune my preferences'),
                    )
                  : null,
            );
          }
          final job = filtered[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Dismissible(
              key: ValueKey('${tab}_${job.id}'),
              background: swipeBackground(
                Icons.bookmark_add_outlined,
                'Save',
                Alignment.centerLeft,
              ),
              secondaryBackground: swipeBackground(
                tab == 2
                    ? Icons.bookmark_remove_outlined
                    : Icons.visibility_off_outlined,
                tab == 2 ? 'Unsave' : 'Dismiss',
                Alignment.centerRight,
              ),
              confirmDismiss: (direction) async {
                final repo = ref.read(servicesProvider).repo;
                try {
                  if (direction == DismissDirection.startToEnd) {
                    await repo.setSaved(job.id, !job.isSaved);
                    return false;
                  }
                  if (tab == 2) {
                    await repo.setSaved(job.id, false);
                  } else {
                    await repo.dismiss(job.id, true);
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          tab == 2 ? 'Removed from Saved' : 'Vacancy dismissed',
                        ),
                        action: SnackBarAction(
                          label: 'Undo',
                          onPressed: () {
                            tab == 2
                                ? repo.setSaved(job.id, true)
                                : repo.dismiss(job.id, false);
                          },
                        ),
                      ),
                    );
                  }
                } catch (_) {
                  if (context.mounted) {
                    showMessage(
                      context,
                      'Could not update this vacancy. Please try again.',
                    );
                  }
                }
                return false;
              },
              child: card(job),
            ),
          );
        },
      ),
    );
  }

  Widget swipeBackground(IconData icon, String text, Alignment alignment) =>
      Container(
        alignment: alignment,
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 5),
            Text(text),
          ],
        ),
      );
  Widget card(StoredJob job) {
    final categories = List<String>.from(jsonDecode(job.categories) as List);
    final terms = List<String>.from(jsonDecode(job.matchedTerms) as List);
    final description = job.excerpt
        .replaceFirst(
          RegExp(r'^Deadline\s*[:\-]*\s*.*?\d{4}\s*', caseSensitive: false),
          '',
        )
        .trim();
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () async {
          await Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => DetailScreen(id: job.id)));
          if (mounted) refreshDatabase(ref);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 12, 17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      categories.take(2).map(categoryLabel).join(' · '),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  if (job.isMatch)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer
                            .withValues(alpha: .5),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        '${job.score} pts',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: job.isSaved ? 'Unsave' : 'Save vacancy',
                    onPressed: () async {
                      try {
                        await ref
                            .read(servicesProvider)
                            .repo
                            .setSaved(job.id, !job.isSaved);
                      } catch (_) {
                        if (mounted) {
                          showMessage(
                            context,
                            'Could not save this vacancy. Please try again.',
                          );
                        }
                      }
                    },
                    icon: Icon(
                      job.isSaved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      size: 22,
                      color: job.isSaved
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      job.title,
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 17,
                        height: 1.3,
                        fontWeight: job.isRead
                            ? FontWeight.w500
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                  if (!job.isRead)
                    Padding(
                      padding: const EdgeInsets.only(top: 7, left: 8, right: 5),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: careerCoral,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                description.isEmpty ? job.excerpt : description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.55,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (terms.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: terms
                      .take(3)
                      .map(
                        (term) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerLow,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            term,
                            style: TextStyle(
                              fontSize: 10,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 13),
                child: Divider(height: 1),
              ),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DeadlineChip(job.deadline),
                  Text(
                    job.postedAt == null
                        ? 'Seen ${shortTime(job.firstSeenAt)}'
                        : 'Posted ${shortTime(job.postedAt)}',
                    style: TextStyle(
                      fontSize: 10,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabsHeader extends SliverPersistentHeaderDelegate {
  _TabsHeader({required this.color, required this.child});
  final Color color;
  final Widget child;
  @override
  double get minExtent => 66;
  @override
  double get maxExtent => 66;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => ColoredBox(
    color: color,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
      child: child,
    ),
  );
  @override
  bool shouldRebuild(covariant _TabsHeader oldDelegate) => true;
}
