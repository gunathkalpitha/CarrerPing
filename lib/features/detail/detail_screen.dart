import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../data/db/app_database.dart';
import '../../domain/models/job_post.dart';

class DetailScreen extends ConsumerStatefulWidget {
  const DetailScreen({super.key, required this.id});
  final int id;
  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  StoredJob? job;
  JobDetail? detail;
  String? error;
  bool loading = true, bodyLoading = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final repo = ref.read(servicesProvider).repo;
      final row = await repo.job(widget.id);
      if (!mounted) return;
      setState(() {
        job = row;
        loading = false;
      });
      if (row == null) return;
      await repo.setRead(row.id);
      if (row.bodyCache != null) {
        if (mounted) {
          setState(() {
            detail = JobDetail(
              row.bodyCache!,
              Map<String, String>.from(
                jsonDecode(row.applyLinks ?? '{}') as Map,
              ),
            );
          });
        }
      } else {
        await loadBody();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = '$e';
          loading = false;
        });
      }
    }
  }

  Future<void> loadBody() async {
    final row = job;
    if (row == null) return;
    setState(() {
      bodyLoading = true;
      error = null;
    });
    try {
      final services = ref.read(servicesProvider);
      final value = await services.source.fetchDetail(
        JobPost(
          url: row.url,
          title: row.title,
          excerpt: row.excerpt,
          sourceId: row.sourceId,
        ),
      );
      await services.repo.cacheDetail(row.id, value);
      if (mounted) {
        setState(() {
          detail = value;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = '$e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          bodyLoading = false;
        });
      }
    }
  }

  Future<void> save() async {
    try {
      final row = job!;
      await ref.read(servicesProvider).repo.setSaved(row.id, !row.isSaved);
      final updated = await ref.read(servicesProvider).repo.job(row.id);
      if (mounted) {
        setState(() {
          job = updated;
        });
      }
    } catch (e) {
      if (mounted) showMessage(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = job;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vacancy'),
        actions: [
          if (row != null) ...[
            IconButton(
              tooltip: row.isSaved ? 'Unsave' : 'Save',
              onPressed: save,
              icon: Icon(row.isSaved ? Icons.bookmark : Icons.bookmark_border),
            ),
            IconButton(
              tooltip: 'Share original link',
              onPressed: () async {
                try {
                  await SharePlus.instance.share(ShareParams(text: row.url));
                } catch (e) {
                  if (context.mounted) {
                    showMessage(context, 'Could not share: $e');
                  }
                }
              },
              icon: const Icon(Icons.ios_share_outlined),
            ),
          ],
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : row == null
          ? EmptyState(
              icon: Icons.work_off_outlined,
              title: 'Vacancy unavailable',
              message:
                  error ??
                  'This vacancy may have been removed by retention cleanup.',
            )
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    List<String>.from(jsonDecode(row.categories) as List)
                        .map(categoryLabel)
                        .join(' · '),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    row.title,
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      DeadlineChip(row.deadline),
                      Text(
                        'Posted ${shortTime(row.postedAt ?? row.firstSeenAt)}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => openLink(context, row.url),
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Open original on jobseeker.lk'),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Verify the vacancy and deadline with the original source before applying.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'About this opportunity',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  SelectableText(
                    detail?.body ?? row.excerpt,
                    style: const TextStyle(height: 1.7),
                  ),
                  if (bodyLoading)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (error != null) ...[
                    const SizedBox(height: 20),
                    Text('Full description could not be loaded: $error'),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: loadBody,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Try again'),
                      ),
                    ),
                  ],
                  if (detail?.links.isNotEmpty ?? false) ...[
                    const SizedBox(height: 28),
                    Text(
                      'Apply & contact',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    ...detail!.links.entries.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: OutlinedButton.icon(
                          onPressed: () => openLink(context, entry.value),
                          icon: Icon(
                            entry.value.startsWith('mailto:')
                                ? Icons.mail_outline
                                : entry.value.startsWith('tel:')
                                ? Icons.phone_outlined
                                : Icons.open_in_new,
                          ),
                          label: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              entry.key,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 32),
                  const Text(
                    'Source: jobseeker.lk · Personal reading only. Content belongs to its respective owners.',
                    style: TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
    );
  }
}
