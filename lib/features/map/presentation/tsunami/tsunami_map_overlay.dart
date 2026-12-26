/// What the tsunami layer draws: the source epicentre, the observed coastal
/// readings, and the predicted coasts blinking in their warning band.
library;

import 'dart:async';

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/features/map/presentation/tsunami/tsunami_band_palette.dart';
import 'package:dpip/features/map/presentation/tsunami/tsunami_geojson.dart';
import 'package:dpip/features/tsunami/domain/tsunami_report.dart';
import 'package:dpip/shared/map/base/map_station_labels.dart';
import 'package:dpip/shared/map/base/map_style.dart';
import 'package:dpip/shared/seismic/intensity_icon_renderer.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// Draws one bulletin on the map and takes it off again, and keeps the
/// predicted coasts blinking in between.
class TsunamiMapOverlay {
  TsunamiMapOverlay(this._currentController);

  /// The controller the layer holds at the time of the call, or null once the
  /// map took the layer off or replaced the style. The blink asks on every
  /// tick, so it never writes to a map that is gone.
  final MapLibreMapController? Function() _currentController;

  static const String _sourceId = 'tsunami-source';
  static const String _epicenterLayerId = 'tsunami-epicenter';
  static const String _epicenterIconId = 'tsunami-epicenter-icon';
  static const String _observationLayerId = 'tsunami-observations';
  static const String _labelLayerId = 'tsunami-labels';

  /// The base style's vector source and the layer in its tiles.
  static const String _areaSourceId = 'exptech';
  static const String _areaSourceLayer = 'tsunami';
  static const String _areaLayerId = 'tsunami-areas';

  /// Coast line width by zoom. A fixed pixel width is a hairline once the map
  /// is close enough to read a district name, so it widens with the zoom.
  static const List<Object> _areaLineWidth = [
    Expressions.interpolate,
    ['linear'],
    [Expressions.zoom],
    5,
    6.0,
    8,
    20.0,
    11,
    24.0,
    14,
    36.0,
  ];

  /// The legacy cadence: a half-second tick, line shown for six ticks of eight.
  static const Duration _blinkTick = Duration(milliseconds: 500);
  static const int _blinkCycle = 8;
  static const int _blinkVisible = 6;

  static String get _strokeColor => '#FFFFFF'.vision;

  /// Replaces what is on the map with [report]; null leaves the map empty.
  Future<void> draw(
    MapLibreMapController controller,
    TsunamiReport? report,
  ) async {
    await remove(controller);
    // `Ok(null)` — CWA has issued nothing, so there is nothing to draw and the
    // map simply has no overlay.
    if (report == null) return;
    // The epicentre cross is drawn in code, like every other map icon, and the
    // legacy tsunami page used this same artwork for the same purpose.
    await controller.addImage(
      _epicenterIconId,
      await IntensityIconRenderer.render('cross'),
    );
    // Underneath the points, so a station dot is never hidden by the coast.
    await _drawAreas(controller, report);
    await controller.addSource(
      _sourceId,
      GeojsonSourceProperties(data: tsunamiGeoJson(report)),
    );
    await controller.addCircleLayer(
      _sourceId,
      _observationLayerId,
      CircleLayerProperties(
        circleRadius: const [
          Expressions.interpolate,
          ['linear'],
          [Expressions.zoom],
          6,
          5.0,
          12,
          9.0,
        ],
        circleColor: _bandColorExpression(),
        circleStrokeColor: _strokeColor,
        circleStrokeWidth: 1.5,
      ),
      filter: _kindIs(tsunamiObservationKind),
      enableInteraction: false,
    );
    // Readings only appear once the map is close enough to attribute a label to
    // the dot it belongs to; nationwide view is the distribution.
    await controller.addSymbolLayer(
      _sourceId,
      _labelLayerId,
      stationLabelProps(textField: const ['get', 'label']),
      filter: _kindIs(tsunamiObservationKind),
      minzoom: 7,
      enableInteraction: false,
    );
    await controller.addSymbolLayer(
      _sourceId,
      _epicenterLayerId,
      SymbolLayerProperties(
        iconImage: _epicenterIconId,
        iconSize: 1,
        iconAllowOverlap: true,
        iconIgnorePlacement: true,
      ),
      filter: _kindIs(tsunamiEpicenterKind),
      enableInteraction: false,
    );
  }

  Timer? _blink;
  int _blinkStep = 0;

  /// Whether the hosting surface can currently be seen. The coast blink
  /// rewrites layer properties twice a second; while the map sits behind
  /// another tab those writes have nothing to show, so the timer runs only
  /// while this is true.
  bool _surfaceVisible = true;

  /// The bands the blink is painting. Held while the surface is hidden so
  /// the timer can resume, and cleared when the area layer is removed.
  Map<String, TsunamiWaveBand>? _blinkBands;

  /// Paints each predicted region's coast in its warning band, blinking.
  ///
  /// A region the asset does not know, or one whose colour has no band, is
  /// simply not drawn — it is logged, because CWA adding a region is the one
  /// way this goes quietly out of date.
  Future<void> _drawAreas(
    MapLibreMapController controller,
    TsunamiReport report,
  ) async {
    final bands = tsunamiAreaBands(report);
    if (bands.isEmpty) return;
    // The base style's own vector source: its `tsunami` layer is CWA's coast,
    // one line per forecast region, named by `AREANAME`.
    await controller.addLineLayer(
      _areaSourceId,
      _areaLayerId,
      LineLayerProperties(
        lineColor: _areaColorExpression(bands),
        lineWidth: _areaLineWidth,
        lineOpacity: 1,
      ),
      belowLayerId: landLayerId,
      sourceLayer: _areaSourceLayer,
      enableInteraction: false,
    );
    _blinkBands = bands;
    if (_surfaceVisible) _startBlink(bands);
  }

  /// A `match` on the `area` property, as the legacy `AREANAME` one was.
  List<Object> _areaColorExpression(Map<String, TsunamiWaveBand> bands) => [
    Expressions.match,
    [Expressions.get, 'AREANAME'],
    for (final entry in bands.entries) ...[
      entry.key,
      TsunamiBandPalette.of(entry.value),
    ],
    '#000000',
  ];

  void _startBlink(Map<String, TsunamiWaveBand> bands) {
    _blink?.cancel();
    _blinkStep = 0;
    // Colour, width and opacity every tick, as the legacy page re-sent its
    // colour with each opacity: a partial update is not guaranteed to leave the
    // properties it omits alone, and a line reset to defaults reads as gone.
    final color = _areaColorExpression(bands);
    var reported = false;
    _blink = Timer.periodic(_blinkTick, (_) {
      _blinkStep = (_blinkStep + 1) % _blinkCycle;
      final controller = _currentController();
      if (controller == null) return;
      controller
          .setLayerProperties(
            _areaLayerId,
            LineLayerProperties(
              lineColor: color,
              lineWidth: _areaLineWidth,
              lineOpacity: _blinkStep < _blinkVisible ? 1 : 0,
            ),
          )
          .catchError((Object error, StackTrace stackTrace) {
            // Once per layer, not once per tick.
            if (reported) return;
            reported = true;
            Log.handle(error, stackTrace, 'tsunami area blink');
          });
    });
  }

  /// Stops the coast blink while the map is off-screen. The bands stay, so
  /// showing the map again resumes the same blink.
  void setSurfaceVisible(bool visible) {
    _surfaceVisible = visible;
    if (!visible) {
      _blink?.cancel();
      _blink = null;
      return;
    }
    final bands = _blinkBands;
    if (bands != null) _startBlink(bands);
  }

  /// Ends the blink: a style reload dropped the coast it painted.
  void onStyleReset() {
    _blink?.cancel();
    _blink = null;
    _blinkBands = null;
  }

  Future<void> _removeAreas(MapLibreMapController controller) async {
    _blink?.cancel();
    _blink = null;
    // The area layer is leaving the map, so a later show must not start a
    // blink for a coast that is no longer drawn.
    _blinkBands = null;
    try {
      await controller.removeLayer(_areaLayerId);
    } catch (_) {
      // Already absent — the style may have been replaced under us.
    }
  }

  /// A `match` on each feature's band name, defaulting to the neutral colour.
  List<Object> _bandColorExpression() => [
    Expressions.match,
    [Expressions.get, 'band'],
    TsunamiWaveBand.over3m.name,
    TsunamiBandPalette.over3m,
    TsunamiWaveBand.from1m.name,
    TsunamiBandPalette.from1m,
    TsunamiWaveBand.from30cm.name,
    TsunamiBandPalette.from30cm,
    TsunamiWaveBand.under30cm.name,
    TsunamiBandPalette.under30cm,
    TsunamiBandPalette.unknown,
  ];

  /// Takes everything this overlay drew off the map.
  Future<void> remove(MapLibreMapController controller) async {
    await _removeAreas(controller);
    for (final id in [_epicenterLayerId, _labelLayerId, _observationLayerId]) {
      try {
        await controller.removeLayer(id);
      } catch (_) {
        // Already absent — the style may have been replaced under us.
      }
    }
    try {
      await controller.removeSource(_sourceId);
    } catch (_) {
      // Same.
    }
  }

  static List<Object> _kindIs(String kind) => <Object>[
    '==',
    <Object>['get', 'kind'],
    kind,
  ];
}
