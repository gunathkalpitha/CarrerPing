import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../diagnostics/diagnostics_screen.dart';
import 'app_version_label.dart';
import 'preference_editor_screen.dart';
import 'notification_settings_screen.dart';
import 'theme_screen.dart';
import 'performance_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void open(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          group(context, 'Preferences', [
            entry(
              context,
              'Job preferences',
              Icons.track_changes_outlined,
              const PreferenceEditorScreen(),
            ),
            entry(
              context,
              'Notifications',
              Icons.notifications_outlined,
              const NotificationSettingsScreen(),
            ),
            entry(
              context,
              'Monitoring schedule',
              Icons.schedule_outlined,
              const PreferenceEditorScreen(initialSection: 1),
            ),
          ]),
          group(context, 'Appearance', [
            entry(
              context,
              'Theme',
              Icons.dark_mode_outlined,
              const ThemeScreen(),
            ),
          ]),
          group(context, 'Advanced', [
            entry(
              context,
              'Diagnostics',
              Icons.monitor_heart_outlined,
              const DiagnosticsScreen(),
            ),
            entry(
              context,
              'Performance',
              Icons.speed_outlined,
              const PerformanceScreen(),
            ),
          ]),
          group(context, 'About', [
            entry(
              context,
              'Application information',
              Icons.info_outline,
              const ApplicationInformationScreen(),
            ),
          ]),
          const SizedBox(height: 20),
          const PreferenceSection(
            key: ValueKey('about-application'),
            title: 'About application',
            subtitle: 'Installed application version',
            icon: Icons.info_outline_rounded,
            child: Center(child: AppVersionLabel()),
          ),
        ],
      ),
    ),
  );

  Widget group(BuildContext context, String title, List<Widget> children) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                ...children,
              ],
            ),
          ),
        ),
      );

  Widget entry(
    BuildContext context,
    String title,
    IconData icon,
    Widget screen,
  ) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => open(context, screen),
  );
}

class ApplicationInformationScreen extends StatelessWidget {
  const ApplicationInformationScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Application information')),
    body: const SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CareerPingWordmark(withIcon: false),
            SizedBox(height: 20),
            AppVersionLabel(),
            SizedBox(height: 20),
            Text(
              'CareerPing helps you discover job vacancies that fit your preferences.',
            ),
            SizedBox(height: 12),
            Text(
              'Vacancies and preferences are stored on this device. Verify vacancy details and closing dates with the original source before applying.',
            ),
          ],
        ),
      ),
    ),
  );
}
