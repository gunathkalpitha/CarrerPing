import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'clock.dart';

String categoryLabel(String slug) =>
    const {
      'it-jobs': 'IT Jobs',
      'internship': 'Internship',
      'remote-work-opportunity': 'Remote',
      'engineering': 'Engineering',
      'quality-assurance': 'Quality assurance',
      'part-time': 'Part time',
    }[slug] ??
    slug
        .split('-')
        .map((s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}')
        .join(' ');

String shortTime(DateTime? instant) {
  if (instant == null) return 'Not yet';
  final difference = DateTime.now().toUtc().difference(instant.toUtc());
  if (difference.inMinutes < 1) return 'Just now';
  if (difference.inHours < 1) return '${difference.inMinutes}m ago';
  if (difference.inDays < 1) return '${difference.inHours}h ago';
  return DateFormat.MMMd().format(colombo(instant));
}

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

Future<void> openLink(BuildContext context, String value) async {
  try {
    if (!await launchUrl(
          Uri.parse(value),
          mode: LaunchMode.externalApplication,
        ) &&
        context.mounted) {
      showMessage(context, 'No app could open this link.');
    }
  } catch (e) {
    if (context.mounted) showMessage(context, 'Could not open link: $e');
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String title, message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 52, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 20),
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        if (action != null) ...[const SizedBox(height: 20), action!],
      ],
    ),
  );
}

class DeadlineChip extends StatelessWidget {
  const DeadlineChip(this.deadline, {super.key});
  final DateTime? deadline;
  @override
  Widget build(BuildContext context) {
    final days = deadline?.difference(colomboDay(DateTime.now())).inDays;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = days == null || days < 0
        ? (dark ? Colors.grey.shade300 : Colors.grey.shade700)
        : days <= 3
        ? (dark ? Colors.amber.shade200 : Colors.brown.shade700)
        : (dark ? Colors.tealAccent.shade100 : Colors.teal.shade800);
    final text = deadline == null
        ? 'Deadline unknown'
        : days! < 0
        ? 'Expired · ${DateFormat.MMMd().format(deadline!.toUtc())}'
        : 'Apply by ${DateFormat.MMMd().format(deadline!.toUtc())}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
