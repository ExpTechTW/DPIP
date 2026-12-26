/// Home-sheet 24h township forecast — redesign of the legacy strip.
library;

import 'dart:ui' show lerpDouble;

import 'package:astro/astro.dart';
import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/forecast/forecast_detail_band.dart';
import 'package:dpip/features/home/presentation/widgets/forecast/forecast_hour_strip.dart';
import 'package:dpip/features/home/presentation/widgets/forecast/forecast_temperature_curve.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:weather_sky/weather_sky.dart';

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
  ForecastTemperatureSeries? _series;
  int _sunMinute = -1;
  ({double sunrise, double sunset})? _sunlight;

  /// The hour-chip strip last handed to the tree, with the inputs it was
  /// built from (see [_chipStrip]).
  ForecastHourStrip? _strip;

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
    final point = points[selected];
    final axisReveal = ((expansion - _axisRevealFrom) / (1 - _axisRevealFrom))
        .clamp(0.0, 1.0);

    return _Shell(
      color: cardColor,
      borderColor: cardBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _titleRow(
            l10n,
            theme,
            palette,
            series: series,
            inkReveal: inkReveal,
            axisReveal: axisReveal,
            failed: forecastFailure != null || retainedFailure,
            onRetry: loading ? null : controller.refresh,
          ),
          const SizedBox(height: AppSpacing.md),
          _curveRow(
            l10n,
            palette,
            series: series,
            selected: selected,
            expansion: expansion,
            axisReveal: axisReveal,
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
                : ForecastDetailBand(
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

  /// The card's title and, on the same line, the day's high and low — or the
  /// retry button while a feed has failed.
  Widget _titleRow(
    AppLocalizations l10n,
    ThemeData theme,
    HomeWeatherPalette palette, {
    required ForecastTemperatureSeries series,
    required double inkReveal,
    required double axisReveal,
    required bool failed,
    required VoidCallback? onRetry,
  }) {
    return Row(
      children: [
        Icon(
          Icons.schedule_outlined,
          size: 16,
          color: Color.lerp(palette.secondary, palette.accent, inkReveal),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            l10n.homeForecastTitle,
            style: theme.textTheme.labelLarge?.copyWith(
              color: palette.foreground,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ),
        if (failed)
          // Localized retry labels can exceed the whole card at a
          // composed accessibility scale. Share the high/low slot.
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(foregroundColor: palette.accent),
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
                  series.max.round().toString(),
                  series.min.round().toString(),
                ),
                textAlign: TextAlign.end,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: palette.secondary,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// The temperature curve and, near full expansion, its axis.
  ///
  /// The sparkline reveals with [expansion] — grown by handing the
  /// painter a shorter box, never by clipping a full-height one, and
  /// painting opacity directly into its strokes to avoid saveLayer.
  Widget _curveRow(
    AppLocalizations l10n,
    HomeWeatherPalette palette, {
    required ForecastTemperatureSeries series,
    required int selected,
    required double expansion,
    required double axisReveal,
  }) {
    return SizedBox(
      height: _sparklineHeight * expansion,
      width: double.infinity,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: CustomPaint(
              painter: ForecastTemperatureCurvePainter(
                temps: series.temps,
                min: series.min,
                max: series.max,
                selected: selected,
                opacity: expansion,
                line: palette.accent,
                mark: palette.foreground,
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
                  series.max.round().toString(),
                  series.min.round().toString(),
                ),
                child: ExcludeSemantics(
                  child: ForecastTemperatureAxis(
                    high: l10n.homeForecastAxisTemp(
                      series.max.round().toString(),
                    ),
                    low: l10n.homeForecastAxisTemp(
                      series.min.round().toString(),
                    ),
                    color: palette.secondary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// The hour-chip strip — the *same* widget instance as last time whenever
  /// nothing it reads has changed (see [_inkSteps]).
  ForecastHourStrip _chipStrip({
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
    return _strip = ForecastHourStrip(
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

  ForecastTemperatureSeries _temperatureSeries(WeatherForecast forecast) {
    final cached = _series;
    if (identical(_seriesForecast, forecast) && cached != null) return cached;

    final series = ForecastTemperatureSeries.of(forecast.forecast);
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

/// The card's plate, the same around every state the section can be in.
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
