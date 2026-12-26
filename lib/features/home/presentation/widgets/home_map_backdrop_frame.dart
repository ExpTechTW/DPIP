/// Which part of the map the home backdrop frames, and how its camera gets
/// there.
library;

import 'dart:ui' show Size;

import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/shared/map/base/base_map.dart';
import 'package:dpip/shared/map/camera/camera_fit.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// How far the selected township's bounds are pushed outward before fitting —
/// a fraction of the box's span added to every side — so it frames with
/// surrounding context instead of edge-to-edge. Fitting the (expanded) bounds
/// keeps the zoom device-independent (MapLibre derives it from the box and the
/// viewport). Raise for a looser frame.
const double _frameExpansion = 0.5;

/// Margin (logical px) kept around the framed box inside the visible map band
/// between the top chrome and the resting sheet. Tighter than
/// [boundsFitCamera]'s 24 px default because the taller resting sheet already
/// narrows the band.
const double _fitPadding = 12;

/// Half-width (degrees) of the GPS-centred frame for 所在地 — the current
/// fix sits at the centre of a small span that [_frameExpansion] then pushes
/// out. ~0.05° ≈ 5.5 km, township scale: the point is to show *where the
/// user is*, not to frame the whole township like a saved area does.
const double _gpsSpan = 0.05;

/// The bounds to frame — the selected township (pushed outward by
/// [_frameExpansion] for breathing room), or the whole island (already
/// framed with margin) for the nationwide view.
LatLngBounds backdropFrame(List<double>? bounds) {
  if (bounds == null) return BaseMap.taiwanBounds;
  final minLng = bounds[0], minLat = bounds[1], maxLng = bounds[2];
  final maxLat = bounds[3];
  final dLng = (maxLng - minLng) * _frameExpansion;
  final dLat = (maxLat - minLat) * _frameExpansion;
  return LatLngBounds(
    southwest: LatLng(minLat - dLat, minLng - dLng),
    northeast: LatLng(maxLat + dLat, maxLng + dLng),
  );
}

/// The frame of 所在地: the user's own [fix] at its centre.
LatLngBounds backdropGpsFrame(GpsFix fix) => backdropFrame([
  fix.lng - _gpsSpan,
  fix.lat - _gpsSpan,
  fix.lng + _gpsSpan,
  fix.lat + _gpsSpan,
]);

/// Frames [box] in the band above the resting sheet.
///
/// Computed in Dart ([boundsFitCamera]) and applied as a plain centre+zoom, so
/// a degenerate or not-yet-laid-out viewport can't abort the app the way
/// MapLibre's native bounds-fit (newLatLngBounds) does.
Future<void> moveBackdropCamera(
  MapLibreMapController controller,
  LatLngBounds box, {
  required Size viewport,
  required double topInset,
  required double bottomInset,
}) async {
  final fit = boundsFitCamera(
    box,
    viewport: viewport,
    topInset: topInset,
    bottomInset: bottomInset,
    padding: _fitPadding,
  );
  if (fit != null) {
    await controller.moveCamera(
      CameraUpdate.newLatLngZoom(fit.target, fit.zoom),
    );
  }
}
