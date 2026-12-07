import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../background/callback_dispatcher.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../core/design.dart';
import '../../domain/models/filter_rules.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.initial,
    required this.onFinish,
  });
  final AppSettings initial;
  final VoidCallback onFinish;
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  late final terms = TextEditingController(
    text: widget.initial.include.join(', '),
  );
  bool busy = false, allowed = false;
  @override
  void dispose() {
    terms.dispose();
    super.dispose();
  }

  Future<void> finish() async {
    final keywords = terms.text
        .split(',')
        .map((s) => s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    if (keywords.isEmpty) {
      showMessage(context, 'Add at least one keyword.');
      return;
    }
    setState(() {
      busy = true;
    });
    try {
      final services = ref.read(servicesProvider);
      await services.settings.save(
        widget.initial.copyWith(include: keywords, onboarded: true),
      );
      try {
        await scheduleChecks(widget.initial.interval);
      } catch (e) {
        await services.repo.put('schedule.error', '$e');
      }
      widget.onFinish();
    } catch (e) {
      if (mounted) showMessage(context, 'Setup could not be saved: $e');
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(28),
            children: [
              const CareerPingWordmark(size: 30),
              const SizedBox(height: 28),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(Icons.work_outline_rounded, size: 44),
                ),
              ),
              const SizedBox(height: 32),
              Text(
                'Your next opportunity.\nA little closer.',
                style: Theme.of(context).textTheme.headlineLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              const Text(
                'Personal job alerts from jobseeker.lk, filtered for the work you want. No account, ads or analytics.',
              ),
              const SizedBox(height: 28),
              Text(
                'What are you looking for?',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: terms,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Include keywords',
                  helperText: 'Separate keywords or phrases with commas',
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Starts with IT Jobs. You can change categories, exclusions and aliases in Settings.',
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Allow job notifications',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Your matches stay in the app even if you choose not to allow alerts.',
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            final result = await ref
                                .read(servicesProvider)
                                .notifications
                                .requestPermission();
                            if (mounted) {
                              setState(() {
                                allowed = result;
                              });
                            }
                          } catch (e) {
                            if (context.mounted) showMessage(context, '$e');
                          }
                        },
                        icon: Icon(
                          allowed
                              ? Icons.check_circle_outline
                              : Icons.notifications_outlined,
                        ),
                        label: Text(
                          allowed
                              ? 'Notifications allowed'
                              : 'Allow notifications',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Checks run about every 15 minutes. Android battery settings may delay them. Diagnostics includes help for background checks.',
              ),
              const SizedBox(height: 12),
              const Text(
                'For personal use. Listings belong to their original owners; open the source to verify and apply.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: busy ? null : finish,
                child: Text(
                  busy ? 'Setting up…' : 'Start finding opportunities',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
