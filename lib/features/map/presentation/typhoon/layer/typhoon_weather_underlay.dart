/// The radar or satellite underlay of the typhoon map, aligned to the bulletin.
library;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/features/map/presentation/radar/radar_scan_range.dart';
import 'package:dpip/features/map/presentation/typhoon/layer/typhoon_vector_layers.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_weather_overlay.dart';
import 'package:dpip/features/typhoon/domain/closest_frame.dart';
import 'package:dpip/features/weather/domain/imagery/radar_repository.dart';
import 'package:dpip/features/weather/domain/imagery/satellite_repository.dart';
import 'package:dpip/shared/map/base/admin_outline.dart';
import 'package:dpip/shared/map/base/map_style.dart';
import 'package:dpip/shared/map/layers/raster_frame_source.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// The weather raster under the typhoon vectors — radar or satellite, at the
/// newest frame no later than the bulletin — with the scan range and borders
/// drawn over it.
///
/// Remembers which of those lines are on the map, so that a sync adds or
/// removes only what changed.
class TyphoonWeatherUnderlay {
  TyphoonWeatherUnderlay({
    required this.radar,
    required this.satellite,
    required this.weatherOverlay,
    required this.showScanRange,
    required this.showCountyOutline,
    required this.showTownOutline,
    required this.bulletinSecond,
    required this.warningNames,
  });

  final RadarRepository radar;
  final SatelliteRepository satellite;
  final ValueListenable<TyphoonWeatherOverlay> weatherOverlay;
  final ValueListenable<bool> showScanRange;
  final ValueListenable<bool> showCountyOutline;
  final ValueListenable<bool> showTownOutline;

  /// The bulletin time the frame is chosen for, read when it is needed.
  final int? Function() bulletinSecond;

  /// The warned counties, whose fill is the lowest vector when there are any.
  final List<String> Function() warningNames;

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
  List<int> radarSecs = const [];
  List<int> satSecs = const [];

  static const String _wxSrc = 'typhoon-wx-src';
  static const String _wxLyr = 'typhoon-wx-lyr';

  /// Adds or removes the weather underlay's chrome — the scan-range outline
  /// (radar only), the country/global border (satellite only), and the county
  /// and township borders (both underlays) — to match the toggles.
  ///
  /// Anchored under the lowest typhoon vector, not on top as on the radar
  /// surface: here the track and the storm bands are the subject, and a white
  /// border crossing them would compete with the thing being read. Below the
  /// vectors it still clears the echo, which is the whole problem.
  Future<void> syncRadarChrome(MapLibreMapController controller) async {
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

    final below = warningNames().isNotEmpty
        ? TyphoonVectorLayers.warningLayerId
        : TyphoonVectorLayers.probabilityLayerId;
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
  /// Both looks are removed unconditionally:
  /// `TyphoonMapLayer.setWeatherOverlay` flips `weatherOverlay` *before* the
  /// queued sync runs, so a teardown cannot know which look a boundary was
  /// drawn with — guessing leaves one of them behind over the other underlay.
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

  /// Draws the chosen underlay again, at the frame the bulletin was made for.
  Future<void> syncWeatherOverlay(MapLibreMapController controller) async {
    await removeWeatherRaster(controller);
    final kind = weatherOverlay.value;
    if (kind == TyphoonWeatherOverlay.none) return;
    final bulletin = bulletinSecond();
    if (bulletin == null) {
      Log.warning('Typhoon weather overlay: no bulletin time yet');
      return;
    }
    final secs = kind == TyphoonWeatherOverlay.radar ? radarSecs : satSecs;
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
    final below = warningNames().isNotEmpty
        ? TyphoonVectorLayers.warningLayerId
        : TyphoonVectorLayers.probabilityLayerId;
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
    await syncRadarChrome(controller);
  }

  /// Takes the underlay and its chrome off the map.
  Future<void> removeWeatherRaster(MapLibreMapController controller) async {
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

  /// Forgets what is on the map: the style reload dropped it.
  void onStyleReset() {
    _rangeShown = false;
    _globalShown = false;
    _boundariesShown.clear();
  }
}

/// Newest-first API ids → ascending Unix seconds for [closestAtOrBefore].
List<int> ascendingFrameSeconds(List<String>? newestFirst) {
  if (newestFirst == null || newestFirst.isEmpty) return const [];
  final secs = <int>[for (final s in newestFirst) ?int.tryParse(s)]..sort();
  return secs;
}
