import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dpip/features/home/presentation/widgets/weather_sky/card_splash_field.dart';
import 'package:flutter_test/flutter_test.dart';

/// A card's width and corner radius, in logical pixels, and one 60 Hz step.
const double _width = 340;
const double _corner = 16;
const double _dt = 1 / 60;

/// Steps [field] for [seconds] and returns the most beads it held at once.
int _run(
  CardSplashField field,
  double seconds, {
  required double intensity,
  double width = _width,
  double inset = _corner,
  CardWaterSurface? surface,
}) {
  var peak = 0;
  final steps = (seconds / _dt).round();
  for (var i = 0; i < steps; i++) {
    field.update(
      _dt,
      width: width,
      intensity: intensity,
      surface: surface,
      inset: inset,
    );
    peak = math.max(peak, field.liveCount);
  }
  return peak;
}

/// What [CardSplashField.writeImpacts] hands the film shader.
List<double> _impacts(CardSplashField field) {
  final values = <double>[];
  field.writeImpacts(values.add);
  return values;
}

void main() {
  group('CardSplashField', () {
    test('no rain throws nothing', () {
      final field = CardSplashField(seed: 11);
      expect(_run(field, 5, intensity: 0), 0);
      expect(field.liveCount, 0);
    });

    test('a downpour keeps beads in the air, inside the capacity', () {
      final field = CardSplashField(seed: 11);
      final peak = _run(field, 2, intensity: 0.85);
      expect(field.liveCount, greaterThan(0));
      expect(peak, lessThanOrEqualTo(CardSplashField.capacity));
    });

    test('a hit that finds the field full throws fewer', () {
      // Twelve cards' worth of edge in a cloudburst: far more beads asked
      // for than the field holds.
      final field = CardSplashField(seed: 11);
      final peak = _run(field, 1, intensity: 1, width: 4000, inset: 0);
      expect(peak, CardSplashField.capacity);
    });

    test('the last beads land within a second of the rain stopping', () {
      final field = CardSplashField(seed: 11);
      _run(field, 2, intensity: 0.85);
      var live = field.liveCount;
      expect(live, greaterThan(0));

      final steps = (1 / _dt).round();
      for (var i = 0; i < steps; i++) {
        field.update(_dt, width: _width, intensity: 0, inset: _corner);
        // Nothing new is thrown once the rain has stopped.
        expect(field.liveCount, lessThanOrEqualTo(live));
        live = field.liveCount;
      }
      expect(field.liveCount, 0);
    });

    test('the hit rate climbs with every grade', () {
      var previous = CardSplashField.impactRate(0);
      expect(previous, greaterThan(0));
      for (var i = 1; i <= 20; i++) {
        final rate = CardSplashField.impactRate(i / 20);
        expect(rate, greaterThan(previous), reason: 'at ${i / 20}');
        previous = rate;
      }
      // Outside 0..1 is the nearest end, not an extrapolation.
      expect(CardSplashField.impactRate(-1), CardSplashField.impactRate(0));
      expect(CardSplashField.impactRate(2), CardSplashField.impactRate(1));
    });

    test('writeImpacts reports eight slots, empty ones at a negative age', () {
      final field = CardSplashField(seed: 11);
      final fresh = _impacts(field);
      expect(fresh, hasLength(16));
      for (var slot = 0; slot < CardSplashField.impactSlots; slot++) {
        expect(fresh[slot * 2 + 1], isNegative, reason: 'slot $slot');
      }

      // Half a second of drizzle is two hits on this edge: the count is the
      // rate's, only where they land is the seed's.
      _run(field, 0.5, intensity: 0.3);
      final some = _impacts(field);
      expect(some, hasLength(16));
      var hit = 0;
      for (var slot = 0; slot < CardSplashField.impactSlots; slot++) {
        final x = some[slot * 2];
        final age = some[slot * 2 + 1];
        if (age < 0) continue;
        hit++;
        expect(age, lessThanOrEqualTo(field.time));
        // On the flat part of the edge, off the rounded corners.
        expect(x, inInclusiveRange(_corner, _width - _corner));
      }
      expect(hit, 2);
    });

    test('a hit ages with the field', () {
      final field = CardSplashField(seed: 11);
      _run(field, 0.5, intensity: 0.3);
      final before = _impacts(field);
      _run(field, 0.25, intensity: 0);
      final after = _impacts(field);
      for (var slot = 0; slot < CardSplashField.impactSlots; slot++) {
        final age = before[slot * 2 + 1];
        if (age < 0) {
          expect(after[slot * 2 + 1], isNegative);
        } else {
          expect(after[slot * 2], before[slot * 2]);
          expect(after[slot * 2 + 1], closeTo(age + 0.25, 1e-6));
        }
      }
    });

    test('clear drops the beads and forgets the hits', () {
      final field = CardSplashField(seed: 11);
      _run(field, 2, intensity: 0.85);
      expect(field.liveCount, greaterThan(0));

      field.clear();
      expect(field.liveCount, 0);
      final impacts = _impacts(field);
      for (var slot = 0; slot < CardSplashField.impactSlots; slot++) {
        expect(impacts[slot * 2 + 1], isNegative, reason: 'slot $slot');
      }
    });

    test('the clock is the sum of the steps, and a step back is not one', () {
      final field = CardSplashField(seed: 11);
      _run(field, 1, intensity: 0.85);
      final time = field.time;
      final live = field.liveCount;
      expect(time, closeTo(1, 1e-6));

      field.update(0, width: _width, intensity: 0.85, inset: _corner);
      field.update(-0.5, width: _width, intensity: 0.85, inset: _corner);
      expect(field.time, time);
      expect(field.liveCount, live);
    });

    test('an edge that is all corner has nowhere to be hit', () {
      final field = CardSplashField(seed: 11);
      expect(_run(field, 2, intensity: 0.85, width: 30), 0);
    });

    test('the same seed rains the same way', () {
      List<int> trace(int seed) {
        final field = CardSplashField(seed: seed);
        return [
          for (var i = 0; i < 120; i++)
            (field..update(_dt, width: _width, intensity: 0.85, inset: _corner))
                .liveCount,
        ];
      }

      expect(trace(11), trace(11));
      expect(trace(11), isNot(trace(12)));
    });

    test('beads are drawn above the edge they left', () async {
      final sprite = CardSplashField.buildSprite();
      expect(sprite.width, CardSplashField.spriteSize);
      expect(sprite.height, CardSplashField.spriteSize);

      final field = CardSplashField(seed: 11);
      _run(field, 2, intensity: 0.85);
      expect(field.liveCount, greaterThan(0));

      // The edge sits 60 px down the image, with the card below it.
      const edge = 60;
      Future<(int above, int below)> ink(double opacity) async {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        canvas.translate(0, edge.toDouble());
        field.paint(
          canvas,
          sprite,
          tint: const ui.Color(0xFFB4C0CC),
          opacity: opacity,
        );
        final image = recorder.endRecording().toImageSync(
          _width.toInt(),
          edge + 20,
        );
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        image.dispose();
        final px = bytes!.buffer.asUint8List();
        var above = 0;
        var below = 0;
        for (var i = 3; i < px.length; i += 4) {
          if (px[i] == 0) continue;
          // A bead's sprite is a few pixels across, so one still at the edge
          // overlaps the rows just under it.
          if ((i ~/ 4) ~/ _width.toInt() < edge + 4) {
            above++;
          } else {
            below++;
          }
        }
        return (above, below);
      }

      final (above, below) = await ink(1);
      expect(above, greaterThan(0));
      expect(below, 0, reason: 'a bead is gone once it falls back');
      expect(await ink(0), (0, 0));
    });
  });

  group('CardSplashField on a CardWaterSurface', () {
    test('nothing solid anywhere means nothing is thrown', () {
      final empty = CardWaterSurface(
        heights: List.filled(20, double.infinity),
        columnWidth: 4,
      );
      final field = CardSplashField(seed: 11);
      expect(_run(field, 2, intensity: 0.85, surface: empty), 0);
    });

    test('hits land on the outline, and the film is told of none', () {
      // Two glyphs with a gap between them.
      final surface = CardWaterSurface(
        heights: [
          ...List.filled(20, 12.0),
          ...List.filled(10, double.infinity),
          ...List.filled(20, 30.0),
        ],
        columnWidth: 4,
      );
      final field = CardSplashField(seed: 11);
      _run(field, 2, intensity: 0.85, surface: surface, inset: 0);
      expect(field.liveCount, greaterThan(0));

      // The impact slots are the flat edge's: an outline has no film.
      final impacts = _impacts(field);
      for (var slot = 0; slot < CardSplashField.impactSlots; slot++) {
        expect(impacts[slot * 2 + 1], isNegative, reason: 'slot $slot');
      }
    });

    test('the hit rate follows how much of the outline is solid', () {
      CardWaterSurface outline(int solid) => CardWaterSurface(
        heights: [
          ...List.filled(solid, 0.0),
          ...List.filled(100 - solid, double.infinity),
        ],
        columnWidth: 3,
      );

      final narrow = _run(
        CardSplashField(seed: 11),
        2,
        intensity: 0.85,
        surface: outline(10),
      );
      final wide = _run(
        CardSplashField(seed: 11),
        2,
        intensity: 0.85,
        surface: outline(100),
      );
      expect(narrow, greaterThan(0));
      expect(wide, greaterThan(narrow * 2));
    });
  });

  group('CardWaterSurface', () {
    test('reads back the column it was built from', () {
      final surface = CardWaterSurface(
        heights: [0, -10, -10, double.infinity, 5],
        columnWidth: 4,
      );
      expect(surface.heightAt(0), 0); // column 0: [0, 4)
      expect(surface.heightAt(3.9), 0);
      expect(surface.heightAt(4), -10); // column 1: [4, 8)
      expect(surface.heightAt(7.9), -10);
      expect(surface.heightAt(8), -10); // column 2
      expect(surface.heightAt(12), double.infinity); // column 3 — empty
      expect(surface.heightAt(16), 5); // column 4
    });

    test('is infinite past both ends of the sampled span', () {
      final surface = CardWaterSurface(heights: [0, 0], columnWidth: 4);
      expect(surface.heightAt(-1), double.infinity);
      expect(surface.heightAt(100), double.infinity);
    });

    test('an all-empty field has no solid x at all', () {
      final surface = CardWaterSurface(
        heights: List.filled(10, double.infinity),
        columnWidth: 4,
      );
      expect(surface.randomSolidX(math.Random(1)), isNull);
      expect(surface.solidWidth, 0);
    });

    test('a solid x always lands in a column that reads back finite', () {
      final surface = CardWaterSurface(
        heights: [double.infinity, 0, double.infinity, -10, double.infinity],
        columnWidth: 4,
      );
      final random = math.Random(7);
      for (var i = 0; i < 50; i++) {
        final x = surface.randomSolidX(random);
        expect(x, isNotNull);
        expect(surface.heightAt(x!), isNot(double.infinity));
      }
    });

    test('its solid width counts the solid columns only', () {
      final surface = CardWaterSurface(
        heights: [double.infinity, 0, double.infinity, -10, double.infinity],
        columnWidth: 4,
      );
      expect(surface.solidWidth, 8);
    });
  });

  group('silhouetteSurface', () {
    // width x height RGBA, alpha-only (rgb stays 0 throughout — only alpha
    // decides what counts as solid).
    ByteData image(int w, int h, List<(int x, int y, int alpha)> pixels) {
      final bytes = Uint8List(w * h * 4);
      for (final (x, y, a) in pixels) {
        bytes[(y * w + x) * 4 + 3] = a;
      }
      return ByteData.sublistView(bytes);
    }

    test('reports the topmost solid row per column band', () {
      const w = 6, h = 5;
      final data = image(w, h, [
        (0, 2, 255), (1, 2, 255), // columns 0-1: solid starting row 2
        (2, 0, 255), (3, 0, 255), // columns 2-3: solid starting row 0
        // columns 4-5: nothing at all
      ]);
      final surface = silhouetteSurface(data, w, h, columnWidth: 2);
      expect(surface.heightAt(0.5), 2.0);
      expect(surface.heightAt(1.9), 2.0);
      expect(surface.heightAt(2.0), 0.0);
      expect(surface.heightAt(3.9), 0.0);
      expect(surface.heightAt(4.5), double.infinity);
      expect(surface.heightAt(5.9), double.infinity);
    });

    test('a thin diagonal stroke is still caught by its column band', () {
      // One solid pixel per row, stepping right — nothing fills a whole
      // 2px-wide band on its own, but each band still has *a* solid pixel in
      // it somewhere, which is the case a coarse column width exists to
      // handle: real glyph strokes are often thinner than the sample spacing.
      const w = 8, h = 4;
      final data = image(w, h, [
        (0, 0, 255),
        (2, 1, 255),
        (4, 2, 255),
        (6, 3, 255),
      ]);
      final surface = silhouetteSurface(data, w, h, columnWidth: 2);
      expect(surface.heightAt(0.5), 0.0); // band [0,2): pixel at x=0,y=0
      expect(surface.heightAt(2.5), 1.0); // band [2,4): pixel at x=2,y=1
      expect(surface.heightAt(4.5), 2.0); // band [4,6): pixel at x=4,y=2
      expect(surface.heightAt(6.5), 3.0); // band [6,8): pixel at x=6,y=3
    });

    test('the threshold is a real cutoff, not just a non-zero check', () {
      const w = 2, h = 3;
      final data = image(w, h, [
        (0, 0, 60), // 24%, below a 0.35 threshold
        (0, 1, 200), // 78%, above it
      ]);
      final surface = silhouetteSurface(
        data,
        w,
        h,
        columnWidth: 2,
        threshold: 0.35,
      );
      expect(
        surface.heightAt(0.5),
        1.0,
        reason: 'the faint pixel at row 0 should not count as solid',
      );
    });

    test('an entirely empty image has no solid column anywhere', () {
      const w = 10, h = 10;
      final data = image(w, h, const []);
      final surface = silhouetteSurface(data, w, h, columnWidth: 3);
      expect(surface.randomSolidX(math.Random(1)), isNull);
    });
  });
}
