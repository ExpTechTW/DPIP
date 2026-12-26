/// The scaffold every history chart of the radio panel is built from: a legend
/// whose entries carry the current reading, a line of small stats, and a
/// touch-enabled line chart on a recessive grid.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/core/meshtastic/data/mesh_store.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/models/series_runs.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

/// One line series in the shared style: thin, softly curved, optional
/// gradient fill fading to nothing so stacked fills never turn to mud.
///
/// Returns **one bar per continuous run** of readings — see [splitSeriesRuns]
/// for what counts as continuous. Runs of a single point are dropped (there is
/// no line in one point).
///
/// Breaking on a missing *value* alone was not enough: the recorder writes a
/// row only when there is something to record, so an hours-long outage leaves
/// no rows at all and the two halves of the day sit adjacent in the list with
/// nothing null between them. The split is therefore on **time** as well.
List<LineChartBarData> meshChartLine(
  List<MeshMetricSample> points,
  double? Function(MeshMetricSample) value,
  Color color, {
  bool filled = false,
}) {
  final gradient = filled
      ? LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.22),
            color.withValues(alpha: 0.02),
          ],
        )
      : null;
  LineChartBarData bar(List<FlSpot> spots) => LineChartBarData(
    spots: spots,
    color: color,
    barWidth: 2,
    isCurved: true,
    curveSmoothness: 0.2,
    preventCurveOverShooting: true,
    dotData: const FlDotData(show: false),
    belowBarData: BarAreaData(show: filled, gradient: gradient),
  );

  final runs = splitSeriesRuns<double>([
    for (final sample in points) (sample.at, value(sample)),
  ]);
  return [
    for (final run in runs)
      if (run.length >= 2)
        bar([
          for (final (at, v) in run)
            FlSpot(at.millisecondsSinceEpoch.toDouble(), v!),
        ]),
  ];
}

/// The shared chart shell: legend, stats line, and a touch-enabled line chart
/// with the day's bounds and midpoint on the time axis.
class MeshChart extends StatelessWidget {
  const MeshChart({
    super.key,
    required this.legend,
    required this.stats,
    required this.minY,
    required this.maxY,
    required this.leftLabel,
    required this.first,
    required this.last,
    required this.series,
    required this.tooltipUnit,
    this.caption = '',
  });

  final List<Widget> legend;

  /// `(label, value)` analysis readouts under the legend; empty hides the row.
  final List<(String, String)> stats;

  final double minY;
  final double maxY;
  final String Function(double) leftLabel;
  final DateTime first;
  final DateTime last;
  final List<LineChartBarData> series;

  /// Appended to tooltip values ('%' or '').
  final String tooltipUnit;

  /// One sentence under the chart saying what the shape means, for readings
  /// whose number is only legible to someone who already knows the mechanics.
  /// Empty hides the line.
  final String caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final firstMs = first.millisecondsSinceEpoch.toDouble();
    final lastMs = last.millisecondsSinceEpoch.toDouble();
    final span = (lastMs - firstMs).clamp(1.0, double.infinity);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.xs,
          ),
          child: Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.xs,
            children: legend,
          ),
        ),
        if (stats.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Wrap(
              spacing: AppSpacing.lg,
              children: [
                for (final (label, value) in stats)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$label ',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        TextSpan(
                          text: value,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          )
        else
          const SizedBox(height: AppSpacing.xs),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: SizedBox(
            height: 132,
            child: LineChart(
              LineChartData(
                minX: firstMs,
                maxX: lastMs,
                minY: minY,
                maxY: maxY,
                clipData: const FlClipData.all(),
                lineTouchData: LineTouchData(
                  // Touch to read a moment: the tooltip names each series'
                  // value at the pressed time. Hit area wider than the line.
                  touchSpotThreshold: 24,
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) =>
                        theme.colorScheme.surfaceContainerHighest,
                    tooltipBorderRadius: AppRadius.small,
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItems: (spots) => [
                      for (final (i, spot) in spots.indexed)
                        LineTooltipItem(
                          i == 0
                              ? '${_clock(spot.x)}\n'
                                    '${_value(spot.y)}$tooltipUnit'
                              : '${_value(spot.y)}$tooltipUnit',
                          theme.textTheme.labelSmall!.copyWith(
                            color: spot.bar.color,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: (maxY - minY) / 2,
                  getDrawingHorizontalLine: (_) => FlLine(
                    // Recessive: the grid orients, it doesn't compete.
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.4,
                    ),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 34,
                      interval: (maxY - minY) / 2,
                      getTitlesWidget: (value, meta) => Text(
                        leftLabel(value),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 20,
                      // Quarters, so the three interior ticks are the ones
                      // that get drawn. A label is centred on its value, so a
                      // tick sitting exactly on `minX` has half of itself
                      // outside the plot — it collided with the y-axis labels
                      // on the left and was clipped on the right. Skipping the
                      // bounds costs nothing: the window is chosen by the
                      // reader, so its ends are already known.
                      interval: span / 4,
                      getTitlesWidget: (value, meta) {
                        final edge = span / 100;
                        if (value <= firstMs + edge || value >= lastMs - edge) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            _clock(value),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineBarsData: series,
              ),
            ),
          ),
        ),
        if (caption.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Text(
              caption,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  static String _clock(double millis) =>
      clockFormat.format(DateTime.fromMillisecondsSinceEpoch(millis.round()));

  static String _value(double value) => value == value.roundToDouble()
      ? '${value.round()}'
      : value.toStringAsFixed(1);
}

/// The consistent empty state: not enough samples for a line yet.
class MeshChartEmpty extends StatelessWidget {
  const MeshChartEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Text(
        AppLocalizations.of(context).meshtasticNoHistory,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// A legend entry that also carries the latest reading — identity never rests
/// on colour alone, and the number people actually want is the current one.
class MeshChartLegendEntry extends StatelessWidget {
  const MeshChartLegendEntry({
    super.key,
    required this.color,
    required this.label,
    required this.text,
  });

  final Color color;
  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          // Text wears text tokens; the swatch beside it carries identity.
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          text,
          style: theme.textTheme.labelMedium?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
