/// What the home backdrop draws on its map, bottom to top: the radar echo, the
/// administrative borders and the outline of the selected township.
///
/// Every step removes its own copy first and tolerates that there is none, so
/// each can run again after a style reload or a partial failure. The caller
/// keeps the steps in order: they must never run at the same time.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/features/weather/domain/imagery/radar_repository.dart';
import 'package:dpip/shared/map/base/admin_outline.dart';
import 'package:dpip/shared/map/base/map_style.dart';
import 'package:dpip/shared/map/layers/raster_frame_source.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

const String _selectedLineLayer = 'home-selected-line';
const String _radarSource = 'home-radar-src';
const String _radarLayer = 'home-radar-lyr';
const double _radarOpacity = 0.85;

/// Which administrative borders the home backdrop draws for [code].
///
/// The county frame is always there — it is how a reader places what they are
/// looking at. The township mesh only joins it once a township is the subject:
/// the nationwide view is framed far enough out that 368 outlines collapse into
/// a grey wash over the echo, where the coarse frame is the only boundary still
/// carrying information.
List<AdminBoundary> backdropBoundaries(String? code) => [
  if (code != null) AdminBoundary.town,
  AdminBoundary.county,
];

/// Swaps the echo on the map for [frame], under the township names.
///
/// It lands above everything [restackBackdropOverlays] adds, which has to
/// follow it.
Future<void> showBackdropRadar(
  MapLibreMapController controller,
  RadarRepository radar,
  String frame,
) async {
  await _removeLayerQuietly(controller, _radarLayer);
  await _removeSourceQuietly(controller, _radarSource);
  await controller.addSource(
    _radarSource,
    rasterFrameSourceProperties(radar, frame),
  );
  await controller.addRasterLayer(
    _radarSource,
    _radarLayer,
    const RasterLayerProperties(rasterOpacity: _radarOpacity),
    // On top of the base style's own borders, as on the radar map: those are
    // hairlines tuned for a bare basemap and they wash out under the echo.
    // [restackBackdropOverlays] puts a legible set back over it. Anchored under
    // the township names so a place name is never buried under the echo — the
    // labels stay the top-most text (see [AdminOutline]).
    belowLayerId: townLabelLayerId,
  );
}

/// Re-adds everything that belongs **above** the echo, bottom-up.
///
/// The radar layer is swapped on every refresh (remove-then-add), which lands
/// it back on top of the style — so these cannot simply be added once. Each
/// step removes its own copy first, making the whole thing idempotent and
/// safe to run from either trigger.
///
/// The township mesh is drawn only when a township is the subject. The
/// whole-island framing is far enough out that 368 outlines collapse into a
/// grey wash over the echo, and there the county frame is the only boundary
/// carrying information.
Future<void> restackBackdropOverlays(
  MapLibreMapController controller, {
  required String? code,
}) async {
  // The subject the frame is drawn for. Callers pass the *effective* code
  // (GPS-aware): a deliberate `null` (GPS lost, or the nationwide view) must
  // reach the outline layers unchanged — falling back to a stale code here
  // would re-draw the previous township's mesh and purple frame. A radar
  // refresh has no selection context, so it passes the last applied one.
  final wanted = backdropBoundaries(code);
  // Bottom-up, so a later add lands above an earlier one: the coarse county
  // frame should win where the two run together along a coastline.
  for (final boundary in [AdminBoundary.town, AdminBoundary.county]) {
    await AdminOutline.remove(controller, boundary);
    if (wanted.contains(boundary)) {
      await AdminOutline.add(controller, boundary);
    }
  }
  // The selection is the point of the backdrop — always last, always on top.
  await _addSelectedLine(controller, _filterFor(_townCode(code)));
}

/// (Re)adds the purple selection outline on the vector `town` layer (filtered
/// by `CODE`), left on top so it sits above the radar/borders. Outline only —
/// no fill, so the township's radar/base stays visible inside it. Idempotent:
/// any prior copy is removed first, so a reload race or partial failure can't
/// wedge the highlight.
Future<void> _addSelectedLine(
  MapLibreMapController controller,
  List<Object> filter,
) async {
  await _removeLayerQuietly(controller, _selectedLineLayer);
  final belowLayerId = await _locationPuckLayerId(controller);
  await controller.addLineLayer(
    'exptech',
    _selectedLineLayer,
    // Not `const`: [selectedColor] follows the colour-vision setting.
    LineLayerProperties(lineColor: selectedColor, lineWidth: 2.5),
    sourceLayer: 'town',
    filter: filter,
    enableInteraction: false,
    belowLayerId: belowLayerId,
  );
}

/// Finds the lowest layer belonging to MapLibre Android's native location
/// puck in the *live* style, or null if it isn't there.
///
/// Android and iOS need opposite handling here, and this one query gives
/// both the right answer without a platform branch:
///
/// - **Android**: the puck is not an overlay drawn above the map — it is
///   itself a handful of runtime style layers (ids like
///   `mapbox-location-shadow-layer`, `…-foreground-layer`, …), so it does
///   not automatically stay above whatever this backdrop adds afterward.
///   Hardcoding one of those names is fragile: the SDK picks between a
///   legacy multi-layer renderer and a newer single "location-indicator"
///   layer internally, not through anything this plugin's Dart API
///   exposes, so a name that matches today's build can silently stop
///   matching after an SDK bump. Querying the live stack for whichever id
///   actually contains "location" survives that. [style.getLayers()][1] —
///   what `getLayerIds()` wraps — orders bottom to top, so the first match
///   is the bottom of the puck's own layer group; anchoring
///   [_addSelectedLine] below *that* keeps it under every sub-layer the
///   puck is made of, however many there are.
/// - **iOS**: this fork's `MapLibreMapController.swift` just flips
///   `MLNMapView.showsUserLocation` — the puck is a native
///   `MLNUserLocationAnnotationView`, composited over the rendered map by
///   the SDK itself, never a style layer. No id here will ever contain
///   "location", so this correctly returns null and [_addSelectedLine]
///   falls back to the plain top-of-stack add — which is already right on
///   iOS, since nothing in the style's layer order can cover an annotation
///   that isn't part of that stack in the first place.
///
/// [1]: MapLibre Android's `Style.getLayers()`.
Future<String?> _locationPuckLayerId(MapLibreMapController controller) async {
  try {
    final ids = await controller.getLayerIds();
    for (final id in ids) {
      if (id is String && id.toLowerCase().contains('location')) return id;
    }
    Log.debug('Home map: no location layer found in $ids');
  } catch (e, st) {
    Log.handle(e, st, 'Home map: getLayerIds failed');
  }
  return null;
}

/// The selected township as an int, or null for the nationwide view.
int? _townCode(String? code) => code == null ? null : int.tryParse(code);

/// A `CODE` equality filter — the impossible `-1` matches nothing, hiding the
/// selection layers for the nationwide view.
List<Object> _filterFor(int? code) => <Object>[
  '==',
  <Object>['get', 'CODE'],
  code ?? -1,
];

/// Removes [layerId] if present, tolerating a "not found" — so re-adding after
/// a style reload or a partial failure is idempotent.
Future<void> _removeLayerQuietly(
  MapLibreMapController controller,
  String layerId,
) async {
  try {
    await controller.removeLayer(layerId);
  } catch (_) {
    // Expected when the layer isn't on the map (fresh style / first add).
  }
}

Future<void> _removeSourceQuietly(
  MapLibreMapController controller,
  String sourceId,
) async {
  try {
    await controller.removeSource(sourceId);
  } catch (_) {
    // Expected when the source isn't on the map (fresh style / first add).
  }
}
