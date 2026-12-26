/// How the movement track looks on the map: its colours, the MapLibre layers
/// that draw it, and the legend that names them.
library;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

const String _sourceId = 'location-track-src';
const String _casingId = 'location-track-casing';
const String _lineId = 'location-track-line';
const String _dotId = 'location-track-dot';
const String _stayId = 'location-track-stay';
const String _selectedLineCasingId = 'location-track-selected-casing';
const String _selectedLineId = 'location-track-selected-line';
const String _selectedStayHaloId = 'location-track-selected-stay-halo';
const String _selectedStayId = 'location-track-selected-stay';
const String _latestHaloId = 'location-track-latest-halo';
const String _latestId = 'location-track-latest';

// Colours are getters, not `const`: the colour-vision transform is not a
// compile-time constant. The legend converts the same hexes, so the key names
// the line it points at under every correction.

/// Classic Timeline route blue — crisp against both light and dark neutral
/// base maps and cleanly distinct from warning reds/ambers.
const Color _newRawColor = Color(0xFF1A73E8);
const Color _oldRawColor = Color(0xFF7BAAF7);

String get _newColor => '#1A73E8'.vision;
String get _oldColor => '#7BAAF7'.vision;
String get _highlightColor => '#0B57D0'.vision;
String get _strokeColor => '#FFFFFF'.vision;

const double _oldOpacity = 0.45;
const double _newOpacity = 0.96;

/// Adds the track's source, holding [data] (see `trackGeoJson`), and every layer
/// that draws from it.
Future<void> addLocationTrackLayers(
  MapLibreMapController controller,
  Map<String, dynamic> data,
) async {
  await controller.addSource(_sourceId, GeojsonSourceProperties(data: data));
  await _addRoute(controller);
  await _addStayPins(controller);
  await _addSelection(controller);
  await _addLatestFix(controller);
}

/// Replaces what the track's layers draw.
Future<void> setLocationTrackData(
  MapLibreMapController controller,
  Map<String, dynamic> data,
) => controller.setGeoJsonSource(_sourceId, data);

Future<void> _addRoute(MapLibreMapController controller) async {
  // Crisp white casing under the route — the visual signature that makes
  // Google Maps Timeline strokes read cleanly over grey road lines.
  await controller.addLineLayer(
    _sourceId,
    _casingId,
    LineLayerProperties(
      lineColor: _strokeColor,
      lineOpacity: _ramp(0.35, 0.85),
      lineWidth: const [
        Expressions.interpolate,
        ['linear'],
        [Expressions.zoom],
        6,
        4.5,
        12,
        6.5,
        16,
        8.5,
      ],
      lineCap: 'round',
      lineJoin: 'round',
      lineSortKey: [Expressions.get, 'r'],
    ),
    filter: _kindIs('line'),
    enableInteraction: false,
  );
  await controller.addLineLayer(
    _sourceId,
    _lineId,
    LineLayerProperties(
      lineColor: _ramp(_oldColor, _newColor),
      lineOpacity: _ramp(_oldOpacity, _newOpacity),
      lineWidth: const [
        Expressions.interpolate,
        ['linear'],
        [Expressions.zoom],
        6,
        2.4,
        12,
        4.0,
        16,
        5.6,
      ],
      lineCap: 'round',
      lineJoin: 'round',
      // Newer strokes on top, so today's route is never hidden under the
      // faded one from last month that runs along the same street.
      lineSortKey: [Expressions.get, 'r'],
    ),
    filter: _kindIs('line'),
    enableInteraction: false,
  );
  await controller.addCircleLayer(
    _sourceId,
    _dotId,
    CircleLayerProperties(
      circleRadius: 3.5,
      circleColor: _ramp(_oldColor, _newColor),
      circleOpacity: _ramp(_oldOpacity, _newOpacity),
      circleStrokeColor: _strokeColor,
      circleStrokeWidth: 1.2,
    ),
    filter: _kindIs('dot'),
    enableInteraction: false,
  );
}

Future<void> _addStayPins(MapLibreMapController controller) async {
  // Stay pins: white-filled circles ringed in route blue, matching Google
  // Maps Timeline's visited-place markers.
  await controller.addCircleLayer(
    _sourceId,
    _stayId,
    CircleLayerProperties(
      circleRadius: const [
        Expressions.interpolate,
        ['linear'],
        [Expressions.zoom],
        6,
        4.0,
        12,
        5.5,
        16,
        7.0,
      ],
      circleColor: _strokeColor,
      circleStrokeColor: _newColor,
      circleStrokeWidth: 2.5,
    ),
    filter: _kindIs('stay'),
    enableInteraction: false,
  );
}

Future<void> _addSelection(MapLibreMapController controller) async {
  // Selected trip highlight (drawn above the base route and stay pins).
  await controller.addLineLayer(
    _sourceId,
    _selectedLineCasingId,
    LineLayerProperties(
      lineColor: _strokeColor,
      lineOpacity: 0.95,
      lineWidth: const [
        Expressions.interpolate,
        ['linear'],
        [Expressions.zoom],
        6,
        7.5,
        12,
        9.5,
        16,
        12.0,
      ],
      lineCap: 'round',
      lineJoin: 'round',
    ),
    filter: _kindIs('selected-trip'),
    enableInteraction: false,
  );
  await controller.addLineLayer(
    _sourceId,
    _selectedLineId,
    LineLayerProperties(
      lineColor: _highlightColor,
      lineOpacity: 1.0,
      lineWidth: const [
        Expressions.interpolate,
        ['linear'],
        [Expressions.zoom],
        6,
        4.2,
        12,
        6.0,
        16,
        8.0,
      ],
      lineCap: 'round',
      lineJoin: 'round',
    ),
    filter: _kindIs('selected-trip'),
    enableInteraction: false,
  );
  // Selected stay focus halo + emphasized pin.
  await controller.addCircleLayer(
    _sourceId,
    _selectedStayHaloId,
    CircleLayerProperties(
      circleRadius: 16.0,
      circleColor: _newColor,
      circleOpacity: 0.24,
    ),
    filter: _kindIs('selected-stay'),
    enableInteraction: false,
  );
  await controller.addCircleLayer(
    _sourceId,
    _selectedStayId,
    CircleLayerProperties(
      circleRadius: 8.5,
      circleColor: _highlightColor,
      circleStrokeColor: _strokeColor,
      circleStrokeWidth: 3.0,
    ),
    filter: _kindIs('selected-stay'),
    enableInteraction: false,
  );
}

Future<void> _addLatestFix(MapLibreMapController controller) async {
  // Latest position: Google Maps blue dot with soft halo.
  await controller.addCircleLayer(
    _sourceId,
    _latestHaloId,
    CircleLayerProperties(
      circleRadius: 13.0,
      circleColor: _newColor,
      circleOpacity: 0.2,
    ),
    filter: _kindIs('latest'),
    enableInteraction: false,
  );
  await controller.addCircleLayer(
    _sourceId,
    _latestId,
    CircleLayerProperties(
      circleRadius: 7.0,
      circleColor: _newColor,
      circleStrokeColor: _strokeColor,
      circleStrokeWidth: 2.5,
    ),
    filter: _kindIs('latest'),
    enableInteraction: false,
  );
}

/// Removes the layers and the source again.
Future<void> removeLocationTrackLayers(MapLibreMapController controller) async {
  for (final layerId in [
    _latestId,
    _latestHaloId,
    _selectedStayId,
    _selectedStayHaloId,
    _selectedLineId,
    _selectedLineCasingId,
    _stayId,
    _dotId,
    _lineId,
    _casingId,
  ]) {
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

/// The key: the newer and the older end of the route, a stay, and the latest
/// position.
Widget locationTrackLegend(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return MapLegendCard(
    child: SymbolLegend(
      items: [
        SymbolLegendItem(
          swatch: LineSwatch(
            color: _newRawColor.vision,
            width: 3.2,
            opacity: _newOpacity,
            casingColor: Colors.white.vision,
            casingWidth: 5.2,
            casingOpacity: 0.85,
          ),
          label: l10n.locationTrackLegendNewer,
        ),
        SymbolLegendItem(
          swatch: LineSwatch(
            color: _oldRawColor.vision,
            width: 3.0,
            opacity: _oldOpacity,
            casingColor: Colors.white.vision,
            casingWidth: 5.0,
            casingOpacity: 0.45,
          ),
          label: l10n.locationTrackLegendOlder,
        ),
        SymbolLegendItem(
          swatch: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: Colors.white.vision,
              shape: BoxShape.circle,
              border: Border.all(color: _newRawColor.vision, width: 2.5),
            ),
          ),
          label: l10n.locationTrackLegendStay,
        ),
        SymbolLegendItem(
          swatch: LegendDot(
            color: _newRawColor.vision,
            size: 12,
            borderWidth: 2,
          ),
          label: l10n.locationTrackLegendLatest,
        ),
      ],
    ),
  );
}

List<Object> _ramp(Object old, Object fresh) => [
  Expressions.interpolate,
  ['linear'],
  [Expressions.get, 'r'],
  0,
  old,
  1,
  fresh,
];

List<Object> _kindIs(String kind) => [
  Expressions.equal,
  [Expressions.get, 'kind'],
  kind,
];
