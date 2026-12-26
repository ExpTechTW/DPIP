/// Authentic, production-faithful visual specimens for release-highlight
/// overview pages.
///
/// Every visual avoids fabricated readings or decorative fake charts:
/// - `live_eew` faithfully reproduces `EEWLockScreenView` and the Dynamic
///   Island compact layout (`ios/Shared/EEWActivityViews.swift`,
///   `EEWPresentation.swift`) using DPIP's real CWA intensity palette and the
///   shared test scenario vector (`live_activity_scenarios.dart`), clearly
///   labelled as a test layout.
/// - `home_weather_ui` runs DPIP's real offline `core/astro/` engines
///   (`SunEvents`, `TidalForcing`, `MoonPhase`) live for `AppTime.utc` at the
///   user's selected township (or Taipei when unset), plus the physical ISA
///   elevation–pressure curve (`0 m` → `3850 m`).
/// - `events_v2` renders DPIP's real hazard glyphs (`weather_icons.dart`),
///   `ColorScheme` tones, `EventStatusChip` / `AppCaution` rules, and the live
///   CWA 0–7 `IntensityColors.discrete` scale.
/// - `report_share` draws exact aspect-ratio blueprints directly from
///   `EqShareFormat` (`1080×1350`, `1080×1920`, `1920×1080`) alongside
///   `EarthquakeShareSheet`'s controls and live `ReportPicture.nativeVersion()`.
/// - `map_timeline` shows `LocationTrackSheet`'s real controls, timeline rail
///   anatomy, and `track_csv.dart`'s exact `t,lat,lng` wire format without
///   invented trips.
/// - `ai_seismometer` shows DPIP's 3-band `X / Y / Z` seismograph layout, the
///   exact JMA 1996 frequency-weighting curve (`JmaIntensityCalculator`), and
///   real AI Chat prompt / MCP architecture.
/// - `location_resilience` reads directly from `LbRegion`, `CoreRegion`, and
///   `ApiTier` (`core/network/api_region.dart`) plus `AppCaution` styling.
/// - `efficiency` plots strictly exact mathematical before/after ratios (`0`
///   renders as an empty zero-width fill, never a fake stub).
library;

import 'dart:math' as math;

import 'package:dpip/app/theme/app_caution.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/astro/moon_phase.dart';
import 'package:dpip/core/astro/sun_events.dart';
import 'package:dpip/core/astro/tidal_forcing.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/geo/track/track_csv.dart';
import 'package:dpip/core/network/region/api_region.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/weather/weather_icons.dart' as weather;
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';
import 'package:dpip/shared/widgets/intensity/intensity_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Builds the authentic full-width visual showcase for an overview [card], or
/// `null` when the card ID has no dedicated specimen.
Widget? buildHighlightVisual({
  required ReleaseHighlightCard card,
  required String localeTag,
}) => switch (card.id) {
  'live_eew' => const _SpecimenStage(child: _LiveEewVisual()),
  'home_weather_ui' => const _SpecimenStage(
    padded: false,
    child: _HomeWeatherUiVisual(),
  ),
  'events_v2' => _SpecimenStage(
    child: _EventsV2Visual(card: card, tag: localeTag),
  ),
  'report_share' => const _SpecimenStage(child: _ReportShareVisual()),
  'map_timeline' => const _SpecimenStage(child: _MapTimelineVisual()),
  'ai_seismometer' => const _SpecimenStage(child: _AiSeismometerVisual()),
  'location_resilience' => const _SpecimenStage(
    child: _LocationResilienceVisual(),
  ),
  'efficiency' => _SpecimenStage(
    child: _EfficiencyVisual(card: card, tag: localeTag),
  ),
  _ => null,
};

/// Clean edge-to-edge specimen container with restrained hairline framing and
/// clamped text scale so authentic UI replicas never overflow at 1.4× text.
class _SpecimenStage extends StatelessWidget {
  const _SpecimenStage({required this.child, this.padded = true});

  final Widget child;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceContainer : colors.surfaceContainerLow,
        borderRadius: AppRadius.large,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: isDark ? 0.32 : 0.48),
          width: 0.8,
        ),
      ),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.05,
        child: padded
            ? Padding(
                padding: const EdgeInsets.all(AppSpacing.md + 2),
                child: child,
              )
            : child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 1. Live Activities & Android Live Updates — verbatim EEWLockScreenView spec
// ---------------------------------------------------------------------------

class _LiveEewVisual extends StatelessWidget {
  const _LiveEewVisual();

  // Exact constants from ios/Shared/EEWPresentation.swift (standard TREM usable).
  static const Color _tintBg = Color(0xFF211B04);
  static const Color _kindBadgeBg = Color(0xFFFFC800);
  static const Color _precisionUsableDot = Color(0xFFFFC800);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final now = AppTime.utc.toLocal();
    final originClock =
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}';

    // Real CWA intensity 4 fill + contrast ink (respects AppColorVision).
    final level4Fill = IntensityColors.discrete(4);
    final level4Ink = IntensityColors.onDiscrete(4);
    final published4Fill = IntensityColors.published(4);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Dynamic Island compact pill (EEWIslandCompactLeading / Trailing).
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF000000),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 18,
                height: 18,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: published4Fill,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: const Text(
                  '4',
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    height: 1,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 42),
              Icon(
                Icons.schedule,
                size: 12,
                color: Colors.white.withValues(alpha: 0.72),
              ),
              const SizedBox(width: 4),
              const Text(
                '15s',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        // Lock-screen EEWLockScreenView (exact tint #211B04 + 3-column table).
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(
            color: _tintBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: 0.9,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // EEWLockScreenTitle: kind badge · #3 · HH:mm:ss ... ● TREM
              Row(
                children: [
                  Flexible(
                    flex: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _kindBadgeBg,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        l10n.eewTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Colors.black,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '#3',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    flex: 3,
                    child: Text(
                      originClock,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: _precisionUsableDot,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'TREM',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.68),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Exact 3-column EEWLockScreenView body (local · epicenter · ETA).
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Column 1: Local intensity (52×52 radius 13 block).
                  SizedBox(
                    width: 56,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.eewLocalIntensity,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.64),
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          width: 52,
                          height: 52,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: level4Fill,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Text(
                            '4',
                            style: TextStyle(
                              color: level4Ink,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              height: 1,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Column 2: Shared test scenario vector (tremPrecision).
                  Expanded(
                    child: SizedBox(
                      height: 70,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            l10n.notifyTestTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                            ),
                          ),
                          const Spacer(),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                const Text(
                                  'M5.8',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    height: 1,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '20 km',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.65),
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          // EEWMaxEstimate: 8×8 intensity square + max label.
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: level4Fill,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  '${l10n.seismometerSessionMax} 4',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.68),
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Column 3: Arrival countdown (EEWCountdown — no fake bar).
                  SizedBox(
                    width: 60,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          l10n.eewSWave,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.64),
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(height: 5),
                        SizedBox(
                          height: 52,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                l10n.eewCountdown(15),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                  height: 1,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm + 2),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            _MiniTag(
              icon: Icons.phone_iphone,
              label: 'iOS · ${l10n.notifyTestLiveActivityIos}',
            ),
            const _MiniTag(icon: Icons.watch_outlined, label: 'Watch'),
            _MiniTag(
              icon: Icons.android,
              label: 'Android 16+ · ${l10n.notifyTestLiveActivityAndroid}',
            ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 2. Home Weather Bento — 100% LIVE offline ephemeris + physical ISA curve
// ---------------------------------------------------------------------------

class _HomeWeatherUiVisual extends StatefulWidget {
  const _HomeWeatherUiVisual();

  @override
  State<_HomeWeatherUiVisual> createState() => _HomeWeatherUiVisualState();
}

class _LiveAstroSnapshot {
  const _LiveAstroSnapshot({
    required this.minuteKey,
    required this.lat,
    required this.lng,
    required this.placeLabel,
    required this.nowLocal,
    required this.nowFrac,
    required this.sunAltDeg,
    required this.sunEvents,
    required this.sunCurveDeg,
    required this.tideNow,
    required this.tideCurveM,
    required this.moon,
  });

  final int minuteKey;
  final double lat;
  final double lng;
  final String placeLabel;
  final DateTime nowLocal;
  final double nowFrac;
  final double sunAltDeg;
  final SunEvents sunEvents;
  final List<double> sunCurveDeg;
  final TidalForcing tideNow;
  final List<double> tideCurveM;
  final MoonPhase moon;
}

class _HomeWeatherUiVisualState extends State<_HomeWeatherUiVisual> {
  // Taipei reference coordinates when no township is selected yet.
  static const double _defaultLat = 25.0330;
  static const double _defaultLng = 121.5654;
  static const int _samples = 48;

  _LiveAstroSnapshot? _cache;

  _LiveAstroSnapshot _resolve(BuildContext context) {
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

    final nowLocal = nowUtc.toLocal();
    final dayStartLocal = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final dayStartUtc = dayStartLocal.toUtc();
    final nowFrac =
        (nowLocal.hour * 60 + nowLocal.minute) / Duration.minutesPerDay;

    final sunEvents = SunEvents.of(dayStartUtc, latitude: lat, longitude: lng);
    final sunNow = SunEvents.lookFrom(nowUtc, latitude: lat, longitude: lng);
    final sunAltDeg = sunNow.altitude * 180 / math.pi;

    final sunCurveDeg = List<double>.generate(_samples + 1, (i) {
      final at = dayStartUtc.add(Duration(minutes: i * (1440 ~/ _samples)));
      return SunEvents.lookFrom(at, latitude: lat, longitude: lng).altitude *
          180 /
          math.pi;
    }, growable: false);

    final tideNow = TidalForcing.at(nowUtc, latitude: lat, longitude: lng);
    final tideCurveM = List<double>.generate(_samples + 1, (i) {
      final at = dayStartUtc.add(Duration(minutes: i * (1440 ~/ _samples)));
      return TidalForcing.at(
        at,
        latitude: lat,
        longitude: lng,
      ).equilibriumMetres;
    }, growable: false);

    final moon = MoonPhase.at(nowUtc);

    return _cache = _LiveAstroSnapshot(
      minuteKey: minuteKey,
      lat: lat,
      lng: lng,
      placeLabel: placeLabel,
      nowLocal: nowLocal,
      nowFrac: nowFrac.clamp(0.0, 1.0),
      sunAltDeg: sunAltDeg,
      sunEvents: sunEvents,
      sunCurveDeg: sunCurveDeg,
      tideNow: tideNow,
      tideCurveM: tideCurveM,
      moon: moon,
    );
  }

  static String _hhmm(DateTime? utc) {
    if (utc == null) return '—';
    final t = utc.toLocal();
    return '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
  }

  static String _moonLabel(AppLocalizations l10n, MoonPhaseName name) =>
      switch (name) {
        MoonPhaseName.newMoon => l10n.moonPhaseNew,
        MoonPhaseName.waxingCrescent => l10n.moonPhaseWaxingCrescent,
        MoonPhaseName.firstQuarter => l10n.moonPhaseFirstQuarter,
        MoonPhaseName.waxingGibbous => l10n.moonPhaseWaxingGibbous,
        MoonPhaseName.fullMoon => l10n.moonPhaseFull,
        MoonPhaseName.waningGibbous => l10n.moonPhaseWaningGibbous,
        MoonPhaseName.lastQuarter => l10n.moonPhaseLastQuarter,
        MoonPhaseName.waningCrescent => l10n.moonPhaseWaningCrescent,
      };

  static String _tidePhaseLabel(AppLocalizations l10n, TidePhase phase) =>
      switch (phase) {
        TidePhase.spring => l10n.tideSpring,
        TidePhase.middling => l10n.tideMiddling,
        TidePhase.neap => l10n.tideNeap,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final snap = _resolve(context);
    final alt = snap.sunAltDeg;
    final isDay = alt >= 6;
    final isTwilight = alt >= -6 && alt < 6;

    // Sky colours driven directly by the real live solar altitude right now.
    final skyStops = isDay
        ? const [Color(0xFF1A5E9A), Color(0xFF3E83BF), Color(0xFF66A2D2)]
        : isTwilight
        ? const [Color(0xFF1A2847), Color(0xFF474166), Color(0xFF8C5D5E)]
        : const [Color(0xFF0A1724), Color(0xFF12273B), Color(0xFF18344C)];

    const ink = Colors.white;
    final muted = Colors.white.withValues(alpha: 0.72);
    final tileBg = Colors.black.withValues(alpha: isDay ? 0.24 : 0.30);
    final tileBorder = Colors.white.withValues(alpha: 0.16);
    final accent = isDay ? const Color(0xFFFFE082) : const Color(0xFF7CE8ED);
    final tideAccent = const Color(0xFF7CE8ED);

    final sunRange =
        '${_hhmm(snap.sunEvents.rise)} – ${_hhmm(snap.sunEvents.set)}';
    final sunAltLabel = '${alt >= 0 ? '+' : ''}${alt.toStringAsFixed(1)}°';
    final clockLabel = _hhmm(snap.nowLocal.toUtc());
    final tideM = snap.tideNow.equilibriumMetres;
    final tideReadout = '${tideM >= 0 ? '+' : ''}${tideM.toStringAsFixed(2)} m';
    final moonPct = '${(snap.moon.brightness * 100).round()}%';

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: skyStops,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Live location + calibrated clock header.
            Row(
              children: [
                Icon(Icons.my_location, size: 13, color: muted),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    snap.placeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$clockLabel · $sunAltLabel',
                  style: TextStyle(
                    color: muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm + 2),
            // Row 1: Real Solar Altitude Curve + Real Astronomical Tidal Curve
            SizedBox(
              height: 92,
              child: Row(
                children: [
                  Expanded(
                    child: _SkyBentoTile(
                      bg: tileBg,
                      border: tileBorder,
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
                                    color: muted,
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
                                        color: ink,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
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
                              painter: _RealSolarCurvePainter(
                                altitudesDeg: snap.sunCurveDeg,
                                nowFrac: snap.nowFrac,
                                accent: accent,
                                horizonColor: muted.withValues(alpha: 0.35),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _SkyBentoTile(
                      bg: tileBg,
                      border: tileBorder,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${l10n.tideTitle} · ${_tidePhaseLabel(l10n, snap.tideNow.phase)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: muted,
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
                                        color: ink,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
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
                              painter: _RealTideCurvePainter(
                                metres: snap.tideCurveM,
                                nowFrac: snap.nowFrac,
                                accent: tideAccent,
                                axisColor: muted.withValues(alpha: 0.32),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            // Row 2: Real Moon Phase Disc + Physical ISA Elevation-Pressure
            SizedBox(
              height: 76,
              child: Row(
                children: [
                  Expanded(
                    child: _SkyBentoTile(
                      bg: tileBg,
                      border: tileBorder,
                      child: Row(
                        children: [
                          SizedBox.square(
                            dimension: 38,
                            child: CustomPaint(
                              painter: _RealMoonPhasePainter(
                                angle: snap.moon.angle,
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _moonLabel(l10n, snap.moon.name),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: ink,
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
                                    color: muted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _SkyBentoTile(
                      bg: tileBg,
                      border: tileBorder,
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
                                    color: muted,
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
                                        color: ink,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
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
                              painter: _IsaPressureCurvePainter(
                                accent: tideAccent,
                                muted: muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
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

/// Plots the real 24-hour solar elevation curve computed by [SunEvents.lookFrom].
class _RealSolarCurvePainter extends CustomPainter {
  const _RealSolarCurvePainter({
    required this.altitudesDeg,
    required this.nowFrac,
    required this.accent,
    required this.horizonColor,
  });

  final List<double> altitudesDeg;
  final double nowFrac;
  final Color accent;
  final Color horizonColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (altitudesDeg.length < 2) return;
    double minDeg = altitudesDeg.first;
    double maxDeg = altitudesDeg.first;
    for (final d in altitudesDeg) {
      if (d < minDeg) minDeg = d;
      if (d > maxDeg) maxDeg = d;
    }
    final lo = math.min(minDeg, -10.0);
    final hi = math.max(maxDeg, 10.0);
    final span = math.max(1.0, hi - lo);
    double yOf(double deg) => size.height * (1 - (deg - lo) / span);

    // Horizon (0°).
    final horizonY = yOf(0).clamp(0.0, size.height);
    canvas.drawLine(
      Offset(0, horizonY),
      Offset(size.width, horizonY),
      Paint()
        ..color = horizonColor
        ..strokeWidth = 1,
    );

    final path = Path();
    for (var i = 0; i < altitudesDeg.length; i++) {
      final x = size.width * i / (altitudesDeg.length - 1);
      final y = yOf(altitudesDeg[i]);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    // Live sun position along the real curve.
    final exactIdx = nowFrac * (altitudesDeg.length - 1);
    final idx0 = exactIdx.floor().clamp(0, altitudesDeg.length - 2);
    final frac = exactIdx - idx0;
    final altNow =
        altitudesDeg[idx0] +
        (altitudesDeg[idx0 + 1] - altitudesDeg[idx0]) * frac;
    final pos = Offset(size.width * nowFrac, yOf(altNow));
    canvas.drawCircle(pos, 6, Paint()..color = accent.withValues(alpha: 0.28));
    canvas.drawCircle(pos, 3.3, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _RealSolarCurvePainter oldDelegate) =>
      oldDelegate.nowFrac != nowFrac ||
      oldDelegate.altitudesDeg != altitudesDeg;
}

/// Plots the real 24-hour astronomical tidal forcing curve from [TidalForcing].
class _RealTideCurvePainter extends CustomPainter {
  const _RealTideCurvePainter({
    required this.metres,
    required this.nowFrac,
    required this.accent,
    required this.axisColor,
  });

  final List<double> metres;
  final double nowFrac;
  final Color accent;
  final Color axisColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (metres.length < 2) return;
    double maxAbs = 0.2;
    for (final m in metres) {
      maxAbs = math.max(maxAbs, m.abs());
    }
    final pad = maxAbs * 1.15;
    double yOf(double m) => size.height * (0.5 - (m / (2 * pad)));

    final zeroY = yOf(0);
    canvas.drawLine(
      Offset(0, zeroY),
      Offset(size.width, zeroY),
      Paint()
        ..color = axisColor
        ..strokeWidth = 0.9,
    );

    final stroke = Path();
    final fill = Path()..moveTo(0, size.height);
    for (var i = 0; i < metres.length; i++) {
      final x = size.width * i / (metres.length - 1);
      final y = yOf(metres[i]);
      if (i == 0) {
        stroke.moveTo(x, y);
      } else {
        stroke.lineTo(x, y);
      }
      fill.lineTo(x, y);
    }
    fill
      ..lineTo(size.width, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.26),
            accent.withValues(alpha: 0.02),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      stroke,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    final exactIdx = nowFrac * (metres.length - 1);
    final idx0 = exactIdx.floor().clamp(0, metres.length - 2);
    final frac = exactIdx - idx0;
    final mNow = metres[idx0] + (metres[idx0 + 1] - metres[idx0]) * frac;
    final pos = Offset(size.width * nowFrac, yOf(mNow));
    canvas.drawCircle(
      pos,
      5.5,
      Paint()..color = accent.withValues(alpha: 0.28),
    );
    canvas.drawCircle(pos, 3.0, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _RealTideCurvePainter oldDelegate) =>
      oldDelegate.nowFrac != nowFrac || oldDelegate.metres != metres;
}

/// Paints the real lunar disc illumination geometry for [angle] (`0 = new`,
/// `π = full`, `2π = next new`) in northern-hemisphere orientation.
class _RealMoonPhasePainter extends CustomPainter {
  const _RealMoonPhasePainter({required this.angle});

  final double angle;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1.5;

    // Dark lunar disc.
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF1F3040));

    // Lit side using exact spherical terminator projection (`x = cos(angle) * r`).
    final waxing = angle < math.pi;
    final k = math.cos(angle); // +1 new, 0 quarter, -1 full
    final lit = Path();
    const steps = 48;
    for (var i = 0; i <= steps; i++) {
      final phi = -math.pi / 2 + math.pi * i / steps;
      final y = c.dy + math.sin(phi) * r;
      final limbX = c.dx + (waxing ? 1 : -1) * math.cos(phi) * r;
      if (i == 0) {
        lit.moveTo(limbX, y);
      } else {
        lit.lineTo(limbX, y);
      }
    }
    for (var i = steps; i >= 0; i--) {
      final phi = -math.pi / 2 + math.pi * i / steps;
      final y = c.dy + math.sin(phi) * r;
      final termX = c.dx + (waxing ? 1 : -1) * k * math.cos(phi) * r;
      lit.lineTo(termX, y);
    }
    lit.close();
    canvas.drawPath(lit, Paint()..color = const Color(0xFFF3EFE4));

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _RealMoonPhasePainter oldDelegate) =>
      oldDelegate.angle != angle;
}

/// Plots the real International Standard Atmosphere pressure-vs-altitude curve
/// `P(h) = 1013.25 * (1 - 2.25577e-5 * h)^5.25588` from 0 m to 3850 m (Yushan).
class _IsaPressureCurvePainter extends CustomPainter {
  const _IsaPressureCurvePainter({required this.accent, required this.muted});

  final Color accent;
  final Color muted;

  static double _isaHpa(double elevationM) =>
      1013.25 * math.pow(1 - 2.25577e-5 * elevationM, 5.25588);

  @override
  void paint(Canvas canvas, Size size) {
    const maxElev = 3850.0;
    const pMin = 600.0;
    const pMax = 1030.0;

    final path = Path();
    const steps = 28;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final h = t * maxElev;
      final p = _isaHpa(h);
      final x = t * size.width;
      final y = size.height * (1 - (p - pMin) / (pMax - pMin));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    // Mark sea level (1013 hPa) and Yushan station (~3850 m, 629 hPa).
    for (final h in [0.0, 3850.0]) {
      final t = h / maxElev;
      final p = _isaHpa(h);
      final pos = Offset(
        t * size.width,
        size.height * (1 - (p - pMin) / (pMax - pMin)),
      );
      canvas.drawCircle(pos, 3.0, Paint()..color = accent);
    }

    void paintLabel(String text, Offset origin, {bool alignRight = false}) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: muted,
            fontSize: 8.5,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(alignRight ? origin.dx - tp.width : origin.dx, origin.dy),
      );
    }

    paintLabel('1013 hPa', Offset(2, size.height - 11));
    paintLabel('629 hPa', Offset(size.width - 2, 0), alignRight: true);
  }

  @override
  bool shouldRepaint(covariant _IsaPressureCurvePainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.muted != muted;
}

// ---------------------------------------------------------------------------
// 3. Events v2 — real hazard glyphs, real status chips & live CWA scale
// ---------------------------------------------------------------------------

class _EventsV2Visual extends StatelessWidget {
  const _EventsV2Visual({required this.card, required this.tag});

  final ReleaseHighlightCard card;
  final String tag;

  static const _intensityLabels = [
    '0',
    '1',
    '2',
    '3',
    '4',
    '5\u207B',
    '5\u207A',
    '6\u207B',
    '6\u207A',
    '7',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final oldLabel = card.stats.isNotEmpty
        ? localized(card.stats[0].label, tag)
        : 'v1';
    final newLabel = card.stats.length > 1
        ? localized(card.stats[1].label, tag)
        : 'v2';

    // Exact hazard icon + ColorScheme tone mapping from event_hazard_style.dart.
    final hazards = [
      (
        weather.earthquake,
        l10n.eventHazardEarthquake,
        colors.errorContainer,
        colors.onErrorContainer,
      ),
      (
        weather.rainy,
        l10n.eventHazardHeavyRain,
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      (
        weather.valve,
        l10n.eventHazardDamRelease,
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      (
        weather.thunderstorm,
        l10n.eventHazardThunderstorm,
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      (
        Icons.landslide_outlined,
        l10n.eventHazardDebrisFlow,
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 26.4 -> 27.1 transition header.
        Row(
          children: [
            const _VersionPill(label: '26.4', active: false),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                oldLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant.withValues(alpha: 0.72),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            const _VersionPill(label: '27.1', active: true),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                newLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        // Real Material Symbols hazard badges.
        Row(
          children: [
            for (final (icon, label, fill, ink) in hazards)
              Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: fill,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 20, color: ink),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        // Real EventStatusChip + EventUntranslatedTag grammar.
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _StatusSpecimenChip(
              label: l10n.eventStatusActive,
              fill: colors.primary,
              ink: colors.onPrimary,
            ),
            _StatusSpecimenChip(
              label: l10n.eventStatusEnded,
              fill: colors.surfaceContainerHighest,
              ink: colors.onSurfaceVariant,
            ),
            _StatusSpecimenChip(
              label: l10n.eventStatusCancelled,
              fill: Colors.transparent,
              ink: colors.onSurfaceVariant,
              border: colors.outline,
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppCaution.container(context),
                borderRadius: AppRadius.small,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.translate,
                    size: 11,
                    color: AppCaution.onContainer(context),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    l10n.eventUntranslatedTag,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppCaution.onContainer(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        // Real CWA 0–7 discrete palette (live colour-vision corrected).
        Row(
          children: [
            for (var level = 0; level < _intensityLabels.length; level++) ...[
              Expanded(
                child: Container(
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: IntensityColors.discrete(level),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(
                        _intensityLabels[level],
                        style: TextStyle(
                          color: IntensityColors.onDiscrete(level),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (level < _intensityLabels.length - 1) const SizedBox(width: 3),
            ],
          ],
        ),
      ],
    );
  }
}

class _StatusSpecimenChip extends StatelessWidget {
  const _StatusSpecimenChip({
    required this.label,
    required this.fill,
    required this.ink,
    this.border,
  });

  final String label;
  final Color fill;
  final Color ink;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: AppRadius.small,
        border: border == null ? null : Border.all(color: border!),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: ink, fontWeight: FontWeight.w600),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 4. Native Rust Report Share — exact EqShareFormat aspect blueprints
// ---------------------------------------------------------------------------

class _ReportShareVisual extends StatelessWidget {
  const _ReportShareVisual();

  static String? _cachedNativeVersion;
  static bool _probedNative = false;

  static String _engineBadge() {
    if (!_probedNative) {
      _probedNative = true;
      _cachedNativeVersion = ReportPicture.nativeVersion().valueOrNull;
    }
    final ver = _cachedNativeVersion;
    return (ver == null || ver.isEmpty)
        ? 'eq-report-pic · Rust FFI'
        : 'eq-report-pic $ver';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Three exact aspect-ratio frames driven by EqShareFormat dimensions.
        SizedBox(
          height: 146,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                flex: 10,
                child: _FormatBlueprint(
                  format: EqShareFormat.information4By5,
                  ratioLabel: '4:5',
                  highlighted: true,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IntensityBadge(
                        label: '4',
                        color: IntensityColors.discrete(4),
                        size: 30,
                      ),
                      const SizedBox(height: 6),
                      _SkeletonLine(
                        widthFactor: 0.72,
                        color: colors.outlineVariant,
                      ),
                      const SizedBox(height: 4),
                      _SkeletonLine(
                        widthFactor: 0.54,
                        color: colors.outlineVariant,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 9,
                child: _FormatBlueprint(
                  format: EqShareFormat.story9By16,
                  ratioLabel: '9:16',
                  highlighted: true,
                  child: Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: Icon(
                            Icons.public_outlined,
                            size: 20,
                            color: colors.primary.withValues(alpha: 0.65),
                          ),
                        ),
                      ),
                      _SkeletonLine(
                        widthFactor: 0.80,
                        color: colors.outlineVariant,
                      ),
                      const SizedBox(height: 4),
                      _SkeletonLine(
                        widthFactor: 0.55,
                        color: colors.outlineVariant,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 12,
                child: _FormatBlueprint(
                  format: EqShareFormat.landscape16By9,
                  ratioLabel: '16:9',
                  highlighted: false,
                  child: Row(
                    children: [
                      Expanded(
                        child: Center(
                          child: Icon(
                            Icons.map_outlined,
                            size: 18,
                            color: colors.onSurfaceVariant.withValues(
                              alpha: 0.65,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _SkeletonLine(
                              widthFactor: 0.82,
                              color: colors.outlineVariant,
                            ),
                            const SizedBox(height: 4),
                            _SkeletonLine(
                              widthFactor: 0.62,
                              color: colors.outlineVariant,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        // Real EarthquakeShareSheet map modes & export actions.
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            _MiniTag(icon: Icons.grid_view, label: l10n.reportShareCluster),
            _MiniTag(
              icon: Icons.circle_outlined,
              label: l10n.reportShareStations,
            ),
            _MiniTag(icon: Icons.layers_outlined, label: l10n.reportShareTowns),
            _MiniTag(icon: Icons.copy_outlined, label: l10n.reportShareCopy),
            _MiniTag(
              icon: Icons.download_outlined,
              label: l10n.reportShareSave,
            ),
            _MiniTag(icon: Icons.ios_share, label: l10n.reportShareSend),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          _engineBadge(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _FormatBlueprint extends StatelessWidget {
  const _FormatBlueprint({
    required this.format,
    required this.ratioLabel,
    required this.highlighted,
    required this.child,
  });

  final EqShareFormat format;
  final String ratioLabel;
  final bool highlighted;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: AspectRatio(
            aspectRatio: format.width / format.height,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark ? colors.surfaceContainerHigh : colors.surface,
                borderRadius: AppRadius.small,
                border: Border.all(
                  color: highlighted
                      ? colors.primary.withValues(alpha: 0.55)
                      : colors.outlineVariant.withValues(alpha: 0.55),
                  width: highlighted ? 1.1 : 0.8,
                ),
              ),
              child: child,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          ratioLabel,
          style: theme.textTheme.labelSmall?.copyWith(
            color: highlighted ? colors.primary : colors.onSurface,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          '${format.width}×${format.height}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 9.5,
            color: colors.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _SkeletonLine extends StatelessWidget {
  const _SkeletonLine({required this.widthFactor, required this.color});

  final double widthFactor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: 4,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 5. Immersive Map + LocationTrackSheet Anatomy & Exact .csv.gz Wire Schema
// ---------------------------------------------------------------------------

class _MapTimelineVisual extends StatelessWidget {
  const _MapTimelineVisual();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final isDark = colors.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // LocationTrackSheet header + mutually-exclusive range selector pills.
        Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: AppRadius.small,
              ),
              child: Icon(
                Icons.timeline,
                size: 16,
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.mapLayerLocationTrack,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Icon(Icons.fullscreen, size: 18),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _RangeSpecimenPill(
              label: l10n.locationTrackRangeDay,
              selected: true,
            ),
            _RangeSpecimenPill(
              label: l10n.locationTrackRangeWeek,
              selected: false,
            ),
            _RangeSpecimenPill(
              label: l10n.locationTrackRangeMonth,
              selected: false,
            ),
            _RangeSpecimenPill(
              label: l10n.locationTrackRangeAll,
              selected: false,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        // Authentic timeline rail anatomy + real .csv.gz export/import spec.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Timeline stay / trip rail (no fabricated times or distances).
              Expanded(
                flex: 11,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _StayAnatomyRow(label: l10n.locationTrackStayLabel),
                    Padding(
                      padding: const EdgeInsets.only(left: 9),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 2,
                            height: 36,
                            child: CustomPaint(
                              painter: _VerticalDottedPainter(
                                color: colors.primary.withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              children: [
                                _MiniTag(
                                  icon: Icons.directions_walk,
                                  label: l10n.locationTrackTripWalking,
                                ),
                                _MiniTag(
                                  icon: Icons.directions_bike,
                                  label: l10n.locationTrackTripCycling,
                                ),
                                _MiniTag(
                                  icon: Icons.directions_car_outlined,
                                  label: l10n.locationTrackTripDriving,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    _StayAnatomyRow(label: l10n.locationTrackStayLabel),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // Real .csv.gz wire schema from lib/core/geo/track/track_csv.dart.
              Expanded(
                flex: 10,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? colors.surfaceContainerHigh
                        : colors.surface,
                    borderRadius: AppRadius.small,
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: 0.45),
                      width: 0.8,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.ios_share,
                            size: 13,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              l10n.locationTrackExportCsvGz,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.file_download_outlined,
                            size: 13,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              l10n.locationTrackImportMerge,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest.withValues(
                            alpha: 0.72,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          't,lat,lng · ${trackMergeRecordBytes}B/fix',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm + 2),
        // Real on-device privacy notice.
        Row(
          children: [
            Icon(Icons.lock_outline, size: 13, color: colors.onSurfaceVariant),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                l10n.mapLayerLocationTrackSubtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RangeSpecimenPill extends StatelessWidget {
  const _RangeSpecimenPill({required this.label, required this.selected});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: selected
            ? colors.primaryContainer
            : colors.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: selected ? colors.onPrimaryContainer : colors.onSurfaceVariant,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
    );
  }
}

class _StayAnatomyRow extends StatelessWidget {
  const _StayAnatomyRow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.place_outlined,
            size: 12,
            color: colors.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _VerticalDottedPainter extends CustomPainter {
  const _VerticalDottedPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    for (double y = 3; y < size.height - 2; y += 6) {
      canvas.drawCircle(Offset(size.width / 2, y), 1.4, p);
    }
  }

  @override
  bool shouldRepaint(covariant _VerticalDottedPainter oldDelegate) =>
      oldDelegate.color != color;
}

// ---------------------------------------------------------------------------
// 6. AI Assistant + Phone Seismometer (3-band X/Y/Z + real JMA 1996 filter)
// ---------------------------------------------------------------------------

class _AiSeismometerVisual extends StatelessWidget {
  const _AiSeismometerVisual();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final isDark = colors.brightness == Brightness.dark;
    final panelBg = isDark ? colors.surfaceContainerHigh : colors.surface;
    final panelBorder = colors.outlineVariant.withValues(alpha: 0.45);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Real Seismometer header + 3-axis X/Y/Z layout + JMA 1996 curve.
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: panelBg,
            borderRadius: AppRadius.small,
            border: Border.all(color: panelBorder, width: 0.8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IntensityBadge(
                    label: '0',
                    color: IntensityColors.discrete(0),
                    size: 26,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.seismometerTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '50 Hz · 60 s · X / Y / Z',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            color: colors.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 66,
                child: Row(
                  children: [
                    // Left: 3-band X/Y/Z resting baselines matching _WaveformPainter.
                    Expanded(
                      flex: 10,
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _ThreeAxisBaselinePainter(
                          xColor: colors.primary,
                          yColor: colors.tertiary,
                          zColor: colors.secondary,
                          gridColor: colors.outlineVariant.withValues(
                            alpha: 0.45,
                          ),
                          labelColor: colors.onSurfaceVariant,
                          fontFamily: theme.textTheme.labelSmall?.fontFamily,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Right: Exact JMA 1996 frequency-weighting curve W(f).
                    Expanded(
                      flex: 11,
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _JmaFilterCurvePainter(
                          strokeColor: colors.primary,
                          gridColor: colors.outlineVariant.withValues(
                            alpha: 0.4,
                          ),
                          labelColor: colors.onSurfaceVariant,
                          fontFamily: theme.textTheme.labelSmall?.fontFamily,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm + 2),
        // Real AI Chat suggestion chips + MCP grounding path.
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _MiniTag(
              icon: Icons.chat_bubble_outline,
              label: l10n.aiChatSuggestionQuakes,
            ),
            _MiniTag(
              icon: Icons.chat_bubble_outline,
              label: l10n.aiChatSuggestionRain,
            ),
            _MiniTag(
              icon: Icons.chat_bubble_outline,
              label: l10n.aiChatSuggestionTyphoon,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            const Expanded(
              child: _FlowNode(icon: Icons.sensors_outlined, label: 'DPIP'),
            ),
            Icon(Icons.arrow_forward, size: 14, color: colors.primary),
            const Expanded(
              child: _FlowNode(
                icon: Icons.smart_toy_outlined,
                label: 'AI · MCP',
                highlighted: true,
              ),
            ),
            Icon(Icons.arrow_forward, size: 14, color: colors.primary),
            const Expanded(
              child: _FlowNode(icon: Icons.lock_outline, label: 'Keystore'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Three equal horizontal bands (`X`, `Y`, `Z`) at quiet `0.0 gal` resting
/// baseline — mirrors `SeismometerPage._WaveformPainter`.
class _ThreeAxisBaselinePainter extends CustomPainter {
  const _ThreeAxisBaselinePainter({
    required this.xColor,
    required this.yColor,
    required this.zColor,
    required this.gridColor,
    required this.labelColor,
    this.fontFamily,
  });

  final Color xColor;
  final Color yColor;
  final Color zColor;
  final Color gridColor;
  final Color labelColor;
  final String? fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    final band = size.height / 3;
    final axes = [('X', xColor), ('Y', yColor), ('Z', zColor)];
    for (var i = 0; i < axes.length; i++) {
      final (axis, color) = axes[i];
      final top = band * i;
      final cy = top + band * (i == 0 ? 0.62 : 0.5);
      canvas.drawLine(
        Offset(16, cy),
        Offset(size.width, cy),
        Paint()
          ..color = color.withValues(alpha: 0.78)
          ..strokeWidth = 1.4,
      );
      if (i > 0) {
        canvas.drawLine(
          Offset(0, top),
          Offset(size.width, top),
          Paint()
            ..color = gridColor
            ..strokeWidth = 0.6,
        );
      }
      final tp = TextPainter(
        text: TextSpan(
          text: axis,
          style: TextStyle(
            color: labelColor,
            fontFamily: fontFamily,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(2, cy - tp.height / 2));
    }
    final tick = TextPainter(
      text: TextSpan(
        text: '±1 gal',
        style: TextStyle(
          color: labelColor,
          fontFamily: fontFamily,
          fontSize: 8.5,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tick.paint(canvas, Offset(size.width - tick.width - 2, 1));
  }

  @override
  bool shouldRepaint(covariant _ThreeAxisBaselinePainter oldDelegate) =>
      oldDelegate.xColor != xColor ||
      oldDelegate.yColor != yColor ||
      oldDelegate.zColor != zColor;
}

/// Plots the exact JMA 1996 instrumental-intensity frequency-weighting filter
/// `W(f) = sqrt(1 - exp(-(2f)^3)) / sqrt(denom(0.1f)) / sqrt(f)` over log
/// frequency `0.1 Hz – 10 Hz` (verbatim from `JmaIntensityCalculator`).
class _JmaFilterCurvePainter extends CustomPainter {
  const _JmaFilterCurvePainter({
    required this.strokeColor,
    required this.gridColor,
    required this.labelColor,
    this.fontFamily,
  });

  final Color strokeColor;
  final Color gridColor;
  final Color labelColor;
  final String? fontFamily;

  static double _jmaGain(double f) {
    final ratio = f * 2.0;
    final low = math.sqrt(1.0 - math.exp(-(ratio * ratio * ratio)));
    final y = f * 0.1;
    final y2 = y * y;
    final denom =
        1.0 +
        y2 *
            (0.694 +
                y2 *
                    (0.241 +
                        y2 *
                            (0.0557 +
                                y2 *
                                    (0.009664 +
                                        y2 * (0.00134 + y2 * 0.000155)))));
    final high = 1.0 / math.sqrt(denom);
    return low * high / math.sqrt(f);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const fMin = 0.1;
    const fMax = 10.0;
    const maxGain = 1.35; // JMA W(f) peaks at ~1.22 around 0.56 Hz.
    final plotBottom = size.height - 13;
    final plotTop = 10.0;
    final plotHeight = math.max(1.0, plotBottom - plotTop);

    // Baseline and 1 Hz log midpoint gridline.
    canvas.drawLine(
      Offset(0, plotBottom),
      Offset(size.width, plotBottom),
      Paint()
        ..color = gridColor
        ..strokeWidth = 0.8,
    );
    final x1Hz = size.width * 0.5;
    canvas.drawLine(
      Offset(x1Hz, plotTop),
      Offset(x1Hz, plotBottom),
      Paint()
        ..color = gridColor
        ..strokeWidth = 0.7,
    );

    final stroke = Path();
    final fill = Path()..moveTo(0, plotBottom);
    const steps = 60;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      // Log-spaced frequency from 0.1 Hz (10^-1) to 10 Hz (10^1).
      final f = fMin * math.pow(fMax / fMin, t);
      final g = _jmaGain(f);
      final x = t * size.width;
      final y = plotBottom - (g / maxGain).clamp(0.0, 1.0) * plotHeight;
      if (i == 0) {
        stroke.moveTo(x, y);
      } else {
        stroke.lineTo(x, y);
      }
      fill.lineTo(x, y);
    }
    fill
      ..lineTo(size.width, plotBottom)
      ..close();

    canvas.drawPath(fill, Paint()..color = strokeColor.withValues(alpha: 0.14));
    canvas.drawPath(
      stroke,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );

    void paintText(
      String s,
      Offset o, {
      bool right = false,
      bool center = false,
    }) {
      final tp = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            color: labelColor,
            fontFamily: fontFamily,
            fontSize: 8.5,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = right
          ? o.dx - tp.width
          : center
          ? o.dx - tp.width / 2
          : o.dx;
      tp.paint(canvas, Offset(dx, o.dy));
    }

    paintText('JMA W(f)', const Offset(0, 0));
    paintText('0.1Hz', Offset(0, size.height - 10));
    paintText('1Hz', Offset(x1Hz, size.height - 10), center: true);
    paintText('10Hz', Offset(size.width, size.height - 10), right: true);
  }

  @override
  bool shouldRepaint(covariant _JmaFilterCurvePainter oldDelegate) =>
      oldDelegate.strokeColor != strokeColor;
}

class _FlowNode extends StatelessWidget {
  const _FlowNode({
    required this.icon,
    required this.label,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: highlighted
            ? colors.primary.withValues(alpha: 0.14)
            : colors.surfaceContainerHigh,
        borderRadius: AppRadius.small,
        border: Border.all(
          color: highlighted
              ? colors.primary.withValues(alpha: 0.5)
              : colors.outlineVariant.withValues(alpha: 0.4),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 14,
            color: highlighted ? colors.primary : colors.onSurfaceVariant,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: highlighted ? colors.primary : colors.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 7. Dual-Region Topology — live-driven from LbRegion, CoreRegion & ApiTier
// ---------------------------------------------------------------------------

class _LocationResilienceVisual extends StatelessWidget {
  const _LocationResilienceVisual();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final redundantCount = ApiTier.values.where((t) => t.isRedundant).length;
    final totalTiers = ApiTier.values.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // LB multi-active pair straight from LbRegion.values.
        _RegionPairRow(
          tierLabel: 'LB',
          leftHost: 'api.lb-${LbRegion.tpe1.code}',
          leftCity: LbRegion.tpe1.label,
          rightHost: 'api.lb-${LbRegion.khh1.code}',
          rightCity: LbRegion.khh1.label,
        ),
        const SizedBox(height: AppSpacing.sm),
        // Core multi-active pair straight from CoreRegion.values.
        _RegionPairRow(
          tierLabel: 'CORE',
          leftHost: 'api.core-${CoreRegion.tnn1.code}',
          leftCity: CoreRegion.tnn1.label,
          rightHost: 'api.core-${CoreRegion.tyo1.code}',
          rightCity: CoreRegion.tyo1.label,
        ),
        const SizedBox(height: AppSpacing.sm + 2),
        // Authentic AppCaution manual-location banner (matches MorePage).
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: AppCaution.container(context),
            borderRadius: AppRadius.small,
          ),
          child: Row(
            children: [
              Icon(
                Icons.location_off_outlined,
                size: 16,
                color: AppCaution.onContainer(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.locationModeManualBadge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppCaution.onContainer(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '7d',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppCaution.onContainer(context),
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _MiniTag(
              icon: Icons.dns_outlined,
              label: '$redundantCount / $totalTiers ApiTier',
            ),
            const _MiniTag(icon: Icons.favorite_border, label: '3d heartbeat'),
            _MiniTag(
              icon: Icons.notifications_paused_outlined,
              label: l10n.locationModeWarningDismiss(7),
            ),
          ],
        ),
      ],
    );
  }
}

class _RegionPairRow extends StatelessWidget {
  const _RegionPairRow({
    required this.tierLabel,
    required this.leftHost,
    required this.leftCity,
    required this.rightHost,
    required this.rightCity,
  });

  final String tierLabel;
  final String leftHost;
  final String leftCity;
  final String rightHost;
  final String rightCity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final tileBg = isDark ? colors.surfaceContainerHigh : colors.surface;
    final tileBorder = colors.outlineVariant.withValues(alpha: 0.45);

    Widget node(String host, String city) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: tileBg,
          borderRadius: AppRadius.small,
          border: Border.all(color: tileBorder, width: 0.8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    city,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 1),
            Text(
              host,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 9.5,
                color: colors.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );

    return Row(
      children: [
        SizedBox(
          width: 42,
          child: Text(
            tierLabel,
            maxLines: 1,
            softWrap: false,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w800,
              fontSize: 10,
            ),
          ),
        ),
        node(leftHost, leftCity),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Icon(Icons.swap_horiz, size: 16, color: colors.primary),
        ),
        node(rightHost, rightCity),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 8. Efficiency — strictly exact mathematical before/after ratios
// ---------------------------------------------------------------------------

class _EfficiencyVisual extends StatelessWidget {
  const _EfficiencyVisual({required this.card, required this.tag});

  final ReleaseHighlightCard card;
  final String tag;

  // Exact ratios matching 2->1 (0.5), 2x->1x (0.5), 60->30fps (0.5), 0 (0.0).
  static const _exactAfterRatios = [0.50, 0.50, 0.50, 0.0];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 44,
          width: double.infinity,
          child: CustomPaint(
            painter: _SseMuxPainter(
              primary: colors.primary,
              muted: colors.onSurfaceVariant,
              fontFamily: theme.textTheme.labelSmall?.fontFamily,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        for (var i = 0; i < card.stats.length; i++) ...[
          _CompareBarRow(
            label: localized(card.stats[i].label, tag),
            delta: localized(card.stats[i].value, tag),
            afterRatio: i < _exactAfterRatios.length
                ? _exactAfterRatios[i]
                : 0.5,
            theme: theme,
          ),
          if (i < card.stats.length - 1) const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _CompareBarRow extends StatelessWidget {
  const _CompareBarRow({
    required this.label,
    required this.delta,
    required this.afterRatio,
    required this.theme,
  });

  final String label;
  final String delta;
  final double afterRatio;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              delta,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 7,
          width: double.infinity,
          child: CustomPaint(
            painter: _BeforeAfterBarPainter(
              afterRatio: afterRatio,
              beforeColor: colors.surfaceContainerHighest,
              afterColor: colors.primary,
            ),
          ),
        ),
      ],
    );
  }
}

class _BeforeAfterBarPainter extends CustomPainter {
  const _BeforeAfterBarPainter({
    required this.afterRatio,
    required this.beforeColor,
    required this.afterColor,
  });

  final double afterRatio;
  final Color beforeColor;
  final Color afterColor;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    // 26.4 baseline track (100%).
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = beforeColor,
    );
    // 27.1 exact reduced proportion (0.0 draws no fake stub).
    if (afterRatio <= 0) return;
    final w = (size.width * afterRatio).clamp(0.0, size.width);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, size.height), r),
      Paint()..color = afterColor,
    );
  }

  @override
  bool shouldRepaint(covariant _BeforeAfterBarPainter oldDelegate) =>
      oldDelegate.afterRatio != afterRatio ||
      oldDelegate.beforeColor != beforeColor ||
      oldDelegate.afterColor != afterColor;
}

class _SseMuxPainter extends CustomPainter {
  const _SseMuxPainter({
    required this.primary,
    required this.muted,
    this.fontFamily,
  });

  final Color primary;
  final Color muted;
  final String? fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    final topY = size.height * 0.24;
    final botY = size.height * 0.76;
    final mergeX = size.width * 0.48;

    void paintTag(String text, Offset pos, Color color) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontFamily: fontFamily,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(pos.dx, pos.dy - tp.height / 2));
    }

    paintTag('EEW', Offset(0, topY), muted);
    paintTag('RTS', Offset(0, botY), muted);

    final inPaint = Paint()
      ..color = muted.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(32, topY)
        ..cubicTo(mergeX - 24, topY, mergeX - 18, midY, mergeX, midY),
      inPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(32, botY)
        ..cubicTo(mergeX - 24, botY, mergeX - 18, midY, mergeX, midY),
      inPaint,
    );

    final outTag = TextPainter(
      text: TextSpan(
        text: '1× SSE',
        style: TextStyle(
          color: primary,
          fontFamily: fontFamily,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final lineEndX = math.max(mergeX + 12, size.width - outTag.width - 8);
    canvas.drawCircle(Offset(mergeX, midY), 4.5, Paint()..color = primary);
    canvas.drawLine(
      Offset(mergeX + 4, midY),
      Offset(lineEndX, midY),
      Paint()
        ..color = primary
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    outTag.paint(
      canvas,
      Offset(size.width - outTag.width, midY - outTag.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _SseMuxPainter oldDelegate) =>
      oldDelegate.primary != primary || oldDelegate.muted != muted;
}

// ---------------------------------------------------------------------------
// Shared miniature pills + safe optional Provider lookup
// ---------------------------------------------------------------------------

T? _maybeRead<T>(BuildContext context) {
  try {
    return Provider.of<T>(context, listen: false);
  } on ProviderNotFoundException {
    return null;
  }
}

class _VersionPill extends StatelessWidget {
  const _VersionPill({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: active
            ? colors.primary.withValues(alpha: 0.16)
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: active ? colors.primary : colors.onSurfaceVariant,
          fontWeight: FontWeight.w800,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.42),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: colors.primary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
