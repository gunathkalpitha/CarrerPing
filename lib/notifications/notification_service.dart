import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';

import '../data/db/app_database.dart';

abstract class NotificationService {
  Future<bool> send(List<StoredJob> jobs);
}

class LocalNotificationService implements NotificationService {
  final FlutterLocalNotificationsPlugin plugin =
      FlutterLocalNotificationsPlugin();
  Future<void> initialize({void Function(String?)? onTap}) async {
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
      onDidReceiveNotificationResponse: (response) =>
          onTap?.call(response.payload),
    );
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        'new_jobs',
        'New job matches',
        description: 'Vacancies that match your keyword rules',
        importance: Importance.high,
      ),
    );
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        'status',
        'Status',
        description: 'Quiet diagnostic updates',
        importance: Importance.low,
      ),
    );
  }

  Future<bool> requestPermission() async =>
      await plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission() ??
      false;
  Future<bool> enabled() async =>
      await plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.areNotificationsEnabled() ??
      false;
  Future<String?> launchPayload() async {
    final details = await plugin.getNotificationAppLaunchDetails();
    return details?.didNotificationLaunchApp == true
        ? details?.notificationResponse?.payload
        : null;
  }

  @override
  Future<bool> send(List<StoredJob> jobs) async {
    if (jobs.isEmpty) return true;
    if (!await enabled()) return false;
    if (jobs.length > 3) {
      // Stable ID replaces a summary if the process dies after the OS accepts
      // it but before the outbox is acknowledged.
      await plugin.show(
        id: 2147483000,
        title: '${jobs.length} new job matches',
        body: jobs.take(3).map((j) => j.title).join(' · '),
        payload: 'matches',
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'new_jobs',
            'New job matches',
            importance: Importance.high,
            priority: Priority.high,
            onlyAlertOnce: true,
            styleInformation: InboxStyleInformation(
              jobs.take(8).map((j) => j.title).toList(),
            ),
          ),
        ),
      );
    } else {
      for (final job in jobs) {
        await plugin.show(
          id: job.id,
          title: job.title,
          body: job.deadline == null
              ? 'Deadline not listed · Tap to view'
              : 'Apply by ${DateFormat.yMMMd().format(job.deadline!.toUtc())}',
          payload: '${job.id}',
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'new_jobs',
              'New job matches',
              importance: Importance.high,
              priority: Priority.high,
              onlyAlertOnce: true,
            ),
          ),
        );
      }
    }
    return true;
  }
}
