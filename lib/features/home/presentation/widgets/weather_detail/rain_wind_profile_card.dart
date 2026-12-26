import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/detail_card_parts.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/rain_humidity_chart_painter.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_detail_summaries.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Full width: the 24-hour rain probability and humidity profile, with the
/// rain peak, the peak wind and the feels-like range below it.
class HomeRainWindProfileCard extends StatelessWidget {
  const HomeRainWindProfileCard({
    super.key,
    required this.points,
    required this.summary,
    required this.palette,
    required this.l10n,
  });

  final List<WeatherForecastPoint> points;
  final HomeForecastSummary summary;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tickIndices = {
      0,
      points.length ~/ 4,
      points.length ~/ 2,
      (points.length * 3) ~/ 4,
      points.length - 1,
    }.toList()..sort();

    return HomeBentoCard(
      palette: palette,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeCardTitleRow(
            icon: Icons.umbrella_outlined,
            title: l10n.homeDetailRainChance,
            palette: palette,
            trailing: Text(
              l10n.homeDetailRainSummary(
                summary.maxPop.toString(),
                summary.avgHumidity.toString(),
              ),
              textAlign: TextAlign.end,
              style: theme.textTheme.labelSmall?.copyWith(
                color: palette.secondary,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          // The chart draws two series on one box — rain chance as bars,
          // humidity as the line — and without a key the line read as rain.
          // A Wrap, so a narrow phone at a large text step folds the key onto
          // a second line instead of running it off the card.
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              _ChartLegendItem(
                swatch: _LegendSwatch.bar,
                color: palette.accent,
                label: l10n.homeDetailRainChance,
                palette: palette,
              ),
              _ChartLegendItem(
                swatch: _LegendSwatch.line,
                color: palette.foreground.withValues(alpha: 0.72),
                label: l10n.weatherHumidity,
                palette: palette,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 68,
            child: CustomPaint(
              painter: HomeRainHumidityChartPainter(
                points: points,
                accent: palette.accent,
                lineColor: palette.foreground.withValues(alpha: 0.72),
                gridColor: palette.divider,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final idx in tickIndices)
                Flexible(
                  child: Text(
                    points[idx].time,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: palette.secondary,
                      fontSize: 10,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
          HomeHairline(color: palette.divider),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs + 2,
            children: [
              // Each chip says what its number is: bare, "20% (00:00)" read as
              // a second copy of the title row and "17°–23°" as the air
              // temperature, when they are the rain peak's hour and the
              // feels-like range.
              HomeCompactStatChip(
                icon: Icons.water_drop_outlined,
                label: l10n.homeDetailRainPeakTime(summary.peakPopTime),
                palette: palette,
              ),
              HomeCompactStatChip(
                icon: Icons.air_outlined,
                label: l10n.homeDetailPeakWind(
                  '${l10n.homeForecastWind(summary.peakWind.direction, summary.peakWind.beaufort.toString())} · ${summary.peakWind.speed.toStringAsFixed(1)} m/s',
                ),
                palette: palette,
              ),
              HomeCompactStatChip(
                icon: Icons.thermostat_outlined,
                label: l10n.homeDetailFeelsLikeRange(
                  summary.minApparent.round().toString(),
                  summary.maxApparent.round().toString(),
                ),
                palette: palette,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _LegendSwatch { bar, line }

/// One entry of a chart's key: a swatch drawn the way its series is (a short
/// bar, or a stroke) beside the series' name.
class _ChartLegendItem extends StatelessWidget {
  const _ChartLegendItem({
    required this.swatch,
    required this.color,
    required this.label,
    required this.palette,
  });

  final _LegendSwatch swatch;
  final Color color;
  final String label;
  final HomeWeatherPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        switch (swatch) {
          _LegendSwatch.bar => Container(
            width: 6,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          _LegendSwatch.line => Container(
            width: 12,
            height: 2,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        },
        const SizedBox(width: AppSpacing.xs),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: palette.secondary, fontSize: 10),
        ),
      ],
    );
  }
}
