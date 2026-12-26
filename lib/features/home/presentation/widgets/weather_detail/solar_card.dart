import 'dart:math' as math;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/detail_card_parts.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/sun_arc_painter.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_detail_summaries.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/astro/astro_labels.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Full width: the sun's path today, daylight, twilight and light windows, the
/// lunar date and the next solar term.
class HomeSolarCard extends StatelessWidget {
  const HomeSolarCard({
    super.key,
    required this.daily,
    required this.live,
    required this.palette,
    required this.l10n,
    required this.monthDayFmt,
  });

  final HomeDailyAstroBundle daily;
  final HomeMinuteAstroSnapshot live;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;
  final DateFormat monthDayFmt;

  String _fmtClock(DateTime? utc) =>
      utc == null ? '—' : clockFormat.format(AppTime.taipei(utc));

  String _fmtWindow(DateTime? start, DateTime? end) {
    if (start == null || end == null) return '—';
    return '${_fmtClock(start)}–${_fmtClock(end)}';
  }

  String _fmtDayLength(Duration d) {
    final hours = d.inHours;
    final mins = d.inMinutes.remainder(60);
    return '${hours}h ${mins.toString().padLeft(2, '0')}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final events = daily.sunEvents;
    final altDeg = live.sunLook.altitude * 180 / math.pi;
    final azCompass = compassPoints[live.sunLook.compassIndex];
    final altBadge =
        '${l10n.planetAltitude} ${altDeg >= 0 ? '+' : ''}${altDeg.toStringAsFixed(1)}° · $azCompass';

    final lunar = daily.lunarDate;
    final lunarText =
        '${lunar.sexagenaryYear} · ${l10n.almanacLunarDate(lunar.isLeapMonth ? l10n.almanacLeapPrefix : '', lunar.month, lunar.day)}';
    final termText =
        '${solarTermName(l10n, daily.nextSolarTerm)} · ${monthDayFmt.format(AppTime.taipei(daily.nextSolarTermAt))}';

    return HomeBentoCard(
      palette: palette,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeCardTitleRow(
            icon: Icons.wb_sunny_outlined,
            title: l10n.sunTitle,
            palette: palette,
            trailing: Text(
              altBadge,
              textAlign: TextAlign.end,
              style: theme.textTheme.labelSmall?.copyWith(
                color: palette.accent,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 82,
            child: CustomPaint(
              painter: HomeSunArcPainter(
                altitudesDeg: daily.sunAltitudesDeg,
                nowHourFraction: live.taipeiHourFraction,
                nowAltitudeDeg: altDeg,
                accent: palette.accent,
                foreground: palette.foreground,
                horizonColor: palette.divider,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          // 4-column headline: Sunrise / Solar Noon / Sunset / Day Length.
          Row(
            children: [
              Expanded(
                child: HomeMiniColumnStat(
                  label: l10n.sunRise,
                  value: _fmtClock(events.rise),
                  palette: palette,
                ),
              ),
              Expanded(
                child: HomeMiniColumnStat(
                  label: l10n.sunNoon,
                  value: _fmtClock(events.noon),
                  palette: palette,
                ),
              ),
              Expanded(
                child: HomeMiniColumnStat(
                  label: l10n.sunSet,
                  value: _fmtClock(events.set),
                  palette: palette,
                ),
              ),
              Expanded(
                child: HomeMiniColumnStat(
                  label: l10n.sunDayLength,
                  value: _fmtDayLength(events.dayLength),
                  palette: palette,
                ),
              ),
            ],
          ),
          HomeHairline(color: palette.divider),
          // Twilight & photography light windows.
          HomeMetricLine(
            label: l10n.sunGoldenHourMorning,
            value: _fmtWindow(events.blueMorningStart, events.goldenMorningEnd),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.sunGoldenHourEvening,
            value: _fmtWindow(events.goldenEveningStart, events.blueEveningEnd),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.sunTwilightCivil,
            value: _fmtWindow(events.civilDawn, events.civilDusk),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.sunTwilightNautical,
            value: _fmtWindow(events.nauticalDawn, events.nauticalDusk),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          HomeMetricLine(
            label: l10n.sunTwilightAstronomical,
            value: _fmtWindow(events.astronomicalDawn, events.astronomicalDusk),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          // Lunar calendar & next solar term strip.
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs + 2,
            children: [
              HomeCompactStatChip(
                icon: Icons.calendar_today_outlined,
                label: '${l10n.almanacLunar} · $lunarText',
                palette: palette,
              ),
              HomeCompactStatChip(
                icon: Icons.eco_outlined,
                label: '${l10n.solarTermNext} · $termText',
                palette: palette,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
