/// The radii of an earthquake's drawn wavefront, and whether the map needs a
/// new set of them.
///
/// The ring is real polygon geometry, so a step smaller than one screen pixel
/// is held, and the next upload draws the radius at that instant, never the
/// one that was skipped.
library;

import 'dart:math' as math;

/// Web Mercator metres per pixel along the equator at zoom 0.
///
/// MapLibre's zoom is defined on 512 px tiles, so the world is `512 · 2^z`
/// logical pixels wide. The familiar 156543 m is the 256 px figure; using it
/// would make every "one pixel" here two.
const double kMercatorMetresPerPixelZoom0 = 78271.51696;

/// One alert's P and S radii, in metres, at a single instant.
class WavefrontRing {
  const WavefrontRing({
    required this.id,
    required this.pMetres,
    required this.sMetres,
    required this.latitude,
  });

  /// Alert identity. A new id is a different quake and always uploads.
  final String id;

  final double pMetres;
  final double sMetres;

  /// Degrees. The pixel size of a metre depends on latitude.
  final double latitude;
}

/// Metres on the ground covered by one screen pixel at [zoom].
double metresPerPixel({required double latitude, required double zoom}) {
  final scale = math.pow(2, zoom).toDouble();
  if (scale == 0 || zoom.isNaN) return double.infinity;
  final metres =
      kMercatorMetresPerPixelZoom0 *
      math.cos(latitude * math.pi / 180).abs() /
      scale;
  return metres <= 0 ? double.infinity : metres;
}

/// Whether [nextMetres] is at least one pixel away from the radius on the map.
bool wavefrontMoved({
  required double previousMetres,
  required double nextMetres,
  required double latitude,
  required double zoom,
}) {
  final pixel = metresPerPixel(latitude: latitude, zoom: zoom);
  return (nextMetres - previousMetres).abs() + 1e-6 >= pixel;
}

/// Whether [next] should replace what [onMap] is showing.
///
/// A missing camera uploads: without a zoom the pixel test cannot promise the
/// ring is within a pixel, and a skipped upload would be the wrong trade.
/// When this returns true the caller draws [next], not the radii in [onMap].
bool wavefrontUploadDue({
  required List<WavefrontRing> next,
  required Map<String, WavefrontRing> onMap,
  required double? zoom,
}) {
  if (zoom == null || zoom.isNaN || zoom.isInfinite) return true;
  if (next.length != onMap.length) return true;
  final scale = math.pow(2, zoom).toDouble();
  if (scale == 0) return false;
  final invScale = kMercatorMetresPerPixelZoom0 / scale;
  const degToRad = math.pi / 180;
  for (final ring in next) {
    final previous = onMap[ring.id];
    if (previous == null) return true;
    final metres = invScale * math.cos(ring.latitude * degToRad).abs();
    final pixel = metres <= 0 ? double.infinity : metres;
    if ((ring.pMetres - previous.pMetres).abs() + 1e-6 >= pixel ||
        (ring.sMetres - previous.sMetres).abs() + 1e-6 >= pixel) {
      return true;
    }
  }
  return false;
}
