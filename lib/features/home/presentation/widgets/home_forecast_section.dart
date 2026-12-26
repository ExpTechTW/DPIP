/// Home-sheet 24h township forecast — redesign of the legacy strip.
library;

import 'dart:ui' show lerpDouble;

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/core/weather/solar_time.dart';
import 'package:dpip/core/weather/weather_condition.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// 24-hour forecast block under the home header.
///
/// Numbers match legacy meaning: [WeatherForecastPoint.time] (`HH:00`),
/// [WeatherForecastPoint.weather] / code → icon, [WeatherForecastPoint.pop] =
/// rain chance %, [WeatherForecastPoint.temperature] = air temp °C.
///
/// [expansion] animates between the one-glance summary (title + hour chips)
/// and the full card (with the smooth temperature curve and detail pills). The
/// hero block's card slot uses it to grow the single forecast card into its
/// complete form as the sheet is pulled up — the summary and the full card are
/// one widget, not two.
class HomeForecastSection extends StatefulWidget {
  const HomeForecastSection({
    super.key,
    this.reveal = 0,
    this.sky,
    this.weatherMode = WeatherMode.auto,
    this.expansion = 1,
  });

  /// Weather-backdrop reveal (0→1) — how far the card has transitioned from a
  /// resting theme plate into a sky-tinted glass pane.
  final double reveal;

  /// The sky colour the card tints itself from — `SkyLutCache.cardAmbient`, or
  /// null when no backdrop is running.
  final Color? sky;

  /// Backdrop sky mode — steers the card's sky-adaptive accent and polarity.
  final WeatherMode weatherMode;

  /// How fully the card is revealed, `0` (title + hour chips only) → `1` (the
  /// full card, with the temperature curve and the feels-like detail band).
  final double expansion;

  @override
  State<HomeForecastSection> createState() => _HomeForecastSectionState();

  /// How many hour chips have been built, over every card — the tappable
  /// chips of the strip, not the two faces it measures its height from. A
  /// test watches it to see which frames build chips and how many; nothing
  /// reads it in the app.
  @visibleForTesting
  static int debugChipBuilds = 0;
}

class _HomeForecastSectionState extends State<HomeForecastSection> {
  /// Height of the fully grown temperature curve. Not text-scaled — it is a
  /// chart, and its readable size comes from the width it is drawn across.
  static const double _sparklineHeight = 46;

  /// Expansion at which the detail band snaps open. Halfway through the
  /// reveal, so the same pull that grows the curve carries the band with it,
  /// and the band never sits on a threshold the scroll cannot cross —
  /// `HomeContent` normalises [HomeForecastSection.expansion] against the
  /// scroll range that actually exists, so 0.5 is always half a pull away.
  static const double _detailOpenAt = 0.5;

  /// Expansion from which the curve's temperature axis fades in (and the
  /// title row's high/low fades out). Not before: the axis stacks two lines of
  /// text, and below this the growing curve is too short to hold them.
  static const double _axisRevealFrom = 0.7;

  /// How many steps the card's ink takes across
  /// [HomeForecastSection.reveal], where the plate under it takes every
  /// value.
  ///
  /// Text that changes colour is re-shaped. The reveal moves on every tick
  /// of a sheet drag and of the list's first scroll, so ink that followed it
  /// exactly rebuilt, laid out and repainted every label in the card on every
  /// one of those frames — the hour chips above all, whose strip is handed
  /// back unchanged only while its colours are (see [_chipStrip]). On a
  /// ladder the ink changes on a few crossings instead, the same reason
  /// `HomeScrollFocus.step` exists for the backdrop's blur. Everything in the
  /// card that takes ink takes it from the same step, so the card never
  /// shows two inks at once.
  static const int _inkSteps = 8;

  int _selected = 0;
  WeatherForecast? _seriesForecast;
  _ForecastTemperatureSeries? _series;
  int _sunMinute = -1;
  ({double sunrise, double sunset})? _sunlight;

  /// The hour-chip strip last handed to the tree, with the inputs it was
  /// built from (see [_chipStrip]).
  _HourChipStrip? _strip;

  /// A method, not a closure built in `build`, so the strip's callback is
  /// the same tear-off every time and never a reason to rebuild it.
  void _select(int index) => setState(() => _selected = index);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final expansion = widget.expansion.clamp(0.0, 1.0);
    final controller = context.read<HomeWeatherController>();
    // A dry hour puts this card in the rain slot. Preserve a way to
    // retry a retained observation or dry trend there as well.
    final retainedFailure = context.select<HomeWeatherController, bool>((c) {
      final rain = c.hourTrend;
      return c.failure != null ||
          (c.hourTrendFailure != null &&
              rain != null &&
              rain.summaryAt(rain.elapsedMinutes)?.grade ==
                  RainHourTrendGrade.none);
    });
    final (:code, :forecast, :loading, :forecastFailure) = context
        .select<
          HomeWeatherController,
          ({
            String? code,
            WeatherForecast? forecast,
            bool loading,
            Failure? forecastFailure,
          })
        >(
          (value) => (
            code: value.areaCode,
            forecast: value.forecast,
            loading: value.loading,
            forecastFailure: value.forecastFailure,
          ),
        );
    final reveal = widget.reveal;
    final inkReveal = (reveal * _inkSteps).round() / _inkSteps;
    final palette = HomeWeatherPalette.resolve(
      colors,
      reveal: reveal,
      inkReveal: inkReveal,
      sky: widget.sky,
      weatherMode: widget.weatherMode,
    );
    final foreground = palette.foreground;
    final secondary = palette.secondary;
    final accent = palette.accent;
    final cardColor = palette.cardFill;
    final cardBorder = palette.cardBorder;

    if (code == null) {
      return _Shell(
        color: cardColor,
        borderColor: cardBorder,
        child: Text(
          l10n.homeForecastUnavailable,
          style: theme.textTheme.bodyMedium?.copyWith(color: secondary),
        ),
      );
    }

    if (forecast == null ||
        (forecast.forecast.isEmpty &&
            (forecastFailure != null || retainedFailure))) {
      if (loading) {
        return _Shell(
          color: cardColor,
          borderColor: cardBorder,
          child: SizedBox(
            height: lerpDouble(120, 168, expansion)!,
            child: Center(child: InlineLoading(color: secondary)),
          ),
        );
      }
      if (forecastFailure != null || retainedFailure) {
        return _Shell(
          color: cardColor,
          borderColor: cardBorder,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.homeForecastEmpty,
                style: theme.textTheme.bodyMedium?.copyWith(color: secondary),
              ),
              TextButton(
                onPressed: loading ? null : controller.refresh,
                style: TextButton.styleFrom(foregroundColor: accent),
                child: Text(l10n.commonRetry),
              ),
            ],
          ),
        );
      }
      return const SizedBox.shrink();
    }

    final points = forecast.forecast;
    if (points.isEmpty) {
      return _Shell(
        color: cardColor,
        borderColor: cardBorder,
        child: Text(
          l10n.homeForecastEmpty,
          style: theme.textTheme.bodyMedium?.copyWith(color: secondary),
        ),
      );
    }

    final selected = _selected.clamp(0, points.length - 1);
    final series = _temperatureSeries(forecast);
    final sunlight = _sunTimesFor(AppTime.utc);
    final temps = series.temps;
    final minTemp = series.min;
    final maxTemp = series.max;
    final point = points[selected];
    final axisReveal = ((expansion - _axisRevealFrom) / (1 - _axisRevealFrom))
        .clamp(0.0, 1.0);

    return _Shell(
      color: cardColor,
      borderColor: cardBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.schedule_outlined,
                size: 16,
                color: Color.lerp(secondary, accent, inkReveal),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  l10n.homeForecastTitle,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              if (forecastFailure != null || retainedFailure)
                // Localized retry labels can exceed the whole card at a
                // composed accessibility scale. Share the high/low slot.
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: loading ? null : controller.refresh,
                      style: TextButton.styleFrom(foregroundColor: accent),
                      child: Text(l10n.commonRetry),
                    ),
                  ),
                )
              else
                // Flexible, not a bare [Text]: a Row lays its non-flex children
                // out unbounded, so at a large text step this one grew past the
                // width left over and the whole title row overflowed to the
                // right. Tight, so the slot is the whole half and the end-aligned
                // text sits against the card's edge rather than mid-row.
                //
                // It hands over to the curve's own axis as the card opens: the
                // same two numbers, moved beside the line they describe.
                Flexible(
                  fit: FlexFit.tight,
                  child: Opacity(
                    opacity: 1 - axisReveal,
                    child: Text(
                      l10n.homeForecastHighLow(
                        maxTemp.round().toString(),
                        minTemp.round().toString(),
                      ),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: secondary,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // The sparkline reveals with [expansion] — grown by handing the
          // painter a shorter box, never by clipping a full-height one, and
          // painting opacity directly into its strokes to avoid saveLayer.
          SizedBox(
            height: _sparklineHeight * expansion,
            width: double.infinity,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: CustomPaint(
                    painter: _TempSparklinePainter(
                      temps: temps,
                      min: minTemp,
                      max: maxTemp,
                      selected: selected,
                      opacity: expansion,
                      line: accent,
                      mark: foreground,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
                if (axisReveal > 0) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Opacity(
                    opacity: axisReveal,
                    child: Semantics(
                      label: l10n.homeForecastHighLow(
                        maxTemp.round().toString(),
                        minTemp.round().toString(),
                      ),
                      child: ExcludeSemantics(
                        child: _TempAxis(
                          high: l10n.homeForecastAxisTemp(
                            maxTemp.round().toString(),
                          ),
                          low: l10n.homeForecastAxisTemp(
                            minTemp.round().toString(),
                          ),
                          color: secondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: AppSpacing.sm * expansion),
          _chipStrip(
            forecast: forecast,
            selected: selected,
            colors: colors,
            palette: palette,
            inkReveal: inkReveal,
            sunlight: sunlight,
          ),
          // Snapped open once expansion crosses [_detailOpenAt], so text is
          // never clipped mid-line while a drag pauses.
          AnimatedSize(
            duration: AppMotion.medium,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: expansion < _detailOpenAt
                ? const SizedBox(width: double.infinity)
                : _DetailBand(
                    weather: point.weather,
                    time: point.time,
                    feelsLike: l10n.homeForecastFeelsLike(
                      point.apparentTemp.round().toString(),
                    ),
                    humidity: l10n.homeForecastHumidity(
                      point.humidity.toString(),
                    ),
                    wind: l10n.homeForecastWind(
                      point.wind.direction,
                      point.wind.beaufort.toString(),
                    ),
                    foreground: foreground,
                    secondary: secondary,
                    accent: accent,
                    pillFill: palette.cardInnerFill,
                    divider: palette.divider,
                  ),
          ),
        ],
      ),
    );
  }

  /// The hour-chip strip — the *same* widget instance as last time whenever
  /// nothing it reads has changed (see [_inkSteps]).
  _HourChipStrip _chipStrip({
    required WeatherForecast forecast,
    required int selected,
    required ColorScheme colors,
    required HomeWeatherPalette palette,
    required double inkReveal,
    required ({double sunrise, double sunset}) sunlight,
  }) {
    final cached = _strip;
    if (cached != null &&
        identical(cached.forecast, forecast) &&
        cached.selected == selected &&
        cached.colors == colors &&
        cached.accent == palette.accent &&
        cached.foreground == palette.foreground &&
        cached.secondary == palette.secondary &&
        cached.selectedFill == palette.selectedChipFill &&
        cached.selectedBorder == palette.selectedChipBorder &&
        cached.inkReveal == inkReveal &&
        cached.skyIsLight == palette.skyIsLight &&
        cached.sunlight == sunlight) {
      return cached;
    }
    return _strip = _HourChipStrip(
      forecast: forecast,
      selected: selected,
      colors: colors,
      palette: palette,
      accent: palette.accent,
      foreground: palette.foreground,
      secondary: palette.secondary,
      selectedFill: palette.selectedChipFill,
      selectedBorder: palette.selectedChipBorder,
      inkReveal: inkReveal,
      skyIsLight: palette.skyIsLight,
      sunlight: sunlight,
      onSelect: _select,
    );
  }

  _ForecastTemperatureSeries _temperatureSeries(WeatherForecast forecast) {
    final cached = _series;
    if (identical(_seriesForecast, forecast) && cached != null) return cached;

    final points = forecast.forecast;
    final temps = List<double>.filled(points.length, 0, growable: false);
    var min = points.first.temperature;
    var max = min;
    for (var i = 0; i < points.length; i++) {
      final temperature = points[i].temperature;
      temps[i] = temperature;
      if (temperature < min) min = temperature;
      if (temperature > max) max = temperature;
    }
    final series = _ForecastTemperatureSeries(temps, min, max);
    _seriesForecast = forecast;
    _series = series;
    return series;
  }

  /// The hour glyphs all share one sunrise/sunset pair. Cache it to the minute
  /// because the sheet rebuilds this section at frame rate while dragging,
  /// whereas the solar result moves by far less than a minute per minute.
  ({double sunrise, double sunset}) _sunTimesFor(DateTime utc) {
    final minute = utc.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;
    final cached = _sunlight;
    if (minute == _sunMinute && cached != null) return cached;
    final sunlight = sunTimes(utc);
    _sunMinute = minute;
    _sunlight = sunlight;
    return sunlight;
  }
}

/// The horizontally scrolling row of hour chips under the sparkline — a lazy
/// list, so only the chips near the viewport exist.
class _HourChipStrip extends StatelessWidget {
  const _HourChipStrip({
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

class _ForecastTemperatureSeries {
  const _ForecastTemperatureSeries(this.temps, this.min, this.max);

  final List<double> temps;
  final double min;
  final double max;
}

class _Shell extends StatelessWidget {
  const _Shell({
    required this.color,
    required this.borderColor,
    required this.child,
  });

  final Color color;
  final Color borderColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppRadius.large,
        border: Border.all(color: borderColor, width: 0.8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: child,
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
    HomeForecastSection.debugChipBuilds++;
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

/// The temperature curve's axis: its highest value at the top and its lowest at
/// the bottom, each with the unit, level with where the painter draws them —
/// the painter insets the line by up to 8 px top and bottom, which is where a
/// small label's centre falls when the two are pushed to the ends.
class _TempAxis extends StatelessWidget {
  const _TempAxis({required this.high, required this.low, required this.color});

  final String high;
  final String low;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: color,
      fontWeight: FontWeight.w600,
      height: 1.2,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // Held at the chart's own scale, like the curve's height: scaled up with
    // the text step, the two labels outgrow the 46 px they share and stop
    // lining up with the points they name. The same numbers stay readable at
    // any size in the title row, and in the semantics label above.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(high, style: style, maxLines: 1),
          Text(low, style: style, maxLines: 1),
        ],
      ),
    );
  }
}

class _DetailBand extends StatelessWidget {
  const _DetailBand({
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

/// Smooth monotone cubic curve across the 24h temperature series with a soft
/// vertical gradient wash and a glowing marker on [selected].
class _TempSparklinePainter extends CustomPainter {
  _TempSparklinePainter({
    required this.temps,
    required this.min,
    required this.max,
    required this.selected,
    required this.opacity,
    required this.line,
    required this.mark,
  });

  final List<double> temps;
  final double min;
  final double max;
  final int selected;
  final double opacity;
  final Color line;
  final Color mark;

  static final Paint _fillPaint = Paint();
  static final Paint _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static final Paint _guidePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;
  static final Paint _markPaint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    if (temps.isEmpty || opacity <= 0 || size.height <= 0) return;
    final invSpan = 1.0 / ((max - min).abs() < 0.01 ? 1.0 : max - min);
    final n = temps.length;
    // Keep horizontal inset equal to the halo radius and vertical inset so
    // peaks and the selected marker never clip flat against the box edge.
    const padX = 6.0;
    final padY = (size.height * 0.18).clamp(2.0, 8.0);
    final usableW = (size.width - padX * 2).clamp(0.0, size.width);
    final usableH = (size.height - padY * 2).clamp(0.0, size.height);
    final xStep = n == 1 ? 0.0 : usableW / (n - 1);
    double xAt(int i) => n == 1 ? size.width * 0.5 : padX + xStep * i;
    double yAt(int i) =>
        padY + usableH * (1.0 - ((temps[i] - min) * invSpan).clamp(0.0, 1.0));

    final xs = List<double>.generate(n, xAt, growable: false);
    final ys = List<double>.generate(n, yAt, growable: false);

    // Build a smooth monotone-clamped cubic spline so curves flow naturally
    // without overshooting past actual highs/lows.
    final path = Path()..moveTo(xs[0], ys[0]);
    if (n == 2) {
      path.lineTo(xs[1], ys[1]);
    } else if (n > 2) {
      for (var i = 0; i < n - 1; i++) {
        final x0 = xs[i];
        final y0 = ys[i];
        final x1 = xs[i + 1];
        final y1 = ys[i + 1];
        final prevY = i == 0 ? y0 : ys[i - 1];
        final nextY = i + 2 >= n ? y1 : ys[i + 2];
        final m0 = (y1 - prevY) * 0.5;
        final m1 = (nextY - y0) * 0.5;
        final seg = y1 - y0;
        // Clamp tangents to preserve monotonicity at extrema.
        final t0 = (seg == 0 || (m0 * seg) < 0)
            ? 0.0
            : m0.clamp(-seg.abs() * 1.5, seg.abs() * 1.5);
        final t1 = (seg == 0 || (m1 * seg) < 0)
            ? 0.0
            : m1.clamp(-seg.abs() * 1.5, seg.abs() * 1.5);
        final dx = (x1 - x0) / 3.0;
        path.cubicTo(x0 + dx, y0 + t0 / 3.0, x1 - dx, y1 - t1 / 3.0, x1, y1);
      }
    }

    final fillPath = Path.from(path)
      ..lineTo(xs.last, size.height)
      ..lineTo(xs.first, size.height)
      ..close();
    final effectiveLine = opacity >= 1.0
        ? line
        : line.withValues(alpha: line.a * opacity);
    final effectiveMark = opacity >= 1.0
        ? mark
        : mark.withValues(alpha: mark.a * opacity);

    _fillPaint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        line.withValues(alpha: 0.28 * opacity),
        line.withValues(alpha: 0.0),
      ],
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, _fillPaint);
    canvas.drawPath(path, _linePaint..color = effectiveLine);

    final idx = selected.clamp(0, n - 1);
    final markAt = Offset(xs[idx], ys[idx]);
    // Subtle vertical drop guide from the selected point to the chip row below.
    canvas.drawLine(
      Offset(markAt.dx, markAt.dy + 5),
      Offset(markAt.dx, size.height),
      _guidePaint..color = line.withValues(alpha: 0.26 * opacity),
    );
    canvas.drawCircle(
      markAt,
      7.0,
      _markPaint..color = line.withValues(alpha: 0.22 * opacity),
    );
    canvas.drawCircle(markAt, 4.2, _markPaint..color = effectiveMark);
    canvas.drawCircle(markAt, 2.2, _markPaint..color = effectiveLine);
  }

  /// The state owns one series per immutable forecast, so identity means the
  /// values are unchanged and avoids a 24-element comparison on every scroll
  /// frame.
  @override
  bool shouldRepaint(covariant _TempSparklinePainter old) =>
      old.selected != selected ||
      old.opacity != opacity ||
      old.line != line ||
      old.mark != mark ||
      old.min != min ||
      old.max != max ||
      !identical(old.temps, temps);
}
