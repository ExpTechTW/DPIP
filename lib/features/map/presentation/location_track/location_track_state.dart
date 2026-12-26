/// What the movement-track layer hands its sheet: the window that is picked,
/// what the last read of it found, and how an import ended.
library;

import 'package:dpip/core/geo/track/track_digest.dart';
import 'package:dpip/core/geo/track/track_timeline.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:flutter/foundation.dart';

/// The windows the sheet offers. [week] is the default: long enough to show a
/// routine, short enough to decode in a blink on any phone.
enum TrackRange { today, week, month, all }

/// The instant [range] starts at, given the calibrated [now].
///
/// [TrackRange.today] is the Taipei calendar day — the same fixed +8 wall clock
/// every other date in the app is read in — and [TrackRange.all] is the epoch,
/// which is older than any fix.
DateTime trackRangeStart(TrackRange range, DateTime now) => switch (range) {
  TrackRange.today => _taipeiMidnight(now),
  TrackRange.week => now.toUtc().subtract(const Duration(days: 7)),
  TrackRange.month => now.toUtc().subtract(const Duration(days: 30)),
  TrackRange.all => DateTime.utc(1970),
};

DateTime _taipeiMidnight(DateTime now) {
  final wall = AppTime.taipei(now);
  return taipeiDayStartUtc(DateTime(wall.year, wall.month, wall.day));
}

/// UTC instant of 00:00 Taipei time on the calendar date [day].
DateTime taipeiDayStartUtc(DateTime day) => DateTime.utc(
  day.year,
  day.month,
  day.day,
).subtract(const Duration(hours: 8));

/// What the sheet shows: whether anything has ever been recorded, what is
/// stored, the map digest, and the segmented chronological timeline.
@immutable
class LocationTrackSnapshot {
  const LocationTrackSnapshot({
    required this.recorded,
    required this.range,
    this.selectedDay,
    this.fixes = 0,
    this.bytes = 0,
    this.oldest,
    this.digest = TrackDigest.empty,
    this.timeline = TrackTimeline.empty,
  });

  /// False on a fresh install, on a device that never allowed background
  /// location, and right after a clear — the sheet's empty state.
  final bool recorded;

  /// The window [digest] covers when [selectedDay] is null.
  final TrackRange range;

  /// Non-null when viewing a specific historical Taipei calendar day.
  final DateTime? selectedDay;

  /// Every fix in the file, whatever the window.
  final int fixes;

  /// The file's size on disk.
  final int bytes;

  /// The oldest fix still in the file.
  final DateTime? oldest;

  /// The selected window, thinned for drawing.
  final TrackDigest digest;

  /// Stays and trips segmented from the selected window.
  final TrackTimeline timeline;
}

/// Result of importing and merging a `.csv.gz` (or `.csv`) track file.
sealed class TrackImportOutcome {
  const TrackImportOutcome();
}

final class TrackImportMerged extends TrackImportOutcome {
  const TrackImportMerged({required this.added, required this.total});

  final int added;
  final int total;
}

final class TrackImportEmpty extends TrackImportOutcome {
  const TrackImportEmpty();
}

final class TrackImportFailed extends TrackImportOutcome {
  const TrackImportFailed();
}
