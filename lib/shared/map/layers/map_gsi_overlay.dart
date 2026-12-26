/// Taiwan street/building detail drawn over the ordinary base map.
///
/// The source is a clipped OpenMapTiles dataset built from OpenStreetMap. It is
/// deliberately a base-map option rather than a [MapLayer]: radar, satellite,
/// wind, and every other weather product remain active above these streets.
/// `gsi` remains only in internal IDs to stay compatible with the already
/// shipped native style and backend route; all user-facing naming is OSM.
library;

import 'package:dpip/core/network/api_paths.dart';
import 'package:dpip/core/network/region/api_region.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_overlay_controller.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_style_layers.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

const String gsiSourceId = 'gsi';

/// OSM detailed-tile origin for [region] (static LB CDN), pinned the same way
/// as the basemap and terrain — see [staticLbOrigin].
String gsiOriginTileUrl(LbRegion region) =>
    '${staticLbOrigin(region)}${ApiPaths.mapOsmV1}{z}/{x}/{y}.pbf';

const double gsiSourceMaxZoom = 14;
const double gsiDisplayMaxZoom = 18;
const List<double> gsiBounds = [114.28579, 10.32677, 122.3283, 26.43722];

VectorSourceProperties gsiSourceProperties(LbRegion region) =>
    VectorSourceProperties(
      tiles: [gsiOriginTileUrl(region)],
      bounds: gsiBounds,
      minzoom: 0,
      maxzoom: gsiSourceMaxZoom,
      attribution: '© OpenStreetMap contributors © OpenMapTiles',
    );

/// Mounts the OSM detailed overlay at two anchors, because the overlay is two
/// different things.
///
/// [groundBelowLayerId] takes the opaque *ground* — landcover, land use,
/// parks, water, buildings. It has to go under the township shaking wash: at
/// one anchor for everything, the 0.9-opacity landcover painted straight over
/// the wash, and 強震監視器 showed a fully tinted island only where OSM
/// happened to have no polygon — a township with no colour reads as a township
/// with no shaking.
///
/// [belowLayerId] takes the roads, place names and POI. Those stay *above* the
/// wash: they are thin, they do not hide a colour, and they are the only thing
/// left to navigate by once the island is tinted.
Future<void> addGsiOverlay(
  MapLibreMapController controller, {
  required Brightness brightness,
  required GsiOverlayController selection,
  required String belowLayerId,
  required String groundBelowLayerId,
  required LbRegion region,
}) async {
  final layers = gsiStyleLayers(brightness);
  final added = <String>[];
  await controller.addSource(gsiSourceId, gsiSourceProperties(region));
  try {
    for (final layer in layers) {
      final properties = layer.propertiesWithVisibility(
        selection.groupEnabled(layer.group),
      );
      switch (layer.kind) {
        case GsiLayerKind.fill:
          await controller.addFillLayer(
            gsiSourceId,
            layer.id,
            properties as FillLayerProperties,
            belowLayerId: groundBelowLayerId,
            sourceLayer: layer.sourceLayer,
            minzoom: layer.minZoom,
            filter: layer.filter,
            enableInteraction: false,
          );
          break;
        case GsiLayerKind.line:
          await controller.addLineLayer(
            gsiSourceId,
            layer.id,
            properties as LineLayerProperties,
            belowLayerId: belowLayerId,
            sourceLayer: layer.sourceLayer,
            minzoom: layer.minZoom,
            filter: layer.filter,
            enableInteraction: false,
          );
          break;
        case GsiLayerKind.symbol:
          await controller.addSymbolLayer(
            gsiSourceId,
            layer.id,
            properties as SymbolLayerProperties,
            belowLayerId: belowLayerId,
            sourceLayer: layer.sourceLayer,
            minzoom: layer.minZoom,
            filter: layer.filter,
            enableInteraction: false,
          );
          break;
      }
      added.add(layer.id);
    }
  } catch (_) {
    for (final id in added.reversed) {
      try {
        await controller.removeLayer(id);
      } catch (_) {}
    }
    try {
      await controller.removeSource(gsiSourceId);
    } catch (_) {}
    rethrow;
  }
}

Future<void> applyGsiLayerVisibility(
  MapLibreMapController controller,
  GsiOverlayController selection,
  Brightness brightness,
) => controller.setLayerPropertiesBatch([
  for (final layer in gsiStyleLayers(brightness))
    (
      layerId: layer.id,
      properties: layer.propertiesWithVisibility(
        selection.groupEnabled(layer.group),
      ),
    ),
], skipNulls: true);

Future<void> removeGsiOverlay(MapLibreMapController controller) async {
  for (final layer in gsiStyleLayers(Brightness.dark).reversed) {
    try {
      await controller.removeLayer(layer.id);
    } catch (_) {
      // A style reload or a partial add may already have removed this layer.
    }
  }
  try {
    await controller.removeSource(gsiSourceId);
  } catch (_) {
    // Same best-effort cleanup rule as the layers above.
  }
}
