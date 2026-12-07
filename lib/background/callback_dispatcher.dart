import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../core/services.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    AppServices? services;
    try {
      services = AppServices();
      await services.notifications.initialize();
      await services.check.run();
    } catch (_) {
      // CheckJob logs pipeline failures. Database/plugin bootstrap failures
      // cannot always be persisted; the next periodic task retries naturally.
    } finally {
      await services?.close();
    }
    return true;
  });
}

Future<void> scheduleChecks(int minutes) async {
  if (minutes < 15 || minutes > 240) {
    throw ArgumentError.value(minutes, 'minutes');
  }
  await Workmanager().initialize(callbackDispatcher);
  await Workmanager().registerPeriodicTask(
    'jobCheck',
    'jobCheck',
    frequency: Duration(minutes: minutes),
    // Home performs the first check instead of racing the new worker.
    initialDelay: Duration(minutes: minutes),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
  );
}
