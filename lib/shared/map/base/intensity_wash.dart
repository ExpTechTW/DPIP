/// The estimated-shaking wash a seismic monitor paints over Taiwan while an
/// earthquake early warning is up — the legacy monitor's county/town fill
/// behaviour.
///
/// The base style's own `town` fill layer is recoloured with a `match` on each
/// township's `CODE`, so the felt-intensity wash reads over the base map
/// without a second geometry source. The county fill underneath stays the
/// opaque grey island throughout — the wash is transparent wherever the
/// estimate reads 0, and something has to be opaque over Taiwan there.
library;

import 'package:dpip/shared/color_hex.dart';
import 'package:dpip/shared/map/base/map_style.dart'
    show MapColors, countyFillLayerId, townFillLayerId;
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

/// Puts back the opaque grey island under the wash.
///
/// That island is the county layer's job in *every* state, alert or not, so
/// this runs before the wash is painted or cleared rather than the layer being
/// hidden under the wash. Hiding it during an alert left nothing opaque over
/// Taiwan wherever the estimate reads 0 — the wash falls back to transparent
/// there — and the EEW S-wave disc, anchored below `landLayerId` so it washes
/// open sea only, came through the island instead.
Future<void> restoreIslandFill(
  MapLibreMapController controller,
  Brightness brightness,
) => controller.setLayerProperties(
  countyFillLayerId,
  FillLayerProperties(fillColor: MapColors.of(brightness).fill, fillOpacity: 1),
);

/// Takes the wash off: back to the baked default.
///
/// The town layer is the wash and nothing else: with no alert up it paints
/// nothing, so the OSM detailed ground — which mounts directly beneath it —
/// keeps showing. The grey island is [countyFillLayerId]'s job (see
/// [restoreIslandFill]).
Future<void> clearIntensityWash(MapLibreMapController controller) =>
    controller.setLayerProperties(
      townFillLayerId,
      const FillLayerProperties(fillColor: '#00000000', fillOpacity: 0),
    );

/// Tints each township by its level (0–9, by code) in [levels]. Writes nothing
/// when no township is above 0.
Future<void> paintIntensityWash(
  MapLibreMapController controller,
  Map<String, int> levels,
) async {
  final entries = <Object>[];
  levels.forEach((code, level) {
    if (level > 0) {
      entries.add(int.parse(code));
      entries.add(IntensityColors.discrete(level).toHexRgb());
    }
  });
  if (entries.isEmpty) return;

  await controller.setLayerProperties(
    townFillLayerId,
    FillLayerProperties(
      fillColor: <Object>[
        'match',
        ['get', 'CODE'],
        ...entries,
        // Transparent, not the palette grey: a township the estimate puts
        // at 0 has to leave whatever is under it showing — the OSM
        // detailed ground when that layer is on, the county fill's grey
        // when it is not. Falling back to grey painted a flat sheet over
        // the detailed map everywhere the shaking was 0.
        'rgba(0, 0, 0, 0)',
      ],
      fillOpacity: 1,
    ),
  );
}
