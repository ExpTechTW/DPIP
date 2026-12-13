/// The Sun: one day's light, and the year's solar terms.
///
/// Computed on the device from `core/astro/` — the same Meeus solar series the
/// moon page reads for the phase, so the two pages can never disagree about
/// where the Sun is.
///
/// The twilights are here for more than stargazing. Civil twilight is the
/// boundary of working outdoors without light, which is what an evacuation
/// window or a night search is planned against — so it is given as a span, not
/// a single time, and sits above the photographers' golden hour rather than
/// among it.
library;

import 'dart:math' as math;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/astro/solar_terms.dart';
import 'package:dpip/core/astro/sun_ephemeris.dart';
import 'package:dpip/core/astro/sun_events.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/data/presentation/observer_place.dart';
import 'package:dpip/features/data/presentation/widgets/astro_card.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Taiwan's fixed offset — the wall clock every time on this page is read in.
const Duration _taiwanOffset = Duration(hours: 8);

class SunPage extends StatelessWidget {
  const SunPage({super.key});

  // Numeric formats only, so no `intl` locale symbol data is needed.
  static final DateFormat _clock = DateFormat('HH:mm');
  static final DateFormat _dayMonth = DateFormat('M/d');

  static const List<String> _compass16 = [
    'N',
    'NNE',
    'NE',
    'ENE',
    'E',
    'ESE',
    'SE',
    'SSE',
    'S',
    'SSW',
    'SW',
    'WSW',
    'W',
    'WNW',
    'NW',
    'NNW',
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final town = observerTown(context);
    final now = AppTime.utc;
    final today = AppTime.taipei(now);
    final dayStart = DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).subtract(_taiwanOffset);

    final events = town == null
        ? null
        : SunEvents.of(dayStart, latitude: town.lat, longitude: town.lng);
    final sunLook = town == null
        ? null
        : SunEvents.lookFrom(now, latitude: town.lat, longitude: town.lng);
    final hourlyAltitudes = town == null
        ? null
        : List<double>.generate(25, (hour) {
            final instant = dayStart.add(Duration(hours: hour));
            return SunEvents.lookFrom(
                  instant,
                  latitude: town.lat,
                  longitude: town.lng,
                ).altitude *
                180 /
                math.pi;
          }, growable: false);
    final equationOfTime = SunEphemeris.at(now).equationOfTime;
    final (nextTerm, nextTermAt) = SolarTerms.upcoming(now);
    final terms = SolarTerms.ofYear(today.year, offset: _taiwanOffset);

    String at(DateTime? utc) =>
        utc == null ? l10n.moonNoEvent : _clock.format(AppTime.taipei(utc));

    final dividerColor = colors.outlineVariant.withValues(
      alpha: isDark ? 0.32 : 0.45,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.sunTitle)),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (hourlyAltitudes != null && sunLook != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _SolarArcHero(
              altitudesDeg: hourlyAltitudes,
              nowHourFraction: today.hour + today.minute / 60.0,
              nowAltitudeDeg: sunLook.altitude * 180 / math.pi,
              azimuthLabel: _compass16[sunLook.compassIndex],
              altitudeLabel: l10n.planetAltitude,
            ),
          ],
          SectionHeader(
            l10n.sunSectionDaylight,
            trailing: town == null
                ? null
                : Text(
                    town.fullName,
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
          ),
          AstroReadings(
            rows: [
              (Icons.wb_twilight_outlined, l10n.sunRise, at(events?.rise)),
              (Icons.wb_sunny_outlined, l10n.sunNoon, at(events?.noon)),
              (Icons.nights_stay_outlined, l10n.sunSet, at(events?.set)),
              (
                Icons.hourglass_bottom_outlined,
                l10n.sunDayLength,
                events == null ? l10n.moonNoEvent : _span(events.dayLength),
              ),
            ],
          ),
          SectionHeader(l10n.sunSectionTwilight),
          AstroCard(
            child: Column(
              children: [
                AstroSpan(
                  icon: Icons.brightness_5_outlined,
                  label: l10n.sunTwilightCivil,
                  from: at(events?.civilDawn),
                  to: at(events?.civilDusk),
                ),
                Divider(
                  height: 1,
                  indent: AppSpacing.lg + 32 + AppSpacing.md,
                  endIndent: AppSpacing.lg,
                  color: dividerColor,
                ),
                AstroSpan(
                  icon: Icons.brightness_4_outlined,
                  label: l10n.sunTwilightNautical,
                  from: at(events?.nauticalDawn),
                  to: at(events?.nauticalDusk),
                ),
                Divider(
                  height: 1,
                  indent: AppSpacing.lg + 32 + AppSpacing.md,
                  endIndent: AppSpacing.lg,
                  color: dividerColor,
                ),
                AstroSpan(
                  icon: Icons.brightness_2_outlined,
                  label: l10n.sunTwilightAstronomical,
                  from: at(events?.astronomicalDawn),
                  to: at(events?.astronomicalDusk),
                ),
              ],
            ),
          ),
          SectionHeader(l10n.sunSectionLight),
          AstroCard(
            child: Column(
              children: [
                AstroSpan(
                  icon: Icons.wb_iridescent_outlined,
                  label: l10n.sunGoldenHourMorning,
                  from: at(events?.blueMorningStart),
                  to: at(events?.goldenMorningEnd),
                ),
                Divider(
                  height: 1,
                  indent: AppSpacing.lg + 32 + AppSpacing.md,
                  endIndent: AppSpacing.lg,
                  color: dividerColor,
                ),
                AstroSpan(
                  icon: Icons.wb_incandescent_outlined,
                  label: l10n.sunGoldenHourEvening,
                  from: at(events?.goldenEveningStart),
                  to: at(events?.blueEveningEnd),
                ),
                Divider(
                  height: 1,
                  indent: AppSpacing.lg + 32 + AppSpacing.md,
                  endIndent: AppSpacing.lg,
                  color: dividerColor,
                ),
                AstroSpan(
                  icon: Icons.water_outlined,
                  label: l10n.sunBlueHour,
                  from: at(events?.blueEveningEnd),
                  to: at(events?.nauticalDusk),
                ),
              ],
            ),
          ),
          SectionHeader(l10n.sunSectionSundial),
          AstroReadings(
            rows: [
              (
                Icons.schedule_outlined,
                l10n.sunEquationOfTime,
                _signedMinutes(equationOfTime, l10n),
              ),
              (
                Icons.eco_outlined,
                l10n.solarTermNext,
                '${solarTermName(l10n, nextTerm)} '
                    '${_dayMonth.format(AppTime.taipei(nextTermAt))}',
              ),
            ],
          ),
          SectionHeader(l10n.sunSectionTerms),
          AstroCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Column(
              children: [
                for (final (term, instant) in terms)
                  _TermRow(
                    name: solarTermName(l10n, term),
                    stamp:
                        '${_dayMonth.format(AppTime.taipei(instant))} '
                        '${_clock.format(AppTime.taipei(instant))}',
                    isMajor: term.isMajor,
                    isNext: term == nextTerm,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// `H:MM` daylight duration.
  static String _span(Duration duration) =>
      // l10n-ignore: digits and a colon
      '${duration.inHours}:'
      '${(duration.inMinutes % 60).toString().padLeft(2, '0')}';

  static String _signedMinutes(Duration value, AppLocalizations l10n) {
    final minutes = value.inSeconds / 60;
    // l10n-ignore: a signed number; the unit word is localised beside it
    final text = '${minutes >= 0 ? '+' : ''}${minutes.toStringAsFixed(1)}';
    return '$text ${l10n.sunMinutes}';
  }
}

/// Live 24-hour astronomical solar trajectory hero card at the top of [SunPage].
class _SolarArcHero extends StatelessWidget {
  const _SolarArcHero({
    required this.altitudesDeg,
    required this.nowHourFraction,
    required this.nowAltitudeDeg,
    required this.azimuthLabel,
    required this.altitudeLabel,
  });

  final List<double> altitudesDeg;
  final double nowHourFraction;
  final double nowAltitudeDeg;
  final String azimuthLabel;
  final String altitudeLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final sunAccent =
        (isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706)).vision;
    final signedAlt =
        '${nowAltitudeDeg >= 0 ? '+' : ''}${nowAltitudeDeg.toStringAsFixed(1)}°';

    return AstroCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.wb_sunny_outlined, size: 16, color: sunAccent),
              const SizedBox(width: AppSpacing.xs + 2),
              Text(
                altitudeLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                '$signedAlt · $azimuthLabel',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: sunAccent,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 112,
            child: CustomPaint(
              painter: _SunPathPainter(
                altitudesDeg: altitudesDeg,
                nowHourFraction: nowHourFraction,
                nowAltitudeDeg: nowAltitudeDeg,
                sunColor: sunAccent,
                nightColor: colors.onSurfaceVariant.withValues(alpha: 0.35),
                horizonColor: colors.outlineVariant,
                orbCenter: colors.surface,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final tick in const [
                '00:00',
                '06:00',
                '12:00',
                '18:00',
                '24:00',
              ])
                Text(
                  tick,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SunPathPainter extends CustomPainter {
  const _SunPathPainter({
    required this.altitudesDeg,
    required this.nowHourFraction,
    required this.nowAltitudeDeg,
    required this.sunColor,
    required this.nightColor,
    required this.horizonColor,
    required this.orbCenter,
  });

  final List<double> altitudesDeg;
  final double nowHourFraction;
  final double nowAltitudeDeg;
  final Color sunColor;
  final Color nightColor;
  final Color horizonColor;
  final Color orbCenter;

  @override
  void paint(Canvas canvas, Size size) {
    if (altitudesDeg.length < 2 || size.width <= 0 || size.height <= 0) return;

    var minAlt = -45.0;
    var maxAlt = 45.0;
    for (final a in altitudesDeg) {
      if (a < minAlt) minAlt = a;
      if (a > maxAlt) maxAlt = a;
    }
    const padTop = 12.0;
    const padBot = 10.0;
    final usableH = size.height - padTop - padBot;
    final span = math.max(20.0, maxAlt - minAlt);

    double yFor(double deg) =>
        padTop + (1 - ((deg - minAlt) / span).clamp(0.0, 1.0)) * usableH;

    final horizonY = yFor(0);
    final twilightY = yFor(-6);

    // Subtle twilight band (0° to -6°).
    canvas.drawRect(
      Rect.fromLTRB(0, horizonY, size.width, twilightY),
      Paint()..color = sunColor.withValues(alpha: 0.08),
    );

    final stepX = size.width / (altitudesDeg.length - 1);
    final pts = [
      for (var i = 0; i < altitudesDeg.length; i++)
        Offset(i * stepX, yFor(altitudesDeg[i])),
    ];
    final path = _catmullRomPath(pts);

    // Above-horizon sunlit dome.
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, horizonY));
    final dome = Path.from(path)
      ..lineTo(size.width, horizonY)
      ..lineTo(0, horizonY)
      ..close();
    canvas.drawPath(
      dome,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            sunColor.withValues(alpha: 0.34),
            sunColor.withValues(alpha: 0.04),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, horizonY)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = sunColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // Below-horizon track.
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0, horizonY, size.width, size.height - horizonY),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = nightColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // Dashed horizon line.
    final dashPaint = Paint()
      ..color = horizonColor
      ..strokeWidth = 1.0;
    for (var x = 0.0; x < size.width; x += 9.0) {
      canvas.drawLine(
        Offset(x, horizonY),
        Offset(math.min(x + 5.0, size.width), horizonY),
        dashPaint,
      );
    }

    // Live solar marker orb.
    final nowX = (nowHourFraction.clamp(0.0, 24.0) / 24.0) * size.width;
    final nowY = yFor(nowAltitudeDeg);
    final activeColor = nowAltitudeDeg >= 0 ? sunColor : nightColor;
    canvas.drawCircle(
      Offset(nowX, nowY),
      10,
      Paint()..color = activeColor.withValues(alpha: 0.24),
    );
    canvas.drawCircle(Offset(nowX, nowY), 5.2, Paint()..color = activeColor);
    canvas.drawCircle(Offset(nowX, nowY), 2.3, Paint()..color = orbCenter);
  }

  @override
  bool shouldRepaint(covariant _SunPathPainter old) =>
      old.altitudesDeg != altitudesDeg ||
      old.nowHourFraction != nowHourFraction ||
      old.nowAltitudeDeg != nowAltitudeDeg ||
      old.sunColor != sunColor ||
      old.nightColor != nightColor ||
      old.horizonColor != horizonColor;

  static Path _catmullRomPath(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = i == 0 ? pts[i] : pts[i - 1];
      final p1 = pts[i];
      final p2 = pts[i + 1];
      final p3 = i + 2 < pts.length ? pts[i + 2] : pts[i + 1];
      final cp1 = Offset(
        p1.dx + (p2.dx - p0.dx) / 6,
        p1.dy + (p2.dy - p0.dy) / 6,
      );
      final cp2 = Offset(
        p2.dx - (p3.dx - p1.dx) / 6,
        p2.dy - (p3.dy - p1.dy) / 6,
      );
      path.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p2.dx, p2.dy);
    }
    return path;
  }
}

class _TermRow extends StatelessWidget {
  const _TermRow({
    required this.name,
    required this.stamp,
    required this.isMajor,
    required this.isNext,
  });

  final String name;
  final String stamp;

  /// 中氣 — the twelve that anchor the lunisolar calendar. Emphasised because
  /// the distinction is real and invisible otherwise.
  final bool isMajor;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 1,
      ),
      decoration: isNext
          ? BoxDecoration(
              color: colors.primaryContainer.withValues(alpha: 0.55),
              borderRadius: AppRadius.small,
            )
          : null,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 10,
            child: isMajor
                ? Icon(Icons.circle, size: 6, color: colors.primary)
                : null,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              name,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: isNext
                    ? FontWeight.w700
                    : isMajor
                    ? FontWeight.w600
                    : FontWeight.w400,
                color: isNext ? colors.onPrimaryContainer : null,
              ),
            ),
          ),
          Text(
            stamp,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: isNext
                  ? colors.onPrimaryContainer
                  : colors.onSurfaceVariant,
              fontWeight: isNext ? FontWeight.w600 : FontWeight.w400,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// The localised name of a solar term.
String solarTermName(AppLocalizations l10n, SolarTerm term) => switch (term) {
  SolarTerm.vernalEquinox => l10n.solarTermVernalEquinox,
  SolarTerm.pureBrightness => l10n.solarTermPureBrightness,
  SolarTerm.grainRain => l10n.solarTermGrainRain,
  SolarTerm.startOfSummer => l10n.solarTermStartOfSummer,
  SolarTerm.grainFull => l10n.solarTermGrainFull,
  SolarTerm.grainInEar => l10n.solarTermGrainInEar,
  SolarTerm.summerSolstice => l10n.solarTermSummerSolstice,
  SolarTerm.minorHeat => l10n.solarTermMinorHeat,
  SolarTerm.majorHeat => l10n.solarTermMajorHeat,
  SolarTerm.startOfAutumn => l10n.solarTermStartOfAutumn,
  SolarTerm.endOfHeat => l10n.solarTermEndOfHeat,
  SolarTerm.whiteDew => l10n.solarTermWhiteDew,
  SolarTerm.autumnalEquinox => l10n.solarTermAutumnalEquinox,
  SolarTerm.coldDew => l10n.solarTermColdDew,
  SolarTerm.frostDescent => l10n.solarTermFrostDescent,
  SolarTerm.startOfWinter => l10n.solarTermStartOfWinter,
  SolarTerm.minorSnow => l10n.solarTermMinorSnow,
  SolarTerm.majorSnow => l10n.solarTermMajorSnow,
  SolarTerm.winterSolstice => l10n.solarTermWinterSolstice,
  SolarTerm.minorCold => l10n.solarTermMinorCold,
  SolarTerm.majorCold => l10n.solarTermMajorCold,
  SolarTerm.startOfSpring => l10n.solarTermStartOfSpring,
  SolarTerm.rainWater => l10n.solarTermRainWater,
  SolarTerm.awakeningOfInsects => l10n.solarTermAwakeningOfInsects,
};
