import '../../core/clock.dart';
import '../models/filter_rules.dart';

bool withinClockWindow(int minute, int start, int end) =>
    start == end ||
    (start < end
        ? minute >= start && minute < end
        : minute >= start || minute < end);

bool isCheckAllowed(AppSettings settings, DateTime now) {
  final local = colombo(now);
  var day = local.weekday;
  final minute = local.hour * 60 + local.minute;
  if (settings.activeHoursEnabled) {
    if (!withinClockWindow(minute, settings.activeStart, settings.activeEnd)) {
      return false;
    }
    // An overnight window belongs to its starting day. Monday 22:00–06:00
    // includes Tuesday 01:00 even when Tuesday itself isn't selected.
    if (settings.activeStart > settings.activeEnd &&
        minute < settings.activeEnd) {
      day = local.subtract(const Duration(days: 1)).weekday;
    }
  }
  return settings.activeDays.contains(day);
}

Duration staleCheckThreshold(AppSettings settings) =>
    Duration(minutes: (settings.interval * 2).clamp(120, 480));

String clockLabel(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
String scheduleDescription(AppSettings settings) {
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final selected = settings.activeDays.length == 7
      ? 'Every day'
      : settings.activeDays.isEmpty
      ? 'No days selected'
      : ([...settings.activeDays]..sort()).map((d) => days[d - 1]).join(', ');
  return 'Every ${settings.interval} min · $selected${settings.activeHoursEnabled ? ' · ${clockLabel(settings.activeStart)}–${clockLabel(settings.activeEnd)} SLT' : ''}';
}
