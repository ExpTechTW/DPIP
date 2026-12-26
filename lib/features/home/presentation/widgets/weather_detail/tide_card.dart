import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/detail_card_parts.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/tide_wave_painter.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_detail_summaries.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/astro/astro_labels.dart';
import 'package:material_ui/material_ui.dart';

/// Astronomical tidal forcing: the day's curve, highs and lows and its strength.
class HomeTideCard extends StatelessWidget {
  const HomeTideCard({
    super.key,
    required this.daily,
    required this.live,
    required this.palette,
    required this.l10n,
  });

  final HomeDailyAstroBundle daily;
  final HomeMinuteAstroSnapshot live;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tide = live.tideNow;
    final phaseLabel = tidePhaseName(l10n, tide.phase);
    final pullPct = ((tide.distanceFactor - 1.0) * 100).round();
    final pullText = '${pullPct >= 0 ? '+' : ''}$pullPct%';
    final eqText =
        '${tide.equilibriumMetres >= 0 ? '+' : ''}${tide.equilibriumMetres.toStringAsFixed(2)} m';

    final highs = daily.tideExtremes
        .where((e) => e.isHigh)
        .map((e) => clockFormat.format(AppTime.taipei(e.at)))
        .take(2)
        .join(' · ');
    final lows = daily.tideExtremes
        .where((e) => !e.isHigh)
        .map((e) => clockFormat.format(AppTime.taipei(e.at)))
        .take(2)
        .join(' · ');

    return HomeBentoCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeCardTitleRow(
            icon: Icons.waves_outlined,
            title: l10n.tideTitle,
            palette: palette,
            trailing: Text(
              phaseLabel,
              textAlign: TextAlign.end,
              style: theme.textTheme.labelSmall?.copyWith(
                color: palette.accent,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 46,
            child: CustomPaint(
              painter: HomeTideWavePainter(
                metres: daily.tideCurveMetres,
                nowHourFraction: live.taipeiHourFraction,
                nowMetres: tide.equilibriumMetres,
                accent: palette.accent,
                foreground: palette.foreground,
                midlineColor: palette.divider,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          HomeHairline(color: palette.divider),
          HomeMetricLine(
            label: l10n.tideHigh,
            value: highs.isEmpty ? '—' : highs,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.tideLow,
            value: lows.isEmpty ? '—' : lows,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.tideLunarDistanceFactor,
            value: pullText,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.tideEquilibrium,
            value: eqText,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          Text(
            l10n.tideDisclaimer,
            style: theme.textTheme.labelSmall?.copyWith(
              color: palette.secondary.withValues(alpha: 0.78),
              fontSize: 9.5,
              height: 1.25,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
