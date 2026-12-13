import 'package:dpip/app/theme/app_glass.dart';
import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG contrast of [ink] laid over an opaque [ground].
double _contrast(Color ink, Color ground) {
  final a = Color.alphaBlend(ink, ground).computeLuminance();
  final b = ground.computeLuminance();
  final (hi, lo) = a > b ? (a, b) : (b, a);
  return (hi + 0.05) / (lo + 0.05);
}

/// A grey of the given relative luminance, to the nearest 8-bit step.
Color _grey(double luminance) {
  var best = 0;
  for (var v = 0; v < 256; v++) {
    final here = Color.fromARGB(255, v, v, v).computeLuminance();
    final held = Color.fromARGB(255, best, best, best).computeLuminance();
    if ((here - luminance).abs() < (held - luminance).abs()) best = v;
  }
  return Color.fromARGB(255, best, best, best);
}

/// The brightest 8-bit grey whose relative luminance does not exceed
/// [luminance] — for a threshold that has to be approached from below.
Color _greyUpTo(double luminance) {
  var best = 0;
  for (var v = 0; v < 256; v++) {
    if (Color.fromARGB(255, v, v, v).computeLuminance() <= luminance) best = v;
  }
  return Color.fromARGB(255, best, best, best);
}

/// The alpha [shade] paints at [y] (0 at the top of its box, 1 at the foot).
double _shadeAt(BoxDecoration shade, double y) {
  final gradient = shade.gradient as LinearGradient?;
  if (gradient == null) return shade.color?.a ?? 0;
  final stops = gradient.stops!;
  final colors = gradient.colors;
  for (var i = 0; i < stops.length - 1; i++) {
    if (y <= stops[i + 1]) {
      final span = stops[i + 1] - stops[i];
      final t = span <= 0 ? 0.0 : (y - stops[i]) / span;
      return Color.lerp(colors[i], colors[i + 1], t)!.a;
    }
  }
  return colors.last.a;
}

void main() {
  const dark = ColorScheme.dark();
  const light = ColorScheme.light();

  // The sky behind the header and behind the hero's card, as the backdrop
  // bakes them (`SkyLutCache.heroAmbient` / `cardAmbient`) in the looks the
  // old one-texel rule got wrong.
  const clearNoonHero = Color(0xFF3B5DA3); // L 0.11
  const clearNoonCard = Color(0xFF79A3DA); // L 0.35
  const clearNightHero = Color(0xFF181B39); // L 0.01
  const fogMorningHero = Color(0xFF6D7B8C); // L 0.19
  const fogMorningCard = Color(0xFFB3B7AC); // L 0.46
  const sandNoonHero = Color(0xFF8E6736); // L 0.16
  const sandNoonCard = Color(0xFF7B5328); // L 0.11
  const overcastNoonCard = Color(0xFF6D7E98); // L 0.20
  // The one texel the ink used to be read from, in blowing sand.
  const sandNoonOldTexel = Color(0xFFA1A88A); // L 0.37

  group('ink polarity', () {
    test('the header takes white ink on every sky the backdrop draws', () {
      for (final hero in [
        clearNoonHero,
        clearNightHero,
        fogMorningHero,
        sandNoonHero,
      ]) {
        expect(skyTakesDarkInk(hero), isFalse, reason: '$hero');
        // …and white ink there is good for large type.
        expect(_contrast(Colors.white, hero), greaterThan(3.0));
      }
    });

    test('sand no longer reads as the one light sky', () {
      // The texel the verdict used to come from was light; what is on screen
      // behind the header, under the dust, is not.
      expect(
        ThemeData.estimateBrightnessForColor(sandNoonOldTexel),
        Brightness.light,
      );
      expect(skyTakesDarkInk(sandNoonHero), isFalse);
      expect(skyTakesDarkInk(sandNoonCard), isFalse);
    });

    test('a fog bank is two skies: dim overhead, bright along the ground', () {
      expect(skyTakesDarkInk(fogMorningHero), isFalse);
      expect(skyTakesDarkInk(fogMorningCard), isTrue);
    });

    test('the flip is at luminance 0.30, where white still makes 3 : 1', () {
      expect(skyDarkInkLuminance, 0.30);
      expect(skyTakesDarkInk(_grey(0.29)), isFalse);
      expect(skyTakesDarkInk(_grey(0.31)), isTrue);
      expect(_contrast(Colors.white, _grey(0.29)), greaterThan(3.0));
      expect(
        _contrast(inkOverWeather(dark, 1, skyIsLight: true), _grey(0.31)),
        greaterThan(6.0),
      );
      // A second ask for the same colour is the remembered answer.
      expect(skyTakesDarkInk(_grey(0.31)), isTrue);
    });

    test('skyIsLightFrom reads the sky, and white ink before there is one', () {
      expect(skyIsLightFrom(clearNoonCard, WeatherMode.rain), isTrue);
      expect(skyIsLightFrom(clearNoonHero, WeatherMode.clear), isFalse);
      expect(skyIsLightFrom(sandNoonHero, WeatherMode.sand), isFalse);
      for (final mode in WeatherMode.values) {
        expect(weatherSkyIsLight(mode), isFalse, reason: '$mode');
        expect(skyIsLightFrom(null, mode), isFalse, reason: '$mode');
      }
    });
  });

  group('ink on the sky', () {
    test('inkOverWeather goes dark on a light sky in dark theme', () {
      expect(inkOverWeather(dark, 1, skyIsLight: true).toARGB32(), 0xFF121212);
    });

    test('inkOverWeather goes white on a dark sky in light theme', () {
      expect(
        inkOverWeather(light, 1, skyIsLight: false).toARGB32(),
        0xFFFFFFFF,
      );
    });

    test('inkOverWeather at reveal 0 keeps theme onSurface', () {
      expect(inkOverWeather(dark, 0, skyIsLight: true), dark.onSurface);
      expect(inkOverWeather(light, 0, skyIsLight: false), light.onSurface);
    });

    test('secondary ink is the primary ink at 0.88 and 0.80', () {
      final onDark = inkOverWeatherVariant(light, 1, skyIsLight: false);
      expect(onDark.withValues(alpha: 1).toARGB32(), 0xFFFFFFFF);
      expect(onDark.a, closeTo(0.88, 1e-6));

      final onLight = inkOverWeatherVariant(dark, 1, skyIsLight: true);
      expect(onLight.withValues(alpha: 1).toARGB32(), 0xFF121212);
      expect(onLight.a, closeTo(0.80, 1e-6));

      expect(
        inkOverWeatherVariant(dark, 0, skyIsLight: true),
        dark.onSurfaceVariant,
      );
    });

    test('secondary ink gains small-type contrast over the old 0.75', () {
      final label = inkOverWeatherVariant(dark, 1, skyIsLight: false);
      final old = Colors.white.withValues(alpha: 0.75);
      expect(_contrast(label, clearNoonHero), greaterThan(4.5));
      expect(_contrast(old, clearNoonHero), lessThan(4.5));
      // Fog is the hardest sky there is for white ink — white itself makes
      // only 4.3 on it — so the label gains what the alpha can give and no
      // more.
      expect(_contrast(label, fogMorningHero), greaterThan(3.5));
      expect(_contrast(old, fogMorningHero), lessThan(3.5));
    });
  });

  group('hero scrim', () {
    test('none below luminance 0.10, all of it from 0.22', () {
      expect(kHeroScrimMax, 0.24);
      // Night, and rain from mid-afternoon on: the sky is left as it is.
      expect(heroScrimAlpha(_grey(0.05)), 0);
      expect(heroScrimAlpha(clearNightHero), 0);
      expect(heroScrimAlpha(_greyUpTo(0.10)), 0);

      // Half way up the ramp: 0.24 × (0.16 − 0.10) / 0.12.
      final mid = _grey(0.16);
      expect(
        heroScrimAlpha(mid),
        closeTo(0.24 * (mid.computeLuminance() - 0.10) / 0.12, 1e-9),
      );
      expect(heroScrimAlpha(mid), closeTo(0.12, 0.005));

      // Full from 0.22 up to the brightest sky that still takes white ink.
      expect(heroScrimAlpha(_grey(0.23)), 0.24);
      final brightest = _greyUpTo(0.30);
      expect(brightest.computeLuminance(), inInclusiveRange(0.29, 0.30));
      expect(heroScrimAlpha(brightest), 0.24);

      // Nothing baked yet is not a sky to be measured.
      expect(heroScrimAlpha(null), 0);
    });

    test('the daytime skies the backdrop draws each get their share', () {
      for (final (hero, expected) in [
        (clearNoonHero, 0.03), // L 0.11
        (sandNoonHero, 0.11), // L 0.16
        (fogMorningHero, 0.19), // L 0.19
      ]) {
        expect(heroScrimAlpha(hero), closeTo(expected, 0.02), reason: '$hero');
      }
    });

    test('a sky that takes dark ink gets no scrim under it', () {
      final bright = _grey(0.31);
      expect(skyTakesDarkInk(bright), isTrue);
      expect(heroScrimAlpha(bright), 0);
      expect(heroScrimAlpha(fogMorningCard), 0);
    });

    test('a maximum of 0 switches it off', () {
      for (final luminance in [0.05, 0.16, 0.23, 0.29]) {
        expect(heroScrimAlpha(_grey(luminance), max: 0), 0);
      }
      // And with no scrim and no dim there is nothing to paint.
      expect(heroShade(scrim: 0), const BoxDecoration());
    });

    test('the scrim lifts the labels on the mid-tone skies', () {
      final label = inkOverWeatherVariant(dark, 1, skyIsLight: false);
      for (final hero in [fogMorningHero, sandNoonHero]) {
        final bare = _contrast(label, hero);
        final shaded = _contrast(label, heroBackdrop(hero));
        expect(shaded, greaterThan(bare + 0.8), reason: '$hero');
        expect(shaded, greaterThan(4.5), reason: '$hero');
      }
      // A night sky is its own backdrop.
      expect(heroBackdrop(clearNightHero), clearNightHero);
    });
  });

  group('hero shade', () {
    test('full to 45 % of the height, gone by 62 %', () {
      final shade = heroShade(scrim: 0.24);
      final gradient = shade.gradient! as LinearGradient;
      expect(gradient.begin, Alignment.topCenter);
      expect(gradient.end, Alignment.bottomCenter);
      expect(gradient.stops, [0, 0.45, 0.62, 1]);
      expect(shade.color, isNull);

      expect(_shadeAt(shade, 0), closeTo(0.24, 1e-6));
      expect(_shadeAt(shade, 0.45), closeTo(0.24, 1e-6));
      expect(_shadeAt(shade, 0.535), closeTo(0.12, 1e-6));
      expect(_shadeAt(shade, 0.62), closeTo(0, 1e-6));
      expect(_shadeAt(shade, 0.74), 0); // where the hero's bottom card starts
      expect(_shadeAt(shade, 1), 0);
      for (final color in gradient.colors) {
        expect(color.withValues(alpha: 1).toARGB32(), 0xFF000000);
      }
    });

    test('with the scroll dim it is the larger of the two, not the sum', () {
      double scrimAt(double scrim, double y) =>
          scrim * (1 - ((y - 0.45) / (0.62 - 0.45)).clamp(0.0, 1.0));

      for (final (scrim, dim) in [
        (0.24, 0.1125),
        (0.24, 0.225),
        (0.19, 0.1125),
        (0.03, 0.0),
      ]) {
        final shade = heroShade(scrim: scrim, dim: dim);
        for (var i = 0; i <= 100; i++) {
          final y = i / 100;
          final want = scrimAt(scrim, y) > dim ? scrimAt(scrim, y) : dim;
          expect(
            _shadeAt(shade, y),
            closeTo(want, 1e-6),
            reason: 'scrim $scrim, dim $dim, y $y',
          );
        }
      }
    });

    test('a dim that is at least the scrim is one flat colour', () {
      for (final (scrim, dim) in [(0.24, 0.45), (0.24, 0.24), (0.0, 0.3375)]) {
        final shade = heroShade(scrim: scrim, dim: dim);
        expect(shade.gradient, isNull);
        expect(shade.color, Colors.black.withValues(alpha: dim));
      }
      expect(heroShade(scrim: 0, dim: 0), const BoxDecoration());
    });

    test('the header reads its ink against the sky under the shade', () {
      // At rest: the sky under its scrim.
      expect(
        heroBackdrop(fogMorningHero),
        Color.alphaBlend(
          Colors.black.withValues(alpha: heroScrimAlpha(fogMorningHero)),
          fogMorningHero,
        ),
      );
      // Scrolled: under the dim, where that is more — not under both.
      expect(
        heroBackdrop(fogMorningHero, dim: 0.45),
        Color.alphaBlend(Colors.black.withValues(alpha: 0.45), fogMorningHero),
      );
      expect(
        heroBackdrop(fogMorningHero, dim: 0.05),
        heroBackdrop(fogMorningHero),
      );

      // A sky bright enough for dark ink stops being that as it dims.
      const bright = Color(0xFFCFD8E7);
      expect(heroSkyIsLightFrom(bright, WeatherMode.clear), isTrue);
      expect(heroSkyIsLightFrom(bright, WeatherMode.clear, dim: 0.45), isFalse);
      expect(
        _contrast(Colors.white, heroBackdrop(bright, dim: 0.45)),
        greaterThan(3.0),
      );
      // Every sky the backdrop draws is white ink either way.
      for (final hero in [clearNoonHero, clearNightHero, sandNoonHero]) {
        expect(heroSkyIsLightFrom(hero, WeatherMode.clear), isFalse);
        expect(heroSkyIsLightFrom(hero, WeatherMode.clear, dim: 0.45), isFalse);
      }
      // Before there is a sky, the mode's fallback.
      expect(heroSkyIsLightFrom(null, WeatherMode.fog, dim: 0.45), isFalse);
    });
  });

  group('ink hand-over', () {
    // The scheme the home page really runs on, not Material's black on
    // white: its dark ink is a shade off black, which is what sets the floor.
    final themed = AppTheme.scheme(Brightness.light);
    final themedDark = AppTheme.scheme(Brightness.dark);
    const steps = 64;

    Color ground(ColorScheme colors, Color sky, double reveal) =>
        Color.lerp(colors.surface, sky, reveal)!;

    test('polarity: a light theme opposes a dark sky, and so on', () {
      expect(inkOpposesTheme(light, skyIsLight: false), isTrue);
      expect(inkOpposesTheme(dark, skyIsLight: true), isTrue);
      expect(inkOpposesTheme(light, skyIsLight: true), isFalse);
      expect(inkOpposesTheme(dark, skyIsLight: false), isFalse);
    });

    test('the ink changes sides where the ground crosses luminance 0.18', () {
      expect(inkSwitchLuminance, 0.18);
      for (final hero in [
        clearNoonHero,
        clearNightHero,
        fogMorningHero,
        sandNoonHero,
      ]) {
        final sky = heroBackdrop(hero);
        var switches = 0;
        var was = false;
        for (var i = 0; i <= steps; i++) {
          final reveal = i / steps;
          final taken = inkTakesSky(themed, reveal, sky: sky);
          if (taken != was) switches++;
          was = taken;
          if (i == 0 || i == steps) continue;
          expect(
            taken,
            ground(themed, sky, reveal).computeLuminance() < 0.18,
            reason: '$hero at $reveal',
          );
        }
        // Once, and by full reveal at the latest.
        expect(switches, 1, reason: '$hero');
        expect(was, isTrue, reason: '$hero');
      }
      // A night sky is dark early; a mid-tone one only near the end.
      double switchAt(Color sky) {
        for (var i = 0; i <= steps; i++) {
          if (inkTakesSky(themed, i / steps, sky: sky)) return i / steps;
        }
        return double.nan;
      }

      expect(switchAt(clearNightHero), inInclusiveRange(0.5, 0.65));
      expect(
        switchAt(heroBackdrop(fogMorningHero)),
        inInclusiveRange(0.8, 0.95),
      );
    });

    test('at rest and at full the answer does not depend on the sky', () {
      for (final sky in [clearNightHero, fogMorningCard, null]) {
        expect(inkTakesSky(themed, 0, sky: sky), isFalse);
        expect(inkTakesSky(themed, 1, sky: sky), isTrue);
        expect(inkTakesSky(dark, 0, sky: sky), isFalse);
        expect(inkTakesSky(dark, 1, sky: sky), isTrue);
      }
      // Nothing baked: a fixed point of the reveal.
      expect(inkSwitchRevealUnbaked, 0.8);
      expect(inkTakesSky(themed, 0.79, sky: null), isFalse);
      expect(inkTakesSky(themed, 0.8, sky: null), isTrue);
    });

    test('a dark theme hands over to a bright sky the other way round', () {
      final sky = _grey(0.5);
      expect(inkTakesSky(dark, 0.2, sky: sky), isFalse);
      expect(inkTakesSky(dark, 0.9, sky: sky), isTrue);
      for (var i = 1; i < steps; i++) {
        final reveal = i / steps;
        expect(
          inkTakesSky(dark, reveal, sky: sky),
          ground(dark, sky, reveal).computeLuminance() > 0.18,
        );
      }
    });

    test("a veil of the caller's own is part of the ground", () {
      // The region bar keeps a fading plate of the surface over the sky, so
      // its ground is brighter than the header's at the same reveal and it
      // hands over later.
      const reveal = 0.7;
      expect(inkTakesSky(themed, reveal, sky: clearNightHero), isTrue);
      expect(
        inkTakesSky(
          themed,
          reveal,
          sky: clearNightHero,
          veil: themed.surface.withValues(alpha: 0.3),
        ),
        isFalse,
      );
    });

    // The primary ink's floor is the theme's ink on a ground of exactly
    // 0.18; the label's is white at 0.88 on the same ground, just after.
    test('opposite polarity: no step of the reveal falls below 3.7 : 1', () {
      for (final hero in [
        clearNoonHero,
        clearNightHero,
        fogMorningHero,
        sandNoonHero,
      ]) {
        final sky = heroBackdrop(hero);
        var worstOld = double.infinity;
        for (var i = 0; i <= steps; i++) {
          final reveal = i / steps;
          final onSky = inkTakesSky(themed, reveal, sky: sky) ? 1.0 : 0.0;
          final under = ground(themed, sky, reveal);
          expect(
            _contrast(
              inkOverWeather(themed, reveal, skyIsLight: false, onSky: onSky),
              under,
            ),
            greaterThan(3.7),
            reason: 'primary on $hero at $reveal',
          );
          expect(
            _contrast(
              inkOverWeatherVariant(
                themed,
                reveal,
                skyIsLight: false,
                onSky: onSky,
              ),
              under,
            ),
            greaterThan(3.6),
            reason: 'secondary on $hero at $reveal',
          );
          final old = _contrast(
            inkOverWeather(themed, reveal, skyIsLight: false),
            under,
          );
          if (old < worstOld) worstOld = old;
        }
        // What fading by the reveal did on the same ground.
        expect(worstOld, lessThan(1.6), reason: '$hero');
      }
    });

    // No sky the backdrop draws is bright enough behind the header to take
    // dark ink, so this side of the rule has no render to be measured on. Its
    // floor is a little lower than the light theme's: the dark theme's own
    // ink is a pale grey, not white, and is what stands on the ground just
    // short of 0.18.
    test('opposite polarity in dark theme stays above 3.5 : 1', () {
      for (final sky in [_grey(0.35), _grey(0.5), fogMorningCard]) {
        for (var i = 0; i <= steps; i++) {
          final reveal = i / steps;
          final onSky = inkTakesSky(themedDark, reveal, sky: sky) ? 1.0 : 0.0;
          expect(
            _contrast(
              inkOverWeather(
                themedDark,
                reveal,
                skyIsLight: true,
                onSky: onSky,
              ),
              ground(themedDark, sky, reveal),
            ),
            greaterThan(3.5),
            reason: '$sky at $reveal',
          );
        }
      }
    });

    test('the mix is the dial, not the reveal, when polarities oppose', () {
      expect(inkFirmReveal, 0.5);
      expect(
        inkOverWeatherVariant(themed, 0, skyIsLight: false, onSky: 0),
        themed.onSurfaceVariant,
      );
      expect(
        inkOverWeatherVariant(themed, 0.5, skyIsLight: false, onSky: 0),
        themed.onSurface,
      );
      for (final reveal in [0.1, 0.5, 0.9]) {
        expect(
          inkOverWeather(themed, reveal, skyIsLight: false, onSky: 0),
          themed.onSurface,
        );
        expect(
          inkOverWeather(themed, reveal, skyIsLight: false, onSky: 1),
          Colors.white,
        );
        // Part of the way through the caller's fade.
        expect(
          inkOverWeather(themed, reveal, skyIsLight: false, onSky: 0.25),
          Color.lerp(themed.onSurface, Colors.white, 0.25),
        );
        // The label firms up to the primary ink while it waits, and is
        // there by half way…
        expect(
          inkOverWeatherVariant(themed, reveal, skyIsLight: false, onSky: 0),
          Color.lerp(
            themed.onSurfaceVariant,
            themed.onSurface,
            (reveal / inkFirmReveal).clamp(0.0, 1.0),
          ),
        );
        // …and is the sky's label once it has gone over.
        expect(
          inkOverWeatherVariant(themed, reveal, skyIsLight: false, onSky: 1),
          Colors.white.withValues(alpha: skySecondaryWhiteAlpha),
        );
      }
    });

    test('same polarity still fades with the reveal, whatever the dial', () {
      for (final reveal in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        for (final onSky in [0.0, 1.0]) {
          // Dark theme under a sky that takes white ink.
          expect(
            inkOverWeather(dark, reveal, skyIsLight: false, onSky: onSky),
            Color.lerp(dark.onSurface, Colors.white, reveal),
          );
          expect(
            inkOverWeatherVariant(
              dark,
              reveal,
              skyIsLight: false,
              onSky: onSky,
            ),
            Color.lerp(
              dark.onSurfaceVariant,
              Colors.white.withValues(alpha: skySecondaryWhiteAlpha),
              reveal,
            ),
          );
          // Light theme under a sky that takes dark ink.
          expect(
            inkOverWeather(themed, reveal, skyIsLight: true, onSky: onSky),
            Color.lerp(themed.onSurface, const Color(0xFF121212), reveal),
          );
        }
      }
    });

    test('a caller that passes no dial keeps the fade by the reveal', () {
      // Ink inside a card: its ground is the card, not the cross-fade.
      expect(
        inkOverWeather(themed, 0.5, skyIsLight: false),
        Color.lerp(themed.onSurface, Colors.white, 0.5),
      );
      expect(
        inkOverWeatherVariant(dark, 0.5, skyIsLight: true),
        Color.lerp(
          dark.onSurfaceVariant,
          const Color(0xFF121212).withValues(alpha: skySecondaryDarkAlpha),
          0.5,
        ),
      );
      expect(
        glassOnSurface(dark, reveal: 0.5, skyIsLight: true),
        inkOverWeather(dark, 0.5, skyIsLight: true),
      );
    });
  });

  group('card film', () {
    test('alpha ramps from 0.20 to 0.50 between luminance 0.06 and 0.30', () {
      expect(skyCardAlpha(0.0), 0.20);
      expect(skyCardAlpha(0.03), 0.20);
      expect(skyCardAlpha(0.06), 0.20);
      // smoothstep(0.06, 0.30, 0.15) = 0.31640625
      expect(skyCardAlpha(0.15), closeTo(0.20 + 0.30 * 0.31640625, 1e-9));
      expect(skyCardAlpha(0.18), closeTo(0.35, 1e-9));
      expect(skyCardAlpha(0.30), closeTo(0.50, 1e-12));
      expect(skyCardAlpha(0.35), closeTo(0.50, 1e-12));
      expect(skyCardAlpha(1.0), closeTo(0.50, 1e-12));
    });

    test('the film moves away from the ink, by 0.35 of HSL lightness', () {
      for (final (luminance, shift) in [
        (0.03, -0.35),
        (0.15, -0.35),
        (0.35, 0.35),
      ]) {
        final sky = _grey(luminance);
        final tint = skyCardTint(sky);
        final from = HSLColor.fromColor(sky).lightness;
        expect(
          HSLColor.fromColor(tint).lightness,
          closeTo((from + shift).clamp(0.0, 1.0), 0.005),
          reason: 'L $luminance',
        );
        expect(
          tint.a,
          closeTo(skyCardAlpha(sky.computeLuminance()), 1e-6),
          reason: 'L $luminance',
        );
      }
    });

    test('the film keeps the hue of the sky it is a film of', () {
      final tint = skyCardTint(overcastNoonCard);
      expect(
        HSLColor.fromColor(tint).hue,
        closeTo(HSLColor.fromColor(overcastNoonCard).hue, 3.0),
      );
      expect(
        HSLColor.fromColor(tint).lightness,
        lessThan(HSLColor.fromColor(overcastNoonCard).lightness),
      );
      // A sky already within 0.35 of an end of the lightness scale has no
      // hue left to keep: the film over it is black, or white.
      expect(
        skyCardTint(sandNoonCard).withValues(alpha: 1).toARGB32(),
        0xFF000000,
      );
      expect(
        skyCardTint(clearNoonCard).withValues(alpha: 1).toARGB32(),
        0xFFFFFFFF,
      );
    });

    test('ink inside the film clears 4.5 : 1 on both sides of the flip', () {
      for (final sky in [
        clearNoonCard,
        fogMorningCard,
        sandNoonCard,
        _grey(0.29),
        _grey(0.31),
      ]) {
        final ground = Color.alphaBlend(skyCardTint(sky), sky);
        final isLight = skyTakesDarkInk(sky);
        expect(
          _contrast(
            glassOnSurface(dark, reveal: 1, skyIsLight: isLight),
            ground,
          ),
          greaterThan(4.5),
          reason: 'title on $sky',
        );
        expect(
          _contrast(
            glassOnSurfaceVariant(dark, reveal: 1, skyIsLight: isLight),
            ground,
          ),
          greaterThan(4.5),
          reason: 'label on $sky',
        );
      }
    });

    test('glass surface stays opaque in light theme and films in dark', () {
      expect(glassSurface(light, 0), light.surfaceContainerLow);
      expect(
        glassSurface(light, 1, sky: clearNoonCard),
        light.surfaceContainerLow,
      );

      final bare = glassSurface(dark, 1);
      expect(bare.a, closeTo(0.92, 0.001));

      expect(
        glassSurface(dark, 1, sky: clearNoonCard),
        skyCardTint(clearNoonCard),
      );
      // Asked again, the remembered film.
      expect(
        glassSurface(dark, 1, sky: clearNoonCard),
        skyCardTint(clearNoonCard),
      );
      expect(
        glassSurface(dark, 0, sky: clearNoonCard),
        dark.surfaceContainerHighest.withValues(alpha: 0.55),
      );
    });

    test('glass ink follows the sky only in dark theme', () {
      expect(
        glassOnSurface(light, reveal: 1, skyIsLight: false),
        light.onSurface,
      );
      expect(
        glassOnSurfaceVariant(light, reveal: 1, skyIsLight: true),
        light.onSurfaceVariant,
      );
      final onSky = glassOnSurface(dark, reveal: 1, skyIsLight: true);
      expect(onSky.computeLuminance(), lessThan(0.2));
      final muted = glassOnSurfaceVariant(dark, reveal: 1, skyIsLight: false);
      expect(muted.computeLuminance(), greaterThan(0.5));
    });

    test('the chart accent turns with the ink, in dark theme only', () {
      expect(glassPrimary(dark, reveal: 1), dark.primary);
      expect(glassPrimary(dark, skyIsLight: true), dark.primary);
      expect(
        glassPrimary(dark, reveal: 1, skyIsLight: true),
        dark.inversePrimary,
      );
      expect(glassPrimary(light, reveal: 1, skyIsLight: true), light.primary);

      // On the film a bright sky gets, the turned accent is the one that
      // shows.
      final ground = Color.alphaBlend(
        skyCardTint(clearNoonCard),
        clearNoonCard,
      );
      expect(
        _contrast(glassPrimary(dark, reveal: 1, skyIsLight: true), ground),
        greaterThan(_contrast(dark.primary, ground)),
      );
    });
  });

  test('lightenOnReveal leaves a light sky alone', () {
    const base = Color(0xFF336699);
    expect(lightenOnReveal(base, 1, skyIsLight: true), base);
    final lifted = lightenOnReveal(base, 1);
    expect(lifted.computeLuminance(), greaterThan(base.computeLuminance()));
  });
}
