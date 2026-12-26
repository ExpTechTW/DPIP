/// The tick labels of a station's trend chart, shared by the line and the bar
/// chart so both reserve the same margins.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/core/geo/geo_math.dart';
import 'package:dpip/features/map/presentation/stations/sheet/trend_axes.dart';
import 'package:dpip/features/map/presentation/wind/wind_speed.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

/// fl_chart reserves a shown side's `reservedSize` as canvas margin
/// (`AxisTitles.totalReservedSize` — `showSideTitles` needs `showTitles`, and
/// `showAxisTitles` needs an `axisNameWidget`, neither of which we use). The
/// rain bar chart shows the Y-axis ([trendYAxisReserved]) and the bottom
/// clock; hidden sides reserve nothing. The cumulative line overlaid on the
/// bars must reserve the same so the two canvases — and therefore every bar
/// slot — line up pixel-for-pixel.
const double trendYAxisReserved = 44;

/// The height reserved under the plot for the time labels of [axes].
double trendXAxisReserved(TrendAxes axes) =>
    // Bottom axis: wind needs a second row for arrows above the clock labels.
    axes.isWind ? 40.0 : 22.0;

/// The value labels on the left and the clock labels below — for wind, each
/// clock label sits under an arrow of the wind at that time.
FlTitlesData trendAxisTitles({
  required TrendAxes axes,
  required ThemeData theme,
  required AppLocalizations l10n,
}) {
  final colors = theme.colorScheme;
  return FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        interval: axes.yInterval,
        // Wide enough for "1007.5" without soft-wrapping mid-number. Shared
        // with the cumulative line so both charts reserve the same gutter.
        reservedSize: trendYAxisReserved,
        getTitlesWidget: (value, meta) {
          if (value <= axes.minY || value >= axes.maxY) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: Text(
              _axisLabel(value, axes.yInterval),
              textAlign: TextAlign.right,
              softWrap: false,
              maxLines: 1,
              overflow: TextOverflow.visible,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          );
        },
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: trendXAxisReserved(axes),
        interval: axes.labelStep,
        getTitlesWidget: (value, meta) {
          if (value < axes.minX - 1 ||
              value > axes.maxX + 1 ||
              !axes.onLabelStep(value)) {
            return const SizedBox.shrink();
          }
          final time = Text(
            axes.timeLabel(value, l10n),
            softWrap: false,
            maxLines: 1,
            overflow: TextOverflow.visible,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );
          // fl_chart sizes each title to the tick slot; without
          // UnconstrainedBox, "20時" wraps to 20 / 時.
          if (!axes.isWind) {
            return SideTitleWidget(
              meta: meta,
              space: AppSpacing.xs,
              child: UnconstrainedBox(child: time),
            );
          }
          final from = axes.nearestDirection(value);
          final speed = axes.nearestSpeed(value);
          final Widget arrow;
          if (from != null && speed != null) {
            arrow = Transform.rotate(
              angle: degToRad(from + 180),
              child: WindArrowIcon(size: 12, color: windSpeedColor(speed)),
            );
          } else {
            // Matches the arrow box height (glyph + outline) so the clock
            // labels stay aligned whether or not this tick has an arrow.
            arrow = const SizedBox(height: 16);
          }
          return SideTitleWidget(
            meta: meta,
            space: 2,
            child: UnconstrainedBox(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [arrow, const SizedBox(height: 2), time],
              ),
            ),
          );
        },
      ),
    ),
  );
}

/// An axis value printed with just enough decimals for its [step], so a 0.5
/// step doesn't collapse to two identical labels. Trailing `.0` is dropped so
/// "1007.0" stays "1007" and fits the left gutter.
String _axisLabel(double value, double step) {
  if (step >= 1) return value.toStringAsFixed(0);
  return trimTrailingZero(value);
}
