/// The Meshtastic node map layer — every mesh node that has reported a
/// position, coloured by whether it has been heard recently.
///
/// A sheet layer, not a timeline one: nodes have no frames, they have a
/// current state. It draws straight from [MeshNodeStore], so it works with no
/// radio attached — the last known mesh is exactly what you want to see when
/// you are trying to reach one.
library;

import 'dart:async';
import 'dart:ui';

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/meshtastic/domain/meshtastic_service.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/features/map/presentation/mesh/mesh_node_sheet.dart';
import 'package:dpip/features/map/presentation/mesh/mesh_trace_controller.dart';
import 'package:dpip/features/map/presentation/mesh/node_layer/mesh_node_geojson.dart';
import 'package:dpip/features/map/presentation/mesh/node_layer/mesh_node_menu.dart';
import 'package:dpip/features/map/presentation/mesh/node_layer/mesh_node_style.dart';
import 'package:dpip/features/map/presentation/mesh/node_layer/mesh_route_overlay.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/layers/map_layer.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

class MeshNodeMapLayer with MapLayerDefaults implements MapLayer {
  MeshNodeMapLayer(this._store, {required this._service});

  final MeshNodeStore _store;
  final MeshtasticService _service;

  static const String _sourceId = 'mesh-node-src';
  static const String _circleId = 'mesh-node-circle';
  static const String _labelId = 'mesh-node-label';

  /// Tap tolerance, in the same logical pixels a touch target is measured in.
  ///
  /// A fixed degree radius is only ever right at one zoom: 0.05° is five
  /// kilometres, which is most of the screen in a street view and a couple of
  /// pixels when the whole island is showing — so zoomed out, the dots became
  /// almost unhittable. Screen distance is what the finger actually works in,
  /// and 44 px is the standard minimum touch target.
  static const double _tapRadiusPx = 44;

  MapLibreMapController? _controller;
  bool _added = false;
  bool _listening = false;

  /// Whether the map tab is the one on screen. Packets keep arriving either
  /// way; uploading a GeoJSON nobody can see does not.
  bool _surfaceVisible = true;

  /// Signature of the feature collection currently on the source. A packet
  /// that does not change a drawn property — position, label, online, mqtt,
  /// direct, selection — is not serialised again.
  String? _drawnOnMap;

  /// The tapped node, or null. A [ValueNotifier] because the sheet is a widget
  /// and this class is not — the scaffold rebuilds it from this.
  final ValueNotifier<int?> _selected = ValueNotifier<int?>(null);

  /// Bumped on every selecting tap, so tapping the same node again re-pops a
  /// sheet the user had collapsed — a same-value notifier would not notify.
  final ValueNotifier<int> _selectionRevision = ValueNotifier<int>(0);

  /// The probe in flight or its answer — the sheet's button reads it, the
  /// overlay draws it.
  late final MeshTraceController _trace = MeshTraceController(
    _service,
    onRoute: () => unawaited(_projectRoute()),
  );

  /// Traceroute state for the sheet's button and the dashed overlay.
  ValueListenable<MeshRouteState> get routeState => _trace.routeState;

  /// Live view of whether the radio is attached, for the sheet.
  ValueListenable<bool> get connected => _trace.connected;

  /// Seconds left before the radio will accept another probe; 0 when free.
  ValueListenable<int> get traceCooldown => _trace.traceCooldown;

  /// The route's hops projected to screen points, split where a hop has no
  /// position (an unknown hop, or a node that never reported GPS). Updated on
  /// camera idle so a pan/zoom lands on the new projection.
  final ValueNotifier<List<List<Offset>>> _routeSegments = ValueNotifier(
    const [],
  );

  /// The projected trace for the overlay, and a way tests can read it.
  ValueListenable<List<List<Offset>>> get routeSegments => _routeSegments;

  @override
  String get id => 'meshtastic';

  @override
  IconData get icon => Icons.hub_outlined;

  @override
  String label(BuildContext context) =>
      AppLocalizations.of(context).mapLayerMeshtastic;

  @override
  String? subtitle(BuildContext context) =>
      AppLocalizations.of(context).mapLayerMeshtasticSubtitle;

  @override
  bool get usesTimeline => false;

  @override
  Future<void> render(MapLibreMapController controller) async {
    _controller = controller;
    _trace.watchLink();
    await _removeFromMap(controller);
    final drawn = meshNodeGeoJson(_store, selected: _selected.value);
    final signature = meshNodeSignature(_store, selected: _selected.value);
    await controller.addSource(_sourceId, GeojsonSourceProperties(data: drawn));
    // The collection just added, not a later store snapshot: the signature
    // and the bytes have to name the same set.
    _drawnOnMap = signature;
    await controller.addCircleLayer(
      _sourceId,
      _circleId,
      meshNodeCircleProps(),
      // **false on purpose.** An interactive layer fires `feature#onTap`
      // instead of `map#onMapClick`, and nothing in this app listens to
      // feature taps — a tap on the dot would go nowhere while a tap on
      // empty sea still reached onMapTap. Every other layer is false too.
      enableInteraction: false,
    );
    // Names only from mid zoom: a dense urban mesh would otherwise be a wall
    // of overlapping labels.
    await controller.addSymbolLayer(
      _sourceId,
      _labelId,
      meshNodeLabelProps(),
      minzoom: 9,
      enableInteraction: false,
    );
    _added = true;
    if (!_listening) {
      _store.addListener(_onNodes);
      _listening = true;
    }
  }

  /// Coalesces store notifications into one trailing push.
  ///
  /// The store notifies per packet, and a config download replays the whole
  /// node table as a burst — ~250 notifications in a couple of seconds, each
  /// of which used to re-serialise a 250-feature GeoJSON and cross the
  /// platform channel. One trailing update renders the same final state; the
  /// intermediate frames were never visible anyway, because the flood itself
  /// was what the frame rate was being spent on.
  void _onNodes() {
    if (!_surfaceVisible) return;
    if (_pushQueued) return;
    _pushQueued = true;
    _pushTimer = Timer(const Duration(milliseconds: 250), () {
      _pushQueued = false;
      unawaited(_push());
    });
  }

  bool _pushQueued = false;
  Timer? _pushTimer;

  @override
  Future<void> onMapTap(LatLng latLng, MapLibreMapController controller) async {
    if (_store.positioned.isEmpty) return;
    final best = await _nodeNear(latLng, controller);
    if (best == null) return;
    _selected.value = best;
    _selectionRevision.value++;
    // The selected node draws with a ring, so the map has to be re-pushed.
    await _push();
  }

  /// The node under (or near) a tap.
  ///
  /// Computes screen distances in Dart instead of asking MapLibre to
  /// hit-test: a rendered-feature query on a **circle** layer is not reliable
  /// for tapping — the engine's point hit test can shrink the reachable area
  /// far below the drawn dot (and the two platforms even differ), which is why
  /// the old 44 px box still felt unhittable while the disaster map's big
  /// symbol icons never did. Projecting the nodes ourselves makes the target
  /// exactly the pixel radius it looks like — one batch call for all of them,
  /// one distance loop, no query semantics to get wrong.
  Future<int?> _nodeNear(
    LatLng latLng,
    MapLibreMapController controller,
  ) async {
    try {
      final tap = await controller.toScreenLocation(latLng);
      final nodes = _store.positioned;
      final points = await controller.toScreenLocationBatch([
        // [positioned] already filtered out nulls — the list this mirrors.
        for (final node in nodes) LatLng(node.latitude!, node.longitude!),
      ]);
      final reach = _tapRadiusPx * _screenScale;
      final reachSquared = reach * reach;
      int? best;
      var bestSquared = reachSquared;
      for (var i = 0; i < points.length; i++) {
        final dx = points[i].x.toDouble() - tap.x.toDouble();
        final dy = points[i].y.toDouble() - tap.y.toDouble();
        final distanceSquared = dx * dx + dy * dy;
        if (distanceSquared < bestSquared) {
          bestSquared = distanceSquared;
          best = nodes[i].num;
        }
      }
      return best;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh node hit test');
    }
    return null;
  }

  /// Android reports screen coordinates in device pixels, iOS in logical
  /// points — so the same tolerance means different things unless it is
  /// scaled.
  double get _screenScale => defaultTargetPlatform == TargetPlatform.android
      ? PlatformDispatcher.instance.views.first.devicePixelRatio
      : 1.0;

  /// Sends a traceroute probe to [nodeNum] — see [MeshTraceController.start].
  Future<void> startTrace(int nodeNum) => _trace.start(nodeNum);

  /// Projects the traced hops to screen points, breaking the line where a
  /// hop has no position. One batch call for all of them.
  Future<void> _projectRoute() async {
    final controller = _controller;
    final route = _trace.routeState.value.result;
    if (controller == null || route == null) return;
    try {
      final coords = <LatLng>[];
      final hopIndices = <int>[];
      for (var i = 0; i < route.towards.length; i++) {
        final node = _store.byNum(route.towards[i].num);
        if (node == null || node.latitude == null || node.longitude == null) {
          continue;
        }
        hopIndices.add(i);
        coords.add(LatLng(node.latitude!, node.longitude!));
      }
      if (coords.isEmpty) {
        _routeSegments.value = const [];
        return;
      }
      final points = await controller.toScreenLocationBatch(coords);
      final segments = <List<Offset>>[];
      var current = <Offset>[];
      var pointIndex = 0;
      for (var i = 0; i < route.towards.length; i++) {
        if (pointIndex < hopIndices.length && hopIndices[pointIndex] == i) {
          current.add(
            Offset(
              points[pointIndex].x.toDouble(),
              points[pointIndex].y.toDouble(),
            ),
          );
          pointIndex++;
        } else if (current.length >= 2) {
          segments.add(current);
          current = <Offset>[];
        }
      }
      if (current.length >= 2) segments.add(current);
      _routeSegments.value = segments;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh route projection');
    }
  }

  @override
  Widget buildSheet(BuildContext context) => MeshNodeSheet(
    store: _store,
    selected: _selected,
    selectionRevision: _selectionRevision,
    routeState: _trace.routeState,
    connected: _trace.connected,
    traceCooldown: _trace.traceCooldown,
    onTraceRoute: (nodeNum) => unawaited(startTrace(nodeNum)),
    onClose: () {
      _selected.value = null;
      unawaited(_push());
    },
  );

  @override
  Widget buildMapOverlay(BuildContext context) {
    // The traced path, drawn as marching ants over the dots. Read the route
    // state and the projection separately so a camera settle (which
    // re-projects) rebuilds only the painter's input, never the sheet.
    return ValueListenableBuilder<MeshRouteState>(
      valueListenable: _trace.routeState,
      builder: (context, state, _) {
        if (state.result == null) return const SizedBox.shrink();
        return ValueListenableBuilder<List<List<Offset>>>(
          valueListenable: _routeSegments,
          builder: (context, segments, _) => segments.isEmpty
              ? const SizedBox.shrink()
              : MeshRouteOverlay(
                  segments: segments,
                  color: const Color(0xFF1E88E5).vision,
                ),
        );
      },
    );
  }

  @override
  Future<void> onCameraIdle(MapLibreMapController controller) async {
    // Re-project after the camera settles — the overlay is keyed by the
    // scaffold's camera epoch, so this runs just before its rebuild.
    if (_trace.routeState.value.result != null) await _projectRoute();
  }

  /// The collapsed peek the scaffold frames around — the sheet is always
  /// present, just resting at its handle when nothing is selected.
  @override
  double get bottomChromeFraction => MeshNodeSheet.peekExtent;

  @override
  void onSurfaceVisibility(bool visible) {
    _surfaceVisible = visible;
    if (!visible) return;
    // One catch-up. Packets that arrived on another tab changed the store
    // and were not uploaded; if they did not change the drawn set this is
    // a signature compare and nothing crosses the platform channel.
    if (_added) unawaited(_push());
  }

  Future<void> _push() async {
    final controller = _controller;
    if (controller == null || !_added || !_surfaceVisible) return;
    final signature = meshNodeSignature(_store, selected: _selected.value);
    if (signature == _drawnOnMap) return;
    // Claimed before the await: two overlapping pushes land in call order,
    // and the later collection is the one the source keeps.
    _drawnOnMap = signature;
    try {
      await controller.setGeoJsonSource(
        _sourceId,
        meshNodeGeoJson(_store, selected: _selected.value),
      );
    } catch (_) {
      // The style can reload underneath us; the next render re-adds.
      // The write never landed, so the claim is dropped.
      _drawnOnMap = null;
    }
  }

  @override
  Future<void> clear(MapLibreMapController controller) async {
    if (_listening) {
      _store.removeListener(_onNodes);
      _listening = false;
    }
    _pushTimer?.cancel();
    _pushQueued = false;
    _selected.value = null;
    _routeSegments.value = const [];
    await _trace.release();
    await _removeFromMap(controller);
    _controller = null;
  }

  Future<void> _removeFromMap(MapLibreMapController controller) async {
    _drawnOnMap = null;
    if (!_added) return;
    _added = false;
    for (final layerId in [_labelId, _circleId]) {
      try {
        await controller.removeLayer(layerId);
      } catch (_) {
        // Not present — the style may have been rebuilt under us.
      }
    }
    try {
      await controller.removeSource(_sourceId);
    } catch (_) {
      // Same.
    }
  }

  @override
  Widget buildLegend(BuildContext context) => meshNodeLegend(context, _store);

  /// Layer-specific chrome beside the layer switcher: the MQTT filter, plus
  /// the shared base-map toggles so the user has one menu rather than three.
  @override
  Widget buildTopTrailingChrome(
    BuildContext context, {
    required ValueListenable<bool> showTownLabels,
    required ValueChanged<bool> onShowTownLabelsChanged,
    required ValueListenable<bool> showTerrain,
    required ValueChanged<bool> onShowTerrainChanged,
    required Future<void> Function() onReloadActive,
  }) => MeshNodeMenu(
    store: _store,
    onExcludeMqttChanged: (exclude) async {
      await _store.setExcludeMqtt(exclude: exclude);
      await _push();
    },
    showTownLabels: showTownLabels,
    onShowTownLabelsChanged: onShowTownLabelsChanged,
    showTerrain: showTerrain,
    onShowTerrainChanged: onShowTerrainChanged,
  );

  @override
  void onStyleReset() {
    _added = false;
    _controller = null;
    _drawnOnMap = null;
  }
}
