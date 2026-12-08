import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/clock.dart';
import '../../core/ui.dart';
import '../../data/db/app_database.dart';

/// A vacancy summary built only from stored source data.
class VacancyCard extends StatelessWidget {
  const VacancyCard({
    super.key,
    required this.job,
    required this.onOpen,
    required this.onToggleSaved,
  });

  final StoredJob job;
  final VoidCallback onOpen, onToggleSaved;

  static List<String> _tags(String value) {
    try {
      final decoded = jsonDecode(value);
      return decoded is List ? decoded.whereType<String>().toList() : [];
    } on FormatException {
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final source = Uri.tryParse(job.url)?.host;
    final tags = {
      ..._tags(job.categories).take(3).map(categoryLabel),
      ..._tags(job.matchedTerms).take(3),
    };
    final expired =
        job.deadline != null &&
        job.deadline!.isBefore(colomboDay(DateTime.now()));
    final matchColor = theme.brightness == Brightness.dark
        ? Colors.greenAccent.shade100
        : Colors.green.shade800;
    final description = job.excerpt
        .replaceFirst(
          RegExp(r'^Deadline\s*[:\-]*\s*.*?\d{4}\s*', caseSensitive: false),
          '',
        )
        .trim();

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      Icons.business_outlined,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: job.isRead
                                ? FontWeight.w500
                                : FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          source == null || source.isEmpty
                              ? 'Source unavailable'
                              : 'Source: $source',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        if (!job.isRead)
                          Text(
                            'Unread',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.primary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: job.isSaved ? 'Unsave' : 'Save vacancy',
                    isSelected: job.isSaved,
                    onPressed: onToggleSaved,
                    icon: const Icon(Icons.bookmark_border_rounded),
                    selectedIcon: Icon(
                      Icons.bookmark_rounded,
                      color: colors.primary,
                    ),
                  ),
                ],
              ),
              if (tags.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: tags
                      .map(
                        (tag) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(tag, style: theme.textTheme.labelMedium),
                        ),
                      )
                      .toList(),
                ),
              ],
              if (description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: expired ? colors.error : colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      job.deadline == null
                          ? 'Closing date: Not provided'
                          : '${expired ? 'Closed' : 'Closing date'}: ${DateFormat.yMMMd().format(job.deadline!.toUtc())}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: expired ? colors.error : colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    job.isMatch
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                    size: 18,
                    color: job.isMatch ? matchColor : colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      job.isMatch
                          ? 'Matches your preferences'
                          : 'Outside your current preferences',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: job.isMatch
                            ? matchColor
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (job.isMatch) ...[
                    const SizedBox(width: 8),
                    Text('${job.score} pts', style: theme.textTheme.labelSmall),
                  ],
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1),
              ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 6,
                children: [
                  Text(
                    job.postedAt == null
                        ? 'First seen ${shortTime(job.firstSeenAt)}'
                        : 'Posted ${shortTime(job.postedAt)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  TextButton(
                    onPressed: onOpen,
                    child: const Text('View vacancy'),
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
