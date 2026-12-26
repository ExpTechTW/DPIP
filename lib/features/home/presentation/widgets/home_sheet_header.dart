import 'package:dpip/app/theme/app_glass.dart';
import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/location_mode.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/core/weather/solar_time.dart';
import 'package:dpip/core/weather/weather_condition.dart';
import 'package:dpip/core/weather/weather_icons.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_lut_cache.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/camera/map_station_handoff.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The header at the top of the home sheet: the selected area name and, for a
/// township, its current weather — condition icon + temperature on the left,
/// precipitation and humidity side by side on the right so the collapsed tray
/// stays compact for the sections below. The nearest-station name + observation
/// time (Taipei HH:mm) sit as small print under the name, with a "view on map"
/// link that opens the map on that station's temperature layer. 全國 shows the
/// name only (no point weather).
///
/// Readings are shown only while they belong to the *selected* area — a
/// previous area's observation is held by the controller while the new fetch
/// runs, but a wrong-area temperature must never masquerade as the new one
/// (the sheet shows dashes instead until the new reading lands).
///
/// When [expanded] (sheet flush full-screen), typography and layout step up to
/// fill the hero band — same pattern as the station/typhoon chart sheets — so a
/// full-height sheet doesn't look like a short card on a void. Weather follows
/// the selected area via [HomeWeatherController]; a dash shows while the first
/// fetch is in flight. Ink tracks the weather sky via [inkOverWeather] — the
/// theme's [ColorScheme.onSurface] is chosen against the theme's surface, and
/// the sky behind the header is neither.
///
/// This widget only decides what the ink is read against: the sky behind the
/// header as the sheet draws it ([heroBackdrop] — under the hero scrim, and
/// under the scroll [dim]), which ink that takes, and whether the ink has
/// left the theme's side for it yet ([inkTakesSky]). Both answers are
/// either/or, and [_HeaderBody] eases every ink in the header across
/// together when one of them changes.
class HomeSheetHeader extends StatelessWidget {
  const HomeSheetHeader({
    super.key,
    this.reveal = 0,
    this.dim = 0,
    this.expanded = false,
    this.weatherMode = WeatherMode.auto,
    this.sky,
  });

  /// Weather-backdrop reveal (0→1) — how far the sheet has opened onto the
  /// sky. The sheet's own, not wound back by the list's scroll: the header
  /// has no plate to fall back to, so scrolling does not take its ink back
  /// to the theme.
  final double reveal;

  /// The black the sheet has laid over its whole sky because the list is
  /// scrolled (`HomeScrollFocus.dim`), as an alpha. The header's ink is read
  /// against the sky under it: a sky bright enough for dark ink stops being
  /// that as it dims, and the ink goes white.
  final double dim;

  /// Sheet is at (or past) the full-screen detent — drive larger type + layout.
  final bool expanded;

  /// Which sky the backdrop is rendering — the fallback [heroSkyIsLightFrom]
  /// uses before [sky] exists.
  final WeatherMode weatherMode;

  /// The sky colour the header sits on — `SkyLutCache.heroAmbient`, or null
  /// before the first bake. The header sits directly on the raw sky with no
  /// card behind it, so this is the one place a wrong light/dark call is most
  /// visible.
  final Color? sky;

  static final DateFormat _clockFormat = DateFormat('HH:mm');

  @override
  Widget build(BuildContext context) {
    final sky = this.sky;
    return _HeaderBody(
      reveal: reveal,
      expanded: expanded,
      sky: sky,
      weatherMode: weatherMode,
      skyIsLight: heroSkyIsLightFrom(sky, weatherMode, dim: dim),
      // Asked of the theme here, in a build: the animated state below reads
      // its targets in `initState`, where the theme may not be depended on.
      onSky: inkTakesSky(
        Theme.of(context).colorScheme,
        reveal,
        sky: sky == null ? null : heroBackdrop(sky, dim: dim),
      ),
    );
  }
}

/// The header itself, with its two ink decisions as plain inputs.
///
/// An implicitly animated widget whose animated values are those two: which
/// ink the sky takes, and whether the ink is the sky's yet or still the
/// theme's. Every ink drawn here mixes by the same pair, on one controller,
/// so they cross together. The name used to be the only thing that eased,
/// through its [AnimatedDefaultTextStyle], while the temperature, the labels
/// and the icons changed at once.
class _HeaderBody extends ImplicitlyAnimatedWidget {
  const _HeaderBody({
    required this.reveal,
    required this.expanded,
    required this.sky,
    required this.weatherMode,
    required this.skyIsLight,
    required this.onSky,
  }) : super(duration: AppMotion.fast, curve: Curves.easeOutCubic);

  final double reveal;
  final bool expanded;
  final Color? sky;
  final WeatherMode weatherMode;

  /// Whether the sky behind the header takes dark ink.
  final bool skyIsLight;

  /// Whether ink of the polarity opposite the theme's has gone over to the
  /// sky's side — see [inkTakesSky].
  final bool onSky;

  @override
  AnimatedWidgetBaseState<_HeaderBody> createState() => _HeaderBodyState();
}

class _HeaderBodyState extends AnimatedWidgetBaseState<_HeaderBody> {
  /// Which ink the sky takes, as a dial: 0 is white, 1 is dark. Everything
  /// drawn in the header mixes its two inks by this one value.
  Tween<double>? _darkInk;

  /// The hand-over between the theme's ink and a sky's of the other
  /// polarity, as a dial: 0 is the theme's, 1 is the sky's. It is a step in
  /// the sheet's reveal, and this is what makes it a short fade in time
  /// instead of a jump.
  Tween<double>? _onSky;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _darkInk = visitor(
      _darkInk,
      widget.skyIsLight ? 1.0 : 0.0,
      (dynamic value) => Tween<double>(begin: value as double),
    ) as Tween<double>?;
    _onSky = visitor(
      _onSky,
      widget.onSky ? 1.0 : 0.0,
      (dynamic value) => Tween<double>(begin: value as double),
    ) as Tween<double>?;
  }

  /// The UTC minute [_night] was computed for, or -1 before the first build.
  int _nightMinute = -1;
  bool _night = false;

  /// Whether the condition glyph takes its night form, cached to the minute.
  /// The sheet rebuilds this header on every scroll tick, and [isNightAt] is
  /// a full solar ephemeris — sunrise moves by about a minute a day, so the
  /// answer cannot change within one, and the day/night flip lands on the
  /// same minute boundary it would have anyway.
  bool _isNight(DateTime utc) {
    final minute = utc.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;
    if (minute == _nightMinute) return _night;
    _nightMinute = minute;
    return _night = isNightAt(utc);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reveal = widget.reveal;
    final expanded = widget.expanded;
    // Directly on the weather sky — not inside a glass card — so the ink is
    // the sky's, not the theme's. At rest the dial is exactly 0 or 1 and each
    // ink is one of [inkOverWeather]'s two answers; only while the sky is
    // crossing the threshold is it a mix of both.
    final darkInk = _darkInk?.evaluate(animation) ?? 0.0;
    // Only the ink that opposes the theme's reads this one; the other fades
    // with the reveal as it always did.
    final onSky = _onSky?.evaluate(animation) ?? 0.0;
    Color ink(Color Function(bool skyIsLight) of) => darkInk <= 0
        ? of(false)
        : darkInk >= 1
        ? of(true)
        : Color.lerp(of(false), of(true), darkInk)!;
    final foreground = ink(
      (skyIsLight) =>
          inkOverWeather(colors, reveal, skyIsLight: skyIsLight, onSky: onSky),
    );
    final secondary = ink(
      (skyIsLight) => inkOverWeatherVariant(
        colors,
        reveal,
        skyIsLight: skyIsLight,
        onSky: onSky,
      ),
    );

    final directory = context.read<TownDirectory>();
    final area = context.select<RegionStore, HomeArea>(
      (store) => store.selected,
    );
    // 所在地 pinned to a township by hand: say so under its name, with the way
    // back to the GPS one tap away. Nullable so a tree without the mode (a
    // widget test) shows no hint.
    final manualLocation =
        area is CurrentArea &&
        context.select<LocationMode?, bool>((mode) => mode?.isManual ?? false);
    final areaName = switch (area) {
      NationwideArea() => l10n.regionNationwide,
      CurrentArea(:final code) =>
        directory.byCode(code)?.fullName ?? l10n.regionCurrent,
      SavedArea(:final code) => directory.byCode(code)?.fullName ?? '',
    };

    final weatherState = context
        .select<
          HomeWeatherController,
          ({String? areaCode, String? weatherCode, WeatherRealtime? weather})
        >(
          (controller) => (
            areaCode: controller.areaCode,
            weatherCode: controller.weatherCode,
            weather: controller.weather,
          ),
        );
    // A reading from a previous area is held while the new one loads (never
    // blanking the sheet), but it must not be shown as the new area's — only
    // data belonging to the currently selected township passes through here.
    final realtime = weatherState.weatherCode == weatherState.areaCode
        ? weatherState.weather
        : null;
    final data = realtime?.data;
    final temp = data?.temperature;
    final humidity = data?.humidity;
    final rain = data?.rain;
    // The condition icon follows the station's code via the shared table; the
    // cloud placeholder only shows before the first reading arrives.
    final weather = data == null
        ? null
        : weatherVisual(
            data.weather,
            data.weatherCode,
            colors,
            isNight: _isNight(AppTime.utc),
          );
    final conditionIcon = weather?.$1 ?? cloudy;
    // Not `weather?.$2` — that accent is a fixed [ColorScheme] role (amber for
    // clear, grey for cloudy, …), chosen for the icon on its own without
    // knowing what backdrop it will sit on. This icon sits directly on the
    // weather sky next to the temperature, so it has to shift with it exactly
    // as [foreground] does — a fixed dark accent is invisible against a night
    // sky's white ink, and a fixed light accent is invisible against a clear
    // noon sky's dark ink, whichever the semantic colour happened to pick.
    final conditionAccent = foreground;

    // 全國 has no township weather — name only. 所在地 with no township
    // resolved (GPS off, or outside Taiwan): say so instead of a dashed row.
    final nationwide = area is NationwideArea;
    final currentUnavailable = area is CurrentArea && area.code == null;

    // Name is the hero — clean centred editorial display when full-bleed.
    final nameStyle =
        (expanded
                ? theme.textTheme.headlineMedium
                : theme.textTheme.headlineSmall)
            ?.copyWith(
              fontWeight: expanded ? FontWeight.w700 : FontWeight.w800,
              height: 1.08,
              letterSpacing: -0.4,
            );
    final skyIsLight = widget.skyIsLight;
    // Derive the decorative inline-stat accent from the lower sky
    // (`cardAmbient`) only when it shares the hero's ink polarity — that keeps
    // sunset/sand warm accents over twilight skies while preventing a dark
    // light-sky accent from pairing with white hero ink on a clear noon zenith.
    final cardSky = SkyLutCache.cardAmbient.value;
    final accentSky =
        cardSky != null &&
            skyIsLightFrom(cardSky, widget.weatherMode) == skyIsLight
        ? cardSky
        : widget.sky;
    final palette = HomeWeatherPalette.resolve(
      colors,
      reveal: reveal,
      sky: accentSky,
      weatherMode: widget.weatherMode,
    );
    // Subtle soft shadow behind white hero typography on textured clouds/sky
    // so numbers stay razor-sharp without darkening the atmosphere.
    final heroShadows = expanded && reveal > 0.2 && !skyIsLight
        ? [
            Shadow(
              color: Colors.black.withValues(alpha: 0.22 * reveal),
              blurRadius: 14,
              offset: const Offset(0, 2),
            ),
          ]
        : null;
    final tempStyle = expanded
        ? theme.textTheme.displayLarge?.copyWith(
            fontSize: 76,
            color: foreground,
            fontWeight: FontWeight.w200,
            height: 1,
            letterSpacing: -3.0,
            fontFeatures: const [FontFeature.tabularFigures()],
            shadows: heroShadows,
          )
        : theme.textTheme.headlineMedium?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w600,
            height: 1,
            fontFeatures: const [FontFeature.tabularFigures()],
          );
    final unitStyle = expanded
        ? theme.textTheme.headlineSmall?.copyWith(
            color: secondary,
            fontWeight: FontWeight.w300,
            height: 1,
            shadows: heroShadows,
          )
        : theme.textTheme.titleSmall?.copyWith(color: secondary);
    final iconSize = expanded ? 18.0 : 36.0;
    final conditionText = data?.weather.trim();

    if (expanded) {
      // Top-left editorial alignment keeps the right and centre sky wide open
      // to admire the live atmosphere, sun, moon, clouds, and precipitation.
      return SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedDefaultTextStyle(
                duration: AppMotion.medium,
                curve: Curves.easeOutCubic,
                style: nameStyle ?? const TextStyle(),
                child: Text(
                  areaName,
                  textAlign: TextAlign.start,
                  style: TextStyle(color: foreground, shadows: heroShadows),
                ),
              ),
              if (manualLocation) ...[
                const SizedBox(height: AppSpacing.xs),
                _ManualLocationHint(color: secondary, expanded: true),
              ],
              if (realtime case final current?) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.weatherDataTime(
                    current.station.name,
                    HomeSheetHeader._clockFormat.format(
                      AppTime.taipei(
                        DateTime.fromMillisecondsSinceEpoch(
                          current.time * 1000,
                          isUtc: true,
                        ),
                      ),
                    ),
                  ),
                  textAlign: TextAlign.start,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: secondary,
                    letterSpacing: 0.2,
                    shadows: heroShadows,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (!nationwide) ...[
                const SizedBox(height: AppSpacing.md),
                if (currentUnavailable)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.location_off_outlined,
                        size: 20,
                        color: secondary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          l10n.regionCurrentUnavailable,
                          textAlign: TextAlign.start,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: secondary,
                          ),
                        ),
                      ),
                    ],
                  )
                else ...[
                  // Light-weight editorial temperature numeral, anchored left.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: temp?.toStringAsFixed(1) ?? '—',
                            style: tempStyle,
                          ),
                          TextSpan(text: '°C', style: unitStyle),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs + 2),
                  // Compact condition icon + label right beneath temperature.
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      Icon(
                        conditionIcon,
                        size: iconSize,
                        color: conditionAccent,
                      ),
                      if (conditionText != null &&
                          conditionText.isNotEmpty) ...[
                        const SizedBox(width: AppSpacing.xs + 2),
                        Flexible(
                          child: Text(
                            conditionText,
                            textAlign: TextAlign.start,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: foreground,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 0.3,
                              shadows: heroShadows,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm + 2),
                  // Whisper-clean inline rain & humidity readout — no heavy
                  // box obscuring the live sky.
                  Wrap(
                    alignment: WrapAlignment.start,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.xs,
                    children: [
                      _HeroInlineStat(
                        icon: Icons.water_drop_outlined,
                        label: l10n.weatherPrecipitation,
                        value: rain == null
                            ? '—'
                            : '${rain.toStringAsFixed(1)} mm',
                        foreground: foreground,
                        secondary: secondary,
                        accent: palette.accent,
                        shadows: heroShadows,
                      ),
                      _HeroInlineStat(
                        icon: Icons.grain_outlined,
                        label: l10n.weatherHumidity,
                        value: humidity == null ? '—' : '$humidity%',
                        foreground: foreground,
                        secondary: secondary,
                        accent: palette.accent,
                        shadows: heroShadows,
                      ),
                    ],
                  ),
                  if (realtime case final current?) ...[
                    const SizedBox(height: AppSpacing.xs + 2),
                    InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      onTap: () => _openNearestStationOnMap(context, current),
                      child: Padding(
                        padding: const EdgeInsets.only(
                          right: AppSpacing.xs,
                          top: AppSpacing.xs,
                          bottom: AppSpacing.xs,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.map_outlined,
                              size: 13,
                              color: foreground,
                            ),
                            const SizedBox(width: AppSpacing.xs + 1),
                            Text(
                              l10n.homeViewOnMap,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: foreground,
                                fontWeight: FontWeight.w600,
                                shadows: heroShadows,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right,
                              size: 14,
                              color: foreground,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The style here eases the name between its two sizes. Its colour
          // is set on the text itself: left in this style it would be eased a
          // second time, towards a target that is itself moving, and the name
          // would trail every other ink in the header.
          AnimatedDefaultTextStyle(
            duration: AppMotion.medium,
            curve: Curves.easeOutCubic,
            style: nameStyle ?? const TextStyle(),
            child: Text(areaName, style: TextStyle(color: foreground)),
          ),
          if (manualLocation) ...[
            const SizedBox(height: AppSpacing.xs),
            _ManualLocationHint(color: secondary, expanded: false),
          ],
          if (realtime case final current?) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.weatherDataTime(
                current.station.name,
                HomeSheetHeader._clockFormat.format(
                  AppTime.taipei(
                    DateTime.fromMillisecondsSinceEpoch(
                      current.time * 1000,
                      isUtc: true,
                    ),
                  ),
                ),
              ),
              style: theme.textTheme.labelSmall?.copyWith(color: secondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (!nationwide) ...[
            const SizedBox(height: AppSpacing.md),
            if (currentUnavailable)
              Row(
                children: [
                  Icon(Icons.location_off_outlined, size: 20, color: secondary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.regionCurrentUnavailable,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: secondary,
                      ),
                    ),
                  ),
                ],
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Left half — condition icon + temperature.
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          conditionIcon,
                          size: iconSize,
                          color: conditionAccent,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: temp?.toStringAsFixed(1) ?? '—',
                                    style: tempStyle,
                                  ),
                                  TextSpan(text: '°C', style: unitStyle),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  // Right half — precipitation and humidity side by side so
                  // the collapsed weather band stays one row tall.
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _Metric(
                            label: l10n.weatherPrecipitation,
                            // A missing reading is a dash, never a fabricated
                            // 0.0 — "no rain" and "no data" must not match.
                            value: rain == null
                                ? '—'
                                : '${rain.toStringAsFixed(1)} mm',
                            foreground: foreground,
                            secondary: secondary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: _Metric(
                            label: l10n.weatherHumidity,
                            value: humidity == null ? '—' : '$humidity%',
                            foreground: foreground,
                            secondary: secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

/// One minimal inline stat beneath the top-right hero temperature.
class _HeroInlineStat extends StatelessWidget {
  const _HeroInlineStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.foreground,
    required this.secondary,
    required this.accent,
    this.shadows,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color foreground;
  final Color secondary;
  final Color accent;
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: accent),
        const SizedBox(width: AppSpacing.xs),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: secondary,
            shadows: shadows,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          value,
          style: theme.textTheme.labelLarge?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
            shadows: shadows,
          ),
        ),
      ],
    );
  }
}

/// A small label over a prominent value (e.g. "Precipitation" / "0.0 mm").
class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.foreground,
    required this.secondary,
  });

  final String label;
  final String value;
  final Color foreground;
  final Color secondary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(color: secondary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

/// Opens the map tab on the temperature layer, focused on [realtime]'s station —
/// the same nearest station the header's reading came from (resolved against the
/// township centre / GPS fix by the repository). The one-shot station hand-off
/// switches the overlay, frames the station, and opens its sheet.
void _openNearestStationOnMap(BuildContext context, WeatherRealtime realtime) {
  context.read<MapStationHandoff>().request(
    layerId: 'temperature',
    stationId: realtime.id,
    latitude: realtime.station.latitude,
    longitude: realtime.station.longitude,
  );
  context.goNamed(AppRoutes.map);
}

/// The line under 所在地's name while it is set by hand: what it is, and that a
/// tap goes back to the GPS. Drawn in the sheet's own secondary ink, which is
/// what stays legible over every sky.
class _ManualLocationHint extends StatelessWidget {
  const _ManualLocationHint({required this.color, required this.expanded});

  final Color color;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style =
        (expanded ? theme.textTheme.labelLarge : theme.textTheme.labelMedium)
            ?.copyWith(color: color, fontWeight: FontWeight.w600);
    return InkWell(
      onTap: () => context.pushNamed(AppRoutes.locationMode),
      borderRadius: AppRadius.small,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.edit_location_alt_outlined,
              size: expanded ? 18 : 16,
              color: color,
            ),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                AppLocalizations.of(context).homeManualLocationHint,
                style: style,
              ),
            ),
            Icon(Icons.chevron_right, size: expanded ? 18 : 16, color: color),
          ],
        ),
      ),
    );
  }
}
