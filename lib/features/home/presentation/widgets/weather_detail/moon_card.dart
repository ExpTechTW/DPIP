import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/detail_card_parts.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/moon_disc_painter.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_detail_summaries.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/astro/astro_labels.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Moon phase disc, rise and set, distance and the next full moon.
class HomeMoonCard extends StatelessWidget {
  const HomeMoonCard({
    super.key,
    required this.daily,
    required this.live,
    required this.palette,
    required this.l10n,
    required this.monthDayFmt,
    required this.intFmt,
  });

  final HomeDailyAstroBundle daily;
  final HomeMinuteAstroSnapshot live;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;
  final DateFormat monthDayFmt;
  final NumberFormat intFmt;

  String _moonEventLabel(DateTime? utc) {
    if (utc != null) return clockFormat.format(AppTime.taipei(utc));
    return live.moonAboveHorizon ? l10n.moonAlwaysUp : l10n.moonNoEvent;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phase = live.moonPhase;
    final illumPct = (phase.brightness * 100).round();

    return HomeBentoCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeCardTitleRow(
            icon: Icons.dark_mode_outlined,
            title: l10n.moonTitle,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              SizedBox.square(
                dimension: 46,
                child: CustomPaint(
                  painter: HomeMoonDiscPainter(
                    phaseAngle: phase.angle,
                    litColor: palette.skyIsLight
                        ? const Color(0xFFFFFAEB)
                        : Colors.white,
                    glowColor: palette.accent,
                    unlitColor: palette.skyIsLight
                        ? palette.foreground.withValues(alpha: 0.28)
                        : Colors.black.withValues(alpha: 0.30),
                    rimColor: palette.skyIsLight
                        ? palette.foreground.withValues(alpha: 0.24)
                        : palette.divider,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      moonPhaseName(l10n, phase.name),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: palette.foreground,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$illumPct% · ${phase.ageInDays.toStringAsFixed(1)} ${l10n.moonDays}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: palette.secondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          HomeHairline(color: palette.divider),
          HomeMetricLine(
            label: l10n.moonRise,
            value: _moonEventLabel(daily.moonRiseSet.rise),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.moonSet,
            value: _moonEventLabel(daily.moonRiseSet.set),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.moonDistance,
            value: '${intFmt.format(phase.distanceKm.round())} km',
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.moonNextFullMoon,
            value: monthDayFmt.format(AppTime.taipei(daily.nextFullMoon)),
            palette: palette,
          ),
        ],
      ),
    );
  }
}
