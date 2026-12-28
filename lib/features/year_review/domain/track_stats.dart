/// The distance and coverage maths behind the review's GPS card.
///
/// Pure Dart, and deliberately separate from the file reader: the track is
/// decoded by a blocking scan inside a background isolate, and the part worth
/// testing is not the scan but what it adds up to. This accumulator takes the
/// same units the scan hands out — Unix seconds and ten-thousandths of a degree
/// — so a test can feed it four integers and check the answer.
library;

import 'dart:math' as math;

import 'package:dpip/features/year_review/domain/year_review.dart';

/// Mean Earth radius (IUGG), in kilometres.
const double earthRadiusKm = 6371.0088;

/// Great-circle distance in kilometres between two points in degrees.
double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  final dLat = _radians(lat2 - lat1);
  final dLng = _radians(lng2 - lng1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_radians(lat1)) *
          math.cos(_radians(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return 2 * earthRadiusKm * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _radians(double degrees) => degrees * math.pi / 180;

/// The latest month of [year] that is over at [taipeiNow], or null when none
/// is: December once the year has ended, last month while it is running.
int? lastFinishedMonth(int year, DateTime taipeiNow) {
  if (taipeiNow.year > year) return 12;
  if (taipeiNow.year < year || taipeiNow.month == 1) return null;
  return taipeiNow.month - 1;
}

/// One fix's distance and extent, folded in as the scan walks the file.
///
/// Two segments are **dropped** rather than counted, because both look like
/// travel when they are not:
///  - a gap of more than [maxGapSeconds] — the device had no fix for hours, so
///    the distance is what happened in between, not a trip it recorded;
///  - an implied speed above [maxSpeedKmh] — a single-position GPS jump, which
///    on a device that woke up in a city centre can be kilometres in seconds.
///
/// The fix itself still becomes the new starting point either way. Measuring
/// the next segment from the last *accepted* fix instead would repeat one jump
/// across every following segment.
class TrackStatsAccumulator {
  /// [pathMonth] is the Taipei month (1–12) whose path is kept as well.
  TrackStatsAccumulator({this.pathMonth});

  final int? pathMonth;

  /// The most points a [MonthPath] holds in all, which is also the limit of
  /// the renderer that draws it.
  static const int maxPathPoints = 20000;

  /// Where the path is kept, in 0.01° cells: the area the picture's map
  /// covers. A line that leaves it ends there.
  static const _pathArea = (south: 2170, north: 2660, west: 11800, east: 12240);

  final List<List<(int, int)>> _path = [];
  bool _pathOpen = false;

  /// Nothing above this speed is a vehicle; it is a jump.
  static const double maxSpeedKmh = 300;

  /// A longer silence means the fixes are not consecutive events in a trip.
  static const int maxGapSeconds = 6 * 60 * 60;

  /// 0.01° is about 1.1 km north–south and 1.0 km east–west at Taiwan's
  /// latitude — the grid cell the "distinct places" count uses, in the same
  /// ten-thousandth units the track stores.
  static const double _cellE4 = 100;

  int _fixCount = 0;
  double _totalKm = 0;

  int? _lastSeconds;
  double? _lastLat;
  double? _lastLng;

  /// The cell the last fix fell in, so the time until the next fix can be
  /// credited to where the user actually was.
  int? _lastCell;

  final Set<(int, int)> _cells = {};
  final Map<int, double> _monthKm = {};
  int? _firstMonth;

  /// Seconds attributed to each 0.01° cell (`_cellKey`), and the part of them
  /// that fell between midnight and 06:00 Taipei.
  final Map<int, int> _dwellSeconds = {};
  final Map<int, int> _nightSeconds = {};

  /// Seconds per cell: how long the device sat in it.
  ///
  /// A sibling of [build]'s summary rather than part of it, because it is a
  /// different question (where did the year happen, not how far did it go) and
  /// the place card needs the per-cell numbers, not an aggregate. Both come
  /// from the same scan — there is one walk of the file per review.
  Map<int, int> get dwellByCell => _dwellSeconds;

  /// The night-time share of [dwellByCell], same keys.
  Map<int, int> get nightByCell => _nightSeconds;

  /// The 0.01° cell a fix falls in, as an int that survives an isolate
  /// hand-off and can key a map: `latIndex * 100000 + lngIndex`.
  ///
  /// 100000 is wider than the lng index can ever be (18000 at 180°), so the
  /// pairing is exact, and staying with `int` rather than a record keeps the
  /// map cheap to send out of the isolate.
  static int cellKey(int latE4, int lngE4) =>
      (latE4 / _cellE4).round() * 100000 + (lngE4 / _cellE4).round();

  /// The centre of the cell [cellKey] names, in degrees.
  ///
  /// [cellKey] rounds, so cell `i` spans `(i ± 0.5) × 0.01°` and its centre is
  /// the index itself. Adding half a cell here (as floor-binning would need)
  /// put every centre ~500 m off, which resolved border cells to the
  /// neighbouring township and coastal ones to the sea.
  static (double, double) cellCentre(int cell) {
    final latIndex = cell ~/ 100000;
    final lngIndex = cell - latIndex * 100000;
    return (latIndex * 0.01, lngIndex * 0.01);
  }

  double? _north, _south, _east, _west;
  double? _northLng, _southLng, _eastLat, _westLat;

  /// Folds in one fix, in the units [LocationTrack.scan] hands out: Unix
  /// seconds and ten-thousandths of a degree.
  void add(int seconds, int latE4, int lngE4) {
    final lat = latE4 / 10000;
    final lng = lngE4 / 10000;
    _fixCount++;
    final cell = cellKey(latE4, lngE4);
    final gridCell = ((latE4 / _cellE4).round(), (lngE4 / _cellE4).round());
    _cells.add(gridCell);
    final month = _taipeiMonth(seconds);
    var continues = false;
    _extend(lat, lng);

    final lastSeconds = _lastSeconds;
    if (lastSeconds != null) {
      final gap = seconds - lastSeconds;

      // Dwell is time, not movement: it is credited to where the *earlier* fix
      // was, capped at [maxGapSeconds] so a phone left in a drawer for a week
      // does not report a week in one township. Deliberately not gated on the
      // GPS-jump test below — a jump says the distance is wrong, not that the
      // person was not standing there.
      if (gap > 0) {
        final capped = gap > maxGapSeconds ? maxGapSeconds : gap;
        final lastCell = _lastCell!;
        _dwellSeconds[lastCell] = (_dwellSeconds[lastCell] ?? 0) + capped;
        if (_isNight(lastSeconds)) {
          _nightSeconds[lastCell] = (_nightSeconds[lastCell] ?? 0) + capped;
        }
      }

      final km = haversineKm(_lastLat!, _lastLng!, lat, lng);
      if (_isPlausible(gap, km)) {
        continues = true;
        _totalKm += km;
        _monthKm[month] = (_monthKm[month] ?? 0) + km;
      }
    }

    if (month == pathMonth) _extendPath(gridCell, continues: continues);

    _firstMonth ??= month;
    _lastSeconds = seconds;
    _lastLat = lat;
    _lastLng = lng;
    _lastCell = cell;
  }

  /// The summary, or null when no fix was added — the card's "no track yet"
  /// state rather than a zero-kilometre year.
  TrackSummary? build() {
    if (_fixCount == 0) return null;

    var busiestMonth = _firstMonth ?? 1;
    var busiestKm = -1.0;
    _monthKm.forEach((month, km) {
      if (km > busiestKm) {
        busiestKm = km;
        busiestMonth = month;
      }
    });

    return TrackSummary(
      totalKm: _totalKm,
      distinctPlaces: _cells.length,
      fixCount: _fixCount,
      busiestMonth: busiestMonth,
      lastMonth: _buildPath(),
      northernmost: _north == null
          ? null
          : TrackPoint(latitude: _north!, longitude: _northLng!),
      southernmost: _south == null
          ? null
          : TrackPoint(latitude: _south!, longitude: _southLng!),
      easternmost: _east == null
          ? null
          : TrackPoint(latitude: _eastLat!, longitude: _east!),
      westernmost: _west == null
          ? null
          : TrackPoint(latitude: _westLat!, longitude: _west!),
    );
  }

  /// Adds [cell] to the month's path. A fix that does not continue from the
  /// one before it — a long silence, a GPS jump — starts a new line, so the
  /// picture never shows a straight line nobody travelled.
  void _extendPath((int, int) cell, {required bool continues}) {
    final (lat, lng) = cell;
    if (lat < _pathArea.south ||
        lat > _pathArea.north ||
        lng < _pathArea.west ||
        lng > _pathArea.east) {
      _pathOpen = false;
      return;
    }
    // Standing still has no speed to be implausible, so a fix in the same cell
    // never breaks a line; two fixes with one timestamp do not either.
    if (!_pathOpen || (!continues && _path.last.last != cell)) _path.add([]);
    _pathOpen = true;
    final line = _path.last;
    if (line.isEmpty || line.last != cell) line.add(cell);
  }

  MonthPath? _buildPath() {
    // One cell is a place, not a movement. The cap on lines leaves every one
    // of them its two ends.
    final lines = _path
        .where((line) => line.length > 1)
        .take(maxPathPoints ~/ 2)
        .toList();
    if (lines.isEmpty) return null;
    final points = lines.fold(0, (sum, line) => sum + line.length);
    // Thinned lines keep both ends on top of every [step]th cell between them.
    final room = maxPathPoints - 2 * lines.length;
    final step = points <= maxPathPoints
        ? 1
        : room == 0
        ? points
        : (points / room).ceil();
    TrackPoint point((int, int) cell) =>
        TrackPoint(latitude: cell.$1 / 100, longitude: cell.$2 / 100);
    return MonthPath(
      month: pathMonth!,
      km: _monthKm[pathMonth] ?? 0,
      segments: [
        for (final line in lines)
          [
            for (var i = 0; i < line.length - 1; i += step) point(line[i]),
            point(line.last),
          ],
      ],
    );
  }

  /// Whether [seconds] falls in the small hours of the Taipei day: 00:00–06:00.
  /// The window the place card calls "slept here".
  static bool _isNight(int seconds) {
    final taipei = DateTime.fromMillisecondsSinceEpoch(
      seconds * 1000,
      isUtc: true,
    ).add(const Duration(hours: 8));
    return taipei.hour < 6;
  }

  static bool _isPlausible(int gapSeconds, double km) {
    if (gapSeconds <= 0) return false;
    if (gapSeconds > maxGapSeconds) return false;
    final hours = gapSeconds / 3600;
    return km / hours <= maxSpeedKmh;
  }

  /// The Taipei month [seconds] falls in — the review is a Taipei calendar, so
  /// a fix just after midnight on the 1st belongs to the month that started.
  static int _taipeiMonth(int seconds) {
    final taipei = DateTime.fromMillisecondsSinceEpoch(
      seconds * 1000,
      isUtc: true,
    ).add(const Duration(hours: 8));
    return taipei.month;
  }

  void _extend(double lat, double lng) {
    if (_north == null || lat > _north!) {
      _north = lat;
      _northLng = lng;
    }
    if (_south == null || lat < _south!) {
      _south = lat;
      _southLng = lng;
    }
    if (_east == null || lng > _east!) {
      _east = lng;
      _eastLat = lat;
    }
    if (_west == null || lng < _west!) {
      _west = lng;
      _westLat = lat;
    }
  }
}
