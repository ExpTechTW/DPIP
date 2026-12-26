/// The `home_weather_ui` highlight: the Home weather Bento.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/home_weather_curve_painters.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/live_astro_snapshot.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/astro/astro_labels.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _ink = Colors.white;
const _tideAccent = Color(0xFF7CE8ED);

/// Runs DPIP's real offline `core/astro/` engines (`SunEvents`, `TidalForcing`,
/// `MoonPhase`) live for `AppTime.utc` at the user's selected township (or
/// Taipei when unset), plus the physical ISA elevation–pressure curve (`0 m` →
/// `3850 m`).
class HomeWeatherUiVisual extends StatefulWidget {
  const HomeWeatherUiVisual({super.key});

  @override
  State<HomeWeatherUiVisual> createState() => _HomeWeatherUiVisualState();
}

class _HomeWeatherUiVisualState extends State<HomeWeatherUiVisual> {
  // Taipei reference coordinates when no township is selected yet.
  static const double _defaultLat = 25.0330;
  static const double _defaultLng = 121.5654;

  LiveAstroSnapshot? _cache;

  LiveAstroSnapshot _resolve(BuildContext context) {
    final regionStore = _maybeRead<RegionStore>(context);
    final directory = _maybeRead<TownDirectory>(context);
    final town = directory?.byCode(regionStore?.selectedCode);
    final lat = town?.lat ?? _defaultLat;
    final lng = town?.lng ?? _defaultLng;
    final placeLabel = town?.fullName ?? '25.03°N · 121.57°E';

    final nowUtc = AppTime.utc;
    final minuteKey = nowUtc.millisecondsSinceEpoch ~/ 60000;
    final existing = _cache;
    if (existing != null &&
        existing.minuteKey == minuteKey &&
        existing.lat == lat &&
        existing.lng == lng) {
      return existing;
    }

    return _cache = LiveAstroSnapshot.at(
      nowUtc,
      minuteKey: minuteKey,
      lat: lat,
      lng: lng,
      placeLabel: placeLabel,
    );
  }

  static String _hhmm(DateTime? utc) =>
      utc == null ? '—' : clockFormat.format(utc.toLocal());

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final snap = _resolve(context);
    final sky = _SkyPalette.at(snap.sunAltDeg);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sky.stops,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _header(snap, sky),
            const SizedBox(height: AppSpacing.sm + 2),
            // Row 1: Real Solar Altitude Curve + Real Astronomical Tidal Curve
            SizedBox(
              height: 92,
              child: Row(
                children: [
                  Expanded(child: _sunTile(l10n, snap, sky)),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: _tideTile(l10n, snap, sky)),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            // Row 2: Real Moon Phase Disc + Physical ISA Elevation-Pressure
            SizedBox(
              height: 76,
              child: Row(
                children: [
                  Expanded(child: _moonTile(l10n, snap, sky)),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: _pressureTile(l10n, sky)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Live location + calibrated clock header.
  Widget _header(LiveAstroSnapshot snap, _SkyPalette sky) {
    final alt = snap.sunAltDeg;
    final sunAltLabel = '${alt >= 0 ? '+' : ''}${alt.toStringAsFixed(1)}°';
    final clockLabel = _hhmm(snap.nowLocal.toUtc());

    return Row(
      children: [
        Icon(Icons.my_location, size: 13, color: sky.muted),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            snap.placeLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _ink,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$clockLabel · $sunAltLabel',
          style: TextStyle(
            color: sky.muted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  /// The real solar altitude curve.
  Widget _sunTile(
    AppLocalizations l10n,
    LiveAstroSnapshot snap,
    _SkyPalette sky,
  ) {
    final sunRange =
        '${_hhmm(snap.sunEvents.rise)} – ${_hhmm(snap.sunEvents.set)}';

    return _SkyBentoTile(
      bg: sky.tileBg,
      border: sky.tileBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  l10n.sunTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: sky.muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      sunRange,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: CustomPaint(
              size: Size.infinite,
              painter: SolarCurvePainter(
                altitudesDeg: snap.sunCurveDeg,
                nowFrac: snap.nowFrac,
                accent: sky.accent,
                horizonColor: sky.muted.withValues(alpha: 0.35),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The real astronomical tidal curve.
  Widget _tideTile(
    AppLocalizations l10n,
    LiveAstroSnapshot snap,
    _SkyPalette sky,
  ) {
    final tideM = snap.tideNow.equilibriumMetres;
    final tideReadout = '${tideM >= 0 ? '+' : ''}${tideM.toStringAsFixed(2)} m';

    return _SkyBentoTile(
      bg: sky.tileBg,
      border: sky.tileBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${l10n.tideTitle} · ${tidePhaseName(l10n, snap.tideNow.phase)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: sky.muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      tideReadout,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: CustomPaint(
              size: Size.infinite,
              painter: TideCurvePainter(
                metres: snap.tideCurveM,
                nowFrac: snap.nowFrac,
                accent: _tideAccent,
                axisColor: sky.muted.withValues(alpha: 0.32),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The real moon phase disc.
  Widget _moonTile(
    AppLocalizations l10n,
    LiveAstroSnapshot snap,
    _SkyPalette sky,
  ) {
    final moonPct = '${(snap.moon.brightness * 100).round()}%';

    return _SkyBentoTile(
      bg: sky.tileBg,
      border: sky.tileBorder,
      child: Row(
        children: [
          SizedBox.square(
            dimension: 38,
            child: CustomPaint(
              painter: MoonDiscPainter(angle: snap.moon.angle),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  moonPhaseName(l10n, snap.moon.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$moonPct · ${(snap.moon.distanceKm / 1000).toStringAsFixed(1)}k km',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: sky.muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The physical ISA elevation–pressure curve.
  Widget _pressureTile(AppLocalizations l10n, _SkyPalette sky) {
    return _SkyBentoTile(
      bg: sky.tileBg,
      border: sky.tileBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'ISA · ${l10n.mapLayerPressure}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: sky.muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '0–3850m',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: CustomPaint(
              size: Size.infinite,
              painter: IsaPressureCurvePainter(
                accent: _tideAccent,
                muted: sky.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The card's colours for one solar altitude.
class _SkyPalette {
  const _SkyPalette._({
    required this.stops,
    required this.muted,
    required this.tileBg,
    required this.tileBorder,
    required this.accent,
  });

  /// Sky colours driven directly by the real live solar altitude right now,
  /// [alt] in degrees.
  factory _SkyPalette.at(double alt) {
    final isDay = alt >= 6;
    final isTwilight = alt >= -6 && alt < 6;

    return _SkyPalette._(
      stops: isDay
          ? const [Color(0xFF1A5E9A), Color(0xFF3E83BF), Color(0xFF66A2D2)]
          : isTwilight
          ? const [Color(0xFF1A2847), Color(0xFF474166), Color(0xFF8C5D5E)]
          : const [Color(0xFF0A1724), Color(0xFF12273B), Color(0xFF18344C)],
      muted: Colors.white.withValues(alpha: 0.72),
      tileBg: Colors.black.withValues(alpha: isDay ? 0.24 : 0.30),
      tileBorder: Colors.white.withValues(alpha: 0.16),
      accent: isDay ? const Color(0xFFFFE082) : const Color(0xFF7CE8ED),
    );
  }

  final List<Color> stops;
  final Color muted;
  final Color tileBg;
  final Color tileBorder;
  final Color accent;
}

class _SkyBentoTile extends StatelessWidget {
  const _SkyBentoTile({
    required this.bg,
    required this.border,
    required this.child,
  });

  final Color bg;
  final Color border;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.small,
        border: Border.all(color: border, width: 0.8),
      ),
      child: child,
    );
  }
}

/// The provider of [T] above [context]; null when there is none.
T? _maybeRead<T>(BuildContext context) {
  try {
    return Provider.of<T>(context, listen: false);
  } on ProviderNotFoundException {
    return null;
  }
}
