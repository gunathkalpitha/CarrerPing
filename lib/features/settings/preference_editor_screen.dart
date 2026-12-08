import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../background/callback_dispatcher.dart';
import '../../core/design.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../data/repositories/job_repository.dart';
import '../../domain/filter/check_schedule.dart';
import '../../domain/filter/keyword_scorer.dart';
import '../../domain/models/filter_rules.dart';
import '../../domain/models/technology_catalog.dart';
import 'preference_widgets.dart';
import 'app_version_label.dart';

class PreferenceEditorScreen extends ConsumerStatefulWidget {
  const PreferenceEditorScreen({super.key, this.initialSection = 0});
  final int initialSection;
  @override
  ConsumerState<PreferenceEditorScreen> createState() =>
      _PreferenceEditorScreenState();
}

class _PreferenceEditorScreenState
    extends ConsumerState<PreferenceEditorScreen> {
  AppSettings? settings;
  final roleInput = TextEditingController(),
      excludeInput = TextEditingController();
  final technologyInput = TextEditingController(),
      customInterval = TextEditingController();
  bool dirty = false, saving = false, previewing = false, custom = false;
  int section = 0;
  String? error;
  String preset = 'Custom';

  @override
  void initState() {
    super.initState();
    section = widget.initialSection;
    load();
  }

  Future<void> load() async {
    try {
      final value = await ref.read(servicesProvider).settings.load();
      if (!mounted) return;
      customInterval.text = '${value.interval}';
      setState(() {
        settings = value;
        custom = ![15, 30, 60].contains(value.interval);
        error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Your preferences could not be opened. Please try again.';
        });
      }
    }
  }

  @override
  void dispose() {
    for (final c in [
      roleInput,
      excludeInput,
      technologyInput,
      customInterval,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void change(AppSettings value) => setState(() {
    settings = value;
    dirty = true;
    preset = 'Custom';
  });
  void typed() => setState(() {
    dirty = true;
    preset = 'Custom';
  });
  AppSettings get draft {
    final value = settings!;
    return value.copyWith(
      include: {...value.include, ...splitTerms(roleInput.text)}.toList(),
      exclude: {...value.exclude, ...splitTerms(excludeInput.text)}.toList(),
      interval: custom
          ? int.tryParse(customInterval.text) ?? value.interval
          : value.interval,
    );
  }

  bool validate({bool forSave = true}) {
    final value = draft;
    String? problem;
    if (value.include.isEmpty && value.technologies.isEmpty) {
      problem = 'Choose at least one role, keyword or technology.';
    } else if (forSave &&
        (value.interval < 15 ||
            value.interval > 240 ||
            custom && int.tryParse(customInterval.text) == null)) {
      problem = 'Choose an interval between 15 and 240 minutes.';
    } else if (forSave && value.activeDays.isEmpty) {
      problem = 'Select at least one day for background checks.';
    } else if (forSave &&
        value.activeHoursEnabled &&
        value.activeStart == value.activeEnd) {
      problem = 'Choose different start and end times, or turn off the active window.';
    } else if (forSave &&
        value.quietEnabled &&
        value.quietStart == value.quietEnd) {
      problem = 'Choose different start and end times for quiet hours.';
    }
    if (problem != null) {
      showMessage(context, problem);
      return false;
    }
    return true;
  }

  Future<void> save() async {
    if (!validate()) return;
    setState(() {
      saving = true;
    });
    try {
      final value = draft;
      final services = ref.read(servicesProvider);
      await services.settings.save(value);
      await services.repo.reclassify(
        (post) => KeywordScorer().score(post, value, services.clock.now()),
      );
      await scheduleChecks(value.interval);
      await services.repo.put('schedule.error', '');
      if (!mounted) return;
      roleInput.clear();
      excludeInput.clear();
      ref.invalidate(settingsProvider);
      refreshDatabase(ref);
      setState(() {
        settings = value;
        dirty = false;
      });
      showMessage(context, 'Preferences saved. Your matches are up to date.');
    } catch (e) {
      try {
        await ref.read(servicesProvider).repo.put('schedule.error', '$e');
      } catch (_) {
        /* best effort */
      }
      if (mounted) {
        showMessage(
          context,
          'Could not finish applying preferences. Try saving again; Diagnostics has details.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  Future<void> preview() async {
    if (!validate(forSave: false)) return;
    setState(() {
      previewing = true;
    });
    try {
      final services = ref.read(servicesProvider);
      final rows = (await services.repo.allJobs()).take(20).toList();
      final value = draft;
      final results = rows
          .map(
            (row) => (
              row,
              KeywordScorer().score(
                JobRepository.toPost(row),
                value,
                services.clock.now(),
              ),
            ),
          )
          .toList();
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .75,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'A little preview',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${results.where((r) => r.$2.accepted).length} of ${results.length} recent vacancies fit these rules.',
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Uses downloaded posts. No alerts are sent.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: results.isEmpty
                      ? const EmptyState(
                          icon: Icons.travel_explore,
                          title: 'Fetch a few opportunities first',
                          message: 'Run a check from Home, then come back to preview your preferences.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                          itemCount: results.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            final (row, result) = results[i];
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 4,
                              ),
                              leading: Icon(
                                result.accepted
                                    ? Icons.check_circle_outline
                                    : Icons.remove_circle_outline,
                                color: result.accepted
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                              ),
                              title: Text(
                                row.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Text(
                                result.accepted
                                    ? '${result.score} points · ${result.terms.join(', ')}'
                                    : result.reason,
                                style: const TextStyle(fontSize: 12),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        showMessage(context, 'The preview could not be loaded. Try again.');
      }
    } finally {
      if (mounted) {
        setState(() {
          previewing = false;
        });
      }
    }
  }

  void applyPreset(String name) {
    final value = settings!;
    final next = switch (name) {
      'Internships' => value.copyWith(
        categories: ['it-jobs', 'internship'],
        categoryMode: MatchMode.all,
        include: ['intern'],
        technologies: [],
        keywordMode: MatchMode.any,
      ),
      'Frontend' => value.copyWith(
        categories: ['it-jobs'],
        categoryMode: MatchMode.any,
        include: [],
        technologies: ['frontend-stack'],
        technologyMode: MatchMode.any,
      ),
      'Mobile' => value.copyWith(
        categories: ['it-jobs'],
        categoryMode: MatchMode.any,
        include: [],
        technologies: ['mobile-stack'],
        technologyMode: MatchMode.any,
      ),
      _ => value,
    };
    roleInput.clear();
    excludeInput.clear();
    setState(() {
      settings = next;
      dirty = true;
      preset = name;
    });
  }

  Future<void> editTechnology({String? id}) async {
    final isNew = id == null;
    final name = TextEditingController(text: isNew ? '' : technologyLabel(id));
    final aliases = TextEditingController(
      text: isNew ? '' : technologyTerms(id, settings!.aliases).join(', '),
    );
    final result = await showDialog<(String, List<String>)>(
      context: context,
      builder: (context) {
        String? validation;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(
              isNew
                  ? 'Your own technology group'
                  : 'Names for ${technologyLabel(id)}',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'A group matches when any of its names appears. It adds points only once.',
                  ),
                  const SizedBox(height: 18),
                  if (isNew) ...[
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'Group name',
                        hintText: 'e.g. Rust',
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextField(
                    controller: aliases,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Names and aliases',
                      hintText: 'e.g. rust, rustlang',
                      helperText: 'Separate names with commas',
                    ),
                  ),
                  if (validation != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        validation!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final terms = splitTerms(aliases.text);
                  final key = isNew ? name.text.trim().toLowerCase() : id;
                  if (key.isEmpty || terms.isEmpty) {
                    setDialogState(() {
                      validation = 'Add a name and at least one alias.';
                    });
                    return;
                  }
                  if (isNew &&
                      (technologyGroup(key) != null ||
                          settings!.aliases.containsKey(key))) {
                    setDialogState(() {
                      validation =
                          'That group already exists. Edit it instead.';
                    });
                    return;
                  }
                  Navigator.pop(context, (key, terms));
                },
                child: const Text('Use this group'),
              ),
            ],
          ),
        );
      },
    );
    // Let dialog teardown finish before disposing its field controllers.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    name.dispose();
    aliases.dispose();
    if (result == null || !mounted) return;
    change(
      settings!.copyWith(
        aliases: {...settings!.aliases, result.$1: result.$2},
        technologies: {...settings!.technologies, result.$1}.toList(),
      ),
    );
  }

  Future<void> timePicker(String field) async {
    final s = settings!;
    final current = switch (field) {
      'activeStart' => s.activeStart,
      'activeEnd' => s.activeEnd,
      'quietStart' => s.quietStart,
      _ => s.quietEnd,
    };
    final result = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: 'Sri Lanka time',
    );
    if (result == null || !mounted) return;
    final minutes = result.hour * 60 + result.minute;
    change(
      s.copyWith(
        activeStart: field == 'activeStart' ? minutes : null,
        activeEnd: field == 'activeEnd' ? minutes : null,
        quietStart: field == 'quietStart' ? minutes : null,
        quietEnd: field == 'quietEnd' ? minutes : null,
      ),
    );
  }

  Future<void> confirmBack(bool didPop) async {
    if (didPop || !dirty || saving) return;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keep your changes?'),
        content: const Text('You have preferences that have not been saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard changes'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() {
        dirty = false;
      });
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final stackActions =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(14) > 20;
    return PopScope(
      canPop: !dirty && !saving,
      onPopInvokedWithResult: (didPop, _) => confirmBack(didPop),
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            section == 0
                ? 'Job preferences'
                : section == 1
                ? 'Monitoring schedule'
                : 'Quiet hours',
          ),
        ),
        bottomNavigationBar: s == null
            ? null
            : SafeArea(
                minimum: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    border: Border(
                      top: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flex(
                        direction: stackActions
                            ? Axis.vertical
                            : Axis.horizontal,
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: stackActions
                            ? CrossAxisAlignment.stretch
                            : CrossAxisAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: saving || previewing ? null : preview,
                            icon: const Icon(
                              Icons.visibility_outlined,
                              size: 18,
                            ),
                            label: Text(previewing ? 'Loading…' : 'Preview'),
                          ),
                          const SizedBox(width: 12, height: 8),
                          Flexible(
                            fit: stackActions ? FlexFit.loose : FlexFit.tight,
                            child: FilledButton.icon(
                              key: const ValueKey('save-preferences'),
                              onPressed: saving || !dirty ? null : save,
                              icon: Icon(
                                saving ? Icons.hourglass_empty : Icons.check,
                                size: 18,
                              ),
                              label: Text(
                                saving
                                    ? 'Saving…'
                                    : dirty
                                    ? 'Save changes'
                                    : 'All saved',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        body: s == null
            ? error == null
                  ? const Center(child: CircularProgressIndicator())
                  : EmptyState(
                      icon: Icons.error_outline,
                      title: 'Could not load preferences',
                      message: error!,
                      action: TextButton(
                        onPressed: load,
                        child: const Text('Try again'),
                      ),
                    )
            : SafeArea(
                child: AbsorbPointer(
                  absorbing: saving,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                    children: [
                      const SmallLabel('Made for your next move'),
                      const SizedBox(height: 8),
                      Text(
                        'Make it yours.',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Less searching. Better-fitting opportunities.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 22),
                      if (section != 2)
                        SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(
                              value: 0,
                              label: Text('Match rules'),
                              icon: Icon(Icons.tune, size: 18),
                            ),
                            ButtonSegment(
                              value: 1,
                              label: Text('Schedule'),
                              icon: Icon(Icons.schedule, size: 18),
                            ),
                          ],
                          selected: {section},
                          showSelectedIcon: false,
                          onSelectionChanged: (values) => setState(() {
                            section = values.single;
                          }),
                        ),
                      const SizedBox(height: 22),
                      if (section == 0)
                        ...matchSections(s)
                      else if (section == 1)
                        ...scheduleSections(s)
                      else
                        ...notificationSections(s),
                      const SizedBox(height: 22),
                      const PreferenceSection(
                        key: ValueKey('about-application'),
                        title: 'About application',
                        subtitle: 'Installed application version',
                        icon: Icons.info_outline_rounded,
                        child: AppVersionLabel(),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  List<Widget> matchSections(AppSettings s) => [
    const SmallLabel('A helpful starting point'),
    const SizedBox(height: 10),
    Wrap(
      spacing: 7,
      runSpacing: 4,
      children: ['Internships', 'Frontend', 'Mobile']
          .map(
            (name) => ChoiceChip(
              label: Text(name),
              selected: preset == name,
              onSelected: (_) => applyPreset(name),
            ),
          )
          .toList(),
    ),
    const SizedBox(height: 18),
    ruleSummary(draft),
    const SizedBox(height: 18),
    PreferenceSection(
      title: 'Categories',
      subtitle: 'Which kinds of vacancy should we watch?',
      icon: Icons.folder_open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MatchModeControl(
            key: const ValueKey('category-mode'),
            value: s.categoryMode,
            onChanged: (mode) => change(s.copyWith(categoryMode: mode)),
          ),
          const SizedBox(height: 10),
          Text(
            s.categoryMode == MatchMode.all
                ? 'A vacancy must have every selected category.'
                : 'A vacancy can have any selected category.',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 7,
            runSpacing: 4,
            children:
                {
                      'it-jobs',
                      'internship',
                      'remote-work-opportunity',
                      'engineering',
                      'quality-assurance',
                      'part-time',
                      ...s.categories,
                    }
                    .map(
                      (slug) => FilterChip(
                        label: Text(categoryLabel(slug)),
                        selected: s.categories.contains(slug),
                        onSelected: (selected) {
                          final values = [...s.categories];
                          selected ? values.add(slug) : values.remove(slug);
                          change(s.copyWith(categories: values));
                        },
                      ),
                    )
                    .toList(),
          ),
          const SizedBox(height: 8),
          const Text(
            'No selection means all categories.',
            style: TextStyle(fontSize: 11),
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    PreferenceSection(
      title: 'Roles & keywords',
      subtitle: 'Tell us what you want to do.',
      icon: Icons.work_outline,
      child: Column(
        children: [
          TermsEditor(
            label: 'Add a role or keyword',
            values: s.include,
            controller: roleInput,
            inputKey: const ValueKey('role-input'),
            onTyping: typed,
            onChanged: (values) => change(s.copyWith(include: values)),
          ),
          const SizedBox(height: 14),
          MatchModeControl(
            key: const ValueKey('keyword-mode'),
            value: s.keywordMode,
            onChanged: (mode) => change(s.copyWith(keywordMode: mode)),
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    PreferenceSection(
      title: 'Technologies',
      subtitle:
          'Choose skills from a dropdown. Their aliases are already included.',
      icon: Icons.code_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) => DropdownMenu<String>(
              key: const ValueKey('technology-picker'),
              controller: technologyInput,
              width: constraints.maxWidth,
              menuHeight: 300,
              enableFilter: true,
              requestFocusOnTap: true,
              label: const Text('Choose a technology group'),
              leadingIcon: const Icon(Icons.search, size: 19),
              dropdownMenuEntries: technologyCatalog
                  .where((g) => !s.technologies.contains(g.id))
                  .map((g) => DropdownMenuEntry(value: g.id, label: g.label))
                  .toList(),
              onSelected: (id) {
                if (id == null) return;
                technologyInput.clear();
                FocusScope.of(context).unfocus();
                change(s.copyWith(technologies: [...s.technologies, id]));
              },
            ),
          ),
          TextButton.icon(
            onPressed: () => editTechnology(),
            icon: const Icon(Icons.add, size: 17),
            label: const Text('Add your own group'),
          ),
          ...s.technologies.map(
            (id) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(12, 10, 2, 10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer
                    .withValues(alpha: .4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => editTechnology(id: id),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            technologyLabel(id),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            technologyTerms(id, s.aliases).join(' · '),
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.5,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit ${technologyLabel(id)} aliases',
                    onPressed: () => editTechnology(id: id),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                  ),
                  IconButton(
                    tooltip: 'Remove ${technologyLabel(id)}',
                    onPressed: () => change(
                      s.copyWith(technologies: [...s.technologies]..remove(id)),
                    ),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
            ),
          ),
          if (s.technologies.isNotEmpty) ...[
            const SizedBox(height: 5),
            MatchModeControl(
              key: const ValueKey('technology-mode'),
              value: s.technologyMode,
              onChanged: (mode) => change(s.copyWith(technologyMode: mode)),
            ),
            const SizedBox(height: 10),
            Text(
              s.technologyMode == MatchMode.all
                  ? 'Every selected group is required. Any alias within a group counts.'
                  : 'Any selected group is enough. Any alias within a group counts.',
              style: const TextStyle(fontSize: 12),
            ),
          ] else
            const Text(
              'Optional. Leave empty to consider every technology.',
              style: TextStyle(fontSize: 12),
            ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    PreferenceSection(
      title: 'Keep the noise out',
      subtitle: 'An excluded keyword always wins.',
      icon: Icons.filter_alt_off_outlined,
      child: TermsEditor(
        label: 'Add a keyword to exclude',
        values: s.exclude,
        controller: excludeInput,
        inputKey: const ValueKey('exclude-input'),
        onTyping: typed,
        onChanged: (values) => change(s.copyWith(exclude: values)),
      ),
    ),
    const SizedBox(height: 16),
    Card(
      child: ExpansionTile(
        title: const Text('Fine-tune matching'),
        subtitle: const Text(
          'Score threshold and keyword aliases',
          style: TextStyle(fontSize: 12),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        children: [
          ScoreStepper(
            value: s.threshold,
            onChanged: (value) => change(s.copyWith(threshold: value)),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            children: [(1, 'Broad'), (3, 'Balanced'), (6, 'Focused')]
                .map(
                  (item) => ChoiceChip(
                    label: Text(item.$2),
                    selected: s.threshold == item.$1,
                    onSelected: (_) => change(s.copyWith(threshold: item.$1)),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          const Text(
            'Each keyword or technology group scores once. Categories, roles and technologies must all pass their own rules.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: s.include
                .map(
                  (term) => ActionChip(
                    label: Text('Aliases: $term'),
                    onPressed: () => editKeywordAliases(term),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    const Text(
      'Saving updates the Matches list. Previously seen jobs never create a fresh alert. Saved jobs stay saved.',
      style: TextStyle(fontSize: 12),
    ),
  ];
  Future<void> editKeywordAliases(String term) async {
    final controller = TextEditingController(
      text: (settings!.aliases[term] ?? [term]).join(', '),
    );
    final result = await showDialog<List<String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Names for $term'),
        content: TextField(
          controller: controller,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Aliases',
            helperText: 'Separate names with commas',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              {term, ...splitTerms(controller.text)}.toList(),
            ),
            child: const Text('Save aliases'),
          ),
        ],
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));
    controller.dispose();
    if (result != null && mounted) {
      change(settings!.copyWith(aliases: {...settings!.aliases, term: result}));
    }
  }

  Widget ruleSummary(AppSettings s) {
    String join(List<String> values, MatchMode mode) => values.isEmpty
        ? 'Any'
        : values.join(mode == MatchMode.all ? ' + ' : ' or ');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer
            .withValues(alpha: .45),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SmallLabel('Your match recipe'),
          const SizedBox(height: 10),
          Text(
            'Categories: ${join(s.categories.map(categoryLabel).toList(), s.categoryMode)}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (s.include.isNotEmpty) ...[
            andLabel(),
            Text('Roles: ${join(s.include, s.keywordMode)}'),
          ],
          if (s.technologies.isNotEmpty) ...[
            andLabel(),
            Text(
              'Technologies: ${join(s.technologies.map(technologyLabel).toList(), s.technologyMode)}',
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Excludes still apply · Minimum ${s.threshold} points',
            style: const TextStyle(fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget andLabel() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Text(
      'AND',
      style: TextStyle(
        fontSize: 10,
        letterSpacing: 1,
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
  List<Widget> scheduleSections(AppSettings s) => [
    PreferenceSection(
      title: 'How often?',
      subtitle: 'Background checks run approximately. Android may delay them.',
      icon: Icons.update,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 5,
            children: [
              ...[15, 30, 60].map(
                (minutes) => ChoiceChip(
                  label: Text('$minutes min'),
                  selected: !custom && s.interval == minutes,
                  onSelected: (_) {
                    setState(() {
                      custom = false;
                      customInterval.text = '$minutes';
                    });
                    change(s.copyWith(interval: minutes));
                  },
                ),
              ),
              ChoiceChip(
                label: const Text('Custom'),
                selected: custom,
                onSelected: (_) => setState(() {
                  custom = true;
                  dirty = true;
                }),
              ),
            ],
          ),
          if (custom) ...[
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('custom-interval'),
              controller: customInterval,
              keyboardType: TextInputType.number,
              onChanged: (_) => typed(),
              decoration: const InputDecoration(
                labelText: 'Check every (minutes)',
                helperText: '15–240 minutes · Android minimum is 15',
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            scheduleDescription(draft),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    PreferenceSection(
      title: 'On your days',
      subtitle: 'Everything follows Sri Lanka time (UTC+05:30).',
      icon: Icons.calendar_today_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 5,
            children: List.generate(
              7,
              (i) => FilterChip(
                label: Text(
                  const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][i],
                ),
                selected: s.activeDays.contains(i + 1),
                onSelected: (selected) {
                  final days = [...s.activeDays];
                  selected ? days.add(i + 1) : days.remove(i + 1);
                  change(s.copyWith(activeDays: days..sort()));
                },
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: () =>
                    change(s.copyWith(activeDays: [1, 2, 3, 4, 5])),
                child: const Text('Weekdays'),
              ),
              TextButton(
                onPressed: () =>
                    change(s.copyWith(activeDays: [1, 2, 3, 4, 5, 6, 7])),
                child: const Text('Every day'),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Set active hours'),
            subtitle: const Text(
              'Fetch new jobs only inside this window.',
              style: TextStyle(fontSize: 12),
            ),
            value: s.activeHoursEnabled,
            onChanged: (v) => change(s.copyWith(activeHoursEnabled: v)),
          ),
          if (s.activeHoursEnabled)
            timeButtons('activeStart', s.activeStart, 'activeEnd', s.activeEnd),
        ],
      ),
    ),
    const SizedBox(height: 16),
    ...notificationSections(s),
  ];
  List<Widget> notificationSections(AppSettings s) => [
    PreferenceSection(
      title: 'A quieter evening',
      subtitle: 'Keep collecting matches without the interruptions.',
      icon: Icons.nightlight_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Quiet hours'),
            value: s.quietEnabled,
            onChanged: (v) => change(s.copyWith(quietEnabled: v)),
          ),
          if (s.quietEnabled) ...[
            timeButtons('quietStart', s.quietStart, 'quietEnd', s.quietEnd),
            const SizedBox(height: 12),
            const Text(
              'Matches are saved immediately. Alerts wait for the next allowed check after quiet hours.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ],
      ),
    ),
    const SizedBox(height: 16),
    const Text(
      'Check now works at any time. It still respects quiet hours and the website’s back-off rules.',
      style: TextStyle(fontSize: 12),
    ),
  ];
  Widget timeButtons(String startKey, int start, String endKey, int end) {
    final stack =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(14) > 20;
    return Flex(
      direction: stack ? Axis.vertical : Axis.horizontal,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: stack
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.center,
      children: [
        Flexible(
          fit: stack ? FlexFit.loose : FlexFit.tight,
          child: OutlinedButton.icon(
            onPressed: () => timePicker(startKey),
            icon: const Icon(Icons.schedule, size: 17),
            label: Text('From ${clockLabel(start)}'),
          ),
        ),
        const SizedBox(width: 8, height: 8),
        Flexible(
          fit: stack ? FlexFit.loose : FlexFit.tight,
          child: OutlinedButton.icon(
            onPressed: () => timePicker(endKey),
            icon: const Icon(Icons.schedule, size: 17),
            label: Text('To ${clockLabel(end)}'),
          ),
        ),
      ],
    );
  }
}
