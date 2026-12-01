import 'package:dpip/shared/seismic/intensity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Intensity.toScale — 新制門檻', () {
    test('each boundary belongs to the level its lower edge names', () {
      expect(Intensity.toScale(-3), 0);
      expect(Intensity.toScale(0), 0);
      expect(Intensity.toScale(0.49), 0);
      expect(Intensity.toScale(0.5), 1);
      expect(Intensity.toScale(1.49), 1);
      expect(Intensity.toScale(1.5), 2);
      expect(Intensity.toScale(2.5), 3);
      expect(Intensity.toScale(3.5), 4);
      expect(Intensity.toScale(4.49), 4);
      expect(Intensity.toScale(4.5), 5);
      expect(Intensity.toScale(5.0), 6);
      expect(Intensity.toScale(5.5), 7);
      expect(Intensity.toScale(6.0), 8);
      expect(Intensity.toScale(6.5), 9);
      expect(Intensity.toScale(9.9), 9);
    });
  });

  group('Intensity.toScale — 無效讀值', () {
    // The ladder is a chain of `<` comparisons, so NaN matches none of them
    // and used to fall through to `return 9` — an unreadable reading drawn as
    // the strongest level on the scale (purple 7 on the monitor). A broken
    // reading must look calm, never alarming.
    test('NaN is 0, not 9', () {
      expect(Intensity.toScale(double.nan), 0);
    });

    test('±infinity is 0 too', () {
      expect(Intensity.toScale(double.infinity), 0);
      expect(Intensity.toScale(double.negativeInfinity), 0);
    });

    test('a zero PGA has no intensity rather than the worst one', () {
      // `fromPga(0)` is -infinity: the guard turns it into 0 rather than
      // letting the ladder decide.
      expect(Intensity.scaleFromPga(0), 0);
      expect(Intensity.scaleFromPga(double.nan), 0);
    });
  });
}
