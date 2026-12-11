/// GeoJSON circle helpers — MapLibre has no native geo-circle primitive, so a
/// geo circle (e.g. an EEW wavefront ring) is approximated as an N-sided
/// closed [LatLng.destinationPoint] polygon, drawn as an outline
/// ([circleFeature], a `LineLayerProperties` line layer) and/or a translucent
/// disc ([circleFillFeature], a `FillLayerProperties` fill layer).
///
/// The ring math is hoisted so a repeated ring is cheap: the bearing table is
/// cached per step count, and each ring computes its centre/delta constants
/// once instead of re-deriving them per vertex (~7 trig per point → 2).
library;

import 'dart:math' as math;

import 'package:dpip/core/geo/geo_math.dart';
import 'package:dpip/core/models/lat_lng.dart';

/// Sides of an earthquake wavefront. A 48-gon's sagitta is about 0.21% of the
/// radius; the previous 64-gon was 0.12%. On a phone that difference is a
/// fraction of the line's own width.
const int kWavefrontSteps = 48;

/// A GeoJSON `Feature` (closed `LineString` geometry) tracing a [steps]-sided
/// approximation of the circle of [radiusMetres] around [center].
///
/// [properties] are attached to the feature (e.g. `{'type': 'p'}`) so one
/// source can carry several rings, distinguished by a layer filter.
Map<String, dynamic> circleFeature(
  LatLng center,
  double radiusMetres, {
  int steps = kWavefrontSteps,
  Map<String, dynamic> properties = const {},
}) => _lineFeature(_ring(center, radiusMetres, steps), properties);

/// A GeoJSON `Feature` (closed `Polygon` geometry) tracing the same circle as
/// [circleFeature], for a `FillLayerProperties` translucent disc under the
/// outline ring — e.g. the already-shaken area inside an EEW wavefront.
Map<String, dynamic> circleFillFeature(
  LatLng center,
  double radiusMetres, {
  int steps = kWavefrontSteps,
  Map<String, dynamic> properties = const {},
}) => _fillFeature(_ring(center, radiusMetres, steps), properties);

/// Appends an outline ring and, when [fillProperties] is set, the disc under
/// it. The S wave draws both every tick; one ring serves the pair instead of
/// solving the same vertices twice.
void addCircleFeatures(
  List<Map<String, dynamic>> features,
  LatLng center,
  double radiusMetres, {
  int steps = kWavefrontSteps,
  Map<String, dynamic>? fillProperties,
  required Map<String, dynamic> lineProperties,
}) {
  final ring = _ring(center, radiusMetres, steps);
  if (fillProperties != null) features.add(_fillFeature(ring, fillProperties));
  features.add(_lineFeature(ring, lineProperties));
}

Map<String, dynamic> _lineFeature(
  List<List<double>> ring,
  Map<String, dynamic> properties,
) => {
  'type': 'Feature',
  'geometry': {'type': 'LineString', 'coordinates': ring},
  'properties': properties,
};

Map<String, dynamic> _fillFeature(
  List<List<double>> ring,
  Map<String, dynamic> properties,
) => {
  'type': 'Feature',
  'geometry': {
    'type': 'Polygon',
    'coordinates': [ring],
  },
  'properties': properties,
};

/// (sin, cos) of each bearing — the same table for every ring of that step
/// count, so per-vertex trig is just the asin/atan2 of the forward geodesic.
final Map<int, List<(double, double)>> _bearingCache = {};

List<(double, double)> _bearings(int steps) => _bearingCache.putIfAbsent(
  steps,
  () => [
    for (var i = 0; i <= steps; i++)
      () {
        final theta = i * 2 * math.pi / steps;
        return (math.sin(theta), math.cos(theta));
      }(),
  ],
);

List<List<double>> _ring(LatLng center, double radiusMetres, int steps) {
  const earthRadius = 6378137.0;
  const radToDeg = 180.0 / math.pi;
  final delta = radiusMetres / earthRadius;
  final sinD = math.sin(delta);
  final cosD = math.cos(delta);
  final lat1 = degToRad(center.latitude);
  final lon1Deg = center.longitude;
  final sinLat1 = math.sin(lat1);
  final cosLat1 = math.cos(lat1);
  final a = sinLat1 * cosD;
  final b = cosLat1 * sinD;
  final bearings = _bearings(steps);

  // Even step counts (including kWavefrontSteps = 48) are symmetric across the
  // central meridian: vertex (steps - i) shares latitude with vertex i and has
  // negated Δlon, cutting asin + atan2 evaluations nearly in half (49 → 25).
  if (steps.isEven) {
    final half = steps >> 1;
    final out = List<List<double>>.filled(steps + 1, const []);
    final north = [lon1Deg, math.asin((a + b).clamp(-1.0, 1.0)) * radToDeg];
    out[0] = north;
    out[steps] = north;
    out[half] = [lon1Deg, math.asin((a - b).clamp(-1.0, 1.0)) * radToDeg];
    for (var i = 1; i < half; i++) {
      final (sinTheta, cosTheta) = bearings[i];
      final sinLat2 = a + b * cosTheta;
      final latDeg = math.asin(sinLat2.clamp(-1.0, 1.0)) * radToDeg;
      final dLonDeg =
          math.atan2(sinTheta * b, cosD - sinLat1 * sinLat2) * radToDeg;
      out[i] = [lon1Deg + dLonDeg, latDeg];
      out[steps - i] = [lon1Deg - dLonDeg, latDeg];
    }
    return out;
  }

  return [
    for (final (sinTheta, cosTheta) in bearings)
      () {
        final sinLat2 = a + b * cosTheta;
        final latDeg = math.asin(sinLat2.clamp(-1.0, 1.0)) * radToDeg;
        final dLonDeg =
            math.atan2(sinTheta * b, cosD - sinLat1 * sinLat2) * radToDeg;
        return [lon1Deg + dLonDeg, latDeg];
      }(),
  ];
}
