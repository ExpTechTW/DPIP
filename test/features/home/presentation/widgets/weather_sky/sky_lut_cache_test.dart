/// The two colours the ink and the cards over the sky are decided from:
/// `SkyLutCache.heroAmbient` and `cardAmbient`.
///
/// They are band averages of the screen gradient with the fog or dust sheet
/// folded in by a model of the two haze shaders, not by reading the picture
/// back. The model is held to the shaders here, so that retuning `fog.frag`
/// or `sand.frag` fails a test instead of quietly moving where the ink flips.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dpip/app/theme/app_glass.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_clouds.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_haze.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_keyframe.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_keyframe_data.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_lut_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// [count] rows of RGB bytes, each from [row].
Uint8List _rows(int count, (int, int, int) Function(int index) row) {
  final bytes = Uint8List(count * 3);
  for (var i = 0; i < count; i++) {
    final (r, g, b) = row(i);
    bytes[i * 3] = r;
    bytes[i * 3 + 1] = g;
    bytes[i * 3 + 2] = b;
  }
  return bytes;
}

const _white = (r: 1.0, g: 1.0, b: 1.0);

SkyHazeSheet _fog(double density) =>
    (sand: false, density: density, color: _white);

SkyHazeSheet _sand(double density) =>
    (sand: true, density: density, color: _white);

/// Mean of [coverage] over the rows of a band, the way [skyBandAmbient]
/// walks them.
double _modelBand(double Function(double y) coverage, (double, double) band) {
  const rows = 1024;
  final first = (band.$1 * rows).floor();
  final last = (band.$2 * rows).ceil();
  var sum = 0.0;
  for (var r = first; r < last; r++) {
    sum += coverage((r + 0.5) / rows);
  }
  return sum / (last - first);
}

/// What a haze shader draws, averaged over [times] and over each band:
/// premultiplied R, G, B and alpha, 0 to 1.
Future<Map<(double, double), List<double>>> _drawnBands(
  void Function(ui.Canvas canvas, ui.Size size, double time) draw,
  List<double> times,
  List<(double, double)> bands,
) async {
  const width = 96;
  const height = 208;
  final sums = {for (final band in bands) band: List<double>.filled(4, 0)};
  for (final time in times) {
    final recorder = ui.PictureRecorder();
    draw(
      ui.Canvas(recorder),
      ui.Size(width.toDouble(), height.toDouble()),
      time,
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    final bytes = data!.buffer.asUint8List();
    for (final band in bands) {
      final first = (band.$1 * height).floor();
      final last = (band.$2 * height).ceil();
      final pixels = (last - first) * width;
      final sum = sums[band]!;
      for (var o = first * width * 4; o < last * width * 4; o += 4) {
        for (var c = 0; c < 4; c++) {
          sum[c] += bytes[o + c] / 255.0 / pixels / times.length;
        }
      }
    }
  }
  return sums;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('skyBandAmbient', () {
    test('averages the rows of the two bands the page reads', () {
      // Black above the middle of the screen, white below it: the header's
      // band is wholly in one and the card's wholly in the other.
      final split = _rows(100, (i) => i < 50 ? (0, 0, 0) : (255, 255, 255));
      final (heroFrom, heroTo) = SkyLutCache.heroBand;
      final (cardFrom, cardTo) = SkyLutCache.cardBand;
      expect((heroFrom, heroTo), (0.16, 0.46));
      expect((cardFrom, cardTo), (0.74, 0.97));
      expect(
        skyBandAmbient(split, from: heroFrom, to: heroTo).toARGB32(),
        0xFF000000,
      );
      expect(
        skyBandAmbient(split, from: cardFrom, to: cardTo).toARGB32(),
        0xFFFFFFFF,
      );

      // Rows 16 to 45 and no others: marking the two rows just outside the
      // band changes nothing, marking the two just inside it does.
      Uint8List marked(Set<int> rows) =>
          _rows(100, (i) => rows.contains(i) ? (255, 255, 255) : (0, 0, 0));
      expect(
        skyBandAmbient(marked({15, 46}), from: heroFrom, to: heroTo).toARGB32(),
        0xFF000000,
      );
      final edges = skyBandAmbient(
        marked({16, 45}),
        from: heroFrom,
        to: heroTo,
      );
      expect(edges.computeLuminance(), closeTo(2 / 30, 0.004));
      // Rows 74 to 96 for the card.
      expect(
        skyBandAmbient(marked({73, 97}), from: cardFrom, to: cardTo).toARGB32(),
        0xFF000000,
      );
      final cardEdges = skyBandAmbient(
        marked({74, 96}),
        from: cardFrom,
        to: cardTo,
      );
      expect(cardEdges.computeLuminance(), closeTo(2 / 23, 0.004));
    });

    test('averages in linear light, so its luminance is the band mean', () {
      final split = _rows(100, (i) => i < 50 ? (0, 0, 0) : (255, 255, 255));
      // Half black, half white is luminance 0.5 — sRGB 188, not 128.
      final half = skyBandAmbient(split, from: 0.25, to: 0.75);
      expect(half.toARGB32(), 0xFFBCBCBC);

      // A gradient with a different colour on every row.
      final ramp = _rows(100, (i) => (i * 2, 40 + i, 255 - i * 2));
      var mean = 0.0;
      for (var i = 16; i < 46; i++) {
        mean +=
            Color.fromARGB(255, i * 2, 40 + i, 255 - i * 2).computeLuminance() /
            30;
      }
      final (from, to) = SkyLutCache.heroBand;
      expect(
        skyBandAmbient(ramp, from: from, to: to).computeLuminance(),
        closeTo(mean, 0.003),
      );
    });

    test('lays the fog over the sky by its coverage at each height', () {
      final black = _rows(100, (_) => (0, 0, 0));
      final (heroFrom, heroTo) = SkyLutCache.heroBand;
      final (cardFrom, cardTo) = SkyLutCache.cardBand;

      // No sheet, and a sheet of no density, leave the sky as it is.
      final grey = _rows(100, (_) => (90, 120, 150));
      final bare = skyBandAmbient(grey, from: heroFrom, to: heroTo);
      expect(bare.toARGB32(), 0xFF5A7896);
      expect(
        skyBandAmbient(grey, from: heroFrom, to: heroTo, haze: _fog(0)),
        bare,
      );

      // One row, so the arithmetic can be followed: the sheet's colour over
      // the sky's by the coverage at the row's centre.
      final one = _rows(1, (_) => (100, 100, 100));
      final a = fogCoverage(0.5, 0.85);
      final v = (100 + (255 - 100) * a).round();
      expect(
        skyBandAmbient(one, from: 0, to: 1, haze: _fog(0.85)).toARGB32(),
        Color.fromARGB(255, v, v, v).toARGB32(),
      );

      // Fog lies along the ground: it lifts the card's band far more than
      // the header's, and more of it lifts both.
      double lum((double, double) band, double density) => skyBandAmbient(
        black,
        from: band.$1,
        to: band.$2,
        haze: _fog(density),
      ).computeLuminance();
      expect(
        lum((cardFrom, cardTo), 0.85),
        greaterThan(lum((heroFrom, heroTo), 0.85) * 4),
      );
      expect(
        lum((heroFrom, heroTo), 0.85),
        greaterThan(lum((heroFrom, heroTo), 0.4)),
      );
      expect(
        lum((cardFrom, cardTo), 0.85),
        greaterThan(lum((cardFrom, cardTo), 0.4)),
      );
    });

    test('lays the dust over the whole sky, reddened', () {
      final black = _rows(100, (_) => (0, 0, 0));
      final (heroFrom, heroTo) = SkyLutCache.heroBand;
      final (cardFrom, cardTo) = SkyLutCache.cardBand;
      final hero = skyBandAmbient(
        black,
        from: heroFrom,
        to: heroTo,
        haze: _sand(0.85),
      );
      final card = skyBandAmbient(
        black,
        from: cardFrom,
        to: cardTo,
        haze: _sand(0.85),
      );
      // Dust is a wall, not a ground layer: it is over the header as well.
      expect(hero.computeLuminance(), greaterThan(0.25));
      expect(card.computeLuminance(), greaterThan(hero.computeLuminance()));
      // A white sheet comes out warm.
      expect(hero.r, greaterThan(hero.g));
      expect(hero.g, greaterThan(hero.b));
    });

    test('coverage is zero without density and never opaque', () {
      for (var i = 0; i <= 20; i++) {
        final y = i / 20;
        expect(fogCoverage(y, 0), 0);
        expect(sandCoverage(y, 0), 0);
        expect(fogCoverage(y, 1), inInclusiveRange(0.0, 0.96));
        expect(sandCoverage(y, 1), inInclusiveRange(0.0, 0.96));
        // Density past 1 is the shaders' clamp, not more haze.
        expect(fogCoverage(y, 3), fogCoverage(y, 1));
        expect(sandCoverage(y, 3), sandCoverage(y, 1));
      }
    });
  });

  group('the model against the shaders', () {
    const bands = [SkyLutCache.heroBand, SkyLutCache.cardBand];
    const grey = (r: 0.5, g: 0.5, b: 0.5);
    // The looks draw both sheets at 0.85.
    const density = 0.85;

    test('fogCoverage is fog.frag averaged over its noise', () async {
      final shader = (await ui.FragmentProgram.fromAsset(
        'shaders/weather/fog.frag',
      )).fragmentShader();
      addTearDown(shader.dispose);
      final paint = Paint();
      final drawn = await _drawnBands(
        (canvas, size, time) => paintFog(
          canvas,
          size,
          shader,
          paint,
          time: time,
          density: density,
          wind: 0.10,
          flash: 0,
          color: grey,
        ),
        [for (var i = 0; i < 64; i++) i * 97.0],
        bands,
      );
      final hero = drawn[SkyLutCache.heroBand]!;
      final card = drawn[SkyLutCache.cardBand]!;
      expect(
        hero[3],
        closeTo(
          _modelBand((y) => fogCoverage(y, density), SkyLutCache.heroBand),
          0.03,
        ),
      );
      // Where the fog is thickest the shader clamps each pixel and the model
      // clamps the mean, so the model runs a little over.
      expect(
        card[3],
        closeTo(
          _modelBand((y) => fogCoverage(y, density), SkyLutCache.cardBand),
          0.06,
        ),
      );
      // Fog draws the colour it is handed.
      for (var c = 0; c < 3; c++) {
        expect(card[c] / card[3], closeTo(0.5, 0.02));
      }
    });

    test('sandCoverage is sand.frag averaged over its noise', () async {
      final shader = (await ui.FragmentProgram.fromAsset(
        'shaders/weather/sand.frag',
      )).fragmentShader();
      addTearDown(shader.dispose);
      final paint = Paint();
      final drawn = await _drawnBands(
        (canvas, size, time) => paintSand(
          canvas,
          size,
          shader,
          paint,
          time: time,
          density: density,
          wind: 0.55,
          color: grey,
        ),
        [for (var i = 0; i < 64; i++) i * 13.0],
        bands,
      );
      for (final band in bands) {
        final seen = drawn[band]!;
        expect(
          seen[3],
          closeTo(_modelBand((y) => sandCoverage(y, density), band), 0.04),
          reason: '$band',
        );
      }
      // What the shader makes of the colour: the gain the model applies to
      // it, read back through a white sheet over black at full coverage.
      final hero = drawn[SkyLutCache.heroBand]!;
      final gain = [for (var c = 0; c < 3; c++) hero[c] / hero[3] / 0.5];
      final one = _rows(1, (_) => (0, 0, 0));
      final modelled = skyBandAmbient(
        one,
        from: 0,
        to: 1,
        haze: (sand: true, density: 1, color: _white),
      );
      final coverage = sandCoverage(0.5, 1);
      expect(modelled.r / coverage, closeTo(gain[0], 0.04));
      expect(modelled.g / coverage, closeTo(gain[1], 0.04));
      expect(modelled.b / coverage, closeTo(gain[2], 0.04));
    });
  });

  group('SkyLutCache', () {
    late ui.FragmentProgram transmittance;
    late ui.FragmentProgram skyLut;

    setUpAll(() async {
      transmittance = await ui.FragmentProgram.fromAsset(
        'shaders/sky/transmittance.frag',
      );
      skyLut = await ui.FragmentProgram.fromAsset('shaders/sky/sky_lut.frag');
    });

    setUp(() {
      final held = (
        SkyLutCache.panelAmbient.value,
        SkyLutCache.heroAmbient.value,
        SkyLutCache.cardAmbient.value,
        SkyLutCache.heroAmbientIsLight.value,
      );
      SkyLutCache.panelAmbient.value = null;
      SkyLutCache.heroAmbient.value = null;
      SkyLutCache.cardAmbient.value = null;
      SkyLutCache.heroAmbientIsLight.value = null;
      addTearDown(() {
        SkyLutCache.panelAmbient.value = held.$1;
        SkyLutCache.heroAmbient.value = held.$2;
        SkyLutCache.cardAmbient.value = held.$3;
        SkyLutCache.heroAmbientIsLight.value = held.$4;
      });
    });

    ResolvedSky skyOf(List<SkyKeyframe> frames, double hour) => resolveSky(
      frames,
      position: keyframePosition(hour, frameCount: frames.length),
      humidity: 0.65,
    );

    /// Bakes [frames] at [hour] and waits for the readback to land.
    Future<SkyLutCache> bake(List<SkyKeyframe> frames, double hour) async {
      final cache = SkyLutCache(
        transmittance.fragmentShader(),
        skyLut.fragmentShader(),
      );
      addTearDown(cache.dispose);
      cache.update(skyOf(frames, hour));
      final clock = Stopwatch()..start();
      while (cache.skyGradient == null &&
          clock.elapsed < const Duration(seconds: 10)) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(cache.skyGradient, isNotNull, reason: 'the readback never landed');
      return cache;
    }

    test('publishes both bands, and the verdict, with the readback', () async {
      await bake(sunnyKeyframes, 12);
      final hero = SkyLutCache.heroAmbient.value;
      final card = SkyLutCache.cardAmbient.value;
      expect(hero, isNotNull);
      expect(card, isNotNull);
      expect(SkyLutCache.panelAmbient.value, isNotNull);
      expect(SkyLutCache.heroAmbientIsLight.value, skyTakesDarkInk(hero!));

      // At noon the sky brightens toward the horizon, which is behind the
      // card; the one texel the ink used to be read from is darker than
      // either band on screen.
      expect(card!.computeLuminance(), greaterThan(hero.computeLuminance()));
      expect(
        SkyLutCache.panelAmbient.value!.computeLuminance(),
        lessThan(hero.computeLuminance()),
      );
      // White ink on the header at noon, as at every other hour.
      expect(SkyLutCache.heroAmbientIsLight.value, isFalse);
    });

    test('a clear night is dark in both bands', () async {
      await bake(sunnyKeyframes, 23);
      expect(SkyLutCache.heroAmbient.value!.computeLuminance(), lessThan(0.06));
      expect(SkyLutCache.cardAmbient.value!.computeLuminance(), lessThan(0.10));
      expect(SkyLutCache.heroAmbientIsLight.value, isFalse);
    });

    test('folds in the sheet the painter drew, off the paint', () async {
      final cache = await bake(sunnyKeyframes, 12);
      final bareHero = SkyLutCache.heroAmbient.value!;
      final bareCard = SkyLutCache.cardAmbient.value!;
      final panel = SkyLutCache.panelAmbient.value;

      var notified = 0;
      void count() => notified++;
      SkyLutCache.ambients.addListener(count);
      addTearDown(() => SkyLutCache.ambients.removeListener(count));

      cache.hazeDrawn(_fog(0.85));
      // This is called from paint, where a listener may not be told to
      // rebuild: nothing has gone out yet.
      expect(SkyLutCache.cardAmbient.value, bareCard);
      expect(notified, 0);
      await Future<void>.delayed(Duration.zero);

      final fogHero = SkyLutCache.heroAmbient.value!;
      final fogCard = SkyLutCache.cardAmbient.value!;
      expect(notified, greaterThan(0));
      expect(
        fogCard.computeLuminance(),
        greaterThan(bareCard.computeLuminance() + 0.2),
      );
      expect(
        fogHero.computeLuminance(),
        greaterThan(bareHero.computeLuminance()),
      );
      // A white bank along the ground: dark ink in the card, and the header
      // above it still white.
      expect(skyTakesDarkInk(fogCard), isTrue);
      expect(SkyLutCache.heroAmbientIsLight.value, skyTakesDarkInk(fogHero));
      // The water's light is the sky's, whatever is drawn in front of it.
      expect(SkyLutCache.panelAmbient.value, panel);

      // The same sheet again is not news.
      notified = 0;
      cache.hazeDrawn(_fog(0.85));
      await Future<void>.delayed(Duration.zero);
      expect(notified, 0);

      // The sheet lifting restores the bare sky.
      cache.hazeDrawn(null);
      await Future<void>.delayed(Duration.zero);
      expect(SkyLutCache.heroAmbient.value, bareHero);
      expect(SkyLutCache.cardAmbient.value, bareCard);
    });

    test('blowing sand does not read as a light sky', () async {
      final cache = await bake(sandyHeavyKeyframes, 12);
      CloudRgb skyAt(double u, double v) {
        final c = cache.skyAt(u, v)!;
        return (r: c.r, g: c.g, b: c.b);
      }

      // The sheet as the painter hands it over.
      cache.hazeDrawn((
        sand: true,
        density: 0.85,
        color: sandColor(sky: skyOf(sandyHeavyKeyframes, 12), skyAt: skyAt),
      ));
      await Future<void>.delayed(Duration.zero);

      // The texel the ink used to be read from calls this the one light sky
      // there is. What is on screen is dust, and white ink reads on it.
      expect(
        ThemeData.estimateBrightnessForColor(SkyLutCache.panelAmbient.value!),
        Brightness.light,
      );
      expect(skyTakesDarkInk(SkyLutCache.heroAmbient.value!), isFalse);
      expect(skyTakesDarkInk(SkyLutCache.cardAmbient.value!), isFalse);
      expect(SkyLutCache.heroAmbientIsLight.value, isFalse);
    });
  });
}
