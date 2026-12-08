import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/ui.dart';
import 'preference_editor_screen.dart';

class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});
  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen>
    with WidgetsBindingObserver {
  bool? enabled;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    try {
      final value = await ref.read(servicesProvider).notifications.enabled();
      if (mounted) {
        setState(() {
          enabled = value;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Notification status unavailable.');
    }
  }

  Future<void> permission({bool androidSettings = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (androidSettings) {
        await const MethodChannel('jobseeker/settings')
            .invokeMethod<void>('notificationSettings');
      } else {
        await ref.read(servicesProvider).notifications.requestPermission();
      }
      if (mounted) await refresh();
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Could not change notifications. Open CareerPing in Android settings.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Job match notifications'),
            subtitle: Text(
              error ??
                  (enabled == null
                      ? 'Checking permission…'
                      : enabled!
                      ? 'Allowed by Android'
                      : 'Not allowed by Android'),
            ),
          ),
          if (error != null)
            TextButton(onPressed: refresh, child: const Text('Try again')),
          if (enabled == false)
            FilledButton(
              onPressed: busy ? null : () => permission(),
              child: const Text('Allow notifications'),
            ),
          OutlinedButton(
            onPressed: busy ? null : () => permission(androidSettings: true),
            child: const Text('Open Android notification settings'),
          ),
          const SizedBox(height: 16),
          ListTile(
            title: const Text('Quiet hours'),
            subtitle: const Text('Choose when job alerts should wait.'),
            leading: const Icon(Icons.bedtime_outlined),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const PreferenceEditorScreen(initialSection: 2),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
