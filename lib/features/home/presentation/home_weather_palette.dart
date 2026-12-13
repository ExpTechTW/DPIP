import 'package:dpip/app/theme/app_glass.dart';
import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:material_ui/material_ui.dart';

/// Sky-adaptive visual tokens for the expanded Home weather dashboard only.
///
/// Scoped strictly to Home's full-screen weather sheet — every other page in
/// the app keeps the standard [AppTheme] scheme. As [reveal] rises `0 → 1`,
/// cards, specular borders, chart accents, selection chips, and inks transition
/// smoothly from the theme's resting surface into a palette harmonised with
/// the live sky behind the cards ([sky], from `SkyLutCache.cardAmbient`) and
/// the active [WeatherMode].
@immutable
class HomeWeatherPalette {
  const HomeWeatherPalette({
    required this.skyIsLight,
    required this.cardFill,
    required this.cardBorder,
    required this.cardInnerFill,
    required this.foreground,
    required this.secondary,
    required this.divider,
    required this.accent,
    required this.selectedChipFill,
    required this.selectedChipBorder,
    required this.topBarMask,
  });

  /// Whether ink over the live sky goes dark (`skyTakesDarkInk`).
  final bool skyIsLight;

  /// Translucent glass fill of a dashboard card.
  final Color cardFill;

  /// Thin specular hairline framing a dashboard card.
  final Color cardBorder;

  /// Recessed fill for nested elements (detail metric pills, no-data pane).
  final Color cardInnerFill;

  /// Primary text / icon ink inside a card.
  final Color foreground;

  /// Muted label / caption ink inside a card.
  final Color secondary;

  /// Subtle horizontal/vertical hairline inside a card.
  final Color divider;

  /// Sky-harmonised accent for charts, high rain chances, and active chips.
  final Color accent;

  /// Wash behind the selected hour chip.
  final Color selectedChipFill;

  /// Crisp outline around the selected hour chip.
  final Color selectedChipBorder;

  /// Base colour for the status-bar gradient mask while the expanded list is
  /// scrolled, matching the dimmed sky so scrolled content never clashes with
  /// the status bar clock or Dynamic Island.
  final Color topBarMask;

  /// Resolves the palette for [colors] at [reveal] (`0..1`) over [sky] and
  /// [weatherMode].
  ///
  /// [inkReveal] may be supplied separately (quantised on a ladder) so cards
  /// whose inner chip strips memoise on ink/accent can animate [cardFill] on
  /// every pixel without rebuilding their child rows on every frame.
  factory HomeWeatherPalette.resolve(
    ColorScheme colors, {
    required double reveal,
    double? inkReveal,
    required Color? sky,
    required WeatherMode weatherMode,
  }) {
    final plateT = reveal.clamp(0.0, 1.0);
    final inkT = (inkReveal ?? reveal).clamp(0.0, 1.0);
    final isLightTheme = colors.brightness == Brightness.light;
    final skyIsLight = skyIsLightFrom(sky, weatherMode);

    // Resting (collapsed sheet / scrolled solid plate) tokens from the theme.
    final restCardFill = isLightTheme
        ? colors.surfaceContainerLow
        : colors.surfaceContainerHighest.withValues(alpha: 0.62);
    final restCardBorder = colors.outlineVariant.withValues(
      alpha: isLightTheme ? 0.55 : 0.30,
    );
    final restCardInner = colors.surfaceContainerHighest.withValues(
      alpha: isLightTheme ? 0.55 : 0.42,
    );
    final restForeground = colors.onSurface;
    final restSecondary = colors.onSurfaceVariant;
    final restDivider = colors.outlineVariant.withValues(alpha: 0.45);
    final restAccent = colors.primary;
    final restChipFill = restAccent.withValues(alpha: 0.14);
    final restChipBorder = restAccent.withValues(alpha: 0.34);

    // Full-sky target tokens, harmonised with the live sky hue & weather mode.
    final skyAccent = _skyAccent(
      sky,
      weatherMode,
      skyIsLight: skyIsLight,
    ).vision;
    final skyCardFill = _skyCardFill(sky, weatherMode, skyIsLight: skyIsLight);
    final skyForeground = _skyForeground(sky, skyIsLight: skyIsLight).vision;
    final skySecondary = skyForeground.withValues(
      alpha: skyIsLight ? 0.72 : 0.82,
    );
    final skyCardBorder = skyIsLight
        ? Colors.white.withValues(alpha: 0.72)
        : Color.lerp(Colors.white, skyAccent, 0.22)!.withValues(alpha: 0.20);
    final skyCardInner = skyIsLight
        ? skyForeground.withValues(alpha: 0.06)
        : Colors.white.withValues(alpha: 0.08);
    final skyDivider = skyForeground.withValues(
      alpha: skyIsLight ? 0.11 : 0.13,
    );
    final skyChipFill = skyAccent.withValues(alpha: skyIsLight ? 0.16 : 0.22);
    final skyChipBorder = skyAccent.withValues(alpha: skyIsLight ? 0.40 : 0.52);

    // Top status-bar mask: matches the sky once dimmed by scrolling, falling
    // back to a deep sky tone before the first LUT bake lands.
    final topMaskBase = sky == null
        ? const Color(0xFF0E1726)
        : HSLColor.fromColor(sky)
              .withLightness(
                (HSLColor.fromColor(sky).lightness * (skyIsLight ? 0.88 : 0.52))
                    .clamp(0.05, 0.78),
              )
              .toColor();

    return HomeWeatherPalette(
      skyIsLight: skyIsLight,
      cardFill: Color.lerp(restCardFill, skyCardFill, plateT)!,
      cardBorder: Color.lerp(restCardBorder, skyCardBorder, plateT)!,
      cardInnerFill: Color.lerp(restCardInner, skyCardInner, inkT)!,
      foreground: Color.lerp(restForeground, skyForeground, inkT)!,
      secondary: Color.lerp(restSecondary, skySecondary, inkT)!,
      divider: Color.lerp(restDivider, skyDivider, inkT)!,
      accent: Color.lerp(restAccent, skyAccent, inkT)!,
      selectedChipFill: Color.lerp(restChipFill, skyChipFill, inkT)!,
      selectedChipBorder: Color.lerp(restChipBorder, skyChipBorder, inkT)!,
      topBarMask: Color.lerp(colors.surface, topMaskBase, plateT)!,
    );
  }

  /// Harmonises a weather-condition glyph colour for an hour chip over the
  /// glass card so neutral cloud/moon icons stay luminous instead of sinking
  /// into a dark sky pane.
  Color chipIconColor(Color? rawAccent, {required double reveal}) {
    if (rawAccent == null) return secondary;
    if (reveal <= 0) return rawAccent;
    // Keep semantic colour hue (warm sun amber, rain blue) while lifting dark
    // muted tones onto the sky's lightness polarity.
    final hsl = HSLColor.fromColor(rawAccent);
    if (hsl.saturation < 0.18) {
      return Color.lerp(rawAccent, secondary, reveal)!;
    }
    final targetLightness = skyIsLight
        ? hsl.lightness.clamp(0.32, 0.50)
        : hsl.lightness.clamp(0.68, 0.84);
    final harmonised = hsl.withLightness(targetLightness).toColor();
    return Color.lerp(rawAccent, harmonised, reveal)!;
  }

  /// Translucent card fill tinted by [sky]'s actual hue and brightness.
  ///
  /// On dark/mid skies (`!skyIsLight`) the card is a deep jewel-toned pane of
  /// the sky with low alpha on night/rain (so falling rain and stars stay
  /// visible through the glass) ramping up on brighter mid-tone skies so white
  /// ink stays well above WCAG 4.5 : 1.
  ///
  /// On bright skies (`skyIsLight`) the card becomes a luminous sky-tinted
  /// frosted pane so deep sky-charcoal ink reads crisply at > 8 : 1.
  static Color _skyCardFill(
    Color? sky,
    WeatherMode mode, {
    required bool skyIsLight,
  }) {
    if (sky == null) {
      return _fallbackCardColor(mode).withValues(alpha: 0.42);
    }
    final hsl = HSLColor.fromColor(sky);
    if (skyIsLight) {
      return hsl
          .withSaturation((hsl.saturation * 0.50).clamp(0.05, 0.30))
          .withLightness(0.92)
          .toColor()
          .withValues(alpha: 0.66);
    }
    final lum = sky.computeLuminance();
    final t = ((lum - 0.04) / 0.26).clamp(0.0, 1.0);
    final smooth = t * t * (3.0 - 2.0 * t);
    // Keep night & dark rain translucent (~0.32) so rain streaks pass through,
    // thickening to 0.54 on brighter mid-tone overcast/sand/fog skies.
    final alpha = 0.32 + 0.22 * smooth;
    return hsl
        .withSaturation((hsl.saturation * 0.85).clamp(0.08, 0.46))
        .withLightness((hsl.lightness * 0.28).clamp(0.05, 0.14))
        .toColor()
        .withValues(alpha: alpha);
  }

  static Color _skyForeground(Color? sky, {required bool skyIsLight}) {
    if (!skyIsLight) return Colors.white;
    if (sky == null) return const Color(0xFF121821);
    final hsl = HSLColor.fromColor(sky);
    return hsl
        .withSaturation((hsl.saturation * 0.35).clamp(0.05, 0.26))
        .withLightness(0.11)
        .toColor();
  }

  /// Sky- and mode-aware accent for charts, highlights, and active controls.
  static Color _skyAccent(
    Color? sky,
    WeatherMode mode, {
    required bool skyIsLight,
  }) {
    final warmSky = sky != null && _isWarmHorizon(sky);
    return switch (mode) {
      WeatherMode.sand =>
        skyIsLight ? const Color(0xFF9A5811) : const Color(0xFFF6C667),
      WeatherMode.thunderstorm =>
        skyIsLight ? const Color(0xFF4338CA) : const Color(0xFFA8B5FF),
      WeatherMode.rain =>
        skyIsLight ? const Color(0xFF0369A1) : const Color(0xFF7DD3FC),
      WeatherMode.snow =>
        skyIsLight ? const Color(0xFF0284C7) : const Color(0xFFBAE6FD),
      WeatherMode.fog =>
        skyIsLight ? const Color(0xFF334155) : const Color(0xFFD6E0EA),
      WeatherMode.cloudy || WeatherMode.overcast =>
        warmSky
            ? (skyIsLight ? const Color(0xFFB45309) : const Color(0xFFFFB570))
            : (skyIsLight ? const Color(0xFF1D4ED8) : const Color(0xFF9CC2FA)),
      WeatherMode.clear || WeatherMode.auto =>
        warmSky
            ? (skyIsLight ? const Color(0xFFB45309) : const Color(0xFFFFB570))
            : (sky != null && sky.computeLuminance() < 0.05)
            ? const Color(0xFF8CC5FF)
            : (skyIsLight ? const Color(0xFF0369A1) : const Color(0xFF85CEFF)),
    };
  }

  /// Whether [sky] carries warm sunrise / sunset / twilight-rose hues.
  static bool _isWarmHorizon(Color sky) {
    final hsl = HSLColor.fromColor(sky);
    return hsl.saturation >= 0.16 && (hsl.hue <= 55 || hsl.hue >= 285);
  }

  static Color _fallbackCardColor(WeatherMode mode) => switch (mode) {
    WeatherMode.sand => const Color(0xFF2B1D0E),
    WeatherMode.thunderstorm => const Color(0xFF15192B),
    WeatherMode.rain => const Color(0xFF141E2B),
    WeatherMode.fog => const Color(0xFF1F2730),
    WeatherMode.snow => const Color(0xFF162230),
    _ => const Color(0xFF131D2D),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HomeWeatherPalette &&
          other.skyIsLight == skyIsLight &&
          other.cardFill == cardFill &&
          other.cardBorder == cardBorder &&
          other.cardInnerFill == cardInnerFill &&
          other.foreground == foreground &&
          other.secondary == secondary &&
          other.divider == divider &&
          other.accent == accent &&
          other.selectedChipFill == selectedChipFill &&
          other.selectedChipBorder == selectedChipBorder &&
          other.topBarMask == topBarMask;

  @override
  int get hashCode => Object.hash(
    skyIsLight,
    cardFill,
    cardBorder,
    cardInnerFill,
    foreground,
    secondary,
    divider,
    accent,
    selectedChipFill,
    selectedChipBorder,
    topBarMask,
  );
}
