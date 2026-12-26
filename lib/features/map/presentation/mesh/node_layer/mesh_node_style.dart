/// How the mesh nodes look on the map: the dot palette, the paint of the dots and
/// their labels, and the legend that names the colours.
library;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/map_station_labels.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

/// Zoom at which a node's readings join its name on the map. Below this the
/// dots are a distribution; above it the user is looking at individuals.
const double _detailZoom = 12;

// The dot palette. Getters rather than `static const`, because the
// colour-vision transform at each definition is not a compile-time constant;
// they are read per paint, which is where the current setting matters. The
// legend below states the same three colours as `Color`s and routes them the
// same way, so the key and the map stay in step under every setting.

/// Heard within [MeshNodeStore.onlineWindow] — a node that is part of the
/// mesh right now.
String get _onlineColor => '#4CAF50'.vision;

/// Known, but silent for a while. Kept on the map rather than hidden: a
/// repeater that was there yesterday is still where you would go looking.
String get _offlineColor => '#9E9E9E'.vision;

/// Only ever heard through an MQTT bridge. A different hue, not a shade of
/// the same one: it is a different *kind* of thing — an internet report of a
/// node, not a radio contact — so it must not read as "a slightly less
/// online node". The correction has to keep that separation, so it is
/// transformed like the rest rather than pinned.
String get _mqttColor => '#7E57C2'.vision;
String get _strokeColor => '#FFFFFF'.vision;

/// Ring around the tapped node — the map has to answer "which one did I
/// tap?" without the user having to compare the sheet to the dots.
String get _selectedColor => '#1E88E5'.vision;

/// The dots, painted from the properties of `meshNodeGeoJson`.
CircleLayerProperties meshNodeCircleProps() => CircleLayerProperties(
  // Grown from 3–7: a node is a thing to tap, and the dot has to look like
  // the target the hit test actually allows.
  circleRadius: [
    Expressions.interpolate,
    ['linear'],
    [Expressions.zoom],
    6,
    4.5,
    12,
    9.0,
  ],
  circleColor: [
    Expressions.caseExpression,
    [
      Expressions.equal,
      [Expressions.get, 'mqtt'],
      1,
    ],
    _mqttColor,
    [
      Expressions.equal,
      [Expressions.get, 'online'],
      1,
    ],
    _onlineColor,
    _offlineColor,
  ],
  circleStrokeWidth: [
    Expressions.caseExpression,
    [
      Expressions.equal,
      [Expressions.get, 'selected'],
      1,
    ],
    3.0,
    // A heavier ring on a direct neighbour. Stroke *width*, not hue: hue is
    // already spoken for by online/silent/MQTT, and adding a fourth meaning
    // to it would make every dot ambiguous.
    [
      Expressions.equal,
      [Expressions.get, 'direct'],
      1,
    ],
    2.2,
    1.0,
  ],
  circleStrokeColor: [
    Expressions.caseExpression,
    [
      Expressions.equal,
      [Expressions.get, 'selected'],
      1,
    ],
    _selectedColor,
    _strokeColor,
  ],
  circleOpacity: [
    Expressions.caseExpression,
    [
      Expressions.equal,
      [Expressions.get, 'online'],
      1,
    ],
    1.0,
    0.55,
  ],
);

/// **One** symbol layer, not two.
///
/// `stationLabelProps` is built for a single two-line label — it owns the
/// offset under the dot and the CJK-aware line height. Two stacked layers
/// would each claim that same offset (drawing the second line on top of the
/// first) and then collide-avoid *each other*, so a node would keep losing
/// one of its own lines. A `step` on zoom switches between the one-line and
/// two-line strings instead: the readings appear only once the map is close
/// enough to attribute them to a specific node.
SymbolLayerProperties meshNodeLabelProps() => stationLabelProps(
  textField: [
    'step',
    [Expressions.zoom],
    [Expressions.get, 'name'],
    _detailZoom,
    [Expressions.get, 'label'],
  ],
  opacity: 1,
);

/// The key for the two dot colours.
///
/// Without it the map shows green and grey dots and never says which is
/// which — the one thing a reader cannot work out by looking.
///
/// The swatches restate the map's hexes as `Color`s, so each one is routed
/// through `.vision` exactly like its counterpart above — same input, same
/// deterministic transform, so the key still names the dot it points at when
/// a correction is on. (Not `const` any more, for the same reason.)
Widget meshNodeLegend(BuildContext context, MeshNodeStore store) {
  final l10n = AppLocalizations.of(context);
  // `MapLegendCard` is the surface every other layer's legend sits on —
  // without it the swatches float straight on the map and the labels fight
  // whatever tiles happen to be underneath.
  return MapLegendCard(
    child: ListenableBuilder(
      listenable: store,
      builder: (context, _) => SymbolLegend(
        items: [
          SymbolLegendItem(
            swatch: LegendDot(color: const Color(0xFF4CAF50).vision),
            label: l10n.meshtasticOnline,
          ),
          SymbolLegendItem(
            swatch: LegendDot(color: const Color(0xFF9E9E9E).vision),
            label: l10n.meshtasticSilent,
          ),
          // Only keyed when such nodes can actually be on the map: a legend
          // row for something the filter is hiding is noise.
          if (!store.excludeMqtt)
            SymbolLegendItem(
              swatch: LegendDot(color: const Color(0xFF7E57C2).vision),
              label: l10n.meshtasticViaMqtt,
            ),
        ],
      ),
    ),
  );
}
