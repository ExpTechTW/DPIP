/// The 颱風 (typhoon) map layer — CWA track / potential / probability / warning
/// plus scrubbable satellite imagery, from the full v5 meteor typhoon surface.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/geo_math.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/models/lat_lng.dart' as geo;
import 'package:dpip/features/map/presentation/radar/radar_scan_range.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_storm_band.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_weather_overlay.dart';
import 'package:dpip/features/map/presentation/widgets/typhoon_forecast_callouts.dart';
import 'package:dpip/features/map/presentation/widgets/typhoon_overlay_menu.dart';
import 'package:dpip/features/map/presentation/widgets/typhoon_panel.dart';
import 'package:dpip/features/typhoon/domain/closest_frame.dart';
import 'package:dpip/features/typhoon/domain/cyclone_identity.dart';
import 'package:dpip/features/typhoon/domain/meteor_typhoon_repository.dart';
import 'package:dpip/features/typhoon/domain/typhoon_cyclone.dart';
import 'package:dpip/features/typhoon/domain/typhoon_intensity.dart';
import 'package:dpip/features/typhoon/domain/typhoon_overlay.dart';
import 'package:dpip/features/typhoon/domain/typhoon_potential.dart';
import 'package:dpip/features/typhoon/domain/typhoon_probability.dart';
import 'package:dpip/features/typhoon/domain/typhoon_track.dart';
import 'package:dpip/features/typhoon/domain/typhoon_warning.dart';
import 'package:dpip/features/weather/domain/imagery/radar_repository.dart';
import 'package:dpip/features/weather/domain/imagery/satellite_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/color_hex.dart';
import 'package:dpip/shared/map/base/admin_outline.dart';
import 'package:dpip/shared/map/base/base_map.dart';
import 'package:dpip/shared/map/base/map_style.dart';
import 'package:dpip/shared/map/camera/camera_fit.dart';
import 'package:dpip/shared/map/layers/map_layer.dart';
import 'package:dpip/shared/map/layers/raster_frame_source.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

/// A tappable storm waypoint parsed from the overlay geojson.
typedef _StormPoint = ({
  double lat,
  double lng,
  String? label,
  String? cycloneKey,
  String kind,
});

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

  bool _rangeShown = false;
  bool _globalShown = false;

  final Set<AdminBoundary> _boundariesShown = {};

  /// Blue-grey, matching the radar surface — distinct from every dBZ colour so
  /// the coverage outline is never mistaken for an echo.
  ///
  /// A getter rather than a `const`: this is an app-drawn vector line, so it
  /// follows the colour-vision setting and is re-read every time the outline is
  /// added. The dBZ echo underneath is server-rendered raster and cannot follow
  /// — see [ColorVisionFilter.rasterExempt].
  static String get _rangeColor => '#78909C'.vision;

  /// Radar / IR tile ids (Unix seconds), ascending — for bulletin alignment.
  List<int> _radarSecs = const [];
  List<int> _satSecs = const [];

  CycloneIndex? _index;
  PotentialPayload? _potential;
  WarningPayload? _rawWarning;

  /// Last known viewport for [frameSelection] (set from the sheet).
  Size? _frameViewport;
  double _frameTopInset = 0;
  double _frameBottomInset = 0;

  /// Set by [render] / [selectCyclone]; cleared once [frameSelection] succeeds.
  bool _wantFrame = false;

  final List<_StormPoint> _points = [];
  List<String> _warningNames = const [];

  static const String _src = 'typhoon-src';
  static const String _wxSrc = 'typhoon-wx-src';
  static const String _wxLyr = 'typhoon-wx-lyr';

  static const String _warnLyr = 'typhoon-warning-areas';
  static const String _probLyr = 'typhoon-probability';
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
    _warnLyr,
    _probLyr,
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
    _radarSecs = _ascendingSecs(radarResult.valueOrNull);
    _satSecs = _ascendingSecs(satResult.valueOrNull);

    _index = index;
    _potential = potentialResult.valueOrNull;
    _rawWarning = warning;
    track.value = trackPayload;
    this.probability.value = probability;

    final key = _keyOfNearestToTaiwan();
    _applySelection(key);
    selectedCycloneKey.value = key;

    final overlay = _buildLiveGeo();
    _parsePoints(overlay);

    await _removeFromMap(controller);
    await _addWarningAreas(controller, _warningNames);
    await _addVectorOverlay(controller, overlay);
    await _syncWeatherOverlay(controller);
    _added = true;
    _wantFrame = true;
    frameSelection();
  }

  /// Bulletin clock for weather-tile alignment (always the live report).
  int? get bulletinSecond => track.value?.updated ?? summary.value?.time;

  int? get _bulletinSecond => bulletinSecond;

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
      _parsePoints(geo);
      await _addWarningAreas(controller, _warningNames);
      await controller.setGeoJsonSource(_src, geo);
      await _syncWeatherOverlay(controller);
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

  /// Stable key of the cyclone nearest Taiwan (index first, else track).
  String? _keyOfNearestToTaiwan() {
    const origin = geo.LatLng(23.7, 121.0);
    final index = _index;
    if (index != null && index.cyclones.isNotEmpty) {
      final i = indexOfNearestCyclone(index.cyclones, origin: origin);
      if (i >= 0) return cycloneKey(index.cyclones[i]);
    }
    final tracks = track.value?.cyclones;
    if (tracks == null || tracks.isEmpty) return null;
    var bestI = -1;
    var bestD = double.infinity;
    for (var i = 0; i < tracks.length; i++) {
      final t = tracks[i];
      if (t.analysis.isEmpty) continue;
      final last = t.analysis.last;
      final d = origin.distanceTo(geo.LatLng(last.latitude, last.longitude));
      if (d < bestD) {
        bestD = d;
        bestI = i;
      }
    }
    if (bestI < 0) return null;
    final t = tracks[bestI];
    return cycloneKeyOf(name: t.name, cwaName: t.cwaName, tdNo: t.tdNo);
  }

  /// Bounds for framing the focused storm: island box + centre + cone ring.
  LatLngBounds? selectedFocusBounds() {
    final points = <LatLng>[
      BaseMap.taiwanBounds.southwest,
      BaseMap.taiwanBounds.northeast,
    ];

    final track = selectedTrack;
    final summary = this.summary.value;
    if (track != null && track.analysis.isNotEmpty) {
      final last = track.analysis.last;
      points.add(LatLng(last.latitude, last.longitude));
    } else if (summary != null) {
      points.add(LatLng(summary.latitude, summary.longitude));
    }

    if (track != null) {
      final td = presentText(track.tdNo);
      TyphoonPotential? pot;
      if (td != null) {
        for (final p in _potential?.cyclones ?? const <TyphoonPotential>[]) {
          if (presentText(p.tdNo) == td) {
            pot = p;
            break;
          }
        }
      }
      final official = pot?.cone;
      final cone = (official != null && official.length >= 3)
          ? official
          : forecastConeRing(track);
      for (final p in cone) {
        points.add(LatLng(p.latitude, p.longitude));
      }
    }

    return boundsFromPoints(points);
  }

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

  /// Forecast fixes for the focused cyclone (Flutter callout source).
  List<TrackForecast> get selectedForecasts =>
      selectedTrack?.forecast ?? const [];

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
    final payload = _rawWarning;
    final s = summary.value;
    TyphoonWarning? matched;
    if (payload != null && s != null) {
      for (final w in payload.cyclones) {
        if (warningAppliesTo(
          w,
          name: s.name,
          cwaName: s.cwaName,
          tdNo: s.tdNo,
        )) {
          matched = w;
          break;
        }
      }
    }
    if (matched != null) {
      warning.value = matched;
      _warningNames = [for (final a in matched.areas) a.name];
    } else {
      warning.value = null;
      _warningNames = const [];
    }
  }

  TyphoonTrack? get _selectedTrack => selectedTrack;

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

  Future<void> _addVectorOverlay(
    MapLibreMapController controller,
    Map<String, dynamic> geo,
  ) async {
    await controller.addSource(_src, GeojsonSourceProperties(data: geo));
    // Defaults: hollow cone + storm circles. Probability / warning are opt-in
    // (and probability hides the cone — see [setShowProbability]).
    final showProb = showProbability.value;
    await controller.addFillLayer(
      _src,
      _probLyr,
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
      _src,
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
      _src,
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
      _src,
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
      _src,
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
      _src,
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
      _src,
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
      _src,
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
      _src,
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
      _src,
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
      _src,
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
      _src,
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
  Future<void> _addWarningAreas(
    MapLibreMapController controller,
    List<String> names,
  ) async {
    try {
      await controller.removeLayer(_warnLyr);
    } catch (_) {
      // Not present yet.
    }
    if (names.isEmpty) return;
    await controller.addFillLayer(
      'exptech',
      _warnLyr,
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
    _queue(() => _syncWeatherOverlay(controller));
  }

  /// Turns the radar coverage outline on/off (radar underlay only).
  void setShowScanRange(bool value) {
    if (showScanRange.value == value) return;
    showScanRange.value = value;
    final controller = _controller;
    if (controller == null || !_added) return;
    _queue(() => _syncRadarChrome(controller));
  }

  /// Turns the 縣市 borders on/off (radar and satellite underlays).
  void setShowCountyOutline(bool value) {
    if (showCountyOutline.value == value) return;
    showCountyOutline.value = value;
    final controller = _controller;
    if (controller == null || !_added) return;
    _queue(() => _syncRadarChrome(controller));
  }

  /// Turns the 鄉鎮 borders on/off (radar and satellite underlays).
  void setShowTownOutline(bool value) {
    if (showTownOutline.value == value) return;
    showTownOutline.value = value;
    final controller = _controller;
    if (controller == null || !_added) return;
    _queue(() => _syncRadarChrome(controller));
  }

  /// Adds or removes the weather underlay's chrome — the scan-range outline
  /// (radar only), the country/global border (satellite only), and the county
  /// and township borders (both underlays) — to match the toggles.
  ///
  /// Anchored under the lowest typhoon vector, not on top as on the radar
  /// surface: here the track and the storm bands are the subject, and a white
  /// border crossing them would compete with the thing being read. Below the
  /// vectors it still clears the echo, which is the whole problem.
  Future<void> _syncRadarChrome(MapLibreMapController controller) async {
    final kind = weatherOverlay.value;
    final isRadar = kind == TyphoonWeatherOverlay.radar;
    final hasUnderlay = kind != TyphoonWeatherOverlay.none;
    final wantRange = isRadar && showScanRange.value;
    // Both underlays are opaque weather rasters, so the admin frame is drawn
    // over each. Satellite is fully opaque and covers the country edges too,
    // so its country border is drawn as well — the frame a satellite viewer
    // navigates by.
    final wantBoundaries = <AdminBoundary>{
      if (hasUnderlay && showTownOutline.value) AdminBoundary.town,
      if (hasUnderlay && showCountyOutline.value) AdminBoundary.county,
    };
    final wantGlobal = hasUnderlay && !isRadar && showCountyOutline.value;

    final below = _warningNames.isNotEmpty ? _warnLyr : _probLyr;
    try {
      if (wantRange != _rangeShown) {
        _rangeShown = wantRange;
        if (wantRange) {
          await RadarScanRange.add(
            controller,
            outlineColor: _rangeColor,
            belowLayerId: below,
          );
        } else {
          await RadarScanRange.remove(controller);
        }
      }
      if (wantGlobal != _globalShown) {
        _globalShown = wantGlobal;
        if (wantGlobal) {
          await controller.addLineLayer(
            AdminOutline.sourceId,
            satelliteGlobalOutlineLayerId,
            LineLayerProperties(
              lineColor: satelliteOutlineColor,
              lineWidth: 1.0,
            ),
            sourceLayer: 'global',
            belowLayerId: below,
            enableInteraction: false,
          );
        } else {
          try {
            await controller.removeLayer(satelliteGlobalOutlineLayerId);
          } catch (_) {}
        }
      }
      // Borders after the range/global so they insert above it: the dashed
      // range is a hint, the borders are the reference frame. Satellite's
      // frame is bright yellow — the hue that survives fully-opaque imagery;
      // radar keeps the default white core.
      for (final boundary in AdminBoundary.values) {
        final shown = _boundariesShown.contains(boundary);
        if (wantBoundaries.contains(boundary) == shown) continue;
        if (shown) {
          _boundariesShown.remove(boundary);
          await _removeBoundaryFrame(controller, boundary);
        } else {
          _boundariesShown.add(boundary);
          await _addBoundaryFrame(
            controller,
            boundary,
            isRadar: isRadar,
            below: below,
          );
        }
      }
    } catch (error, stackTrace) {
      // A style reload or an overlay switch can race this; the next sync
      // rebuilds from a known-clean state.
      _rangeShown = false;
      _globalShown = false;
      _boundariesShown.clear();
      Log.handle(
        error,
        stackTrace,
        'Failed to sync the typhoon weather chrome',
      );
    }
  }

  /// Adds [boundary]'s frame in the look the current underlay wants.
  ///
  /// The satellite underlay draws the county frame exactly like the standalone
  /// B13 layer does — a bare bright-yellow line. The shared cased stroke reads
  /// as a *black* border over opaque IR: the dark casing dominates the thin
  /// yellow core, which is the look the user did not ask for.
  Future<void> _addBoundaryFrame(
    MapLibreMapController controller,
    AdminBoundary boundary, {
    required bool isRadar,
    required String below,
  }) async {
    if (!isRadar && boundary == AdminBoundary.county) {
      await controller.addLineLayer(
        AdminOutline.sourceId,
        satelliteCountyOutlineLayerId,
        LineLayerProperties(lineColor: satelliteOutlineColor, lineWidth: 1.0),
        sourceLayer: 'city',
        belowLayerId: below,
        enableInteraction: false,
      );
      return;
    }
    await AdminOutline.add(
      controller,
      boundary,
      lineColor: isRadar
          ? AdminOutline.lineColor
          : boundary == AdminBoundary.town
          ? satelliteTownOutlineColor
          : satelliteOutlineColor,
      belowLayerId: below,
    );
  }

  /// Removes [boundary]'s frame, undoing whichever look [_addBoundaryFrame]
  /// drew — the satellite county line lives under its own layer id.
  ///
  /// Both looks are removed unconditionally: [setWeatherOverlay] flips
  /// `weatherOverlay` *before* the queued sync runs, so a teardown cannot know
  /// which look a boundary was drawn with — guessing leaves one of them behind
  /// over the other underlay.
  Future<void> _removeBoundaryFrame(
    MapLibreMapController controller,
    AdminBoundary boundary,
  ) async {
    if (boundary == AdminBoundary.county) {
      try {
        await controller.removeLayer(satelliteCountyOutlineLayerId);
      } catch (_) {}
    }
    await AdminOutline.remove(controller, boundary);
  }

  Future<void> _syncWeatherOverlay(MapLibreMapController controller) async {
    await _removeWeatherRaster(controller);
    final kind = weatherOverlay.value;
    if (kind == TyphoonWeatherOverlay.none) return;
    final bulletin = _bulletinSecond;
    if (bulletin == null) {
      Log.warning('Typhoon weather overlay: no bulletin time yet');
      return;
    }
    final secs = kind == TyphoonWeatherOverlay.radar ? _radarSecs : _satSecs;
    final frame = closestAtOrBefore(secs, bulletin);
    if (frame == null) {
      Log.warning('Typhoon weather overlay: no ${kind.name} frame ≤ $bulletin');
      return;
    }
    final RasterFrameSource frameSource = kind == TyphoonWeatherOverlay.radar
        ? radar
        : satellite;
    // Warm ambient via ApiClient before MapLibre races its own GETs.
    try {
      final bounds = await controller.getVisibleRegion();
      final zoom = controller.cameraPosition?.zoom ?? 8;
      final args = (
        frames: ['$frame'],
        south: bounds.southwest.latitude,
        west: bounds.southwest.longitude,
        north: bounds.northeast.latitude,
        east: bounds.northeast.longitude,
        zoom: zoom,
      );
      if (kind == TyphoonWeatherOverlay.radar) {
        await radar.warmFrameTiles(
          frames: args.frames,
          south: args.south,
          west: args.west,
          north: args.north,
          east: args.east,
          zoom: args.zoom,
          immediate: true,
        );
      } else {
        await satellite.warmFrameTiles(
          frames: args.frames,
          south: args.south,
          west: args.west,
          north: args.north,
          east: args.east,
          zoom: args.zoom,
          immediate: true,
        );
      }
    } catch (_) {}
    await controller.addSource(
      _wxSrc,
      rasterFrameSourceProperties(frameSource, '$frame'),
    );
    // Sit under the bottom typhoon fill so vectors/warning stay on top.
    final below = _warningNames.isNotEmpty ? _warnLyr : _probLyr;
    await controller.addRasterLayer(
      _wxSrc,
      _wxLyr,
      RasterLayerProperties(
        rasterOpacity: kind == TyphoonWeatherOverlay.radar ? 0.85 : 1.0,
      ),
      belowLayerId: below,
    );
    Log.info('Typhoon ${kind.name} overlay @ $frame (bulletin $bulletin)');
    // Only now — the chrome belongs to the radar underlay, so it is built once
    // the underlay actually exists, and every early return above leaves it off.
    await _syncRadarChrome(controller);
  }

  Future<void> _removeWeatherRaster(MapLibreMapController controller) async {
    // The chrome outlives nothing: it exists only while the radar underlay
    // does, so it comes down with it rather than being left over an IR image
    // or a bare map.
    if (_rangeShown) {
      _rangeShown = false;
      await RadarScanRange.remove(controller);
    }
    if (_globalShown) {
      _globalShown = false;
      try {
        await controller.removeLayer(satelliteGlobalOutlineLayerId);
      } catch (_) {}
    }
    for (final boundary in _boundariesShown.toList()) {
      _boundariesShown.remove(boundary);
      await _removeBoundaryFrame(controller, boundary);
    }
    try {
      await controller.removeLayer(_wxLyr);
    } catch (_) {}
    try {
      await controller.removeSource(_wxSrc);
    } catch (_) {}
  }

  /// Newest-first API ids → ascending Unix seconds for [closestAtOrBefore].
  static List<int> _ascendingSecs(List<String>? newestFirst) {
    if (newestFirst == null || newestFirst.isEmpty) return const [];
    final secs = <int>[for (final s in newestFirst) ?int.tryParse(s)]..sort();
    return secs;
  }

  void _applyOverlayVisibility() {
    final controller = _controller;
    if (controller == null || !_added) return;
    _queue(() async {
      final showProb = showProbability.value;
      final showL7 = stormBand.value == TyphoonStormBand.level7;
      // Each call swallows its own failure — parallelise the round trips.
      await Future.wait([
        _setLayerVisibility(controller, _probLyr, showProb),
        _setLayerVisibility(controller, _coneLyr, !showProb),
        _setLayerVisibility(controller, _warnLyr, showWarningAreas.value),
        _setLayerVisibility(controller, _c15Lyr, showL7),
        _setLayerVisibility(controller, _avg15Lyr, showL7),
        _setLayerVisibility(controller, _c25Lyr, !showL7),
        _setLayerVisibility(controller, _avg25Lyr, !showL7),
      ]);
    });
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

  @override
  Future<void> onMapTap(LatLng latLng, MapLibreMapController controller) async {
    const threshold = 0.5 * 0.5;
    final cosLat = math.cos(degToRad(latLng.latitude));
    _StormPoint? best;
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
  TrackForecast? forecastForLabel(String? label) {
    if (label == null) return null;
    _StormPoint? point;
    for (final p in _points) {
      if (p.label == label) {
        point = p;
        break;
      }
    }
    if (point == null) return null;
    final byKey = point.cycloneKey == null
        ? null
        : trackForKey(track.value, point.cycloneKey!);
    final forecasts =
        byKey?.forecast ??
        _selectedTrack?.forecast ??
        [
          for (final c in (track.value?.cyclones ?? const <TyphoonTrack>[]))
            ...c.forecast,
        ];
    if (forecasts.isEmpty) return null;
    TrackForecast? best;
    var bestD = double.infinity;
    for (final f in forecasts) {
      final dLat = f.latitude - point.lat;
      final dLng = f.longitude - point.lng;
      final d = dLat * dLat + dLng * dLng;
      if (d < bestD) {
        bestD = d;
        best = f;
      }
    }
    return best;
  }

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
  Widget buildLegend(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        showProbability,
        showWarningAreas,
        stormBand,
        weatherOverlay,
        showScanRange,
        showCountyOutline,
        showTownOutline,
      ]),
      builder: (context, _) {
        final showProb = showProbability.value;
        final showL7 = stormBand.value == TyphoonStormBand.level7;
        // The radar chrome is switchable *and* underlay-dependent, so the key
        // has to follow it: naming a line that is not on the map is worse than
        // saying nothing.
        final isRadar = weatherOverlay.value == TyphoonWeatherOverlay.radar;
        final isSatellite =
            weatherOverlay.value == TyphoonWeatherOverlay.satellite;
        return MapLegendCard(
          child: SymbolLegend(
            items: [
              SymbolLegendItem(
                swatch: _TrackSwatch(
                  color: const Color(0xFF2196F3).vision,
                  dashed: false,
                ),
                label: l10n.typhoonIntensityTd,
              ),
              SymbolLegendItem(
                swatch: _TrackSwatch(
                  color: const Color(0xFF43A047).vision,
                  dashed: false,
                ),
                label: l10n.typhoonIntensityMild,
              ),
              SymbolLegendItem(
                swatch: _TrackSwatch(
                  color: const Color(0xFFFB8C00).vision,
                  dashed: false,
                ),
                label: l10n.typhoonIntensityModerate,
              ),
              SymbolLegendItem(
                swatch: _TrackSwatch(
                  color: const Color(0xFFE53935).vision,
                  dashed: false,
                ),
                label: l10n.typhoonIntensityIntense,
              ),
              SymbolLegendItem(
                swatch: _TrackSwatch(
                  color: const Color(0xFFEF5350).vision,
                  dashed: true,
                ),
                label: l10n.typhoonLegendForecast,
              ),
              SymbolLegendItem(
                swatch: LegendDot(
                  color: const Color(0xFFFF7043).vision,
                  borderWidth: 1,
                ),
                label: l10n.typhoonLegendForecastPoint,
              ),
              SymbolLegendItem(
                swatch: LegendDot(
                  color: const Color(0xFFD32F2F).vision,
                  size: 10,
                  borderWidth: 1,
                ),
                label: l10n.typhoonLegendCurrent,
              ),
              if (!showProb)
                SymbolLegendItem(
                  swatch: Container(
                    width: 16,
                    height: 10,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: const Color(0xFFFF5252).vision
                            .withValues(alpha: 0.9),
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  label: l10n.typhoonLegendCone,
                ),
              if (showL7) ...[
                SymbolLegendItem(
                  swatch: Container(
                    width: 16,
                    height: 10,
                    decoration: BoxDecoration(
                      color: const Color(0xFF9C27B0).vision
                          .withValues(alpha: 0.35),
                      border: Border.all(color: const Color(0xFF7B1FA2).vision),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  label: l10n.typhoonLegendCircle15,
                ),
                SymbolLegendItem(
                  swatch: _TrackSwatch(
                    color: const Color(0xFF9C27B0).vision,
                    dashed: true,
                  ),
                  label: l10n.typhoonLegendCircleAvg,
                ),
              ] else ...[
                SymbolLegendItem(
                  swatch: Container(
                    width: 16,
                    height: 10,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFC107).vision
                          .withValues(alpha: 0.35),
                      border: Border.all(color: const Color(0xFFFFA000).vision),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  label: l10n.typhoonLegendCircle25,
                ),
                SymbolLegendItem(
                  swatch: _TrackSwatch(
                    color: const Color(0xFFFFC107).vision,
                    dashed: true,
                  ),
                  label: l10n.typhoonLegendCircleAvg,
                ),
              ],
              if (showProb)
                SymbolLegendItem(
                  swatch: Container(
                    width: 16,
                    height: 10,
                    decoration: BoxDecoration(
                      color: const Color(0xFFB71C1C).vision
                          .withValues(alpha: 0.4),
                      border: Border.all(color: const Color(0xFFB71C1C).vision),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  label: l10n.typhoonLegendProbability,
                ),
              if (showWarningAreas.value)
                SymbolLegendItem(
                  swatch: Container(
                    width: 16,
                    height: 10,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFC107).vision
                          .withValues(alpha: 0.35),
                      border: Border.all(color: const Color(0xFFFF8F00).vision),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  label: l10n.typhoonLegendWarningAreas,
                ),
              if (isRadar && showScanRange.value)
                SymbolLegendItem(
                  swatch: LineSwatch(
                    color: const Color(0xFF78909C).vision,
                    width: 1.5,
                    opacity: 0.7,
                    dash: const [3, 2],
                  ),
                  label: l10n.radarScanRange,
                ),
              if (isSatellite && showCountyOutline.value)
                SymbolLegendItem(
                  swatch: LineSwatch(
                    color: const Color(0xFFFFD400).vision,
                    width: 1.0,
                  ),
                  label: l10n.mapLayerSatelliteGlobalOutline,
                ),
              // The two admin-outline colours are corrected where they are
              // declared (`AdminOutline.lineColor` / `satelliteOutlineColor`),
              // so they are read here as-is — `colorFromHexRgb` stays a pure
              // converter and must never transform.
              if ((isRadar || isSatellite) && showCountyOutline.value)
                SymbolLegendItem(
                  swatch: LineSwatch(
                    color: colorFromHexRgb(
                      isRadar ? AdminOutline.lineColor : satelliteOutlineColor,
                    )!,
                    width: AdminBoundary.county.lineWidth,
                    opacity: AdminBoundary.county.lineOpacity,
                    casingColor: const Color(0xFF000000).vision,
                    casingWidth: AdminBoundary.county.casingWidth,
                    casingOpacity: AdminBoundary.county.casingOpacity,
                  ),
                  label: l10n.radarCountyOutline,
                ),
              if ((isRadar || isSatellite) && showTownOutline.value)
                SymbolLegendItem(
                  swatch: LineSwatch(
                    color: colorFromHexRgb(
                      isRadar
                          ? AdminOutline.lineColor
                          : satelliteTownOutlineColor,
                    )!,
                    width: AdminBoundary.town.lineWidth,
                    opacity: AdminBoundary.town.lineOpacity,
                    casingColor: const Color(0xFF000000).vision,
                    casingWidth: AdminBoundary.town.casingWidth,
                    casingOpacity: AdminBoundary.town.casingOpacity,
                  ),
                  label: l10n.radarTownOutline,
                ),
            ],
          ),
        );
      },
    );
  }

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
    _rangeShown = false;
    _globalShown = false;
    _boundariesShown.clear();
  }

  void _parsePoints(Map<String, dynamic> geo) {
    _points.clear();
    final features = geo['features'];
    if (features is! List) return;
    for (final feature in features) {
      if (feature is! Map) continue;
      final properties = feature['properties'];
      final kind = properties is Map ? properties['kind'] : null;
      if (kind != 'current' && kind != 'forecastPoint') continue;
      final geometry = feature['geometry'];
      if (geometry is! Map || geometry['type'] != 'Point') continue;
      final coordinates = geometry['coordinates'];
      if (coordinates is! List || coordinates.length < 2) continue;
      final lng = coordinates[0];
      final lat = coordinates[1];
      if (lng is! num || lat is! num) continue;
      _points.add((
        lat: lat.toDouble(),
        lng: lng.toDouble(),
        label: properties is Map ? properties['label'] as String? : null,
        cycloneKey: properties is Map ? properties['cyclone'] as String? : null,
        kind: kind as String,
      ));
    }
  }

  Future<void> _removeFromMap(MapLibreMapController controller) async {
    await _removeWeatherRaster(controller);
    for (final layerId in _vectorLayers) {
      try {
        await controller.removeLayer(layerId);
      } catch (_) {}
    }
    try {
      await controller.removeSource(_src);
    } catch (_) {}
  }

  void _queue(Future<void> Function() op) {
    _ops = _ops.then((_) => op()).catchError((Object e, StackTrace st) {
      Log.handle(e, st, 'Typhoon layer op failed');
    });
  }
}

class _TrackSwatch extends StatelessWidget {
  const _TrackSwatch({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(16, 10),
      painter: _TrackPainter(color: color, dashed: dashed),
    );
  }
}

class _TrackPainter extends CustomPainter {
  _TrackPainter({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      return;
    }
    const dash = 3.0;
    const gap = 2.0;
    var x = 0.0;
    while (x < size.width) {
      final end = math.min(x + dash, size.width);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _TrackPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.dashed != dashed;
}

/// Bounding box of every coordinate in a typhoon [geo] `FeatureCollection`.
LatLngBounds? typhoonGeojsonBounds(Map<String, dynamic> geo) {
  final features = geo['features'];
  if (features is! List) return null;

  double? minLat, maxLat, minLng, maxLng;
  void visit(dynamic node) {
    if (node is! List || node.isEmpty) return;
    if (node[0] is num && node.length >= 2 && node[1] is num) {
      final lng = (node[0] as num).toDouble();
      final lat = (node[1] as num).toDouble();
      if (!lng.isFinite || !lat.isFinite) return;
      minLat = minLat == null ? lat : math.min(minLat!, lat);
      maxLat = maxLat == null ? lat : math.max(maxLat!, lat);
      minLng = minLng == null ? lng : math.min(minLng!, lng);
      maxLng = maxLng == null ? lng : math.max(maxLng!, lng);
      return;
    }
    for (final child in node) {
      visit(child);
    }
  }

  for (final feature in features) {
    if (feature is Map && feature['geometry'] is Map) {
      visit((feature['geometry'] as Map)['coordinates']);
    }
  }
  if (minLat == null) return null;
  return LatLngBounds(
    southwest: LatLng(minLat!, minLng!),
    northeast: LatLng(maxLat!, maxLng!),
  );
}
