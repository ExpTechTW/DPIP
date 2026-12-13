/// The haze colours and the rainbow's geometry are arithmetic on the sky's
/// own numbers. Nothing here needs a GPU, and each of them has one way of
/// being wrong that still draws something: a fog that glows at night, dust
/// that is the sky's blue, a bow centred on the sun.
library;

import 'dart:math' as math;

import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_clouds.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_deck.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_haze.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_keyframe.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_rainbow.dart';
import 'package:flutter_test/flutter_test.dart';

ResolvedSky _sky(double sunAngleY) => ResolvedSky(
  sunAngleY: sunAngleY,
  cameraYaw: 6,
  sunIntensity: 12,
  rayleighHeight: 8000,
  mieScatter: 3e-6,
  mieAbsorb: 0,
  mieHeight: 1200,
  mieAsymmetry: 0.8,
  ozoneThickness: 15000,
  postColor: (1, 0, 0, 0, 1),
);

double _luma(CloudRgb c) => 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;

void main() {
  const slate = (r: 0.30, g: 0.36, b: 0.48);
  CloudRgb flat(double u, double v) => slate;

  test('the haze sheet covers the margin the deck slides through', () {
    expect(kSkyHazeOverscan, greaterThan(kSkyDeckMargin));
  });

  test('fog is the horizon, lifted toward white only by day', () {
    final night = fogColor(sky: _sky(0.02), skyAt: flat);
    expect(night, slate, reason: 'nothing to scatter at night');

    final noon = fogColor(sky: _sky(0.5), skyAt: flat);
    expect(noon.r, greaterThan(slate.r));
    expect(noon.g, greaterThan(slate.g));
    expect(noon.b, greaterThan(slate.b));
    expect(noon.b, lessThan(1));
    // Lifted toward white, so the cast is kept but thinner.
    expect(noon.b - noon.r, lessThan(slate.b - slate.r));
    expect(noon.b, greaterThan(noon.r));
  });

  test('fog reads the sky low over the horizon, at the keyframe u', () {
    late double seenU;
    late double seenV;
    fogColor(
      sky: _sky(0.3),
      skyAt: (u, v) {
        seenU = u;
        seenV = v;
        return slate;
      },
    );
    expect(seenU, 0.3);
    expect(seenV, greaterThan(cloudProbeV(cloudFrustum, 0)));
    expect(seenV, lessThan(cloudProbeV(cloudFrustum, 0.5)));
  });

  test('dust is ochre at the brightness of the sky it hangs in', () {
    final day = sandColor(sky: _sky(0.5), skyAt: flat);
    expect(day.r, greaterThan(day.g));
    expect(day.g, greaterThan(day.b), reason: 'warm, not the sky blue');
    expect(_luma(day), closeTo(_luma(slate), 0.02));

    const dark = (r: 0.05, g: 0.06, b: 0.09);
    final night = sandColor(sky: _sky(0.02), skyAt: (u, v) => dark);
    expect(_luma(night), closeTo(_luma(dark), 0.01));
    expect(_luma(night), lessThan(_luma(day)));
  });

  test('the bow rises, holds and goes, once', () {
    expect(skyRainbowEnvelope(-1), 0);
    expect(skyRainbowEnvelope(0), 0);
    expect(skyRainbowEnvelope(kSkyRainbowRise * 0.5), closeTo(0.5, 1e-9));
    expect(skyRainbowEnvelope(kSkyRainbowRise), closeTo(1, 1e-9));
    expect(
      skyRainbowEnvelope(kSkyRainbowRise + kSkyRainbowHold * 0.5),
      closeTo(1, 1e-9),
    );
    const end = kSkyRainbowRise + kSkyRainbowHold + kSkyRainbowFall;
    expect(skyRainbowEnvelope(end - kSkyRainbowFall * 0.5), closeTo(0.5, 1e-9));
    expect(skyRainbowEnvelope(end), 0);
    expect(skyRainbowEnvelope(end + 100), 0);
  });

  test('a bow needs a sun that is up but under 42 degrees', () {
    expect(skyRainbowSun(0.02), 0, reason: 'night');
    expect(skyRainbowSun(0.5), 0, reason: 'midday keyframes');
    expect(skyRainbowSun(0.57), 0);
    expect(skyRainbowSun(0.2), 1, reason: 'mid-morning');
    expect(skyRainbowSun(0.08), inExclusiveRange(0, 1));
    expect(skyRainbowSun(0.4), inExclusiveRange(0, 1));
  });

  test('the bow stands opposite the sun and sinks as the sun climbs', () {
    final morning = skyRainbowAxis(day: 0.3, sunX: -0.7);
    final afternoon = skyRainbowAxis(day: 0.3, sunX: 0.7);
    for (final axis in [morning, afternoon]) {
      expect(
        math.sqrt(axis.x * axis.x + axis.y * axis.y + axis.z * axis.z),
        closeTo(1, 1e-12),
      );
      expect(axis.y, lessThan(0), reason: 'the antisolar point is below');
      expect(axis.z, greaterThan(0), reason: 'and in front');
    }
    // Sun on the left, bow's centre to the right — and the reverse.
    expect(morning.x, greaterThan(0));
    expect(afternoon.x, lessThan(0));
    expect(afternoon.x, closeTo(-morning.x, 1e-12));

    final low = skyRainbowAxis(day: 0.1, sunX: -0.7);
    final high = skyRainbowAxis(day: 0.9, sunX: -0.7);
    expect(high.y, lessThan(low.y));
    // The crown is 42° above the centre, and has to stay on screen: the
    // layer's view reaches 35° above its middle.
    for (final axis in [low, high]) {
      final crown = math.asin(axis.y) * 180 / math.pi + 42;
      expect(crown, inExclusiveRange(0, 35));
    }
  });
}
