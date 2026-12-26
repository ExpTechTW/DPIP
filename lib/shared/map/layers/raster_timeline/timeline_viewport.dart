/// The part of the map a raster timeline works for.
library;

import 'package:maplibre_gl/maplibre_gl.dart';

/// The visible rectangle and zoom of one map surface, asked from the platform
/// once per camera.
class TimelineViewport {
  /// The last answer from [read], with the camera it was read at.
  ///
  /// Every readiness probe and every warm needs the visible rectangle, and
  /// `getVisibleRegion` is a platform round-trip. A timeline scrub asked for
  /// one per crossed frame while the camera was, by construction, standing
  /// still — the finger is on the ruler, not on the map — so a fast drag spent
  /// a round-trip per tick re-deriving a rectangle that had not moved, on the
  /// same platform thread the tile bytes have to come back through.
  ({LatLngBounds bounds, double zoom})? _viewportCache;
  CameraPosition? _viewportCamera;

  /// The camera's visible region and zoom, re-read only when the camera moved.
  ///
  /// [CameraPosition] has value equality and is maintained on the Dart side
  /// from the camera-move stream, so the check is free and exact: any pan,
  /// zoom, rotation or tilt misses. The position compared is the one observed
  /// *before* the platform answered, so a camera that moved while the query was
  /// in flight invalidates the entry instead of serving a rectangle that never
  /// existed. The layer calls [invalidate] on camera idle too, which covers a
  /// surface resize — the same event already invalidates the layer's ready
  /// frames for the same reason.
  Future<({LatLngBounds bounds, double zoom})> read(
    MapLibreMapController controller,
  ) async {
    final camera = controller.cameraPosition;
    final cached = _viewportCache;
    if (cached != null && _viewportCamera == camera) return cached;
    final viewport = (
      bounds: await controller.getVisibleRegion(),
      zoom: camera?.zoom ?? 8,
    );
    _viewportCamera = camera;
    _viewportCache = viewport;
    return viewport;
  }

  /// Forgets the rectangle so the next [read] asks the platform again.
  void invalidate() {
    _viewportCache = null;
    _viewportCamera = null;
  }

  /// The camera, rounded to the precision the warm actually depends on.
  ///
  /// Comparing [CameraPosition] directly makes the guard useless: the camera
  /// settles with sub-pixel jitter, so every idle reported a different position
  /// and re-ran the band. The band depends on which tiles the viewport covers,
  /// and that does not change for a ten-thousandth of a degree — roughly 10 m,
  /// against a tile that is kilometres across at these zooms.
  static String? warmKeyFor(CameraPosition? camera) {
    if (camera == null) return null;
    return '${camera.target.latitude.toStringAsFixed(4)},'
        '${camera.target.longitude.toStringAsFixed(4)},'
        '${camera.zoom.toStringAsFixed(2)},'
        '${camera.bearing.round()},${camera.tilt.round()}';
  }
}
