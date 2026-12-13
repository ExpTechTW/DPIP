import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dpip/features/home/presentation/widgets/weather_sky/precipitation_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// The particle field reproduces the reference's emitter and compute shader, so the
/// properties that define its look are pinned here — most importantly that
/// precipitation falls *down*, which a still frame cannot show and which a
/// sign slip silently inverted once already.
void main() {
  const size = Size(360, 620);

  PrecipitationField field({int capacity = 400, bool tumble = false}) =>
      PrecipitationField(
        atlas: _stubAtlas(),
        capacity: capacity,
        variants: 4,
        cell: const Size(32, 68),
        tumble: tumble,
        seed: 3,
      );

  test('particles fall downward', () {
    // A properly recycling field keeps its mean y near mid-screen across
    // frames, so test per-particle downward displacement directly over a short
    // step where almost no particle wraps past the bottom.
    final f = field(capacity: 200);
    List<double> ys() {
      final batch = f.step(
        size: size,
        dt: 1 / 60,
        intensity: 1.0,
        fallSpeed: 1.0,
        wind: 0.0,
        opacity: 1.0,
        tint: const Color(0xFFFFFFFF),
        sizeMin: 0.013,
        sizeMax: 0.042,
        life: 500,
      );
      return [
        for (var p = 0; p < batch.count; p++) batch.transforms[p * 4 + 3],
      ];
    }

    final before = ys();
    final after = ys();
    expect(after.length, before.length);
    var downward = 0;
    for (var i = 0; i < before.length; i++) {
      if (after[i] > before[i]) downward++;
    }
    expect(
      downward / before.length,
      greaterThan(0.95),
      reason: 'almost every non-wrapping drop must advance downward',
    );
  });

  test('the high rain pool is one rung under the storm count', () {
    expect(PrecipitationField.highRainCapacity, 1472);
    expect(PrecipitationField.highRainCapacity, lessThan(1792));
    expect(PrecipitationField.lowRainCapacity, 1024);
    expect(PrecipitationField.highSnowCapacity, 739);
    expect(PrecipitationField.lowSnowCapacity, 640);
  });

  test('particles recycle on bottom exit instead of piling up off-screen', () {
    final f = field(capacity: 600);
    late ({
      Float32List transforms,
      Float32List rects,
      Int32List colors,
      int count,
    })
    batch;
    // Step 5 seconds (> 3 s life) at full rain fall speed.
    for (var i = 0; i < 300; i++) {
      batch = f.step(
        size: size,
        dt: 1 / 60,
        intensity: 1.0,
        fallSpeed: 2.4,
        wind: 0.0,
        opacity: 0.30,
        tint: const Color(0xFFFFFFFF),
        sizeMin: 0.018,
        sizeMax: 0.050,
        life: 3.0,
      );
    }
    var onScreen = 0;
    for (var p = 0; p < batch.count; p++) {
      final y = batch.transforms[p * 4 + 3];
      if (y >= -60 && y <= size.height + 60) onScreen++;
    }
    expect(
      onScreen / batch.count,
      greaterThan(0.95),
      reason: 'exited drops should recycle to the top instead of drifting off',
    );
  });

  test(
    'stationary pre-warm matches steady-state density without a drop-off',
    () {
      final f = field(capacity: 1472);
      int onScreenCount(
        ({
          Float32List transforms,
          Float32List rects,
          Int32List colors,
          int count,
        })
        b,
      ) {
        var n = 0;
        for (var p = 0; p < b.count; p++) {
          final y = b.transforms[p * 4 + 3];
          if (y >= -40 && y <= size.height + 40) n++;
        }
        return n;
      }

      final opening = onScreenCount(
        f.step(
          size: size,
          dt: 1 / 60,
          intensity: 0.35,
          fallSpeed: 2.25,
          wind: 0.0,
          opacity: 0.30,
          tint: const Color(0xFFFFFFFF),
          sizeMin: 0.018,
          sizeMax: 0.037,
          life: 3.0,
        ),
      );
      var steadyMin = 1 << 20;
      var steadySum = 0;
      var samples = 0;
      for (var i = 1; i <= 360; i++) {
        final b = f.step(
          size: size,
          dt: 1 / 60,
          intensity: 0.35,
          fallSpeed: 2.25,
          wind: 0.0,
          opacity: 0.30,
          tint: const Color(0xFFFFFFFF),
          sizeMin: 0.018,
          sizeMax: 0.037,
          life: 3.0,
        );
        if (i >= 120) {
          final c = onScreenCount(b);
          if (c < steadyMin) steadyMin = c;
          steadySum += c;
          samples++;
        }
      }
      final steadyMean = steadySum / samples;
      expect(
        (opening - steadyMean).abs() / steadyMean,
        lessThan(0.15),
        reason:
            'opening count ($opening) should match steady state ($steadyMean)',
      );
      expect(
        steadyMin / steadyMean,
        greaterThan(0.85),
        reason: 'on-screen count should stay steady without intermittent dips',
      );
    },
  );

  test('viewport expansion rescales particles across the full sky', () {
    final f = field(capacity: 400);
    // Seed at collapsed sheet height, then expand to full height.
    f.step(
      size: const Size(360, 260),
      dt: 0,
      intensity: 1.0,
      fallSpeed: 2.25,
      wind: 0.0,
      opacity: 1.0,
      tint: const Color(0xFFFFFFFF),
      sizeMin: 0.018,
      sizeMax: 0.042,
      life: 3.0,
    );
    final expanded = f.step(
      size: const Size(360, 620),
      dt: 1 / 60,
      intensity: 1.0,
      fallSpeed: 2.25,
      wind: 0.0,
      opacity: 1.0,
      tint: const Color(0xFFFFFFFF),
      sizeMin: 0.018,
      sizeMax: 0.042,
      life: 3.0,
    );
    var lowerHalf = 0;
    for (var p = 0; p < expanded.count; p++) {
      if (expanded.transforms[p * 4 + 3] > 310) lowerHalf++;
    }
    expect(
      lowerHalf,
      greaterThan(expanded.count * 0.25),
      reason: 'expanding the viewport must not leave the bottom half empty',
    );
  });

  test('wind carries particles sideways in its own direction', () {
    double meanX(double wind) {
      final f = field();
      var last = 0.0;
      for (var i = 0; i < 30; i++) {
        final batch = f.step(
          size: size,
          dt: 1 / 60,
          intensity: 1.0,
          fallSpeed: 1.0,
          wind: wind,
          opacity: 1.0,
          tint: const Color(0xFFFFFFFF),
          sizeMin: 0.013,
          sizeMax: 0.042,
          life: 500,
        );
        var sum = 0.0;
        for (var p = 0; p < batch.count; p++) {
          sum += batch.transforms[p * 4 + 2];
        }
        last = batch.count == 0 ? 0.0 : sum / batch.count;
      }
      return last;
    }

    expect(meanX(0.8), greaterThan(meanX(-0.8)));
  });

  test('intensity scales how many particles are live', () {
    final f = field(capacity: 400);
    int countAt(double intensity) => f
        .step(
          size: size,
          dt: 1 / 60,
          intensity: intensity,
          fallSpeed: 1.0,
          wind: 0.0,
          opacity: 1.0,
          tint: const Color(0xFFFFFFFF),
          sizeMin: 0.013,
          sizeMax: 0.042,
          life: 3.0,
        )
        .count;

    expect(countAt(0.25), lessThan(countAt(1.0)));
  });

  test(
    'depth is biased toward distant particles, as the reference weights it',
    () {
      // The reference's spawn uses `easeInCubic(0,1,rand)`, which is `rand⁴` — so most
      // particles are far and only a few are close. That shows up as most
      // sprites being small: the near ones are rare by construction.
      final f = field(capacity: 2000);
      final batch = f.step(
        size: size,
        dt: 1 / 60,
        intensity: 1.0,
        fallSpeed: 1.0,
        wind: 0.0,
        opacity: 1.0,
        tint: const Color(0xFFFFFFFF),
        sizeMin: 0.0,
        sizeMax: 1.0, // so the transform's scale reads back as depth directly
        life: 3.0,
      );

      var small = 0;
      for (var p = 0; p < batch.count; p++) {
        // scos = transforms[0] is the uniform scale at zero rotation.
        final scale = batch.transforms[p * 4];
        // depth < 0.5 maps to scale < 0.5 * size.height / cell.height.
        if (scale < 0.5 * size.height / 68) small++;
      }
      // rand⁴ < 0.5 for rand < 0.84, so ~84% should be in the far half.
      expect(small / batch.count, greaterThan(0.75));
    },
  );

  test('the snow atlas is three cells, and nearer flakes are softer', () async {
    // A solid disc stands in for the shipped flake.
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawCircle(
      const Offset(20, 20),
      13,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    final flake = recorder.endRecording().toImageSync(40, 40);
    final atlas = PrecipitationField.buildSnowAtlas(flake);
    addTearDown(flake.dispose);
    addTearDown(atlas.dispose);

    const cell = PrecipitationField.snowCell;
    expect(atlas.width, cell * PrecipitationField.snowVariants);
    expect(atlas.height, cell);

    final bytes = (await atlas.toByteData())!;
    int alphaAt(int index, double dx) {
      final x = (index * cell + cell / 2 + dx).floor();
      final y = (cell / 2).floor();
      return bytes.getUint8((y * atlas.width + x) * 4 + 3);
    }

    // Peak alpha falls with nearness: a flake against the lens is a faint
    // disc, never a solid one.
    expect(alphaAt(0, 0), greaterThan(240));
    expect(alphaAt(1, 0), lessThan(alphaAt(0, 0)));
    expect(alphaAt(2, 0), lessThan(alphaAt(1, 0)));
    expect(alphaAt(2, 0), inInclusiveRange(60, 140));
    // And every cell is clear at its edge, so neighbours cannot bleed.
    for (var i = 0; i < PrecipitationField.snowVariants; i++) {
      expect(alphaAt(i, cell / 2 - 1), lessThan(8), reason: 'cell $i edge');
    }
  });

  test('a variant scale enlarges only the cells it names', () {
    PrecipitationField snow(List<double>? scale) => PrecipitationField(
      atlas: _stubAtlas(),
      capacity: 600,
      variants: 3,
      variantScale: scale,
      cell: const Size.square(48),
      seed: 5,
    );

    ({Float32List transforms, Float32List rects, int count}) run(
      PrecipitationField f,
    ) {
      final batch = f.step(
        size: size,
        dt: 1 / 60,
        intensity: 1.0,
        fallSpeed: 0.2,
        wind: 0.0,
        opacity: 1.0,
        tint: const Color(0xFFFFFFFF),
        sizeMin: 0.004,
        sizeMax: 0.016,
        life: 500,
      );
      return (
        transforms: batch.transforms,
        rects: batch.rects,
        count: batch.count,
      );
    }

    final plain = run(snow(null));
    final scaled = run(snow(PrecipitationField.snowVariantScale));
    expect(scaled.count, plain.count);
    expect(scaled.count, greaterThan(100));

    final seen = <int>{};
    for (var p = 0; p < scaled.count; p++) {
      final variant = (scaled.rects[p * 4] / 48).round();
      seen.add(variant);
      expect(
        scaled.transforms[p * 4] / plain.transforms[p * 4],
        closeTo(PrecipitationField.snowVariantScale[variant], 1e-4),
        reason: 'particle $p in cell $variant',
      );
    }
    expect(seen, {0, 1, 2});
  });

  test('a long stall does not teleport the field', () {
    // The widget clamps dt, but the field must also behave if handed a large
    // step — particles should stay finite and on a sane scale.
    final f = field();
    final batch = f.step(
      size: size,
      dt: 5.0,
      intensity: 1.0,
      fallSpeed: 1.0,
      wind: 0.0,
      opacity: 1.0,
      tint: const Color(0xFFFFFFFF),
      sizeMin: 0.013,
      sizeMax: 0.042,
      life: 3.0,
    );
    for (var p = 0; p < batch.count; p++) {
      expect(batch.transforms[p * 4 + 3].isFinite, isTrue);
    }
  });
}

/// A 4-cell stand-in for the rain atlas; content is irrelevant to the maths.
ui.Image _stubAtlas() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    const Rect.fromLTWH(0, 0, 128, 68),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  return recorder.endRecording().toImageSync(128, 68);
}
