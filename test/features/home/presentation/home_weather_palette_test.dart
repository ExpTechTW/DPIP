import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG contrast ratio of [ink] blended over opaque [ground].
double _contrast(Color ink, Color ground) {
  final a = Color.alphaBlend(ink, ground).computeLuminance();
  final b = ground.computeLuminance();
  final (hi, lo) = a > b ? (a, b) : (b, a);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  final dark = AppTheme.scheme(Brightness.dark);
  final light = AppTheme.scheme(Brightness.light);

  // Representative live `SkyLutCache.cardAmbient` samples baked across modes.
  const skies = <({String name, Color sky, WeatherMode mode})>[
    (name: 'clear noon', sky: Color(0xFF6F9EDA), mode: WeatherMode.clear),
    (name: 'clear sunset', sky: Color(0xFF93658F), mode: WeatherMode.clear),
    (name: 'clear night', sky: Color(0xFF2E3660), mode: WeatherMode.clear),
    (name: 'cloudy morning', sky: Color(0xFFA1C0F5), mode: WeatherMode.cloudy),
    (name: 'overcast noon', sky: Color(0xFF6D7E98), mode: WeatherMode.overcast),
    (name: 'rain afternoon', sky: Color(0xFF3F485A), mode: WeatherMode.rain),
    (
      name: 'thunderstorm',
      sky: Color(0xFF29384E),
      mode: WeatherMode.thunderstorm,
    ),
    (name: 'snow noon', sky: Color(0xFF9297C0), mode: WeatherMode.snow),
    (name: 'fog morning', sky: Color(0xFFB3B7AC), mode: WeatherMode.fog),
    (name: 'sand noon', sky: Color(0xFF7B5328), mode: WeatherMode.sand),
  ];

  group('HomeWeatherPalette', () {
    test('at reveal 0 keeps the theme resting palette', () {
      for (final scheme in [light, dark]) {
        final p = HomeWeatherPalette.resolve(
          scheme,
          reveal: 0,
          sky: const Color(0xFF2E3660),
          weatherMode: WeatherMode.rain,
        );
        expect(p.foreground, scheme.onSurface);
        expect(p.secondary, scheme.onSurfaceVariant);
        expect(p.accent, scheme.primary);
      }
    });

    test(
      'primary and secondary ink clear 4.5:1 on every sky in both themes',
      () {
        for (final scheme in [light, dark]) {
          for (final s in skies) {
            final p = HomeWeatherPalette.resolve(
              scheme,
              reveal: 1,
              sky: s.sky,
              weatherMode: s.mode,
            );
            final ground = Color.alphaBlend(p.cardFill, s.sky);
            expect(
              _contrast(p.foreground, ground),
              greaterThan(4.5),
              reason: '${scheme.brightness.name} / ${s.name} foreground',
            );
            expect(
              _contrast(p.secondary, ground),
              greaterThan(4.5),
              reason: '${scheme.brightness.name} / ${s.name} secondary',
            );
          }
        }
      },
    );

    test('adapts accent hues distinctly across weather modes and sunset', () {
      Color accentOf(Color sky, WeatherMode mode) => HomeWeatherPalette.resolve(
        dark,
        reveal: 1,
        sky: sky,
        weatherMode: mode,
      ).accent;

      final night = accentOf(const Color(0xFF2E3660), WeatherMode.clear);
      final sunset = accentOf(const Color(0xFF93658F), WeatherMode.clear);
      final sand = accentOf(const Color(0xFF7B5328), WeatherMode.sand);
      final storm = accentOf(const Color(0xFF29384E), WeatherMode.thunderstorm);
      final rain = accentOf(const Color(0xFF3F485A), WeatherMode.rain);
      final fog = accentOf(const Color(0xFFB3B7AC), WeatherMode.fog);

      // Distinct from the app's generic theme primary and from each other.
      expect(night, isNot(dark.primary));
      expect(sunset, isNot(night));
      expect(sand, isNot(rain));
      expect(storm, isNot(rain));
      expect(fog, isNot(sand));
      // Warm skies get warm accents (hue <= 60°); night/rain stay cool blue.
      expect(HSLColor.fromColor(sunset).hue, lessThan(60));
      expect(HSLColor.fromColor(sand).hue, lessThan(60));
      expect(HSLColor.fromColor(rain).hue, inInclusiveRange(180, 230));
    });

    test('separate inkReveal lets plate track drag without shifting inks', () {
      final a = HomeWeatherPalette.resolve(
        dark,
        reveal: 0.26,
        inkReveal: 0.25,
        sky: const Color(0xFFCFE4F7),
        weatherMode: WeatherMode.clear,
      );
      final b = HomeWeatherPalette.resolve(
        dark,
        reveal: 0.30,
        inkReveal: 0.25,
        sky: const Color(0xFFCFE4F7),
        weatherMode: WeatherMode.clear,
      );
      expect(a.cardFill, isNot(b.cardFill));
      expect(a.foreground, b.foreground);
      expect(a.accent, b.accent);
      expect(a.selectedChipFill, b.selectedChipFill);
    });
  });
}
