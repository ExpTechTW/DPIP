/// Cloud placement is pure arithmetic: a wrong wrap or a near-first sort
/// paints the deck inside-out, and where the light probes land in the sky is
/// what decides whether the sprites come out white or sky-blue.
library;

import 'dart:math' as math;

import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_clouds.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_keyframe.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_lut_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('smoothstep clamps outside the ramp and eases the middle', () {
    expect(smoothstep(0, 1, -1), 0);
    expect(smoothstep(0, 1, 2), 1);
    expect(smoothstep(0, 1, 0), 0);
    expect(smoothstep(0, 1, 1), 1);
    // Hermite at the midpoint is exactly 0.5.
    expect(smoothstep(0, 1, 0.5), 0.5);
  });

  test('placeClouds hides a clear sky and wraps a deck blown off the left', () {
    expect(
      placeClouds(
        CloudLayout.fair,
        width: 200,
        height: 100,
        time: 0,
        coverage: 0,
      ),
      isEmpty,
    );

    final blown = placeClouds(
      CloudLayout.rain,
      width: 320,
      height: 180,
      time: 40,
      coverage: 2,
      wind: -4,
    );
    expect(blown, hasLength(CloudLayout.rain.clouds.length));
    for (var i = 1; i < blown.length; i++) {
      expect(blown[i - 1].depth, greaterThanOrEqualTo(blown[i].depth));
    }
    for (final cloud in blown) {
      expect(cloud.width, greaterThan(0));
      expect(cloud.height, greaterThan(0));
      expect(cloud.left.isFinite, isTrue);
    }
  });

  test('every authored deck places', () {
    for (final layout in const [
      CloudLayout.fair,
      CloudLayout.scattered,
      CloudLayout.overcast,
      CloudLayout.rain,
    ]) {
      final placed = placeClouds(
        layout,
        width: 400,
        height: 200,
        time: 3,
        coverage: 0.4,
        wind: 0.2,
        spriteAspect: 2,
      );
      expect(placed, isNotEmpty);
      expect(placed.length, lessThanOrEqualTo(layout.clouds.length));
    }
  });

  test('warmth peaks at midday and is gone at night', () {
    expect(cloudWarmth(0), 0);
    expect(cloudWarmth(0.5), closeTo(0.8, 1e-12));
    expect(cloudWarmth(1), closeTo(0, 1e-12));
    expect(cloudWarmth(0.25), closeTo(0.4, 1e-12));
    expect(cloudWarmth(0.1), lessThan(cloudWarmth(0.3)));
    expect(cloudWarmth(0.02), lessThan(0.01), reason: 'the night keyframes');
  });

  test('a probe is a position in the visible sky, not an elevation', () {
    final frustum = buildFrustum(4);
    double elevation(List<double> ray) =>
        math.asin(ray[1] / math.sqrt(ray[0] * ray[0] + ray[1] * ray[1]));
    // The LUT's own mapping, written out: v = ½ + ½·√(θ / ½π), then the 141
    // rows that start at row 115 of 256.
    double lutV(double theta) =>
        ((0.5 + 0.5 * math.sqrt(theta / (math.pi / 2))) * 256 - 115) / 141;

    expect(
      cloudProbeV(frustum, 0),
      closeTo(lutV(elevation(frustum.bottom)), 1e-12),
    );
    expect(
      cloudProbeV(frustum, 1),
      closeTo(lutV(elevation(frustum.top)), 1e-12),
    );
    // The whole view is about twenty degrees tall, so even its top edge is
    // far short of the zenith row.
    expect(cloudProbeV(frustum, 1), lessThan(0.7));
    expect(cloudProbeV(frustum, 0.5), greaterThan(cloudProbeV(frustum, 0.2)));
    // The lift is an offset in v, scaled by the LUT's 256/141 row stretch.
    expect(
      cloudProbeV(frustum, 0.05, 0.1) - cloudProbeV(frustum, 0.05),
      closeTo(0.1 * 256 / 141, 1e-12),
    );
    expect(cloudProbeV(frustum, 0, -1), 0, reason: 'clamped to the LUT');
    expect(cloudProbeV(frustum, 1, 1), 1);
  });

  test('lights are the probes, warmed by day and cut by fog', () {
    // A sky whose colour is its own v, so each light reports where it read.
    CloudRgb skyAt(double u, double v) => (r: v, g: u, b: 0.5);
    const noon = ResolvedSky(
      sunAngleY: 0.5,
      cameraYaw: 9,
      sunIntensity: 20,
      rayleighHeight: 8000,
      mieScatter: 3e-6,
      mieAbsorb: 0,
      mieHeight: 1200,
      mieAsymmetry: 0.8,
      ozoneThickness: 15000,
      postColor: (1, 0, 0, 0, 1),
    );
    // The probes sit along the resting view, whatever the keyframe's yaw.
    final frustum = cloudFrustum;
    final rig = noon.cloud;

    final clear = resolveCloudLights(
      sky: noon,
      fog: 0,
      cloudDepth: 0.85,
      skyAt: skyAt,
    );
    expect(clear.warmth, closeTo(0.8, 1e-12));
    // u is the keyframe's sun angle on every probe.
    expect(clear.base.g, 0.5);
    expect(clear.back.g, 0.5);
    // The body reads 5% up the view, lifted by the rig; the haze reads 95% up.
    expect(
      clear.base.r,
      closeTo(cloudProbeV(frustum, 0.05, rig.baseLift * 0.85), 1e-12),
    );
    expect(clear.haze.r, closeTo(cloudProbeV(frustum, 0.95), 1e-12));
    expect(clear.haze.r, greaterThan(clear.base.r));
    // The back light is the sun's probe, untouched — its gain is per pixel.
    final sunV = clear.back.r;
    expect(sunV, lessThan(clear.base.r), reason: 'the sun reads the horizon');
    // Each light is its probe mixed 80% toward its own warm tint.
    expect(clear.sun.r, closeTo(sunV + (1.0 - sunV) * 0.8, 1e-12));
    expect(clear.sun.b, closeTo(0.5 + (0.53 - 0.5) * 0.8, 1e-12));
    expect(clear.ground.b, closeTo(0.5 + (0.37 - 0.5) * 0.8, 1e-12));
    expect(clear.ambient.b, closeTo(0.5 + (0.42 - 0.5) * 0.8, 1e-12));

    final foggy = resolveCloudLights(
      sky: noon,
      fog: 0.5,
      cloudDepth: 0.85,
      skyAt: skyAt,
    );
    expect(foggy.sun.r, closeTo(clear.sun.r * 0.75, 1e-12));
    expect(foggy.ambient.b, closeTo(clear.ambient.b * 0.75, 1e-12));
    // Fog dims the lights, not the probes the shader gains itself.
    expect(foggy.base, clear.base);
    expect(foggy.back, clear.back);
  });

  test('the sun reaches near clouds in full and far ones in part', () {
    expect(cloudSunReach(0), 1);
    expect(cloudSunReach(0.6), 1);
    expect(cloudSunReach(1), closeTo(0.4, 1e-12));
    expect(cloudSunReach(0.9), lessThan(cloudSunReach(0.7)));
  });
}
