/// The station sheet's trend chart: picks the plot that suits the series, or
/// says that there is nothing to plot.
library;

import 'package:dpip/features/map/presentation/stations/sheet/line_trend_chart.dart';
import 'package:dpip/features/map/presentation/stations/sheet/rain_trend_chart.dart';
import 'package:dpip/features/map/presentation/stations/sheet/station_sheet_source.dart';
import 'package:dpip/features/map/presentation/stations/sheet/trend_axes.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The fl_chart plot of a [TrendSeries] over [range].
///
/// Default is a curved line. Rain uses [bars]. Wind series keep direction
/// **off** the curve: each bottom-axis tick is `arrow` over `time` (X-axis →
/// direction → clock), matching the map's blow-toward convention. Tooltip still
/// carries the exact ° reading.
class StationTrendChart extends StatelessWidget {
  const StationTrendChart({
    super.key,
    required this.series,
    required this.range,
    required this.unit,
    this.accent,
    this.fixedMinY,
    this.fixedMaxY,
    this.bars = false,
  });

  final TrendSeries series;
  final String range;
  final String unit;

  /// Station's map colour — tints the curve / bars so the sheet matches the
  /// tapped dot.
  final Color? accent;

  /// When set, pins the Y axis (humidity 0–100, wind/rain floor 0, …).
  final double? fixedMinY;
  final double? fixedMaxY;

  /// Rainfall uses bars (with a cumulative line overlaid); everything else
  /// uses a line.
  final bool bars;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final lineColor = accent ?? colors.primary;

    final (:spots, :sampleAt) = trendSpots(series);
    if (spots.isEmpty || (!bars && spots.length < 2)) {
      return Center(
        child: Text(
          l10n.trendNoData,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      );
    }

    final axes = TrendAxes.fit(
      series: series,
      range: range,
      spots: spots,
      sampleAt: sampleAt,
      fixedMinY: fixedMinY,
      fixedMaxY: fixedMaxY,
    );
    return bars
        ? buildRainTrendChart(
            axes: axes,
            barColor: lineColor,
            unit: unit,
            theme: theme,
            l10n: l10n,
          )
        : buildLineTrendChart(
            axes: axes,
            lineColor: lineColor,
            unit: unit,
            theme: theme,
            l10n: l10n,
          );
  }
}
