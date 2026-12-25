/// The spectrogram layer — the seismic stations sending waveforms right now,
/// and the last five minutes of the chosen one in a sheet.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/geo/geo_math.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/map/presentation/waveform_controller.dart';
import 'package:dpip/features/map/presentation/widgets/waveform_sheet.dart';
import 'package:dpip/features/waveform/domain/waveform_repository.dart';
import 'package:dpip/features/waveform/domain/waveform_station.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/map_layer.dart';
import 'package:dpip/shared/map/map_station_labels.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

/// A sheet layer that opens with its sheet up: there is always one station to
/// show, and a tap on another dot shows that one instead.
///
/// [WaveformSheet] loads the stations and runs the connection, so neither
/// happens while another layer is active. The dots follow the same controller.
class WaveformMapLayer with MapLayerDefaults implements MapLayer {
  WaveformMapLayer(WaveformRepository repository, SettingsStore settings)
    : _waveforms = WaveformController(repository, settings);

  /// This layer's `MapLayer.id` — 頻譜圖.
  static const String layerId = 'waveform';

  static const String _sourceId = 'waveform-station-src';
  static const String _circleId = 'waveform-station-circle';
  static const String _labelId = 'waveform-station-label';

  /// How far from a dot a tap still counts, in logical pixels.
  static const double _tapRadius = 44;

  static String get _dotColor => '#1E88E5'.vision;
  static String get _strokeColor => '#FFFFFF'.vision;

  final WaveformController _waveforms;

  /// Counts the taps on a station, the one already shown included.
  final ValueNotifier<int> _taps = ValueNotifier(0);

  /// The map holding this layer's dots, or null.
  MapLibreMapController? _map;

  /// What the dots on [_map] were drawn from.
  (Object?, String?, AppLocalizations?)? _drawn;

  /// The language the sheet was last built in; the dots only have names once it
  /// has loaded the stations.
  AppLocalizations? _l10n;

  @override
  String get id => layerId;

  @override
  IconData get icon => Icons.ssid_chart_outlined;

  @override
  String label(BuildContext context) =>
      AppLocalizations.of(context).waveformSpectrogram;

  @override
  String? subtitle(BuildContext context) =>
      AppLocalizations.of(context).waveformLayerSubtitle;

  @override
  bool get usesTimeline => false;

  @override
  double get bottomChromeFraction => WaveformSheet.restExtent;

  @override
  Widget buildSheet(BuildContext context) {
    _l10n = AppLocalizations.of(context);
    return WaveformSheet(waveforms: _waveforms, taps: _taps);
  }

  List<WaveformStation> get _stations =>
      _waveforms.stations?.valueOrNull ?? const [];

  @override
  Future<void> onMapTap(LatLng latLng, MapLibreMapController controller) async {
    // Measured in degrees of longitude, which Web Mercator draws at one size
    // everywhere: a world 512 px wide at zoom 0. A degree of latitude is drawn
    // 1/cos φ as long.
    final zoom = controller.cameraPosition?.zoom ?? mapMinZoom;
    final cosLat = math.cos(degToRad(latLng.latitude));
    var best = _tapRadius * 360 / (512 * math.pow(2, zoom));
    WaveformStation? tapped;
    for (final station in _stations) {
      final dx = station.longitude - latLng.longitude;
      final dy = (station.latitude - latLng.latitude) / cosLat;
      final distance = math.sqrt(dx * dx + dy * dy);
      if (distance > best) continue;
      best = distance;
      tapped = station;
    }
    if (tapped == null) return;
    _waveforms.showStation(tapped);
    _taps.value++;
  }

  @override
  Future<void> render(MapLibreMapController controller) async {
    await _removeFromMap();
    _drawn = _drawnFrom;
    await controller.addSource(
      _sourceId,
      GeojsonSourceProperties(data: _geoJson()),
    );
    await controller.addCircleLayer(
      _sourceId,
      _circleId,
      CircleLayerProperties(
        circleColor: _dotColor,
        circleRadius: _ifSelected(9, 6),
        circleStrokeColor: _strokeColor,
        circleStrokeWidth: _ifSelected(3, 1),
      ),
      // An interactive layer would take the tap before [onMapTap] sees it.
      enableInteraction: false,
    );
    await controller.addSymbolLayer(
      _sourceId,
      _labelId,
      stationLabelProps(textField: const [Expressions.get, 'name']),
      enableInteraction: false,
    );
    _map = controller;
    // A style reload renders again without a [clear] in between.
    _waveforms
      ..removeListener(_redraw)
      ..addListener(_redraw);
    _redraw();
  }

  static List<Object> _ifSelected(num selected, num other) => [
    Expressions.caseExpression,
    [
      Expressions.equal,
      [Expressions.get, 'selected'],
      1,
    ],
    selected,
    other,
  ];

  /// Every load makes a new list, so the list stands for all that is in it.
  (Object?, String?, AppLocalizations?) get _drawnFrom =>
      (_waveforms.stations, _waveforms.station?.key, _l10n);

  /// Draws the dots again if the stations or the chosen one changed. Most of
  /// what the controller announces is about the trace.
  void _redraw() {
    final map = _map;
    final from = _drawnFrom;
    if (map == null || from == _drawn) return;
    _drawn = from;
    unawaited(
      map
          .setGeoJsonSource(_sourceId, _geoJson())
          .catchError(
            (Object error, StackTrace stackTrace) =>
                Log.handle(error, stackTrace, 'waveform station dots'),
          ),
    );
  }

  Map<String, dynamic> _geoJson() => {
    'type': 'FeatureCollection',
    'features': [
      for (final station in _stations)
        {
          'type': 'Feature',
          'geometry': {
            'type': 'Point',
            'coordinates': [station.longitude, station.latitude],
          },
          'properties': {
            'name': switch (_l10n) {
              final l10n? => _waveforms.nameOf(l10n, station),
              null => station.code,
            },
            'selected': station.key == _waveforms.station?.key ? 1 : 0,
          },
        },
    ],
  };

  @override
  Future<void> clear(MapLibreMapController controller) async {
    _waveforms.removeListener(_redraw);
    await _removeFromMap();
  }

  Future<void> _removeFromMap() async {
    final map = _map;
    if (map == null) return;
    _map = null;
    for (final remove in [
      () => map.removeLayer(_labelId),
      () => map.removeLayer(_circleId),
      () => map.removeSource(_sourceId),
    ]) {
      try {
        await remove();
      } catch (_) {
        // Not present — the style was rebuilt under us.
      }
    }
  }

  @override
  void onStyleReset() => _map = null;
}
