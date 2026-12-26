import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/detail_card_parts.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/pressure_gauge_painter.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_detail_summaries.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Barometric pressure on an arc gauge, its change and its 24-hour range.
class HomePressureCard extends StatelessWidget {
  const HomePressureCard({
    super.key,
    required this.pressure,
    required this.referenceHpa,
    required this.trendSummary,
    required this.palette,
    required this.l10n,
  });

  final double? pressure;
  final double referenceHpa;
  final HomeTrendSummary? trendSummary;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final delta3h = trendSummary?.pressureDelta3h;
    final String primaryLabel;
    final String primaryValue;
    if (delta3h != null) {
      primaryLabel = 'Δ 3h';
      primaryValue =
          '${delta3h >= 0 ? '+' : ''}${delta3h.toStringAsFixed(1)} hPa';
    } else if (pressure != null) {
      final delta = pressure! - referenceHpa;
      primaryLabel = 'Δ ${referenceHpa.round()}';
      primaryValue = '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)} hPa';
    } else {
      primaryLabel = 'Δ ${referenceHpa.round()}';
      primaryValue = '—';
    }

    final minP = trendSummary?.minPressure24h;
    final maxP = trendSummary?.maxPressure24h;
    final range24h = minP != null && maxP != null
        ? '${minP.toStringAsFixed(0)}–${maxP.toStringAsFixed(0)}'
        : null;

    return HomeBentoCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeCardTitleRow(
            icon: Icons.speed_outlined,
            title: l10n.mapLayerPressure,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          SizedBox(
            height: 76,
            child: CustomPaint(
              painter: HomePressureGaugePainter(
                pressure: pressure,
                referenceHpa: referenceHpa,
                trackColor: palette.cardInnerFill,
                tickColor: palette.secondary,
                accent: palette.accent,
                foreground: palette.foreground,
              ),
              child: Align(
                alignment: const Alignment(0, 0.55),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        pressure == null ? '—' : pressure!.toStringAsFixed(1),
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: palette.foreground,
                          fontWeight: FontWeight.w700,
                          height: 1.0,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        'hPa',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: palette.secondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: primaryLabel,
            value: primaryValue,
            palette: palette,
          ),
          if (range24h != null) ...[
            const SizedBox(height: AppSpacing.xs),
            HomeMetricLine(
              label: l10n.trendRange24h,
              value: range24h,
              palette: palette,
            ),
          ],
        ],
      ),
    );
  }
}
