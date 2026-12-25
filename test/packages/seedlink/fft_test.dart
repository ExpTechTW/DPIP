import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:seedlink/src/dsp/fft.dart';

void main() {
  for (final length in [4, 8, 32, 256]) {
    test('$length samples match the transform by definition', () {
      final random = math.Random(length);
      final samples = Float64List.fromList([
        for (var i = 0; i < length; i++) random.nextDouble() - 0.3,
      ]);
      final fft = RealFft(length)..transform(samples);
      for (var k = 0; k <= length ~/ 2; k++) {
        var re = 0.0;
        var im = 0.0;
        for (var n = 0; n < length; n++) {
          re += samples[n] * math.cos(2 * math.pi * k * n / length);
          im -= samples[n] * math.sin(2 * math.pi * k * n / length);
        }
        expect(fft.real[k], closeTo(re, 1e-10), reason: 'real $k');
        expect(fft.imaginary[k], closeTo(im, 1e-10), reason: 'imaginary $k');
      }
    });
  }

  test('a transform leaves nothing behind for the next', () {
    final ramp = Float64List.fromList([for (var i = 0; i < 16; i++) i * 1.0]);
    final once = RealFft(16)..transform(ramp);
    final twice = RealFft(16)
      ..transform(Float64List(16)..fillRange(0, 16, 7))
      ..transform(ramp);
    expect(twice.real, once.real);
    expect(twice.imaginary, once.imaginary);
  });
}
