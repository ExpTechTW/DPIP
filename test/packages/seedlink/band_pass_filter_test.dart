import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:seedlink/seedlink.dart';

const FrequencyBand _band = (low: 1, high: 10);

/// How much of a sine of [hertz] comes through once the filter has settled.
double _gain(double sampleRate, double hertz) {
  final filter = BandPassFilter(_band, sampleRate);
  final settled = (40 * sampleRate).round();
  final end = (60 * sampleRate).round();
  var power = 0.0;
  for (var i = 0; i < end; i++) {
    // Off the peaks, or at half the sample rate it would be all zeros.
    final y = filter.process(
      math.sin(2 * math.pi * hertz * i / sampleRate + 1),
    );
    if (i >= settled) power += y * y;
  }
  return math.sqrt(2 * power / (end - settled));
}

/// Butterworth's own formula, with the bilinear transform's warped frequencies.
double _expected(double sampleRate, double hertz) {
  double warped(double f) => math.tan(math.pi * f / sampleRate);
  double end(double ratio) => 1 / math.sqrt(1 + math.pow(ratio, 8));
  final low = end(warped(_band.low) / warped(hertz));
  return _band.high < sampleRate / 2
      ? low * end(warped(hertz) / warped(_band.high))
      : low;
}

void main() {
  for (final rate in [20.0, 40.0, 50.0, 100.0]) {
    test('has a Butterworth\'s response at $rate Hz', () {
      for (final hertz in [0.2, 0.5, 1.0, 2.0, 5.0, 9.0, 10.0, 15.0, 30.0]) {
        if (hertz >= rate / 2) continue;
        expect(
          _gain(rate, hertz),
          closeTo(_expected(rate, hertz), 1e-3),
          reason: '$hertz Hz',
        );
      }
    });
  }

  test('keeps the band and drops what is outside', () {
    expect(_gain(100, 1), closeTo(math.sqrt1_2, 1e-3));
    expect(_gain(100, 3), closeTo(1, 1e-3));
    expect(_gain(100, 10), closeTo(math.sqrt1_2, 1e-3));
    expect(_gain(100, 0.2), lessThan(0.002));
    expect(_gain(100, 40), lessThan(0.002));
  });

  test('an offset does not ring, not after a reset either', () {
    final filter = BandPassFilter(_band, 50);
    for (final offset in [1e6, -3e5]) {
      for (var i = 0; i < 500; i++) {
        expect(filter.process(offset), closeTo(0, 1e-6));
      }
      filter.reset();
    }
  });
}
