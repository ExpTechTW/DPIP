/// The band the forecast card opens under its hours.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// What the selected hour is like: its weather and time, and under them how it
/// feels, its humidity and its wind.
class ForecastDetailBand extends StatelessWidget {
  const ForecastDetailBand({
    super.key,
    required this.weather,
    required this.time,
    required this.feelsLike,
    required this.humidity,
    required this.wind,
    required this.foreground,
    required this.secondary,
    required this.accent,
    required this.pillFill,
    required this.divider,
  });

  final String weather;
  final String time;
  final String feelsLike;
  final String humidity;
  final String wind;
  final Color foreground;
  final Color secondary;
  final Color accent;
  final Color pillFill;
  final Color divider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: divider, width: 0.8)),
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      weather,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    time,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: secondary,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm + 2),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  _MetaPill(
                    icon: Icons.thermostat_outlined,
                    text: feelsLike,
                    foreground: foreground,
                    iconColor: accent,
                    fill: pillFill,
                  ),
                  _MetaPill(
                    icon: Icons.water_drop_outlined,
                    text: humidity,
                    foreground: foreground,
                    iconColor: accent,
                    fill: pillFill,
                  ),
                  _MetaPill(
                    icon: Icons.air_outlined,
                    text: wind,
                    foreground: foreground,
                    iconColor: accent,
                    fill: pillFill,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.text,
    required this.foreground,
    required this.iconColor,
    required this.fill,
  });

  final IconData icon;
  final String text;
  final Color foreground;
  final Color iconColor;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm + 2,
          vertical: AppSpacing.xs + 2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: iconColor),
            const SizedBox(width: AppSpacing.xs + 1),
            Flexible(
              child: Text(
                text,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
