/// 潮汐 — the astronomical part of the tide.
///
/// Deliberately not a tide table. A real prediction needs a harbour's harmonic
/// constants, which are the ocean's response and cannot be derived from the
/// sky; the CWA publishes those and this page says so. What it *does* give is
/// the forcing, which is purely astronomical and therefore works offline: when
/// the pull peaks, whether this is a spring or a neap, and whether a perigean
/// spring — the highest water of the season, and the one to check a storm
/// surge against — is coming.
library;

import 'dart:math' as math;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/astro/tidal_forcing.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/data/presentation/observer_place.dart';
import 'package:dpip/features/data/presentation/widgets/astro_card.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

const Duration _taiwanOffset = Duration(hours: 8);

class TidePage extends StatelessWidget {
  const TidePage({super.key});

  static final DateFormat _clock = DateFormat('HH:mm');
  static final DateFormat _date = DateFormat('yyyy/MM/dd');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final town = observerTown(context);
    final now = AppTime.utc;
    final today = AppTime.taipei(now);
    final dayStart = DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).subtract(_taiwanOffset);

    if (town == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tideTitle)),
        body: const SizedBox.shrink(),
      );
    }

    final forcing = TidalForcing.at(
      now,
      latitude: town.lat,
      longitude: town.lng,
    );
    final extremes = TidalForcing.extremes(
      dayStart,
      latitude: town.lat,
      longitude: town.lng,
    );
    final curveMetres = List<double>.generate(25, (hour) {
      final at = dayStart.add(Duration(hours: hour));
      return TidalForcing.at(
        at,
        latitude: town.lat,
        longitude: town.lng,
      ).equilibriumMetres;
    }, growable: false);
    final perigean = TidalForcing.nextPerigeanSpring(now);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tideTitle)),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceContainerHigh.withValues(
                  alpha: isDark ? 0.65 : 0.85,
                ),
                borderRadius: AppRadius.medium,
                border: Border.all(
                  color: colors.outlineVariant.withValues(
                    alpha: isDark ? 0.30 : 0.45,
                  ),
                  width: 0.8,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm + 2,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.info_outline,
                        size: 16,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        l10n.tideDisclaimer,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _TideCurveHero(
            metres: curveMetres,
            nowHourFraction: today.hour + today.minute / 60.0,
            nowMetres: forcing.equilibriumMetres,
          ),
          SectionHeader(
            l10n.tideSectionNow,
            trailing: Text(
              town.fullName,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          AstroReadings(
            rows: [
              (
                Icons.waves_outlined,
                l10n.tidePhase,
                switch (forcing.phase) {
                  TidePhase.spring => l10n.tideSpring,
                  TidePhase.neap => l10n.tideNeap,
                  TidePhase.middling => l10n.tideMiddling,
                },
              ),
              (
                Icons.straighten_outlined,
                l10n.tideLunarDistanceFactor,
                // l10n-ignore: a multiplier
                '${forcing.distanceFactor.toStringAsFixed(2)}×',
              ),
              (
                Icons.trending_up_outlined,
                l10n.tideEquilibrium,
                // l10n-ignore: metres, with the unit localised beside it
                '${forcing.equilibriumMetres.toStringAsFixed(2)} ${l10n.tideMetres}',
              ),
              if (perigean != null)
                (
                  Icons.warning_amber_outlined,
                  l10n.tidePerigeanSpring,
                  _date.format(AppTime.taipei(perigean)),
                ),
            ],
          ),
          SectionHeader(l10n.tideSectionTurningPoints),
          AstroReadings(
            rows: [
              for (final extreme in extremes)
                (
                  extreme.isHigh ? Icons.arrow_upward : Icons.arrow_downward,
                  extreme.isHigh ? l10n.tideHigh : l10n.tideLow,
                  _clock.format(AppTime.taipei(extreme.at)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Live 24-hour equilibrium tidal forcing wave hero card at the top of
/// [TidePage].
class _TideCurveHero extends StatelessWidget {
  const _TideCurveHero({
    required this.metres,
    required this.nowHourFraction,
    required this.nowMetres,
  });

  final List<double> metres;
  final double nowHourFraction;
  final double nowMetres;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final tideAccent =
        (isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E)).vision;

    return AstroCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 98,
            child: CustomPaint(
              painter: _TideForcingWavePainter(
                metres: metres,
                nowHourFraction: nowHourFraction,
                nowMetres: nowMetres,
                accent: tideAccent,
                midlineColor: colors.outlineVariant,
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

class _TideForcingWavePainter extends CustomPainter {
  const _TideForcingWavePainter({
    required this.metres,
    required this.nowHourFraction,
    required this.nowMetres,
    required this.accent,
    required this.midlineColor,
    required this.orbCenter,
  });

  final List<double> metres;
  final double nowHourFraction;
  final double nowMetres;
  final Color accent;
  final Color midlineColor;
  final Color orbCenter;

  @override
  void paint(Canvas canvas, Size size) {
    if (metres.length < 2 || size.width <= 0 || size.height <= 0) return;

    var maxAbs = 0.25;
    for (final m in metres) {
      if (m.abs() > maxAbs) maxAbs = m.abs();
    }
    const pad = 10.0;
    final midY = size.height / 2;
    final amp = size.height / 2 - pad;

    double yFor(double v) => midY - (v / maxAbs).clamp(-1.0, 1.0) * amp;

    // Dashed 0 m equilibrium line.
    final dashPaint = Paint()
      ..color = midlineColor
      ..strokeWidth = 1.0;
    for (var x = 0.0; x < size.width; x += 9.0) {
      canvas.drawLine(
        Offset(x, midY),
        Offset(math.min(x + 5.0, size.width), midY),
        dashPaint,
      );
    }

    final stepX = size.width / (metres.length - 1);
    final pts = [
      for (var i = 0; i < metres.length; i++)
        Offset(i * stepX, yFor(metres[i])),
    ];
    final path = _catmullRomPath(pts);

    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.30),
            accent.withValues(alpha: 0.03),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    final nowX = (nowHourFraction.clamp(0.0, 24.0) / 24.0) * size.width;
    final nowY = yFor(nowMetres);
    canvas.drawCircle(
      Offset(nowX, nowY),
      9.5,
      Paint()..color = accent.withValues(alpha: 0.24),
    );
    canvas.drawCircle(Offset(nowX, nowY), 5.0, Paint()..color = accent);
    canvas.drawCircle(Offset(nowX, nowY), 2.2, Paint()..color = orbCenter);
  }

  @override
  bool shouldRepaint(covariant _TideForcingWavePainter old) =>
      old.metres != metres ||
      old.nowHourFraction != nowHourFraction ||
      old.nowMetres != nowMetres ||
      old.accent != accent ||
      old.midlineColor != midlineColor;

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
