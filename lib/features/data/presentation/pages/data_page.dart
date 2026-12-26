/// Bottom-nav "資料" hub — links into catalogue pages (earthquake reports,
/// weather observation rankings, and offline astronomy surfaces).
library;

import 'dart:math' as math;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/astro/lunisolar_calendar.dart';
import 'package:dpip/core/astro/moon_phase.dart';
import 'package:dpip/core/astro/solar_terms.dart';
import 'package:dpip/core/astro/sun_events.dart';
import 'package:dpip/core/astro/tidal_forcing.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/platform/device/device_sensors.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/experimental_settings.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/features/data/presentation/observer_place.dart';
import 'package:dpip/features/data/presentation/pages/sun_page.dart'
    show solarTermName;
import 'package:dpip/features/data/presentation/widgets/moon_glyph.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/base_map.dart';
import 'package:dpip/shared/map/camera/map_camera_handoff.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Catalogue of in-app data surfaces. The shell's 4th tab; entries push nested
/// routes under `/data/…` so the bottom nav stays visible.
///
/// Opens with a compact offline celestial telemetry pulse (current moon phase,
/// lunisolar date, upcoming solar term, and daylight window), followed by
/// full-width featured seismic cards and two responsive Bento grids for
/// weather rankings and astronomy tools.
class DataPage extends StatefulWidget {
  const DataPage({super.key});

  /// This page's branch index in the shell.
  static const int tabIndex = 3;

  /// Every sortable weather/rain metric — keep in sync with
  /// `WeatherRankingTab` (`?tab=` query values).
  static const _weatherRankingEntries = <(String tab, IconData icon)>[
    ('rain', Icons.umbrella_outlined),
    ('temperature', Icons.thermostat_outlined),
    ('tempExtremes', Icons.thermostat_auto_outlined),
    ('wind', Icons.air_outlined),
    ('gust', Icons.storm_outlined),
    ('humidity', Icons.water_drop_outlined),
    ('pressure', Icons.speed_outlined),
  ];

  static String _weatherRankingLabel(AppLocalizations l10n, String tab) =>
      switch (tab) {
        'temperature' => l10n.mapLayerTemperature,
        'tempExtremes' => l10n.weatherRankingTempExtremes,
        'wind' => l10n.weatherRankingWind,
        'gust' => l10n.weatherRankingGust,
        'humidity' => l10n.mapLayerHumidity,
        'pressure' => l10n.mapLayerPressure,
        _ => l10n.mapLayerRain,
      };

  @override
  State<DataPage> createState() => _DataPageState();
}

class _DataPageState extends State<DataPage> {
  static final DateFormat _clockFmt = DateFormat('HH:mm');
  static final DateFormat _monthDayFmt = DateFormat('M/d');

  (int utcMinute, String? townCode)? _pulseKey;
  _DataSkyPulse? _pulse;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;

    // Experimental, and off until its switch on the Experimental features
    // page is turned on. The card is only the way in: the route refuses on
    // its own under the same condition (`seismometerRedirect` in app/router),
    // which also turns away a link and closes a page left open when the
    // switch goes off. The switch alone is not enough: one restored from a
    // backup can be on for a device with no accelerometer, where the
    // Experimental features page does not even offer it — and an
    // accelerometer still being asked about counts as none, so the card can
    // arrive late but never comes and goes.
    final seismometerEnabled = context.select<ExperimentalSettings, bool>(
      (s) => s.seismometerEnabled,
    );
    final hasAccelerometer = context.select<DeviceSensors, bool>(
      (s) => s.has(DeviceSensor.accelerometer),
    );
    final town = _optionalObserverTown(context);
    final pulse = _resolvePulse(AppTime.utc, town);

    final sunSpan =
        pulse.sunEvents?.rise != null && pulse.sunEvents?.set != null
        ? '${_clockFmt.format(AppTime.taipei(pulse.sunEvents!.rise!))}–${_clockFmt.format(AppTime.taipei(pulse.sunEvents!.set!))}'
        : null;
    final lunarShort = l10n.almanacLunarDate(
      pulse.lunar.isLeapMonth ? l10n.almanacLeapPrefix : '',
      pulse.lunar.month,
      pulse.lunar.day,
    );
    final tideLabel = switch (pulse.tidePhase) {
      TidePhase.spring => l10n.tideSpring,
      TidePhase.middling => l10n.tideMiddling,
      TidePhase.neap => l10n.tideNeap,
      null => null,
    };

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(
            top: AppSpacing.md,
            bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // Editorial top header: large hub title + optional location pill.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xs,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      l10n.navData,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  if (town != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 168),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHigh,
                          borderRadius: AppRadius.large,
                          border: Border.all(
                            color: colors.outlineVariant.withValues(
                              alpha: isDark ? 0.38 : 0.55,
                            ),
                            width: 0.8,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.xs + 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: colors.primary,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Flexible(
                                child: Text(
                                  town.townName,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Live offline sky pulse banner — instant visual density at zero
            // network cost, mirroring Home Page 2's Bento telemetry craft.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              child: _SkyPulseBanner(
                pulse: pulse,
                lunarLabel: lunarShort,
                sunSpan: sunSpan,
                tideLabel: tideLabel,
                monthDayFmt: _monthDayFmt,
              ),
            ),

            SectionHeader(l10n.dataSectionSeismic),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: _SeismicCard(
                icon: Icons.monitor_heart_outlined,
                title: l10n.dataEarthquakeSubtitle,
                accent: colors.primary,
                onTap: () => context.pushNamed(AppRoutes.earthquake),
              ),
            ),
            if (seismometerEnabled && hasAccelerometer)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: _SeismicCard(
                  icon: Icons.vibration,
                  title: l10n.seismometerTitle,
                  accent: colors.primary,
                  // `go`, not `push` like the cards around it: a push leaves
                  // the location at /data, so the route's redirect would
                  // never see this page to close it.
                  onTap: () => context.goNamed(AppRoutes.seismometer),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: _SeismicCard(
                icon: Icons.ssid_chart,
                title: l10n.waveformSpectrogram,
                accent: colors.primary,
                onTap: () {
                  context.read<MapCameraHandoff>().request(
                    BaseMap.taiwanBounds,
                    layerId: 'waveform',
                  );
                  context.goNamed(AppRoutes.map);
                },
              ),
            ),

            SectionHeader(l10n.dataSectionWeather),
            GridView(
              gridDelegate: _rankingGrid(context),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              children: [
                for (final (tab, icon) in DataPage._weatherRankingEntries)
                  _BentoHubTile(
                    icon: icon,
                    title: DataPage._weatherRankingLabel(l10n, tab),
                    onTap: () => context.pushNamed(
                      AppRoutes.weatherRanking,
                      queryParameters: {'tab': tab},
                    ),
                  ),
              ],
            ),

            SectionHeader(l10n.dataSectionAstronomy),
            GridView(
              gridDelegate: _rankingGrid(context),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              children: [
                _BentoHubTile(
                  icon: Icons.nightlight_outlined,
                  customLeading: MoonGlyph(
                    angle: pulse.moonPhase.angle,
                    size: 20,
                    lit: const Color(0xFFFFFAEB),
                    dark: colors.onSurface.withValues(
                      alpha: isDark ? 0.24 : 0.34,
                    ),
                  ),
                  title: l10n.moonTitle,
                  subtitle: '${(pulse.moonPhase.brightness * 100).round()}%',
                  onTap: () => context.pushNamed(AppRoutes.moon),
                ),
                _BentoHubTile(
                  icon: Icons.wb_sunny_outlined,
                  title: l10n.sunTitle,
                  subtitle: sunSpan,
                  onTap: () => context.pushNamed(AppRoutes.sun),
                ),
                _BentoHubTile(
                  icon: Icons.blur_circular_outlined,
                  title: l10n.planetsTitle,
                  onTap: () => context.pushNamed(AppRoutes.planets),
                ),
                _BentoHubTile(
                  icon: Icons.dark_mode_outlined,
                  title: l10n.tonightTitle,
                  onTap: () => context.pushNamed(AppRoutes.tonight),
                ),
                _BentoHubTile(
                  icon: Icons.auto_awesome_outlined,
                  title: l10n.skyChartTitle,
                  onTap: () => context.pushNamed(AppRoutes.skyChart),
                ),
                _BentoHubTile(
                  icon: Icons.calendar_month_outlined,
                  title: l10n.almanacTitle,
                  subtitle: lunarShort,
                  onTap: () => context.pushNamed(AppRoutes.almanac),
                ),
                _BentoHubTile(
                  icon: Icons.waves_outlined,
                  title: l10n.tideTitle,
                  subtitle: tideLabel,
                  onTap: () => context.pushNamed(AppRoutes.tide),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Resolves the observer township when [TownDirectory] and [RegionStore] are
  /// mounted above this hub (always true in the app; omitted in isolated hub
  /// route tests).
  static Town? _optionalObserverTown(BuildContext context) {
    final directory = Provider.of<TownDirectory?>(context, listen: false);
    final regions = Provider.of<RegionStore?>(context);
    if (directory == null || regions == null) return null;
    return directory.byCode(regions.selectedCode ?? regions.currentCode) ??
        directory.nearest(fallbackPlace.lat, fallbackPlace.lng);
  }

  _DataSkyPulse _resolvePulse(DateTime utcNow, Town? town) {
    final minute =
        utcNow.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;
    final key = (minute, town?.code);
    if (_pulseKey == key && _pulse != null) return _pulse!;

    final taipei = AppTime.taipei(utcNow);
    final dayStartUtc = DateTime.utc(
      taipei.year,
      taipei.month,
      taipei.day,
    ).subtract(const Duration(hours: 8));

    final moonPhase = MoonPhase.at(utcNow);
    final lunar = LunisolarCalendar.of(utcNow);
    final (nextTerm, nextTermAt) = SolarTerms.upcoming(utcNow);
    final sunEvents = town == null
        ? null
        : SunEvents.of(dayStartUtc, latitude: town.lat, longitude: town.lng);
    final tidePhase = town == null
        ? null
        : TidalForcing.at(
            utcNow,
            latitude: town.lat,
            longitude: town.lng,
          ).phase;

    final pulse = _DataSkyPulse(
      moonPhase: moonPhase,
      lunar: lunar,
      nextTerm: nextTerm,
      nextTermAt: nextTermAt,
      sunEvents: sunEvents,
      tidePhase: tidePhase,
    );
    _pulseKey = key;
    _pulse = pulse;
    return pulse;
  }
}

class _DataSkyPulse {
  const _DataSkyPulse({
    required this.moonPhase,
    required this.lunar,
    required this.nextTerm,
    required this.nextTermAt,
    required this.sunEvents,
    required this.tidePhase,
  });

  final MoonPhase moonPhase;
  final LunisolarDate lunar;
  final SolarTerm nextTerm;
  final DateTime nextTermAt;
  final SunEvents? sunEvents;
  final TidePhase? tidePhase;
}

/// Compact offline sky-telemetry strip at the top of the Data hub: live moon
/// phase disc, lunar calendar date, next solar term, and daylight span.
class _SkyPulseBanner extends StatelessWidget {
  const _SkyPulseBanner({
    required this.pulse,
    required this.lunarLabel,
    required this.sunSpan,
    required this.tideLabel,
    required this.monthDayFmt,
  });

  final _DataSkyPulse pulse;
  final String lunarLabel;
  final String? sunSpan;
  final String? tideLabel;
  final DateFormat monthDayFmt;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final phaseLabel = _moonPhaseLabel(l10n, pulse.moonPhase.name);
    final illumPct = (pulse.moonPhase.brightness * 100).round();
    final termChip =
        '${solarTermName(l10n, pulse.nextTerm)} · ${monthDayFmt.format(AppTime.taipei(pulse.nextTermAt))}';

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.surfaceContainerHigh,
            Color.lerp(
              colors.surfaceContainer,
              colors.primaryContainer,
              isDark ? 0.24 : 0.34,
            )!,
          ],
        ),
        borderRadius: AppRadius.large,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: isDark ? 0.36 : 0.55),
          width: 0.8,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.primary.withValues(
                      alpha: isDark ? 0.14 : 0.10,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: MoonGlyph(
                      angle: pulse.moonPhase.angle,
                      size: 34,
                      lit: const Color(0xFFFFFAEB),
                      dark: colors.onSurface.withValues(
                        alpha: isDark ? 0.24 : 0.34,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${pulse.lunar.sexagenaryYear} · $lunarLabel',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$phaseLabel · $illumPct%',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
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
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs + 2,
              children: [
                _PulseChip(
                  icon: Icons.eco_outlined,
                  label: termChip,
                  accent: colors.primary,
                ),
                if (sunSpan != null)
                  _PulseChip(
                    icon: Icons.wb_sunny_outlined,
                    label: sunSpan!,
                    accent: colors.primary,
                  ),
                if (tideLabel != null)
                  _PulseChip(
                    icon: Icons.waves_outlined,
                    label: tideLabel!,
                    accent: colors.primary,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _moonPhaseLabel(AppLocalizations l10n, MoonPhaseName name) =>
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
}

class _PulseChip extends StatelessWidget {
  const _PulseChip({
    required this.icon,
    required this.label,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: isDark ? 0.36 : 0.72),
        borderRadius: AppRadius.small,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: isDark ? 0.26 : 0.42),
          width: 0.7,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs + 1,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: accent),
            const SizedBox(width: AppSpacing.xs + 1),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The seismic entry — a full-width highlighted card so the primary hazard
/// surface stands out from the Bento grids below it, with a subtle ghosted
/// P/S-wave seismogram trace painted behind the trailing edge.
class _SeismicCard extends StatelessWidget {
  const _SeismicCard({
    required this.icon,
    required this.title,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      borderRadius: AppRadius.large,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              colors.surfaceContainer,
              Color.lerp(
                colors.surfaceContainer,
                accent,
                isDark ? 0.14 : 0.08,
              )!,
            ],
          ),
          borderRadius: AppRadius.large,
          border: Border.all(
            color: colors.outlineVariant.withValues(
              alpha: isDark ? 0.36 : 0.55,
            ),
            width: 0.8,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _SeismicWavePainter(
                      color: accent.withValues(alpha: isDark ? 0.16 : 0.12),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.20 : 0.14),
                        borderRadius: AppRadius.medium,
                        border: Border.all(
                          color: accent.withValues(alpha: isDark ? 0.34 : 0.26),
                          width: 0.8,
                        ),
                      ),
                      child: Icon(icon, color: accent),
                    ),
                    const SizedBox(width: AppSpacing.md + 2),
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surface.withValues(
                          alpha: isDark ? 0.40 : 0.72,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Subtle decorative P/S-wave seismogram trace painted on the trailing half of
/// [_SeismicCard].
class _SeismicWavePainter extends CustomPainter {
  const _SeismicWavePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final startX = size.width * 0.42;
    final spanW = size.width - startX - 18;
    if (spanW <= 20) return;
    final midY = size.height * 0.5;
    final maxAmp = size.height * 0.30;

    final path = Path();
    const samples = 56;
    for (var i = 0; i <= samples; i++) {
      final t = i / samples;
      final x = startX + t * spanW;
      // Quiet baseline → compact P-wave arrival → stronger decaying S-wave.
      final pEnv = math.exp(-math.pow((t - 0.28) / 0.08, 2)) * 0.38;
      final sEnv = math.exp(-math.pow((t - 0.58) / 0.14, 2)) * 1.0;
      final fadeEdge = math.sin(t * math.pi);
      final wave = math.sin(t * 15 * math.pi) * (pEnv + sEnv) * fadeEdge;
      final y = midY - wave * maxAmp;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SeismicWavePainter old) => old.color != color;
}

/// The Bento tiles' geometry, shared by both grids so 氣象 and 天文 stay the
/// same shape: two columns on a phone, four on a tablet, height scaling with
/// text size instead of stretching into empty grey bands on wide screens.
SliverGridDelegate _rankingGrid(BuildContext context) {
  const twoLabelLines = 44.0;
  const maxTileWidth = 340.0;
  final insets = MediaQuery.paddingOf(context);
  final width =
      MediaQuery.sizeOf(context).width -
      insets.left -
      insets.right -
      AppSpacing.lg * 2;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: math.max(
      2,
      (width / (maxTileWidth + AppSpacing.sm + 2)).ceil(),
    ),
    crossAxisSpacing: AppSpacing.sm + 2,
    mainAxisSpacing: AppSpacing.sm + 2,
    mainAxisExtent: math.max(
      82,
      AppSpacing.md * 2 + MediaQuery.textScalerOf(context).scale(twoLabelLines),
    ),
  );
}

/// A quiet Bento hub tile — uniform tonal surface, crisp hairline border,
/// theme-harmonised icon squircle, title, optional live telemetry subtitle,
/// and a subtle trailing chevron.
class _BentoHubTile extends StatelessWidget {
  const _BentoHubTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.customLeading,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final String? subtitle;
  final Widget? customLeading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Material(
      color: isDark ? colors.surfaceContainer : colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.large,
        side: BorderSide(
          color: colors.outlineVariant.withValues(alpha: isDark ? 0.30 : 0.48),
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(
                    alpha: isDark ? 0.58 : 0.72,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child:
                      customLeading ??
                      Icon(icon, size: 19, color: colors.primary),
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: subtitle == null ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle case final sub?) ...[
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                Icons.chevron_right,
                size: 16,
                color: colors.onSurfaceVariant.withValues(alpha: 0.50),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
