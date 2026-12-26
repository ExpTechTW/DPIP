import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/detail_card_parts.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_detail_summaries.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_readings.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Visibility, sunshine hours and the 24-hour temperature and humidity range.
class HomeVisibilitySunshineCard extends StatelessWidget {
  const HomeVisibilitySunshineCard({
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
    final visibilityText = HomeWeatherReadings.cleanSensorText(
      data?.visibilityText,
    );
    final visibilityLabel = data?.visibility != null
        ? '${data!.visibility!.toStringAsFixed(1)} km'
        : visibilityText ?? '—';

    final sunshineLabel = data?.sunshine != null
        ? '${data!.sunshine!.toStringAsFixed(1)} h'
        : '—';

    final diurnalRange = summary == null
        ? '—'
        : '${(summary!.maxTemp - summary!.minTemp).toStringAsFixed(1)}°C';

    final humidityRange = summary == null
        ? '—'
        : '${summary!.minHumidity}%–${summary!.maxHumidity}%';

    return HomeBentoCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeCardTitleRow(
            icon: Icons.visibility_outlined,
            title: l10n.eventFactVisibility,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              visibilityLabel,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: palette.foreground,
                fontWeight: FontWeight.w700,
                height: 1.1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          HomeHairline(color: palette.divider),
          HomeMetricLine(
            label: l10n.sunSectionDaylight,
            value: sunshineLabel,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.weatherRankingExtremeRange,
            value: diurnalRange,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.weatherHumidity,
            value: humidityRange,
            palette: palette,
          ),
        ],
      ),
    );
  }
}
