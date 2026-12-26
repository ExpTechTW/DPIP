import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/detail_card_parts.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_detail_summaries.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_readings.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Humidity with its bar, dew point, rainfall, rain risk and feels-like range.
class HomeHumidityDewCard extends StatelessWidget {
  const HomeHumidityDewCard({
    super.key,
    required this.data,
    required this.summary,
    required this.palette,
    required this.l10n,
  });

  final WeatherRealtimeData? data;
  final HomeForecastSummary? summary;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final humidity = data?.humidity ?? summary?.current.humidity;
    final temp = data?.temperature ?? summary?.current.temperature;
    final dewPoint = HomeWeatherReadings.dewPointCelsius(temp, humidity);
    final apparent = summary?.current.apparentTemp;
    final rain = data?.rain;

    final fillFraction = humidity == null
        ? 0.0
        : (humidity.clamp(0, 100) / 100.0);

    final popText = summary == null
        ? '—'
        : '${summary!.maxPop}% · ${summary!.peakPopTime}';

    return HomeBentoCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeCardTitleRow(
            icon: Icons.water_drop_outlined,
            title: l10n.weatherHumidity,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              humidity == null ? '—' : '$humidity%',
              style: theme.textTheme.headlineMedium?.copyWith(
                color: palette.foreground,
                fontWeight: FontWeight.w700,
                height: 1.05,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: palette.cardInnerFill),
                  FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: fillFraction,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            palette.accent.withValues(alpha: 0.65),
                            palette.accent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          HomeMetricLine(
            label: l10n.homeDetailDewPoint,
            value: dewPoint == null ? '—' : '${dewPoint.toStringAsFixed(1)}°C',
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.eventFactRainfall,
            value: rain == null ? '—' : '${rain.toStringAsFixed(1)} mm',
            palette: palette,
            highlight: (rain ?? 0) > 0,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.homeDetailRainChance,
            value: popText,
            palette: palette,
            highlight: (summary?.maxPop ?? 0) >= 50,
          ),
          if (apparent != null) ...[
            const SizedBox(height: AppSpacing.xs),
            HomeMetricLine(
              label: l10n.homeForecastFeelsLike(apparent.round().toString()),
              value:
                  '${summary!.minApparent.round()}°–${summary!.maxApparent.round()}°',
              palette: palette,
            ),
          ],
        ],
      ),
    );
  }
}
