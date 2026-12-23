/// Carries a target framing (and optional overlay) to the map tab.
library;

import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// A hand-off of "frame the map to these bounds when it next opens".
///
/// The home backdrop keeps [homeBounds] in sync with what it currently shows;
/// tapping it (only when a current/saved township is selected) requests that
/// same view so the map tab lands on it. Every other entry — the nav bar, or a
/// tap while 全國 / a GPS-less 所在地 is selected — requests the nationwide
/// framing instead. The map surface consumes one pending request per open (a
/// one-shot), so a later manual pan/zoom is never clobbered.
///
/// [layerId] is optional: Home's backdrop tap forces radar (`radar`); the nav
/// bar passes the user's [DefaultMapLayerController] id so a re-tap resets the
/// overlay to match the bar icon (e.g. 衛星 while viewing 雷達). With the
/// 台灣置中 setting off, the nav bar sends only that overlay ([requestLayer]):
/// the map frames the island on its first open by itself, and a return keeps
/// the user's camera.
class MapCameraHandoff extends ChangeNotifier {
  /// The fit box the home backdrop currently frames (nationwide island, or the
  /// selected township). Only the *geography* is handed over — the map re-fits it
  /// into its own visible band, which differs from Home's (no region bar, and a
  /// timeline or a collapsed sheet instead of the weather sheet).
  LatLngBounds? homeBounds;

  LatLngBounds? _pending;
  String? _pendingLayerId;
  CameraPosition? _pendingCamera;
  bool _requested = false;
  int _generation = 0;
  Future<CameraPosition?> Function()? _resolve;

  /// Resolve a sensitive widget request only after the map is ready.
  void requestDeferred(
    Future<CameraPosition?> Function() resolve, {
    required String layerId,
  }) {
    _generation++;
    _pending = null;
    _pendingCamera = null;
    _resolve = resolve;
    _pendingLayerId = layerId;
    _requested = true;
    notifyListeners();
  }

  /// Whether a framing is waiting to be consumed by a ready map. A layer-only
  /// request ([requestLayer]) is not one: it must not stop the map restoring
  /// its own camera.
  bool get hasPending =>
      _resolve != null || _pending != null || _pendingCamera != null;

  /// Requests the map open framed on the home backdrop's current view. No-op if
  /// the backdrop hasn't framed anything yet.
  void requestHomeView({String? layerId}) {
    final bounds = homeBounds;
    if (bounds == null) return;
    request(bounds, layerId: layerId);
  }

  /// Requests the map open framed on [bounds] (e.g. the nationwide view).
  ///
  /// When [layerId] is set, [MapScaffold] switches to that overlay before
  /// framing (must match a `MapLayer.id`).
  void request(LatLngBounds bounds, {String? layerId}) {
    _generation++;
    _resolve = null;
    _pending = bounds;
    _pendingLayerId = layerId;
    _pendingCamera = null;
    _requested = true;
    notifyListeners();
  }

  /// Requests the map open on exactly [camera] (the 台灣置中 overview) rather
  /// than a fit to bounds.
  void requestCamera(CameraPosition camera, {String? layerId}) {
    _pending = null;
    _pendingLayerId = layerId;
    _generation++;
    _resolve = null;
    _pendingCamera = camera;
    _requested = true;
    notifyListeners();
  }

  /// Requests the map switch to [layerId] without moving its camera.
  void requestLayer(String layerId) {
    _generation++;
    _resolve = null;
    _pending = null;
    _pendingLayerId = layerId;
    _pendingCamera = null;
    _requested = true;
    notifyListeners();
  }

  /// Consumes the pending request, or null when there is none (so the map keeps
  /// its current view / overlay).
  MapCameraRequest? takePending() {
    if (!_requested) return null;
    final generation = _generation;
    final resolve = _resolve;
    _resolve = null;
    final request = MapCameraRequest(
      resolve: resolve == null
          ? null
          : () async {
              if (generation != _generation) return null;
              final camera = await resolve();
              return generation == _generation ? camera : null;
            },
      bounds: _pending,
      layerId: _pendingLayerId,
      camera: _pendingCamera,
    );
    _pending = null;
    _pendingLayerId = null;
    _pendingCamera = null;
    _requested = false;
    return request;
  }
}

/// Immutable payload returned by [MapCameraHandoff.takePending].
class MapCameraRequest {
  const MapCameraRequest({
    this.bounds,
    this.layerId,
    this.camera,
    this.resolve,
  });

  final Future<CameraPosition?> Function()? resolve;

  /// What to frame, or null to keep the map's current camera (unless [camera]
  /// is set).
  final LatLngBounds? bounds;

  /// An exact camera to move to instead of fitting [bounds] — the 台灣置中
  /// overview. It is the whole map's view, so it is not refitted when the
  /// layer's timeline or sheet is measured.
  final CameraPosition? camera;

  /// Optional `MapLayer.id` to switch to (e.g. `radar` from Home).
  final String? layerId;
}
