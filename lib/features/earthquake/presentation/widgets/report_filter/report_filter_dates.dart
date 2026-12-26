import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/earthquake/domain/report/report_list_query.dart';
import 'package:material_ui/material_ui.dart';

/// The first day of the report catalogue.
final DateTime earliestReportDate = DateTime(1995, 1, 1);

/// Taipei calendar "today" from [AppTime.utc8] (fields are UTC+8 wall time).
DateTime get reportFilterToday {
  final t = AppTime.utc8;
  return DateTime(t.year, t.month, t.day);
}

/// The date range of [q], or null when it does not limit both ends.
DateTimeRange? reportFilterDatesOf(ReportListQuery q) {
  final start = q.startTime;
  final end = q.endTime;
  if (start == null || end == null) return null;
  final s = _parseYmd(start);
  final e = _parseYmd(end);
  if (s == null || e == null) return null;
  return DateTimeRange(start: s, end: e);
}

/// Local calendar day — `DateTime.tryParse('YYYY-MM-DD')` is UTC and can
/// shift the day in non-Taipei zones / confuse the range picker restore.
DateTime? _parseYmd(String ymd) {
  final parts = ymd.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

/// [d] in the query's `YYYY-MM-DD` format.
String reportFilterYmd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// The range the picker opens with: [existing], or the last 30 days.
DateTimeRange initialReportFilterDates(
  DateTimeRange? existing, {
  required DateTime today,
}) {
  // Clamp a remembered range into the legal window (clock / policy drift).
  DateTimeRange initialRange;
  if (existing != null) {
    var start = existing.start.isBefore(earliestReportDate)
        ? earliestReportDate
        : existing.start;
    var end = existing.end.isAfter(today) ? today : existing.end;
    if (start.isAfter(end)) start = end;
    initialRange = DateTimeRange(start: start, end: end);
  } else {
    final start = today.subtract(const Duration(days: 30));
    initialRange = DateTimeRange(
      start: start.isBefore(earliestReportDate) ? earliestReportDate : start,
      end: today,
    );
  }
  return initialRange;
}
