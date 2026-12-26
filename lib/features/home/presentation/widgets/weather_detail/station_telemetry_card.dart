import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/detail_card_parts.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/camera/map_station_handoff.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Full width: the nearest weather station, its position and update times, and
/// the way to it on the map.
class HomeStationTelemetryCard extends StatelessWidget {
  const HomeStationTelemetryCard({
    super.key,
    required this.realtime,
    required this.forecast,
    required this.palette,
    required this.l10n,
  });

  final WeatherRealtime realtime;
  final WeatherForecast? forecast;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;

  void _openOnMap(BuildContext context) {
    final handoff = Provider.of<MapStationHandoff?>(context, listen: false);
    final router = GoRouter.maybeOf(context);
    if (handoff == null || router == null) return;
    handoff.request(
      layerId: 'temperature',
      stationId: realtime.id,
      latitude: realtime.station.latitude,
      longitude: realtime.station.longitude,
    );
    router.goNamed(AppRoutes.map);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final st = realtime.station;
    final obsClock = clockFormat.format(
      AppTime.taipei(
        DateTime.fromMillisecondsSinceEpoch(realtime.time * 1000, isUtc: true),
      ),
    );
    final forecastClock = forecast != null && forecast!.updateTime > 0
        ? clockFormat.format(AppTime.taipei(forecast!.updatedAt))
        : null;
    final latDir = st.latitude >= 0 ? 'N' : 'S';
    final lngDir = st.longitude >= 0 ? 'E' : 'W';
    final coordLabel =
        '${st.latitude.abs().toStringAsFixed(3)}°$latDir, ${st.longitude.abs().toStringAsFixed(3)}°$lngDir';

    return HomeBentoCard(
      palette: palette,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeCardTitleRow(
            icon: Icons.sensors_outlined,
            title: l10n.eventFactStation,
            palette: palette,
            trailing: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.cardInnerFill,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs + 2,
                  vertical: 2,
                ),
                child: Text(
                  realtime.id,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: palette.secondary,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  st.name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: palette.foreground,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  onTap: () => _openOnMap(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            l10n.homeViewOnMap,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: palette.accent,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right,
                          size: 16,
                          color: palette.accent,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          HomeHairline(color: palette.divider),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs + 2,
            children: [
              HomeCompactStatChip(
                icon: Icons.near_me_outlined,
                label:
                    '${l10n.moonDistance} · ${st.distance.toStringAsFixed(1)} km',
                palette: palette,
              ),
              HomeCompactStatChip(
                icon: Icons.terrain_outlined,
                label: '${l10n.homeDetailElevation} · ${st.altitude.round()} m',
                palette: palette,
              ),
              HomeCompactStatChip(
                icon: Icons.schedule_outlined,
                label: obsClock,
                palette: palette,
              ),
              if (forecastClock != null)
                HomeCompactStatChip(
                  icon: Icons.update_outlined,
                  label: l10n.homeRainTrendUpdated(forecastClock),
                  palette: palette,
                ),
              HomeCompactStatChip(
                icon: Icons.my_location_outlined,
                label: coordLabel,
                palette: palette,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
