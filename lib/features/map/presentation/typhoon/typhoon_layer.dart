/// The 颱風 (typhoon) map layer — CWA track / potential / probability / warning
/// plus scrubbable satellite imagery, from the full v5 meteor typhoon surface.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/geo_math.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/features/map/presentation/typhoon/layer/typhoon_focus.dart';
import 'package:dpip/features/map/presentation/typhoon/layer/typhoon_legend.dart';
import 'package:dpip/features/map/presentation/typhoon/layer/typhoon_storm_points.dart';
import 'package:dpip/features/map/presentation/typhoon/layer/typhoon_vector_layers.dart';
import 'package:dpip/features/map/presentation/typhoon/layer/typhoon_weather_underlay.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_forecast_callouts.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_overlay_menu.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_panel.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_storm_band.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_weather_overlay.dart';
import 'package:dpip/features/typhoon/domain/cyclone_identity.dart';
import 'package:dpip/features/typhoon/domain/meteor_typhoon_repository.dart';
import 'package:dpip/features/typhoon/domain/typhoon_cyclone.dart';
import 'package:dpip/features/typhoon/domain/typhoon_overlay.dart';
import 'package:dpip/features/typhoon/domain/typhoon_potential.dart';
import 'package:dpip/features/typhoon/domain/typhoon_probability.dart';
import 'package:dpip/features/typhoon/domain/typhoon_track.dart';
import 'package:dpip/features/typhoon/domain/typhoon_warning.dart';
import 'package:dpip/features/weather/domain/imagery/radar_repository.dart';
import 'package:dpip/features/weather/domain/imagery/satellite_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/camera/camera_fit.dart';
import 'package:dpip/shared/map/layers/map_layer.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

/// Sheet-type [MapLayer]: renders every typhoon dataset on the map and drives
/// [TyphoonPanel] (summary, warning) via notifiers. Meteor satellite PNG and
/// optional radar/IR underlays are aligned to the live bulletin time.
class TyphoonMapLayer with MapLayerDefaults implements MapLayer {
  TyphoonMapLayer(
    this._repository, {
    required this.radar,
    required this.satellite,
  });

  final MeteorTyphoonRepository _repository;
  final RadarRepository radar;
  final SatelliteRepository satellite;

  MapLibreMapController? _controller;
  bool _added = false;
  Future<void> _ops = Future<void>.value();

  final ValueNotifier<TyphoonCyclone?> summary = ValueNotifier(null);
  final ValueNotifier<TrackPayload?> track = ValueNotifier(null);
  final ValueNotifier<TyphoonWarning?> warning = ValueNotifier(null);
  final ValueNotifier<TyphoonProbability?> probability = ValueNotifier(null);
  final ValueNotifier<String?> tapped = ValueNotifier(null);
  final ValueNotifier<int> tapRevision = ValueNotifier(0);

  /// International name of the focused cyclone (nearest to Taiwan by default).
  final ValueNotifier<String?> selectedCycloneKey = ValueNotifier(null);

  /// Strike-probability fill — off by default; mutually exclusive with the cone.
  final ValueNotifier<bool> showProbability = ValueNotifier(false);

  /// Forecast-point Flutter callout cards — on by default (overlay menu).
  final ValueNotifier<bool> showForecastCallouts = ValueNotifier(true);

  /// CAP warning county fills — off by default (opt-in via overlay menu).
  final ValueNotifier<bool> showWarningAreas = ValueNotifier(false);

  /// L7 vs L10 storm-band combo — mutually exclusive; default L7.
  final ValueNotifier<TyphoonStormBand> stormBand = ValueNotifier(
    TyphoonStormBand.level7,
  );

  /// Radar XOR Himawari IR under the vectors — frame ≤ bulletin time.
  /// Defaults to radar so the first open already shows echo under the track.
  final ValueNotifier<TyphoonWeatherOverlay> weatherOverlay = ValueNotifier(
    TyphoonWeatherOverlay.radar,
  );

  /// Whether the radar composite's observed area is outlined under the track.
  ///
  /// Radar-only, and gone the moment the underlay is not radar: a coverage
  /// boundary drawn over Himawari IR would be bounding an instrument that is
  /// not on screen. Defaults on, as on the radar surface — outside it, blank
  /// means *not observed*, not *no rain*.
  final ValueNotifier<bool> showScanRange = ValueNotifier(true);

  /// Whether 縣市 borders are redrawn over the radar underlay. Also radar-only:
  /// the echo is what buries the base style's borders.
  final ValueNotifier<bool> showCountyOutline = ValueNotifier(true);

  /// Whether 鄉鎮 borders are redrawn over the radar underlay, switchable apart
  /// from the county set — over a storm track the fine mesh is usually the
  /// first thing worth dropping.
  final ValueNotifier<bool> showTownOutline = ValueNotifier(true);

  /// The typhoon vectors: probability, cone, storm bands, track, centres.
  late final TyphoonVectorLayers _vectors = TyphoonVectorLayers(
    showProbability: showProbability,
    showWarningAreas: showWarningAreas,
    stormBand: stormBand,
  );

  /// The radar or satellite raster under them, with its borders.
  late final TyphoonWeatherUnderlay _underlay = TyphoonWeatherUnderlay(
    radar: radar,
    satellite: satellite,
    weatherOverlay: weatherOverlay,
    showScanRange: showScanRange,
    showCountyOutline: showCountyOutline,
    showTownOutline: showTownOutline,
    bulletinSecond: () => bulletinSecond,
    warningNames: () => _warningNames,
  );

  CycloneIndex? _index;
  PotentialPayload? _potential;
  WarningPayload? _rawWarning;

  /// Last known viewport for [frameSelection] (set from the sheet).
  Size? _frameViewport;
  double _frameTopInset = 0;
  double _frameBottomInset = 0;

  /// Set by [render] / [selectCyclone]; cleared once [frameSelection] succeeds.
  bool _wantFrame = false;

  final List<TyphoonStormPoint> _points = [];
  List<String> _warningNames = const [];

  @override
  String get id => 'typhoon';

  @override
  IconData get icon => Icons.cyclone_outlined;

  @override
  String label(BuildContext context) =>
      AppLocalizations.of(context).mapLayerTyphoon;

  @override
  bool get usesTimeline => false;

  @override
  double get bottomChromeFraction => TyphoonPanel.peekExtent;

  /// Basin-wide framing — lower than radar's floor so distant storms fit.
  @override
  double get mapMinZoom => 3;

  @override
  Future<void> render(MapLibreMapController controller) async {
    _controller = controller;
    final results = await Future.wait([
      _repository.cyclones(),
      _repository.track(),
      _repository.potential(),
      _repository.probability(),
      _repository.warning(),
      radar.frames(),
      satellite.frames(),
    ]);

    final indexResult = results[0] as Result<CycloneIndex>;
    final trackResult = results[1] as Result<TrackPayload>;
    final potentialResult = results[2] as Result<PotentialPayload>;
    final probabilityResult = results[3] as Result<TyphoonProbability>;
    final warningResult = results[4] as Result<WarningPayload>;
    final radarResult = results[5] as Result<List<String>>;
    final satResult = results[6] as Result<List<String>>;

    final trackPayload = trackResult.valueOrNull;
    final probability = probabilityResult.valueOrNull;
    final warning = warningResult.valueOrNull;
    final index = indexResult.valueOrNull;
    _underlay.radarSecs = ascendingFrameSeconds(radarResult.valueOrNull);
    _underlay.satSecs = ascendingFrameSeconds(satResult.valueOrNull);

    _index = index;
    _potential = potentialResult.valueOrNull;
    _rawWarning = warning;
    track.value = trackPayload;
    this.probability.value = probability;

    final key = cycloneKeyNearestTaiwan(_index, track.value);
    _applySelection(key);
    selectedCycloneKey.value = key;

    final overlay = _buildLiveGeo();
    readTyphoonStormPoints(overlay, _points);

    await _removeFromMap(controller);
    await _vectors.addWarningAreas(controller, _warningNames);
    await _vectors.addVectorOverlay(controller, overlay);
    await _underlay.syncWeatherOverlay(controller);
    _added = true;
    _wantFrame = true;
    frameSelection();
  }

  /// Bulletin clock for weather-tile alignment (always the live report).
  int? get bulletinSecond => track.value?.updated ?? summary.value?.time;

  /// Warning only when CAP typhoon matches the focused storm (`tdNo` / name).
  TyphoonWarning? get matchedWarning {
    final payload = _rawWarning;
    final s = summary.value;
    if (payload == null || s == null) return null;
    for (final w in payload.cyclones) {
      if (warningAppliesTo(w, name: s.name, cwaName: s.cwaName, tdNo: s.tdNo)) {
        return w;
      }
    }
    return null;
  }

  /// Focus another active cyclone (map tap on its centre).
  void selectCyclone(String key) {
    if (selectedCycloneKey.value == key) {
      tapRevision.value++;
      return;
    }
    // Apply summary/warning *before* flipping the key — ValueNotifier notifies
    // synchronously, and the sheet must never paint a mixed A-name / B-track
    // frame.
    _applySelection(key);
    selectedCycloneKey.value = key;
    clearForecastSelection();
    tapRevision.value++;
    _wantFrame = true;
    frameSelection();
    final controller = _controller;
    if (controller == null || !_added) return;
    _queue(() async {
      final geo = _buildLiveGeo();
      readTyphoonStormPoints(geo, _points);
      await _vectors.addWarningAreas(controller, _warningNames);
      await controller.setGeoJsonSource(TyphoonVectorLayers.sourceId, geo);
      await _underlay.syncWeatherOverlay(controller);
    });
  }

  /// Cache the map's visible band so [frameSelection] works from map taps too.
  void rememberFrameMetrics({
    required Size viewport,
    required double topInset,
    required double bottomInset,
  }) {
    _frameViewport = viewport;
    _frameTopInset = topInset;
    _frameBottomInset = bottomInset;
    if (_wantFrame && _added) frameSelection();
  }

  /// Fit the camera to Taiwan (+Kinmen) ∪ selected centre ∪ forecast cone.
  void frameSelection() {
    final controller = _controller;
    final viewport = _frameViewport;
    final bounds = selectedFocusBounds();
    if (controller == null || viewport == null || bounds == null) return;
    final safe = safeFitBounds(bounds);
    if (safe == null) return;
    final fit = boundsFitCamera(
      safe,
      viewport: viewport,
      topInset: _frameTopInset,
      bottomInset: _frameBottomInset,
      minZoom: mapMinZoom,
      maxZoom: mapMaxZoom,
    );
    if (fit == null) return;
    _wantFrame = false;
    unawaited(
      controller.animateCamera(
        CameraUpdate.newLatLngZoom(fit.target, fit.zoom),
      ),
    );
  }

  /// Bounds for framing the focused storm: island box + centre + cone ring.
  LatLngBounds? selectedFocusBounds() => typhoonFocusBounds(
    track: selectedTrack,
    summary: summary.value,
    potential: _potential,
  );

  /// Clears the sheet's tapped-forecast highlight.
  void clearForecastSelection() {
    tapped.value = null;
  }

  /// Hide Flutter forecast chips while the finger is down / camera is moving.
  final ValueNotifier<bool> suppressCallouts = ValueNotifier(false);

  @override
  void onMapGestureStart() => suppressCallouts.value = true;

  @override
  void onMapGestureEnd() => suppressCallouts.value = false;

  /// Active MapLibre controller (for Flutter screen-space callouts).
  MapLibreMapController? get mapController => _controller;

  /// Track entry for the focused cyclone — sheet / callout SoT.
  TyphoonTrack? get selectedTrack =>
      trackForKey(track.value, selectedCycloneKey.value);

  void _applySelection(String? key) {
    summary.value =
        cycloneForKey(_index, key) ??
        () {
          final t = trackForKey(track.value, key);
          if (t == null || t.analysis.isEmpty) return null;
          final last = t.analysis.last;
          return TyphoonCyclone(
            name: t.name,
            cwaName: t.cwaName,
            year: t.year,
            tdNo: t.tdNo,
            tyNo: t.tyNo,
            time: last.time,
            latitude: last.latitude,
            longitude: last.longitude,
            wind: last.wind,
            gust: last.gust,
            pressure: last.pressure,
            speed: t.now?.speed,
            direction: t.now?.direction,
          );
        }();
    final matched = matchedWarning;
    if (matched != null) {
      warning.value = matched;
      _warningNames = [for (final a in matched.areas) a.name];
    } else {
      warning.value = null;
      _warningNames = const [];
    }
  }

  List<TyphoonCyclone> get _cyclones =>
      _index?.cyclones ?? const <TyphoonCyclone>[];

  /// Active cyclones from the index (picker fallback when track is empty).
  List<TyphoonCyclone> get activeCyclones => _cyclones;

  Map<String, dynamic> _buildLiveGeo() {
    final tracks = track.value?.cyclones;
    if (tracks == null || tracks.isEmpty) {
      return emptyTyphoonFeatureCollection;
    }
    return buildTyphoonOverlay(
      tracks: tracks,
      potentials: _potential?.cyclones ?? const [],
      probability: probability.value,
      cyclones: _cyclones,
      selectedKey: selectedCycloneKey.value,
    );
  }

  /// Turns strike-probability on/off. On ⇒ cone hidden; off ⇒ cone restored.
  void setShowProbability(bool value) {
    if (showProbability.value == value) return;
    showProbability.value = value;
    _applyOverlayVisibility();
  }

  /// Turns forecast-point Flutter callout cards on/off.
  void setShowForecastCallouts(bool value) {
    if (showForecastCallouts.value == value) return;
    showForecastCallouts.value = value;
  }

  /// Turns CAP warning-area fills on/off (independent of cone/probability).
  void setShowWarningAreas(bool value) {
    if (showWarningAreas.value == value) return;
    showWarningAreas.value = value;
    _applyOverlayVisibility();
  }

  /// Switches the L7 ↔ L10 storm-band combo (mutually exclusive).
  void setStormBand(TyphoonStormBand band) {
    if (stormBand.value == band) return;
    stormBand.value = band;
    _applyOverlayVisibility();
  }

  /// Radar XOR Himawari IR under vectors; frame closest ≤ bulletin time.
  void setWeatherOverlay(TyphoonWeatherOverlay value) {
    if (weatherOverlay.value == value) return;
    weatherOverlay.value = value;
    final controller = _controller;
    if (controller == null || !_added) return;
    _queue(() => _underlay.syncWeatherOverlay(controller));
  }

  /// Turns the radar coverage outline on/off (radar underlay only).
  void setShowScanRange(bool value) {
    if (showScanRange.value == value) return;
    showScanRange.value = value;
    final controller = _controller;
    if (controller == null || !_added) return;
    _queue(() => _underlay.syncRadarChrome(controller));
  }

  /// Turns the 縣市 borders on/off (radar and satellite underlays).
  void setShowCountyOutline(bool value) {
    if (showCountyOutline.value == value) return;
    showCountyOutline.value = value;
    final controller = _controller;
    if (controller == null || !_added) return;
    _queue(() => _underlay.syncRadarChrome(controller));
  }

  /// Turns the 鄉鎮 borders on/off (radar and satellite underlays).
  void setShowTownOutline(bool value) {
    if (showTownOutline.value == value) return;
    showTownOutline.value = value;
    final controller = _controller;
    if (controller == null || !_added) return;
    _queue(() => _underlay.syncRadarChrome(controller));
  }

  void _applyOverlayVisibility() {
    final controller = _controller;
    if (controller == null || !_added) return;
    _queue(() => _vectors.applyOverlayVisibility(controller));
  }

  @override
  Future<void> onMapTap(LatLng latLng, MapLibreMapController controller) async {
    const threshold = 0.5 * 0.5;
    final cosLat = math.cos(degToRad(latLng.latitude));
    TyphoonStormPoint? best;
    var bestDistance = threshold;
    for (final point in _points) {
      final dLat = point.lat - latLng.latitude;
      final dLng = (point.lng - latLng.longitude) * cosLat;
      final distance = dLat * dLat + dLng * dLng;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = point;
      }
    }
    if (best == null) {
      if (tapped.value != null) clearForecastSelection();
      return;
    }
    if (best.kind == 'current' && best.cycloneKey != null) {
      selectCyclone(best.cycloneKey!);
      return;
    }
    // Forecast callouts auto-show when zoomed; tap only drives the sheet.
    tapped.value = best.label;
    tapRevision.value++;
  }

  /// Nearest [TrackForecast] to a tapped label's coordinates (for sheet detail).
  TrackForecast? forecastForLabel(String? label) => forecastAtStormPoint(
    label,
    points: _points,
    track: track.value,
    selectedTrack: selectedTrack,
  );

  @override
  Widget buildSheet(BuildContext context) =>
      TyphoonPanel(key: const ValueKey('typhoon'), layer: this);

  @override
  Widget buildMapOverlay(BuildContext context) =>
      TyphoonForecastCalloutOverlay(layer: this);

  @override
  Widget buildTopTrailingChrome(
    BuildContext context, {
    required ValueListenable<bool> showTownLabels,
    required ValueChanged<bool> onShowTownLabelsChanged,
    required ValueListenable<bool> showTerrain,
    required ValueChanged<bool> onShowTerrainChanged,
    required Future<void> Function() onReloadActive,
  }) => TyphoonOverlayMenu(
    layer: this,
    showTownLabels: showTownLabels,
    onShowTownLabelsChanged: onShowTownLabelsChanged,
    showTerrain: showTerrain,
    onShowTerrainChanged: onShowTerrainChanged,
  );

  @override
  Widget buildLegend(BuildContext context) => buildTyphoonLegend(
    context,
    showProbability: showProbability,
    showWarningAreas: showWarningAreas,
    stormBand: stormBand,
    weatherOverlay: weatherOverlay,
    showScanRange: showScanRange,
    showCountyOutline: showCountyOutline,
    showTownOutline: showTownOutline,
  );

  @override
  Future<void> clear(MapLibreMapController controller) async {
    await _removeFromMap(controller);
    tapped.value = null;
    _controller = null;
  }

  @override
  void onStyleReset() {
    // The reload dropped every runtime layer, the chrome included; forget it so
    // the next attach re-adds instead of no-oping on stale state.
    _added = false;
    _underlay.onStyleReset();
  }

  Future<void> _removeFromMap(MapLibreMapController controller) async {
    await _underlay.removeWeatherRaster(controller);
    await _vectors.removeVectorOverlay(controller);
  }

  void _queue(Future<void> Function() op) {
    _ops = _ops.then((_) => op()).catchError((Object e, StackTrace st) {
      Log.handle(e, st, 'Typhoon layer op failed');
    });
  }
}
