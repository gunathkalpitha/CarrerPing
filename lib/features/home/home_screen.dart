import 'dart:async';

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
import 'vacancy_card.dart';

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
  int destination = 0;
  bool settingsOpen = false;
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
    if (settingsOpen) return;
    settingsOpen = true;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
    settingsOpen = false;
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
    return PopScope(
      canPop: destination == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && destination != 0) {
          setState(() {
            destination = 0;
            query = '';
          });
        }
      },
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
              key: const ValueKey('home-settings'),
              tooltip: 'Settings',
              onPressed: openSettings,
              icon: const Icon(Icons.settings_outlined, size: 23),
            ),
            const SizedBox(width: 8),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          key: const ValueKey('main-navigation'),
          selectedIndex: destination,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (index) {
            if (index == 3) {
              openSettings();
            } else {
              setState(() {
                destination = index;
                query = '';
              });
            }
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.work_outline_rounded),
              selectedIcon: Icon(Icons.work_rounded),
              label: 'Jobs',
            ),
            NavigationDestination(
              icon: Icon(Icons.bookmark_border_rounded),
              selectedIcon: Icon(Icons.bookmark_rounded),
              label: 'Saved',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'Settings',
              tooltip: 'Open Settings',
            ),
          ],
        ),
        body: SafeArea(
          child: NestedScrollView(
            key: PageStorageKey('vacancy-feed-$destination'),
            headerSliverBuilder: (context, scrolled) => [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (destination == 0) ...[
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
                    ],
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: TextField(
                        key: ValueKey('vacancy-search-$destination'),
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
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          [
                            'For you',
                            'All vacancies',
                            'Saved vacancies',
                          ][destination],
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${[matching, all, saved][destination].length}',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],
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
              data: (_) =>
                  list([matching, all, saved][destination], destination),
            ),
          ),
        ),
      ),
    );
  }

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
              Flex(
                direction: MediaQuery.textScalerOf(context).scale(14) > 20
                    ? Axis.vertical
                    : Axis.horizontal,
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.schedule,
                    color: Color(0xffe1d8ef),
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    fit: FlexFit.loose,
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
                  const SizedBox(width: 4, height: 8),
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
        key: PageStorageKey('vacancies-$tab'),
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
  Widget card(StoredJob job) => VacancyCard(
    key: ValueKey('vacancy-${job.id}'),
    job: job,
    onOpen: () async {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => DetailScreen(id: job.id)));
      if (mounted) refreshDatabase(ref);
    },
    onToggleSaved: () async {
      try {
        await ref.read(servicesProvider).repo.setSaved(job.id, !job.isSaved);
      } catch (_) {
        if (mounted) {
          showMessage(
            context,
            'Could not save this vacancy. Please try again.',
          );
        }
      }
    },
  );
}
