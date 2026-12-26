/// The axes of a station's trend chart: which readings are plotted, the span
/// of both axes, and where their ticks land.
library;

import 'dart:math' as math;

import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/map/presentation/stations/sheet/station_sheet_source.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

/// The 7-day axis date. One instance: fl_chart asks `getTitlesWidget` for
/// every tick on every layout, and each ask re-parsed this pattern into a
/// fresh formatter. Numeric-only, so no locale symbol data is needed — the
/// same reasoning as the timeline's `HH:mm` / `yyyy/MM/dd` statics.
final DateFormat trendMonthDay = DateFormat('M/d');

const double _hourSec = 3600;

/// The readings of [series] as chart points, gaps skipped.
///
/// `sampleAt` maps a spot's index to its sample's index in the series' times,
/// values and directions.
({List<FlSpot> spots, List<int> sampleAt}) trendSpots(TrendSeries series) {
  final spots = <FlSpot>[];
  final sampleAt = <int>[];
  final count = math.min(series.times.length, series.values.length);
  for (var i = 0; i < count; i++) {
    final value = series.values[i];
    if (value == null) continue;
    sampleAt.add(i);
    spots.add(FlSpot(series.times[i].toDouble(), value));
  }
  return (spots: spots, sampleAt: sampleAt);
}

/// The two axes of one trend chart, fitted to its readings once per build and
/// shared by the line chart, the bar chart and their tick labels.
class TrendAxes {
  const TrendAxes._({
    required this.series,
    required this.range,
    required this.spots,
    required this.sampleAt,
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
    required this.labelStep,
    required this.gridStep,
    required this.yInterval,
    required this._labelAnchor,
  });

  /// Fits the axes to [spots] and [sampleAt] — the [trendSpots] of [series],
  /// not empty. [fixedMinY] / [fixedMaxY] pin a bound of the value axis.
  factory TrendAxes.fit({
    required TrendSeries series,
    required String range,
    required List<FlSpot> spots,
    required List<int> sampleAt,
    double? fixedMinY,
    double? fixedMaxY,
  }) {
    // Hourly feed → snap labels onto a clock-friendly step (1/2/3/4/6… h).
    // Compact "{hour}時" ticks fit denser than "HH:00"; wind arrows need a
    // little more room. Grid stays finer than labels when the step is small.
    final isWind = series.directions != null;
    final spanSec = (spots.last.x - spots.first.x).abs();
    final labelStep = niceTimeLabelStepSec(
      spanSec,
      targetTicks: range == '7d' ? 8 : (isWind ? 8 : 12),
    );
    final gridStep = labelStep <= 4 * _hourSec ? _hourSec : labelStep / 2;
    // Domain = first→last sample so the curve spans the plot (no empty gutters
    // from snapping minX/maxX out past the data onto clock labels).
    final minX = spots.first.x;
    final maxX = spots.last.x == minX ? minX + labelStep : spots.last.x;

    var dataMinY = spots.first.y, dataMaxY = spots.first.y;
    for (final s in spots) {
      if (s.y < dataMinY) dataMinY = s.y;
      if (s.y > dataMaxY) dataMaxY = s.y;
    }
    // Round the value axis onto a "nice" step and snap the bounds to it, so the
    // ticks land on 30 / 32 / 34 rather than wherever the data happened to stop.
    final axisLo = fixedMinY ?? dataMinY;
    final axisHi = fixedMaxY ?? dataMaxY;
    final yInterval = niceAxisStep((axisHi - axisLo).abs(), 8);
    final headroom = yInterval / 2;
    final minY =
        fixedMinY ??
        ((dataMinY - headroom) / yInterval).floorToDouble() * yInterval;
    var maxY =
        fixedMaxY ??
        ((dataMaxY + headroom) / yInterval).ceilToDouble() * yInterval;
    if (maxY <= minY) maxY = minY + yInterval;

    return TrendAxes._(
      series: series,
      range: range,
      spots: spots,
      sampleAt: sampleAt,
      minX: minX,
      maxX: maxX,
      minY: minY,
      maxY: maxY,
      labelStep: labelStep,
      gridStep: gridStep,
      yInterval: yInterval,
      // Label grid still snaps to clock hours; anchor independently of minX.
      labelAnchor: _floorToStep(spots.first.x, labelStep),
    );
  }

  final TrendSeries series;

  /// `24h` | `7d`.
  final String range;

  /// The plotted readings, in time order.
  final List<FlSpot> spots;

  /// Spot index → sample index into the series' lists (gaps skipped).
  final List<int> sampleAt;

  /// The time axis, in Unix seconds.
  final double minX;
  final double maxX;

  final double minY;
  final double maxY;

  /// Seconds between two time labels, and between two vertical grid lines.
  final double labelStep;
  final double gridStep;

  /// The value axis' tick step.
  final double yInterval;

  final double _labelAnchor;

  /// Whether the series carries wind directions.
  bool get isWind => series.directions != null;

  /// The time label at chart-x [x].
  String timeLabel(double x, AppLocalizations l10n) {
    final t = AppTime.taipei(
      DateTime.fromMillisecondsSinceEpoch(x.toInt() * 1000, isUtc: true),
    );
    final hourMark = l10n.chartHourLabel(t.hour);
    // Daily-or-wider: date only. Sub-daily 7d: date + hour. 24h: compact hour.
    if (labelStep >= 24 * _hourSec) return trendMonthDay.format(t);
    if (range == '7d') {
      return t.hour == 0
          ? trendMonthDay.format(t)
          : '${trendMonthDay.format(t)} $hourMark';
    }
    return hourMark;
  }

  /// Whether chart-x [value] is one of the labelled ticks.
  bool onLabelStep(double value) => _isOnStep(value, _labelAnchor, labelStep);

  /// Sample index (into the [series] values / directions) nearest chart-x [x] —
  /// works across the per-bucket segment bars, whose `spotIndex` is relative
  /// to each segment's own list and so can't index back into the series.
  ///
  /// Spots are ordered by time, so this is a binary search — a 7 d series is
  /// ~170 points, and this runs for every axis tick and tooltip.
  int nearestSample(double x) {
    var lo = 0, hi = spots.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (spots[mid].x < x) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    if (lo == 0) return sampleAt[0];
    if (lo == spots.length) return sampleAt[lo - 1];
    // Tie → the earlier index, matching the old scan's strict `<`.
    return (spots[lo].x - x).abs() < (x - spots[lo - 1].x).abs()
        ? sampleAt[lo]
        : sampleAt[lo - 1];
  }

  /// Nearest sample's meteorological "from" at chart-x [x] (for axis ticks).
  int? nearestDirection(double x) {
    final directions = series.directions;
    if (directions == null) return null;
    return directions[nearestSample(x)];
  }

  /// Nearest sample's wind speed at chart-x [x], or null when the series has
  /// no value there.
  double? nearestSpeed(double x) => series.values[nearestSample(x)];
}

/// Floors [x] onto a multiple of [step] (Unix-second axis helpers).
double _floorToStep(double x, double step) => (x / step).floorToDouble() * step;

/// Whether [value] sits on `origin + n·step` within 1 s (float-safe).
bool _isOnStep(double value, double origin, double step) {
  final n = ((value - origin) / step).round();
  return (value - (origin + n * step)).abs() < 1;
}

/// Clock-friendly hour steps (divide a day cleanly, then multi-day).
const _niceTimeHours = [1.0, 2.0, 3.0, 4.0, 6.0, 8.0, 12.0, 24.0, 48.0, 72.0];

/// A label interval in **seconds** for a time axis spanning [spanSec], aiming
/// for about [targetTicks] labels. Picks the smallest hour step in
/// [_niceTimeHours] that is ≥ the rough spacing — so a 24 h series with
/// target 12 lands on 2 h ticks, not every hour.
double niceTimeLabelStepSec(double spanSec, {int targetTicks = 12}) {
  if (!spanSec.isFinite || spanSec <= 0) return 3600;
  final roughHours = (spanSec / 3600) / math.max(targetTicks, 1);
  for (final hours in _niceTimeHours) {
    if (hours >= roughHours) return hours * 3600;
  }
  return _niceTimeHours.last * 3600;
}

/// A "nice" axis step (1, 2, 5 × a power of ten) that splits [span] into roughly
/// [targetTicks] intervals. Public so the tick maths is unit-testable.
///
/// Axis ticks have to sit on numbers a reader can subtract in their head: with an
/// arbitrary step the gaps between labels are unequal, and the eye reads slope
/// from spacing, so an uneven axis quietly misrepresents the curve.
double niceAxisStep(double span, int targetTicks) {
  if (!span.isFinite || span <= 0) return 1;
  final rough = span / targetTicks;
  final magnitude = math
      .pow(10, (math.log(rough) / math.ln10).floor())
      .toDouble();
  final normalised = rough / magnitude;
  final step = normalised <= 1
      ? 1.0
      : normalised <= 2
      ? 2.0
      : normalised <= 5
      ? 5.0
      : 10.0;
  return step * magnitude;
}
