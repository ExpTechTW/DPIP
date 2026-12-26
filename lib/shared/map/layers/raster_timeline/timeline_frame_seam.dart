/// The empty style layer that keeps a timeline's frames below its chrome.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// Mounts and removes the seam of one timeline layer. What the seam is for is
/// told at `RasterTimelineDefaults.frameSeamLayerId`.
class TimelineFrameSeam {
  TimelineFrameSeam({required this.id, required this.frameSeamLayerId});

  /// The id of the timeline layer the seam belongs to.
  final String id;

  final String frameSeamLayerId;

  String get _frameSeamSourceId => '$id-frame-seam-src';

  /// Whether [frameSeamLayerId] is currently on the map.
  bool _seamMounted = false;
  bool get isMounted => _seamMounted;

  /// Shared by parallel ring mounts. Without this, every cold neighbour could
  /// observe `_seamMounted == false` and race `addSource` for the same id.
  Future<void>? _seamMounting;

  /// Puts the seam on the map once, before the first frame.
  ///
  /// Best-effort: if it cannot be added the frames fall back to the shared
  /// anchor, which is the old behaviour — a scrub that re-buries the borders is
  /// worse than the alternative, but a map with no echo at all is worse still.
  Future<void> ensure(
    MapLibreMapController controller, {
    required String? belowLayerId,
  }) {
    if (_seamMounted) return Future<void>.value();
    final mounting = _seamMounting;
    if (mounting != null) return mounting;
    final future = _mountSeam(controller, belowLayerId);
    _seamMounting = future;
    return future.whenComplete(() {
      if (identical(_seamMounting, future)) _seamMounting = null;
    });
  }

  Future<void> _mountSeam(
    MapLibreMapController controller,
    String? belowLayerId,
  ) async {
    try {
      await controller.addGeoJsonSource(_frameSeamSourceId, const {
        'type': 'FeatureCollection',
        'features': <Object>[],
      });
      await controller.addLineLayer(
        _frameSeamSourceId,
        frameSeamLayerId,
        const LineLayerProperties(lineOpacity: 0),
        belowLayerId: belowLayerId,
        enableInteraction: false,
      );
      _seamMounted = true;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, '$id frame seam');
    }
  }

  Future<void> remove(MapLibreMapController controller) async {
    if (!_seamMounted) return;
    _seamMounted = false;
    try {
      await controller.removeLayer(frameSeamLayerId);
    } catch (_) {}
    try {
      await controller.removeSource(_frameSeamSourceId);
    } catch (_) {}
  }

  /// Forgets the seam without touching the map: a style reload has already
  /// dropped it.
  void reset() {
    _seamMounted = false;
    _seamMounting = null;
  }
}
