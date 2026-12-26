import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/detail_card_parts.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_detail_summaries.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_readings.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/wind_compass_painter.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Wind & gust: the compass with the speed in it, the direction and Beaufort
/// label, the gust and the 24-hour peak.
class HomeWindCard extends StatelessWidget {
  const HomeWindCard({
    super.key,
    required this.data,
    required this.summary,
    required this.trendSummary,
    required this.palette,
    required this.l10n,
  });

  final WeatherRealtimeData? data;
  final HomeForecastSummary? summary;
  final HomeTrendSummary? trendSummary;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wind = data?.wind;
    final gust = data?.gust;
    final rawDirection =
        HomeWeatherReadings.cleanSensorText(wind?.direction) ??
        HomeWeatherReadings.cleanSensorText(summary?.current.wind.direction);
    final speed = wind?.speed ?? summary?.current.wind.speed;
    final beaufort = wind?.beaufort ?? summary?.current.wind.beaufort;
    // Prefer the station's exact 1° wind bearing from `/weather/trend/:id`
    // when wind is blowing; fall back to parsing the compass text label.
    final parsedBearing = HomeWeatherReadings.parseWindBearingDegrees(
      rawDirection,
    );
    final bearing = (speed != null && speed > 0)
        ? (trendSummary?.latestWindBearingDegrees ?? parsedBearing)
        : parsedBearing;

    final dirLabel = rawDirection != null && beaufort != null
        ? l10n.homeForecastWind(rawDirection, beaufort.toString())
        : rawDirection ??
              (beaufort != null
                  ? l10n.homeDetailBeaufort(beaufort.toString())
                  : '—');

    final gustValue = gust?.speed != null
        ? '${gust!.speed!.toStringAsFixed(1)} m/s'
        : gust?.beaufort != null
        ? l10n.homeDetailBeaufort(gust!.beaufort!.toString())
        : '—';

    final peakWind = summary?.peakWind;
    final peakLabel = peakWind == null
        ? '—'
        : '${peakWind.speed.toStringAsFixed(1)} m/s';

    return HomeBentoCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeCardTitleRow(
            icon: Icons.air_outlined,
            title: l10n.weatherRankingWind,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: SizedBox.square(
              dimension: 84,
              child: CustomPaint(
                painter: HomeWindCompassPainter(
                  bearingDegrees: bearing,
                  foreground: palette.foreground,
                  secondary: palette.secondary,
                  accent: palette.accent,
                  ringColor: palette.divider,
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            speed == null ? '—' : speed.toStringAsFixed(1),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: palette.foreground,
                              fontWeight: FontWeight.w700,
                              height: 1.0,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            'm/s',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: palette.secondary,
                              fontSize: 9.5,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            dirLabel,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge?.copyWith(
              color: palette.foreground,
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          HomeHairline(color: palette.divider),
          HomeMetricLine(
            label: l10n.eventFactGust,
            value: gustValue,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.trendRange24h,
            value: peakLabel,
            palette: palette,
          ),
        ],
      ),
    );
  }
}
