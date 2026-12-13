/// The planets, tonight.
///
/// Ordered by what actually decides whether you can see one: how high it gets,
/// not how far out it orbits. A planet below the horizon or inside the Sun's
/// glare is listed as such rather than given a magnitude that implies it is
/// there to be seen — magnitude answers "how bright", never "is it visible".
///
/// Computed on the device from JPL's Keplerian elements (`core/astro/
/// planet_ephemeris.dart`), pinned against JPL Horizons.
library;

import 'dart:math' as math;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/astro/planet_ephemeris.dart';
import 'package:dpip/core/astro/sky_position.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/data/presentation/observer_place.dart';
import 'package:dpip/features/data/presentation/widgets/astro_card.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

const Duration _taiwanOffset = Duration(hours: 8);

/// Below this elongation a planet is lost in twilight whatever its magnitude.
const double _glareElongation = 15;

class PlanetsPage extends StatelessWidget {
  const PlanetsPage({super.key});

  static final DateFormat _clock = DateFormat('HH:mm');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final town = observerTown(context);
    final now = AppTime.utc;
    final today = AppTime.taipei(now);
    final dayStart = DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).subtract(_taiwanOffset);

    final observer = town == null
        ? null
        : Observer(latitude: town.lat, longitude: town.lng);

    // `PlanetEphemeris.at` solves Kepler three times — Earth, the planet, then
    // the planet again for light-time — not a lookup, so bind it once per
    // planet and reuse it for the horizontal look-up below.
    final entries = <_Entry>[];
    for (final planet in Planet.values) {
      final body = PlanetEphemeris.at(planet, now);
      entries.add(
        _Entry(
          planet: planet,
          body: body,
          now: observer?.lookAt(body.equatorial, now),
          events: observer == null
              ? null
              : RiseSet.solve(
                  from: dayStart,
                  observer: observer,
                  track: PlanetEphemeris.trackOf(planet),
                  horizon: (_) => pointHorizon,
                ),
        ),
      );
    }
    entries.sort((a, b) => b.rank.compareTo(a.rank));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.planetsTitle)),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          SectionHeader(
            l10n.planetsSectionTonight,
            trailing: town == null
                ? null
                : Text(
                    town.fullName,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
          ),
          for (final entry in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: AstroCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: _PlanetTile(entry: entry, clock: _clock),
              ),
            ),
        ],
      ),
    );
  }
}

/// A planet with everything the tile needs, resolved once.
class _Entry {
  _Entry({
    required this.planet,
    required this.body,
    required this.now,
    required this.events,
  });

  final Planet planet;
  final PlanetEphemeris body;
  final Horizontal? now;
  final RiseSet? events;

  bool get isUp => (now?.altitude ?? -1) > 0;
  bool get isInGlare => body.elongation * 180 / math.pi < _glareElongation;

  /// Sort key: up and clear of the Sun first, then by brightness. A dim planet
  /// you can actually see beats a bright one that has set.
  double get rank {
    if (isInGlare) return -100;
    if (!isUp) return -50 - body.magnitude;
    return 10 - body.magnitude;
  }
}

class _PlanetTile extends StatelessWidget {
  const _PlanetTile({required this.entry, required this.clock});

  final _Entry entry;
  final DateFormat clock;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final body = entry.body;

    final status = entry.isInGlare
        ? l10n.planetInGlare
        : entry.isUp
        ? l10n.planetUp
        : l10n.planetDown;
    final statusColor = entry.isInGlare
        ? colors.onSurfaceVariant
        : entry.isUp
        ? colors.primary
        : colors.onSurfaceVariant;

    String time(DateTime? at) =>
        at == null ? l10n.moonNoEvent : clock.format(AppTime.taipei(at));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox.square(
              dimension: 34,
              child: CustomPaint(
                painter: _PlanetOrbPainter(planet: entry.planet),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                planetName(l10n, entry.planet),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm + 2,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: isDark ? 0.18 : 0.12),
                borderRadius: AppRadius.large,
                border: Border.all(
                  color: statusColor.withValues(alpha: isDark ? 0.34 : 0.24),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (entry.isUp && !entry.isInGlare) ...[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs + 1),
                  ],
                  Text(
                    status,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _Fact(
              label: l10n.planetMagnitude,
              // l10n-ignore: a signed number
              value: body.magnitude.toStringAsFixed(1),
            ),
            _Fact(
              label: l10n.planetElongation,
              // l10n-ignore: degree symbol
              value: '${(body.elongation * 180 / math.pi).round()}°',
            ),
            _Fact(
              label: l10n.planetSky,
              value: body.isEvening ? l10n.planetEvening : l10n.planetMorning,
            ),
            _Fact(
              label: l10n.planetDistance,
              // l10n-ignore: the unit word is localised beside it
              value: '${body.distanceAu.toStringAsFixed(2)} ${l10n.planetAu}',
            ),
            if (entry.now != null && entry.isUp)
              _Fact(
                label: l10n.planetAltitude,
                // l10n-ignore: degree symbol
                value: '${(entry.now!.altitude * 180 / math.pi).round()}°',
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest.withValues(
              alpha: isDark ? 0.36 : 0.55,
            ),
            borderRadius: AppRadius.small,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _TimePoint(
                  icon: Icons.arrow_upward,
                  text: time(entry.events?.rise),
                ),
                _TimePoint(
                  icon: Icons.vertical_align_top,
                  text: time(entry.events?.transit),
                ),
                _TimePoint(
                  icon: Icons.arrow_downward,
                  text: time(entry.events?.set),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TimePoint extends StatelessWidget {
  const _TimePoint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: colors.onSurfaceVariant),
        const SizedBox(width: AppSpacing.xs),
        Text(
          text,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Custom-painted miniature planet disc with shaded sphere + Saturn's ring.
class _PlanetOrbPainter extends CustomPainter {
  const _PlanetOrbPainter({required this.planet});

  final Planet planet;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final (Color lit, Color shade, bool ringed) = switch (planet) {
      Planet.mercury => (
        const Color(0xFFCBD5E1).vision,
        const Color(0xFF64748B).vision,
        false,
      ),
      Planet.venus => (
        const Color(0xFFFEF3C7).vision,
        const Color(0xFFD97706).vision,
        false,
      ),
      Planet.mars => (
        const Color(0xFFFCA5A5).vision,
        const Color(0xFFB91C1C).vision,
        false,
      ),
      Planet.jupiter => (
        const Color(0xFFFDE68A).vision,
        const Color(0xFFB45309).vision,
        false,
      ),
      Planet.saturn => (
        const Color(0xFFFEF08A).vision,
        const Color(0xFFA16207).vision,
        true,
      ),
      Planet.uranus => (
        const Color(0xFFA5F3FC).vision,
        const Color(0xFF0891B2).vision,
        false,
      ),
      Planet.neptune => (
        const Color(0xFF93C5FD).vision,
        const Color(0xFF1D4ED8).vision,
        false,
      ),
    };

    final r = ringed ? size.width * 0.29 : size.width * 0.38;

    // Soft atmospheric halo.
    canvas.drawCircle(
      center,
      r + 3.2,
      Paint()..color = lit.withValues(alpha: 0.16),
    );

    // Back half of Saturn's ring.
    if (ringed) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(-0.34);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 3.1, height: r * 0.95),
        Paint()
          ..color = lit.withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      canvas.restore();
    }

    // Lit planetary sphere.
    final rect = Rect.fromCircle(center: center, radius: r);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          radius: 0.95,
          colors: [lit, shade],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _PlanetOrbPainter old) => old.planet != planet;
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(
          alpha: isDark ? 0.36 : 0.55,
        ),
        borderRadius: AppRadius.small,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm + 2,
          vertical: AppSpacing.xs + 2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            Text(
              value,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The localised name of a planet.
String planetName(AppLocalizations l10n, Planet planet) => switch (planet) {
  Planet.mercury => l10n.planetMercury,
  Planet.venus => l10n.planetVenus,
  Planet.mars => l10n.planetMars,
  Planet.jupiter => l10n.planetJupiter,
  Planet.saturn => l10n.planetSaturn,
  Planet.uranus => l10n.planetUranus,
  Planet.neptune => l10n.planetNeptune,
};
