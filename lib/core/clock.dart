abstract class Clock {
  DateTime now();
}

class SystemClock implements Clock {
  @override
  DateTime now() => DateTime.now().toUtc();
}

// Sri Lanka has no daylight saving time. Always compare calendar dates here,
// independently of the phone's selected time zone.
DateTime colombo(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 5, minutes: 30));
DateTime colomboDay(DateTime instant) {
  final local = colombo(instant);
  return DateTime.utc(local.year, local.month, local.day);
}
