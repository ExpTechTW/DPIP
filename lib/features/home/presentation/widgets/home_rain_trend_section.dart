/// Home-sheet card: next-hour per-minute precipitation as a bar chart.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/weather_sky_host.dart';
import 'package:dpip/features/home/presentation/widgets/home_rain_trend_chart.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:weather_sky/weather_sky.dart';

/// Bar chart of the coming hour's rain (one rod per minute). Y has no mm labels;
/// the bottom axis shows a few clock ticks.
///
/// Reads the live trend from [HomeWeatherController] (which follows the
/// selected township). The title carries the data's update time — the server's
/// `start` stamp as Taipei wall clock. While no data is available the chart
/// area is a grey pane: a spinner during the first fetch, an error + retry row
/// on failure — never a fabricated chart.
class HomeRainTrendSection extends StatelessWidget {
  const HomeRainTrendSection({
    super.key,
    this.reveal = 0,
    this.trend,
    this.summary,
    this.summarySource,
    this.summaryMinute = 0,
    this.rain = 0,
    this.rainOpacity,
    this.rainActive = true,
    this.sky,
    this.weatherMode = WeatherMode.auto,
  });

  /// Weather-backdrop reveal (0→1) — glass + lightened foregrounds.
  final double reveal;

  /// Live trend override (widget tests); null → the controller's own data.
  final RainHourTrend? trend;

  /// Precomputed reading for the resolved trend, supplied by [HomeContent] so
  /// the immutable 60-minute series is not reduced again on every scroll frame.
  final RainHourTrendSummary? summary;
  final RainHourTrend? summarySource;
  final int summaryMinute;

  /// The sky colour the card tints itself from — `SkyLutCache.cardAmbient`, or
  /// null when no backdrop is running. The card is a film of the sky, so
  /// without one there is nothing for it to be a film *of* and it falls back
  /// to an opaque plate.
  final Color? sky;

  /// Backdrop sky mode — decides whether card ink goes dark or white as the
  /// card dissolves into the sky.
  final WeatherMode weatherMode;

  /// How hard it is raining *on this card* (0→1): droplets clinging to its face
  /// and water splashing off its top edge. 0 leaves the card untouched.
  final double rain;

  /// Opacity of the card's rain effect, defaulting to [reveal]. Passed
  /// separately when the list scrolls so the water fades out while the card
  /// keeps its sky-adaptive palette.
  final double? rainOpacity;

  /// Whether that rain animates. False holds the water where it is — the
  /// sheet's list has come to rest scrolled, with the sky frozen behind it.
  final bool rainActive;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = HomeWeatherPalette.resolve(
      colors,
      reveal: reveal,
      sky: sky,
      weatherMode: weatherMode,
    );
    final foreground = palette.foreground;
    final secondary = palette.secondary;
    final accent = palette.accent;
    final cardColor = palette.cardFill;
    final cardBorder = palette.cardBorder;

    final controller = context.read<HomeWeatherController>();
    final controllerTrend = context
        .select<HomeWeatherController, RainHourTrend?>(
          (value) => value.hourTrend,
        );
    final loading = context.select<HomeWeatherController, bool>(
      (value) => value.loading,
    );
    final failure = context.select<HomeWeatherController, Failure?>(
      (value) => value.hourTrendFailure,
    );
    final data = trend ?? controllerTrend;
    // During an area slide the outgoing panel still holds the last
    // summary, but the chart and the header already follow the new area.
    final sameSource = data != null && identical(data, summarySource);
    final elapsed = sameSource ? summaryMinute : data?.elapsedMinutes ?? 0;
    final resolvedSummary = sameSource ? summary : data?.summaryAt(elapsed);

    // An empty `[]` response (or an all-zero series) means no rain this hour —
    // the card has nothing to chart, so it disappears. The hero block's bottom
    // card slot is taken over by the compact 24h forecast instead (see
    // `HomeContent`); this guard keeps the section a no-op wherever else it is
    // placed with a dry trend.
    if (resolvedSummary?.grade == RainHourTrendGrade.none) {
      return const SizedBox.shrink();
    }

    final Widget body;
    if (data != null) {
      body = RainTrendChart(
        data: data,
        elapsedMinutes: elapsed,
        barColor: accent,
        secondary: secondary,
      );
    } else {
      body = _NoData(
        loading: loading,
        failure: failure,
        secondary: secondary,
        accent: accent,
        fill: palette.cardInnerFill,
        onRetry: controller.refresh,
      );
    }

    // The one-line reading under the title — intensity and whether the rain
    // keeps up through the hour. Nothing for an all-dry hour.
    String? subtitle;
    if (resolvedSummary != null) {
      final s = resolvedSummary;
      subtitle = switch (s.grade) {
        RainHourTrendGrade.none => null,
        RainHourTrendGrade.scattered => l10n.homeRainTrendScattered,
        RainHourTrendGrade.light =>
          s.sustained
              ? l10n.homeRainTrendLightSustained
              : l10n.homeRainTrendLightStopping(s.stopInMinutes!),
        RainHourTrendGrade.heavy =>
          s.sustained
              ? l10n.homeRainTrendHeavySustained
              : l10n.homeRainTrendHeavyStopping(s.stopInMinutes!),
      };
    }

    return RainOnCard(
      host: weatherSkyHost,
      intensity: rain,
      // The backdrop reveal is the scene alpha: the effect fades in with the
      // sky and runs at full strength once the sheet is up.
      opacity: rainOpacity ?? reveal,
      active: rainActive,
      cornerRadius: AppRadius.lg,
      // What the water along the top edge lies on. Without it the film is
      // lit by the sky alone and reads as a dark line on a light card.
      surface: cardColor,
      // glass defaults to true: the face gets the refracting droplets, same
      // as every other card — gated off automatically once the card's own
      // position gate closes, on its way up past the fold.
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: AppRadius.large,
          border: Border.all(color: cardBorder, width: 0.8),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Keep the reading time and retry action reachable when the
              // localized heading no longer fits beside them at large scales.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.water_drop_outlined,
                        size: 16,
                        color: Color.lerp(secondary, accent, reveal),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          l10n.homeRainTrendTitle,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (data != null && failure != null)
                    TextButton(
                      onPressed: loading ? null : controller.refresh,
                      style: TextButton.styleFrom(foregroundColor: accent),
                      child: Text(l10n.commonRetry),
                    ),
                  if (data != null)
                    Text(
                      l10n.homeRainTrendUpdated(_updatedClock(data)),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: secondary,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpacing.xs + 2),
                Text(
                  subtitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              body,
            ],
          ),
        ),
      ),
    );
  }

  /// Taipei wall-clock `HH:mm` of the trend's server `start` stamp — the
  /// data's own moment, so it stays honest even if the fetch was a while ago.
  static String _updatedClock(RainHourTrend data) {
    final taipei = AppTime.taipei(data.startUtc);
    return clockFormat.format(taipei);
  }
}

/// The empty pane reserves the chart height and grows for large retry labels.
class _NoData extends StatelessWidget {
  const _NoData({
    required this.loading,
    required this.failure,
    required this.secondary,
    required this.accent,
    required this.fill,
    required this.onRetry,
  });

  final bool loading;
  final Failure? failure;
  final Color secondary;
  final Color accent;
  final Color fill;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Widget child;
    if (loading) {
      child = InlineLoading(color: secondary);
    } else if (failure != null) {
      child = Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            AppLocalizations.of(context).homeForecastEmpty,
            style: theme.textTheme.bodyMedium?.copyWith(color: secondary),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(foregroundColor: accent),
            child: Text(AppLocalizations.of(context).commonRetry),
          ),
        ],
      );
    } else {
      child = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_outlined, size: 22, color: secondary),
          const SizedBox(height: AppSpacing.xs),
          Text(
            AppLocalizations.of(context).homeRainTrendNoData,
            style: theme.textTheme.labelMedium?.copyWith(color: secondary),
          ),
        ],
      );
    }
    return Container(
      constraints: const BoxConstraints(minHeight: 120),
      decoration: BoxDecoration(color: fill, borderRadius: AppRadius.medium),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Center(child: child),
    );
  }
}
