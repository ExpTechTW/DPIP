/// The forecast card's row of hours, each a chip with its weather, temperature
/// and rain chance.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/weather/weather_condition.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The horizontally scrolling row of hour chips under the sparkline — a lazy
/// list, so only the chips near the viewport exist.
class ForecastHourStrip extends StatelessWidget {
  const ForecastHourStrip({
    super.key,
    required this.forecast,
    required this.selected,
    required this.colors,
    required this.palette,
    required this.accent,
    required this.foreground,
    required this.secondary,
    required this.selectedFill,
    required this.selectedBorder,
    required this.inkReveal,
    required this.skyIsLight,
    required this.sunlight,
    required this.onSelect,
  });

  final WeatherForecast forecast;
  final int selected;
  final ColorScheme colors;
  final HomeWeatherPalette palette;
  final Color accent;
  final Color foreground;
  final Color secondary;
  final Color selectedFill;
  final Color selectedBorder;
  final double inkReveal;
  final bool skyIsLight;
  final ({double sunrise, double sunset}) sunlight;
  final ValueChanged<int> onSelect;

  /// How many hour chips have been built, over every card — the tappable
  /// chips of the strip, not the two faces it measures its height from. A
  /// test watches it to see which frames build chips and how many; nothing
  /// reads it in the app.
  @visibleForTesting
  static int debugChipBuilds = 0;

  /// `"14:00"` → `14` for [AppLocalizations.chartHourLabel] (`14時`).
  static int _hourNumber(String time) {
    final colon = time.indexOf(':');
    final raw = colon <= 0 ? time : time.substring(0, colon);
    return int.tryParse(raw) ?? 0;
  }

  static String _timeLabel(AppLocalizations l10n, int hour) =>
      l10n.chartHourLabel(hour);

  static String _tempLabel(WeatherForecastPoint p) =>
      '${p.temperature.round()}°';

  static String _popLabel(AppLocalizations l10n, WeatherForecastPoint p) =>
      l10n.homeForecastPop(p.pop.toString());

  static String _longer(String a, String b) => b.length > a.length ? b : a;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final points = forecast.forecast;
    var longestTime = '';
    var longestTemp = '';
    var longestPop = '';
    for (final p in points) {
      longestTime = _longer(longestTime, _timeLabel(l10n, _hourNumber(p.time)));
      longestTemp = _longer(longestTemp, _tempLabel(p));
      longestPop = _longer(longestPop, _popLabel(l10n, p));
    }
    return Stack(
      children: [
        Visibility(
          visible: false,
          maintainState: true,
          maintainAnimation: true,
          maintainSize: true,
          child: Stack(
            children: [
              for (final selected in const [false, true])
                _HourChipFace(
                  time: longestTime,
                  icon: Icons.schedule_outlined,
                  iconColor: secondary,
                  temp: longestTemp,
                  pop: longestPop,
                  popColor: secondary,
                  selected: selected,
                  foreground: foreground,
                  secondary: secondary,
                ),
            ],
          ),
        ),
        Positioned.fill(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            scrollCacheExtent: const ScrollCacheExtent.pixels(
              2 * (_HourChipFace.width + AppSpacing.sm),
            ),
            itemCount: points.length,
            separatorBuilder: (context, index) =>
                const SizedBox(width: AppSpacing.xs + 2),
            itemBuilder: (context, index) =>
                _buildChip(l10n, index, points[index]),
          ),
        ),
      ],
    );
  }

  Widget _buildChip(AppLocalizations l10n, int index, WeatherForecastPoint p) {
    final hour = _hourNumber(p.time);
    final (icon, rawAccent) = weatherVisual(
      p.weather,
      p.weatherCode,
      colors,
      isNight: hour < sunlight.sunrise || hour >= sunlight.sunset,
    );
    final iconColor = palette.chipIconColor(rawAccent, reveal: inkReveal);
    final popColor = p.pop >= 30 ? accent : secondary;
    return _HourChip(
      selectedFill: selectedFill,
      selectedBorder: selectedBorder,
      onTap: () => onSelect(index),
      face: _HourChipFace(
        time: _timeLabel(l10n, hour),
        icon: icon,
        iconColor: iconColor,
        temp: _tempLabel(p),
        pop: _popLabel(l10n, p),
        popColor: popColor,
        selected: index == selected,
        foreground: foreground,
        secondary: secondary,
      ),
    );
  }
}

/// One hour of the strip: an [_HourChipFace] on the plate that is tapped to
/// select it, washed with [selectedFill] and framed by [selectedBorder] while
/// selected.
class _HourChip extends StatelessWidget {
  const _HourChip({
    required this.face,
    required this.selectedFill,
    required this.selectedBorder,
    required this.onTap,
  });

  static const BorderRadius _radius = BorderRadius.all(Radius.circular(14));

  final _HourChipFace face;
  final Color selectedFill;
  final Color selectedBorder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    ForecastHourStrip.debugChipBuilds++;
    return Material(
      color: face.selected ? selectedFill : Colors.transparent,
      borderRadius: _radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: _radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: _radius,
            border: face.selected
                ? Border.all(color: selectedBorder, width: 0.9)
                : null,
          ),
          child: face,
        ),
      ),
    );
  }
}

/// What an hour chip shows — the hour, its weather, the temperature and the
/// rain chance — without the plate it is tapped on.
class _HourChipFace extends StatelessWidget {
  const _HourChipFace({
    required this.time,
    required this.icon,
    required this.iconColor,
    required this.temp,
    required this.pop,
    required this.popColor,
    required this.selected,
    required this.foreground,
    required this.secondary,
  });

  /// How wide every chip is, whatever its labels.
  static const double width = 62;

  final String time;
  final IconData icon;
  final Color iconColor;
  final String temp;
  final String pop;
  final Color popColor;
  final bool selected;
  final Color foreground;
  final Color secondary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.sm + 2,
          horizontal: AppSpacing.xs,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              time,
              style: theme.textTheme.labelSmall?.copyWith(
                color: selected ? foreground : secondary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Icon(icon, size: 22, color: iconColor),
            const SizedBox(height: AppSpacing.xs),
            Text(
              temp,
              style: theme.textTheme.titleSmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
                height: 1.05,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              pop,
              style: theme.textTheme.labelSmall?.copyWith(
                color: popColor,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
