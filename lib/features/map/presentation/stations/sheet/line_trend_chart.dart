/// The curve of a station's trend (temperature, humidity, pressure, wind) and
/// the card a touch on it opens.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/map/presentation/stations/sheet/station_sheet_source.dart';
import 'package:dpip/features/map/presentation/stations/sheet/trend_axes.dart';
import 'package:dpip/features/map/presentation/stations/sheet/trend_axis_titles.dart';
import 'package:dpip/features/map/presentation/wind/wind_speed.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

/// The trend of [axes] as a curve in [lineColor], or for wind in the colours
/// of the speed ramp.
Widget buildLineTrendChart({
  required TrendAxes axes,
  required Color lineColor,
  required String unit,
  required ThemeData theme,
  required AppLocalizations l10n,
}) {
  final colors = theme.colorScheme;

  /// The ramp colour at chart-x [x] — used for the tooltip, so a tooltip over
  /// a strong reading is as coloured as the curve.
  Color speedColorAt(double x) =>
      axes.isWind ? windSpeedColor(axes.nearestSpeed(x)!) : lineColor;

  // Wind: the speed curve is drawn in per-bucket runs (white → pink, the same
  // ramp as the map arrows), so crossing a threshold visibly changes colour —
  // one colour for the whole line hides how strong the wind is.
  final windSegments = axes.isWind
      ? _windSegments(axes.spots, axes.sampleAt, axes.series)
      : null;
  LineChartBarData lineBar(List<FlSpot> barSpots, Color color) {
    final isWholeSeries = identical(barSpots, axes.spots);
    final isSeriesEnd =
        windSegments != null &&
        barSpots.isNotEmpty &&
        identical(barSpots.last, axes.spots.last);
    return LineChartBarData(
      spots: barSpots,
      isCurved: true,
      preventCurveOverShooting: true,
      color: color,
      barWidth: 2.5,
      isStrokeCapRound: true,
      isStrokeJoinRound: true,
      shadow: Shadow(
        color: color.withValues(alpha: 0.28),
        blurRadius: 6,
        offset: const Offset(0, 2),
      ),
      // End marker for the whole series only — a per-segment marker would
      // dot every threshold crossing.
      dotData: FlDotData(
        checkToShowDot: (spot, bar) =>
            (isWholeSeries || isSeriesEnd) && spot == bar.spots.last,
        getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
          radius: 4.5,
          color: color,
          strokeColor: colors.surface,
          strokeWidth: 2,
        ),
      ),
      belowBarData: BarAreaData(
        show: true,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.22),
            color.withValues(alpha: 0.02),
          ],
        ),
      ),
    );
  }

  return LineChart(
    LineChartData(
      minX: axes.minX,
      maxX: axes.maxX,
      minY: axes.minY,
      maxY: axes.maxY,
      lineBarsData: [
        if (windSegments != null)
          for (final segment in windSegments)
            lineBar(segment.spots, segment.color)
        else
          lineBar(axes.spots, lineColor),
      ],
      gridData: FlGridData(
        drawVerticalLine: true,
        // Hourly grid (data cadence); labels may be every N hours.
        verticalInterval: axes.gridStep,
        horizontalInterval: axes.yInterval,
        getDrawingHorizontalLine: (_) => FlLine(
          color: colors.outlineVariant.withValues(alpha: 0.4),
          strokeWidth: 1,
        ),
        getDrawingVerticalLine: (value) {
          // Emphasise labelled hours so the fine grid doesn't compete.
          final labelled = axes.onLabelStep(value);
          return FlLine(
            color: colors.outlineVariant.withValues(
              alpha: labelled ? 0.35 : 0.14,
            ),
            strokeWidth: 1,
          );
        },
      ),
      borderData: FlBorderData(show: false),
      titlesData: trendAxisTitles(axes: axes, theme: theme, l10n: l10n),
      lineTouchData: LineTouchData(
        getTouchedSpotIndicator: (bar, indices) => [
          for (final _ in indices)
            TouchedSpotIndicatorData(
              FlLine(
                color: (bar.color ?? lineColor).withValues(alpha: 0.35),
                strokeWidth: 1,
                dashArray: const [4, 3],
              ),
              FlDotData(
                getDotPainter: (spot, percent, bar, index) =>
                    FlDotCirclePainter(
                      radius: 5,
                      color: bar.color ?? lineColor,
                      strokeColor: colors.surface,
                      strokeWidth: 2,
                    ),
              ),
            ),
        ],
        touchTooltipData: LineTouchTooltipData(
          getTooltipColor: (_) => colors.surfaceContainerHigh,
          tooltipBorderRadius: AppRadius.small,
          tooltipPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          tooltipMargin: AppSpacing.sm,
          maxContentWidth: 168,
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          tooltipBorder: BorderSide(
            color: lineColor.withValues(alpha: 0.55),
            width: 1,
          ),
          getTooltipItems: (touched) => windTooltipItems(
            touched: touched,
            unit: unit,
            timeLabel: (x) => axes.timeLabel(x, l10n),
            directionAt: axes.nearestDirection,
            accentAt: speedColorAt,
            colors: colors,
            textTheme: theme.textTheme,
          ),
        ),
      ),
    ),
    // No tween on rebuild — a mid-drag remount used to re-animate the curve
    // and read as pull-to-refresh. Data swaps still replace spots instantly.
    duration: Duration.zero,
  );
}

/// Splits [spots] into contiguous same-bucket runs of the wind ramp, so the
/// chart can draw each run in its bucket colour.
///
/// Each run after the first starts at the previous run's last spot (a shared
/// endpoint), so the curve never gaps at a threshold crossing — the shared
/// point renders in the new bucket's colour, which reads as the step happening
/// exactly there. A leading run shorter than two spots is dropped: the next
/// run already draws it (it starts at that spot), and fl_chart can't stroke a
/// one-point bar.
List<({List<FlSpot> spots, Color color})> _windSegments(
  List<FlSpot> spots,
  List<int> sampleAt,
  TrendSeries series,
) {
  final buckets = [
    for (final i in sampleAt) windSpeedBucket(series.values[i]!),
  ];
  final segments = <({List<FlSpot> spots, Color color})>[];
  var start = 0;
  while (start < spots.length) {
    final bucket = buckets[start];
    var end = start + 1;
    while (end < spots.length && buckets[end] == bucket) {
      end++;
    }
    final from = segments.isEmpty ? start : start - 1;
    final run = [for (var i = from; i < end; i++) spots[i]];
    if (run.length >= 2) {
      segments.add((spots: run, color: windBuckets[bucket].$2));
    }
    start = end;
  }
  return segments;
}

/// Builds the wind-chart tooltip items for [touched].
///
/// fl_chart hard-requires **one item per touched spot** (`drawTouchTooltip`
/// throws on a length mismatch). The wind curve is drawn as per-bucket segment
/// bars that share their boundary spots, so a single touch near a threshold
/// crossing can land on two bars at the same x — every item must be returned,
/// and the duplicates (same value, same time) render perfectly overlapping, so
/// a boundary touch still reads as a single card. Do **not** dedupe here.
@visibleForTesting
List<LineTooltipItem> windTooltipItems({
  required List<LineBarSpot> touched,
  required String unit,
  required String Function(double x) timeLabel,
  required int? Function(double x) directionAt,
  required Color Function(double x) accentAt,
  required ColorScheme colors,
  required TextTheme textTheme,
}) {
  return [
    for (final spot in touched)
      _tooltipItem(
        spot: spot,
        unit: unit,
        time: timeLabel(spot.x),
        direction: directionAt(spot.x),
        colors: colors,
        textTheme: textTheme,
        accent: accentAt(spot.x),
      ),
  ];
}

/// Chart touch tooltip: value emphasized, meta (direction / time) muted.
LineTooltipItem _tooltipItem({
  required FlSpot spot,
  required String unit,
  required String time,
  required int? direction,
  required ColorScheme colors,
  required TextTheme textTheme,
  required Color accent,
}) {
  final valueStyle = textTheme.titleSmall!.copyWith(
    color: accent,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: 0.1,
  );
  final metaStyle = textTheme.labelSmall!.copyWith(
    color: colors.onSurfaceVariant,
    height: 1.4,
  );
  return LineTooltipItem(
    '${spot.y.toStringAsFixed(1)} $unit',
    valueStyle,
    textAlign: TextAlign.start,
    children: [
      if (direction != null)
        TextSpan(
          text: '\n${_compassLabel(direction)} · $direction°',
          style: metaStyle,
        ),
      TextSpan(text: '\n$time', style: metaStyle),
    ],
  );
}

/// 8-point compass label for a meteorological "from" bearing.
String _compassLabel(int fromDegrees) {
  const labels = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
  return labels[((fromDegrees % 360) / 45).round() % 8];
}
