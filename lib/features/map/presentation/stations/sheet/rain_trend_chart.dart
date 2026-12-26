/// A station's rain trend: one bar per reading, the running total drawn over
/// the bars, and the card a touch on a bar opens.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/map/presentation/stations/sheet/rain_running_totals.dart';
import 'package:dpip/features/map/presentation/stations/sheet/trend_axes.dart';
import 'package:dpip/features/map/presentation/stations/sheet/trend_axis_titles.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

/// The rain of [axes] as bars in [barColor], with the 累計 curve over them and
/// its legend above.
Widget buildRainTrendChart({
  required TrendAxes axes,
  required Color barColor,
  required String unit,
  required ThemeData theme,
  required AppLocalizations l10n,
}) {
  final spots = axes.spots;
  // Slot-based thin rods (bar width is a pixel width — the dense 10-min
  // rain series stays readable as thin rods), but on a linear time x-axis
  // so the 累計 line overlaid above lands on the same seconds.
  final barWidth = spots.length > 100
      ? 1.5
      : spots.length > 48
      ? 2.5
      : spots.length > 24
      ? 4.0
      : 6.0;
  final groups = [
    for (var i = 0; i < spots.length; i++)
      BarChartGroupData(
        x: spots[i].x.toInt(),
        barRods: [
          BarChartRodData(
            toY: spots[i].y,
            width: barWidth,
            color: barColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
          ),
        ],
      ),
  ];
  // Running total (mm) at each bar — the overlaid 累計 curve, and the extra
  // line in the bar tooltip. Each hour of rain counted once; see
  // [rainRunningTotals].
  final cumulative = rainRunningTotals(spots);
  final cumulativeColor = theme.colorScheme.tertiary;
  final cumulativeMax = cumulative.isEmpty ? 0.0 : cumulative.last;

  // The 累計 legend sits above the plot — the curve's endpoint would
  // otherwise need a touch to read. The plot is the bars plus the line.
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _cumulativeLegend(
        total: cumulativeMax,
        color: cumulativeColor,
        theme: theme,
        l10n: l10n,
      ),
      Expanded(
        // BarChart has no linear x-axis — `BarChartData.minX/maxX` are
        // hardcoded to 0/1 and bars are laid out on pixel slots, so the
        // cumulative line must reproduce those slots (not sample time) to
        // sit on each bar. The canvas width drops the title reservations,
        // matching fl_chart's own `calculateGroupsX`.
        child: LayoutBuilder(
          builder: (context, constraints) {
            // BarChart's canvas drops the left Y-axis reservation
            // (44 px — fl_chart's totalReservedSize; hidden sides reserve
            // nothing because showSideTitles needs showTitles), so the
            // cumulative line measures the same canvas width.
            final plotWidth = constraints.maxWidth - trendYAxisReserved;
            return Stack(
              children: [
                _rainBars(
                  axes: axes,
                  groups: groups,
                  cumulative: cumulative,
                  barColor: barColor,
                  cumulativeColor: cumulativeColor,
                  unit: unit,
                  theme: theme,
                  l10n: l10n,
                ),
                // The 累計 line: same axis domain and widget size as the bars, so its
                // linear pixel mapping lands on the bar slots. Its own scale runs
                // 0 → total across the plot height (the running total is unrelated to
                // per-interval mm, so the line isn't comparable bar-by-bar). Touch is
                // disabled — the bar tooltip already reports the cumulative.
                Positioned.fill(
                  child: IgnorePointer(
                    child: _cumulativeLine(
                      axes: axes,
                      cumulative: cumulative,
                      barWidth: barWidth,
                      plotWidth: plotWidth,
                      color: cumulativeColor,
                      dotStroke: theme.colorScheme.surface,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ],
  );
}

/// The 累計 key: a dash of the curve's colour and the series' whole [total].
Widget _cumulativeLegend({
  required double total,
  required Color color,
  required ThemeData theme,
  required AppLocalizations l10n,
}) => Padding(
  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
  child: Row(
    children: [
      Container(
        width: 18,
        height: 2.5,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(1.5),
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      Text(
        l10n.trendCumulativeTotal(total.toStringAsFixed(1)),
        style: theme.textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ],
  ),
);

/// The bars, with the axes both charts share and the touch card.
Widget _rainBars({
  required TrendAxes axes,
  required List<BarChartGroupData> groups,
  required List<double> cumulative,
  required Color barColor,
  required Color cumulativeColor,
  required String unit,
  required ThemeData theme,
  required AppLocalizations l10n,
}) {
  final colors = theme.colorScheme;
  return BarChart(
    BarChartData(
      minY: axes.minY,
      maxY: axes.maxY,
      alignment: BarChartAlignment.spaceBetween,
      groupsSpace: 0,
      barGroups: groups,
      gridData: FlGridData(
        drawVerticalLine: false,
        horizontalInterval: axes.yInterval,
        getDrawingHorizontalLine: (_) => FlLine(
          color: colors.outlineVariant.withValues(alpha: 0.4),
          strokeWidth: 1,
        ),
      ),
      borderData: FlBorderData(show: false),
      titlesData: trendAxisTitles(axes: axes, theme: theme, l10n: l10n),
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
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
          getTooltipItem: (group, groupIndex, rod, rodIndex) {
            final inRange = groupIndex >= 0 && groupIndex < axes.spots.length;
            return rainBarTooltipItem(
              value: rod.toY,
              x: inRange ? axes.spots[groupIndex].x : 0.0,
              runningTotal: inRange ? cumulative[groupIndex] : null,
              range: axes.range,
              unit: unit,
              l10n: l10n,
              valueColor: barColor,
              totalColor: cumulativeColor,
              colors: colors,
              textTheme: theme.textTheme,
            );
          },
        ),
      ),
    ),
    duration: Duration.zero,
  );
}

/// The running total of each bar as a curve over a canvas [plotWidth] wide.
Widget _cumulativeLine({
  required TrendAxes axes,
  required List<double> cumulative,
  required double barWidth,
  required double plotWidth,
  required Color color,
  required Color dotStroke,
}) {
  final spots = axes.spots;
  final cumulativeMax = cumulative.isEmpty ? 0.0 : cumulative.last;
  return LineChart(
    LineChartData(
      // Same pixel domain as the bar chart's canvas: x is a
      // bar-slot centre, so the line lands on the bars.
      minX: 0,
      maxX: plotWidth,
      minY: 0,
      maxY: cumulativeMax <= 0 ? 1 : cumulativeMax,
      lineBarsData: [
        LineChartBarData(
          spots: [
            for (var i = 0; i < spots.length; i++)
              FlSpot(
                barSlotCenterX(i, spots.length, barWidth, plotWidth),
                cumulative[i],
              ),
          ],
          isCurved: true,
          preventCurveOverShooting: true,
          color: color,
          barWidth: 2,
          isStrokeCapRound: true,
          isStrokeJoinRound: true,
          dotData: FlDotData(
            checkToShowDot: (spot, bar) => spot == bar.spots.last,
            getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
              radius: 3.5,
              color: color,
              strokeColor: dotStroke,
              strokeWidth: 1.5,
            ),
          ),
          belowBarData: BarAreaData(
            show: true,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: 0.14),
                color.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ],
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      // Reserve the same title space as the bar chart so both
      // canvases — and every bar slot — line up. Ticks are
      // blank: the bar chart owns the axes.
      titlesData: FlTitlesData(
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: trendYAxisReserved,
            getTitlesWidget: (_, _) => const SizedBox.shrink(),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: trendXAxisReserved(axes),
            getTitlesWidget: (_, _) => const SizedBox.shrink(),
          ),
        ),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
      ),
      lineTouchData: const LineTouchData(enabled: false),
    ),
    duration: Duration.zero,
  );
}

/// fl_chart's `BarChartAlignment.spaceBetween` bar-slot centre, relative to the
/// bar chart's canvas width [plotWidth] (full width minus title reservations).
/// BarChart positions bars by pixel slots, not by their x value, so the
/// cumulative line reproduces the same slots instead of using sample time —
/// with a gap in the samples (a null hour) time and slots would diverge.
/// Public so a test can pin it to fl_chart's own `calculateGroupsX`.
double barSlotCenterX(int index, int count, double barWidth, double plotWidth) {
  if (count <= 1) return barWidth / 2;
  final eachSpace = (plotWidth - count * barWidth) / (count - 1);
  return barWidth / 2 + index * (barWidth + eachSpace);
}

/// A rain bar's tooltip: its value, which hour of rain that is, the running
/// total there ([rainRunningTotals]; null leaves the line out), and its time.
///
/// Every bar is the rain of the hour before its reading, so the tooltip has to
/// say which hour. A 24-hour bar is a 10-minute reading: its time is given to
/// the minute, and the rain is that of the hour up to it. A 7-day bar is the
/// server's hourly value, the last 10-minute reading of the clock hour it is
/// drawn at — about 13:50–14:50 for 14:00, not 13:00–14:00 — and the series
/// carries only the hour, so it says so instead of naming a minute it does not
/// have. Times are Taipei wall clock, as on the axis.
@visibleForTesting
BarTooltipItem rainBarTooltipItem({
  required double value,
  required double x,
  required double? runningTotal,
  required String range,
  required String unit,
  required AppLocalizations l10n,
  required Color valueColor,
  required Color totalColor,
  required ColorScheme colors,
  required TextTheme textTheme,
}) {
  final t = AppTime.taipei(
    DateTime.fromMillisecondsSinceEpoch(x.toInt() * 1000, isUtc: true),
  );
  final hourly = range == '7d';
  final meta = textTheme.labelSmall?.copyWith(
    color: colors.onSurfaceVariant,
    height: 1.4,
  );
  return BarTooltipItem(
    '${value.toStringAsFixed(1)} $unit',
    textTheme.titleSmall!.copyWith(
      color: valueColor,
      fontWeight: FontWeight.w600,
      height: 1.2,
    ),
    textAlign: TextAlign.start,
    children: [
      TextSpan(
        text:
            '\n${hourly ? l10n.trendRainHourLastReading : l10n.trendRainPastHour}',
        style: meta,
      ),
      if (runningTotal != null)
        TextSpan(
          text:
              '\n${l10n.trendCumulativeTotal(runningTotal.toStringAsFixed(1))}',
          style: textTheme.labelSmall?.copyWith(
            color: totalColor,
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
        ),
      TextSpan(
        text: hourly
            ? '\n${trendMonthDay.format(t)} ${l10n.chartHourLabel(t.hour)}'
            : '\n${clockFormat.format(t)}',
        style: meta,
      ),
    ],
  );
}
