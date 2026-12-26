import 'package:dpip/core/realtime/app_time.dart';

/// Midnight in Taipei on the calendar day [utc] falls on there, as a UTC
/// instant: where the astronomy pages start a day's rise, set and curves.
DateTime taipeiDayStart(DateTime utc) {
  final day = AppTime.taipei(utc);
  return DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).subtract(const Duration(hours: 8));
}
