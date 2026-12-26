/// The home header's layout on a full-screen sheet.
library;

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/home/presentation/widgets/sheet_header/header_content.dart';
import 'package:dpip/features/home/presentation/widgets/sheet_header/manual_location_hint.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/camera/map_station_handoff.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The hero layout: the name, a large temperature numeral, the condition and
/// the inline stats, all anchored to the top left.
///
/// A function, not a widget, so that the header's own build context is the one
/// everything in it reads.
Widget buildExpandedHomeHeader(
  BuildContext context,
  HomeHeaderContent content,
) {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);
  final conditionText = content.realtime?.data.weather.trim();

  // Top-left editorial alignment keeps the right and centre sky wide open
  // to admire the live atmosphere, sun, moon, clouds, and precipitation.
  return SizedBox(
    width: double.infinity,
    child: Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedDefaultTextStyle(
            duration: AppMotion.medium,
            curve: Curves.easeOutCubic,
            style: content.nameStyle ?? const TextStyle(),
            child: Text(
              content.areaName,
              textAlign: TextAlign.start,
              style: TextStyle(
                color: content.foreground,
                shadows: content.shadows,
              ),
            ),
          ),
          if (content.manualLocation) ...[
            const SizedBox(height: AppSpacing.xs),
            ManualLocationHint(color: content.secondary, expanded: true),
          ],
          if (content.realtime case final current?) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              HomeHeaderContent.observationLine(l10n, current),
              textAlign: TextAlign.start,
              style: theme.textTheme.labelMedium?.copyWith(
                color: content.secondary,
                letterSpacing: 0.2,
                shadows: content.shadows,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (!content.nationwide) ...[
            const SizedBox(height: AppSpacing.md),
            if (content.currentUnavailable)
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Icon(
                    Icons.location_off_outlined,
                    size: 20,
                    color: content.secondary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      l10n.regionCurrentUnavailable,
                      textAlign: TextAlign.start,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: content.secondary,
                      ),
                    ),
                  ),
                ],
              )
            else ...[
              // Light-weight editorial temperature numeral, anchored left.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: content.temperatureText,
                        style: content.tempStyle,
                      ),
                      TextSpan(text: '°C', style: content.unitStyle),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs + 2),
              // Compact condition icon + label right beneath temperature.
              Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Icon(
                    content.conditionIcon,
                    size: 18,
                    color: content.foreground,
                  ),
                  if (conditionText != null && conditionText.isNotEmpty) ...[
                    const SizedBox(width: AppSpacing.xs + 2),
                    Flexible(
                      child: Text(
                        conditionText,
                        textAlign: TextAlign.start,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: content.foreground,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.3,
                          shadows: content.shadows,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.sm + 2),
              // Whisper-clean inline rain & humidity readout — no heavy
              // box obscuring the live sky.
              Wrap(
                alignment: WrapAlignment.start,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: [
                  _HeroInlineStat(
                    icon: Icons.water_drop_outlined,
                    label: l10n.weatherPrecipitation,
                    value: content.rainText,
                    foreground: content.foreground,
                    secondary: content.secondary,
                    accent: content.accent,
                    shadows: content.shadows,
                  ),
                  _HeroInlineStat(
                    icon: Icons.grain_outlined,
                    label: l10n.weatherHumidity,
                    value: content.humidityText,
                    foreground: content.foreground,
                    secondary: content.secondary,
                    accent: content.accent,
                    shadows: content.shadows,
                  ),
                ],
              ),
              if (content.realtime case final current?) ...[
                const SizedBox(height: AppSpacing.xs + 2),
                _viewOnMapLink(context, content, current),
              ],
            ],
          ],
        ],
      ),
    ),
  );
}

/// The link under the stats that shows [reading]'s station on the map.
Widget _viewOnMapLink(
  BuildContext context,
  HomeHeaderContent content,
  WeatherRealtime reading,
) => InkWell(
  borderRadius: BorderRadius.circular(AppRadius.sm),
  onTap: () => _openNearestStationOnMap(context, reading),
  child: Padding(
    padding: const EdgeInsets.only(
      right: AppSpacing.xs,
      top: AppSpacing.xs,
      bottom: AppSpacing.xs,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.map_outlined, size: 13, color: content.foreground),
        const SizedBox(width: AppSpacing.xs + 1),
        Text(
          AppLocalizations.of(context).homeViewOnMap,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: content.foreground,
            fontWeight: FontWeight.w600,
            shadows: content.shadows,
          ),
        ),
        const SizedBox(width: 2),
        Icon(Icons.chevron_right, size: 14, color: content.foreground),
      ],
    ),
  ),
);

/// One minimal inline stat beneath the top-right hero temperature.
class _HeroInlineStat extends StatelessWidget {
  const _HeroInlineStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.foreground,
    required this.secondary,
    required this.accent,
    this.shadows,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color foreground;
  final Color secondary;
  final Color accent;
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: accent),
        const SizedBox(width: AppSpacing.xs),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: secondary,
            shadows: shadows,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          value,
          style: theme.textTheme.labelLarge?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
            shadows: shadows,
          ),
        ),
      ],
    );
  }
}

/// Opens the map tab on the temperature layer, focused on [realtime]'s station —
/// the same nearest station the header's reading came from (resolved against the
/// township centre / GPS fix by the repository). The one-shot station hand-off
/// switches the overlay, frames the station, and opens its sheet.
void _openNearestStationOnMap(BuildContext context, WeatherRealtime realtime) {
  context.read<MapStationHandoff>().request(
    layerId: 'temperature',
    stationId: realtime.id,
    latitude: realtime.station.latitude,
    longitude: realtime.station.longitude,
  );
  context.goNamed(AppRoutes.map);
}
