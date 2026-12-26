/// The typhoon vectors: their source, layers, paint and visibility.
library;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_storm_band.dart';
import 'package:dpip/features/typhoon/domain/typhoon_intensity.dart';
import 'package:dpip/shared/map/base/map_style.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// The typhoon vectors on the map — strike probability, forecast cone, storm
/// bands, past and forecast track, storm centres — and the warned counties.
///
/// The toggles are read when a layer is added or switched, not when the call is
/// made: both run behind awaits, and a toggle may have moved in between.
class TyphoonVectorLayers {
  TyphoonVectorLayers({
    required this.showProbability,
    required this.showWarningAreas,
    required this.stormBand,
  });

  final ValueListenable<bool> showProbability;
  final ValueListenable<bool> showWarningAreas;
  final ValueListenable<TyphoonStormBand> stormBand;

  static const String sourceId = 'typhoon-src';

  static const String warningLayerId = 'typhoon-warning-areas';
  static const String probabilityLayerId = 'typhoon-probability';
  static const String _coneLyr = 'typhoon-cone';
  static const String _c15Lyr = 'typhoon-circle15';
  static const String _avg15Lyr = 'typhoon-circle-avg15';
  static const String _c25Lyr = 'typhoon-circle25';
  static const String _avg25Lyr = 'typhoon-circle-avg25';
  static const String _pastLyr = 'typhoon-past';
  static const String _forecastLyr = 'typhoon-forecast';
  static const String _fpointLyr = 'typhoon-fpoint';
  static const String _fpointLabelLyr = 'typhoon-fpoint-label';
  static const String _currentLyr = 'typhoon-current';
  static const String _currentLabelLyr = 'typhoon-current-label';

  static const List<String> _vectorLayers = [
    warningLayerId,
    probabilityLayerId,
    _coneLyr,
    _c15Lyr,
    _avg15Lyr,
    _c25Lyr,
    _avg25Lyr,
    _pastLyr,
    _forecastLyr,
    _fpointLyr,
    _fpointLabelLyr,
    _currentLyr,
    _currentLabelLyr,
  ];

  /// Adds the source holding [geo] and every layer drawn from it.
  Future<void> addVectorOverlay(
    MapLibreMapController controller,
    Map<String, dynamic> geo,
  ) async {
    await controller.addSource(sourceId, GeojsonSourceProperties(data: geo));
    // Defaults: hollow cone + storm circles. Probability / warning are opt-in
    // (and probability hides the cone — see
    // `TyphoonMapLayer.setShowProbability`).
    final showProb = showProbability.value;
    await controller.addFillLayer(
      sourceId,
      probabilityLayerId,
      FillLayerProperties(
        fillColor: <Object>[
          'match',
          const <Object>['get', 'p'],
          100,
          'rgba(183, 28, 28, 0.40)'.vision,
          80,
          'rgba(211, 47, 47, 0.32)'.vision,
          60,
          'rgba(239, 83, 80, 0.26)'.vision,
          40,
          'rgba(255, 138, 101, 0.20)'.vision,
          20,
          'rgba(255, 183, 77, 0.16)'.vision,
          'rgba(255, 183, 77, 0.12)'.vision,
        ],
        fillOutlineColor: 'rgba(183, 28, 28, 0.55)'.vision,
        visibility: showProb ? 'visible' : 'none',
      ),
      filter: _kindIs('probability'),
      belowLayerId: outlineLayerId,
      enableInteraction: false,
    );
    await controller.addFillLayer(
      sourceId,
      _coneLyr,
      FillLayerProperties(
        // Hollow outline — fill fully transparent so track/radar stay readable.
        fillColor: 'rgba(255,82,82,0)'.vision,
        fillOutlineColor: 'rgba(255,82,82,0.85)'.vision,
        visibility: showProb ? 'none' : 'visible',
      ),
      filter: _kindIs('cone'),
      belowLayerId: outlineLayerId,
      enableInteraction: false,
    );
    // L7 purple fill+dashed avg ↔ L10 yellow fill+dashed avg (mutex via
    // [stormBand] visibility).
    final showL7 = stormBand.value == TyphoonStormBand.level7;
    await controller.addFillLayer(
      sourceId,
      _c15Lyr,
      FillLayerProperties(
        fillColor: 'rgba(156, 39, 176, 0.16)'.vision,
        fillOutlineColor: 'rgba(123, 31, 162, 0.9)'.vision,
        visibility: showL7 ? 'visible' : 'none',
      ),
      filter: _kindIs('circle15'),
      belowLayerId: outlineLayerId,
      enableInteraction: false,
    );
    await controller.addLineLayer(
      sourceId,
      _avg15Lyr,
      LineLayerProperties(
        lineColor: '#9C27B0'.vision,
        lineWidth: 2,
        lineDasharray: const [2, 1.5],
        lineCap: 'butt',
        lineJoin: 'miter',
        visibility: showL7 ? 'visible' : 'none',
      ),
      filter: _kindIs('circleAvg15'),
      enableInteraction: false,
    );
    await controller.addFillLayer(
      sourceId,
      _c25Lyr,
      FillLayerProperties(
        fillColor: 'rgba(255, 193, 7, 0.16)'.vision,
        fillOutlineColor: 'rgba(255, 160, 0, 0.9)'.vision,
        visibility: showL7 ? 'none' : 'visible',
      ),
      filter: _kindIs('circle25'),
      belowLayerId: outlineLayerId,
      enableInteraction: false,
    );
    await controller.addLineLayer(
      sourceId,
      _avg25Lyr,
      LineLayerProperties(
        lineColor: '#FFC107'.vision,
        lineWidth: 2,
        lineDasharray: const [2, 1.5],
        lineCap: 'butt',
        lineJoin: 'miter',
        visibility: showL7 ? 'none' : 'visible',
      ),
      filter: _kindIs('circleAvg25'),
      enableInteraction: false,
    );
    await controller.addLineLayer(
      sourceId,
      _pastLyr,
      LineLayerProperties(
        // CWA intensity on each segment (`properties.intensity`). The four
        // intensity colours are corrected at their own definition
        // ([TyphoonIntensity.colorHex]) and arrive here already transformed;
        // only the unknown-intensity fallback is declared in this file.
        lineColor: <Object>[
          'match',
          <Object>['get', 'intensity'],
          TyphoonIntensity.td.wire,
          TyphoonIntensity.td.colorHex,
          TyphoonIntensity.mild.wire,
          TyphoonIntensity.mild.colorHex,
          TyphoonIntensity.moderate.wire,
          TyphoonIntensity.moderate.colorHex,
          TyphoonIntensity.intense.wire,
          TyphoonIntensity.intense.colorHex,
          '#B0BEC5'.vision,
        ],
        lineWidth: 3,
        lineCap: 'round',
        lineJoin: 'round',
      ),
      filter: _kindIs('past'),
      enableInteraction: false,
    );
    await controller.addLineLayer(
      sourceId,
      _forecastLyr,
      LineLayerProperties(
        lineColor: '#EF5350'.vision,
        lineWidth: 3,
        lineDasharray: const [2, 1.5],
        lineCap: 'round',
      ),
      filter: _kindIs('forecast'),
      enableInteraction: false,
    );
    await controller.addCircleLayer(
      sourceId,
      _fpointLyr,
      CircleLayerProperties(
        circleRadius: 4,
        circleColor: '#FF7043'.vision,
        circleStrokeColor: '#FFFFFF'.vision,
        circleStrokeWidth: 1.5,
      ),
      filter: _kindIs('forecastPoint'),
      enableInteraction: false,
    );
    await controller.addSymbolLayer(
      sourceId,
      _fpointLabelLyr,
      SymbolLayerProperties(
        textField: const ['get', 'label'],
        textFont: const ['Noto Sans TC Regular'],
        textSize: 11,
        textColor: '#FFFFFF'.vision,
        textHaloColor: '#000000'.vision,
        textHaloWidth: 1.2,
        textOffset: const [0, 1.2],
        textAllowOverlap: false,
        textOptional: true,
      ),
      filter: _kindIs('forecastPoint'),
      // Keep +Nh labels available as fallback if Flutter callouts are blocked.
      minzoom: 5,
      enableInteraction: false,
    );
    await controller.addCircleLayer(
      sourceId,
      _currentLyr,
      CircleLayerProperties(
        // Selected storm larger; others still tappable.
        circleRadius: const [
          'case',
          [
            '==',
            ['get', 'selected'],
            1,
          ],
          8,
          5,
        ],
        circleColor: '#D32F2F'.vision,
        circleOpacity: const [
          'case',
          [
            '==',
            ['get', 'selected'],
            1,
          ],
          1,
          0.55,
        ],
        circleStrokeColor: '#FFFFFF'.vision,
        circleStrokeWidth: const [
          'case',
          [
            '==',
            ['get', 'selected'],
            1,
          ],
          2.5,
          1.5,
        ],
      ),
      filter: _kindIs('current'),
      enableInteraction: false,
    );
    // Name tooltip beside each centre (multi-storm switcher cue).
    await controller.addSymbolLayer(
      sourceId,
      _currentLabelLyr,
      SymbolLayerProperties(
        textField: const ['get', 'label'],
        textFont: const ['Noto Sans TC Regular'],
        textSize: 13,
        textColor: '#FFFFFF'.vision,
        textHaloColor: '#B71C1C'.vision,
        textHaloWidth: 1.4,
        textOffset: const [0, 1.35],
        textAllowOverlap: true,
        textOptional: false,
      ),
      filter: _kindIs('current'),
      minzoom: 3,
      enableInteraction: false,
    );
  }

  /// Highlights warned counties on the base `city` layer (matched by NAME).
  Future<void> addWarningAreas(
    MapLibreMapController controller,
    List<String> names,
  ) async {
    try {
      await controller.removeLayer(warningLayerId);
    } catch (_) {
      // Not present yet.
    }
    if (names.isEmpty) return;
    await controller.addFillLayer(
      'exptech',
      warningLayerId,
      FillLayerProperties(
        fillColor: 'rgba(255, 193, 7, 0.22)'.vision,
        fillOutlineColor: 'rgba(255, 143, 0, 0.85)'.vision,
        visibility: showWarningAreas.value ? 'visible' : 'none',
      ),
      sourceLayer: 'city',
      // Membership via `in` + literal — NOT `match` with a bare name list
      // (that needs label/output pairs; an even name count made the expression
      // arity odd and aborted the iOS process).
      filter: <Object>[
        'in',
        <Object>['get', 'NAME'],
        <Object>['literal', names],
      ],
      belowLayerId: outlineLayerId,
      enableInteraction: false,
    );
  }

  /// Shows the layers the toggles ask for and hides the rest.
  Future<void> applyOverlayVisibility(MapLibreMapController controller) async {
    final showProb = showProbability.value;
    final showL7 = stormBand.value == TyphoonStormBand.level7;
    // Each call swallows its own failure — parallelise the round trips.
    await Future.wait([
      _setLayerVisibility(controller, probabilityLayerId, showProb),
      _setLayerVisibility(controller, _coneLyr, !showProb),
      _setLayerVisibility(controller, warningLayerId, showWarningAreas.value),
      _setLayerVisibility(controller, _c15Lyr, showL7),
      _setLayerVisibility(controller, _avg15Lyr, showL7),
      _setLayerVisibility(controller, _c25Lyr, !showL7),
      _setLayerVisibility(controller, _avg25Lyr, !showL7),
    ]);
  }

  static Future<void> _setLayerVisibility(
    MapLibreMapController controller,
    String layerId,
    bool visible,
  ) async {
    try {
      // Must use setLayerVisibility — setLayerProperties sends nulls for every
      // omitted paint prop (skipNulls: false) and clears fill-color to black.
      await controller.setLayerVisibility(layerId, visible);
    } catch (_) {
      // Layer may be absent (e.g. no warning names / no L10 yet).
    }
  }

  static List<Object> _kindIs(String kind) => <Object>[
    '==',
    <Object>['get', 'kind'],
    kind,
  ];

  /// Takes the vector layers, the warned counties and their source off the map.
  Future<void> removeVectorOverlay(MapLibreMapController controller) async {
    for (final layerId in _vectorLayers) {
      try {
        await controller.removeLayer(layerId);
      } catch (_) {}
    }
    try {
      await controller.removeSource(sourceId);
    } catch (_) {}
  }
}
