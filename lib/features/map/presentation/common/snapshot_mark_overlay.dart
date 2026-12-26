/// Marks drawn from one timed snapshot at a time — the MapLibre source, symbol
/// layer, baked icons and snapshot cache behind the lightning strikes and the
/// station wind arrows.
library;

import 'dart:async';

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// Draws the marks of an `S` snapshot on one map surface, a frame at a time.
///
/// A subclass says where a snapshot comes from ([history], [fetch]) and what
/// its marks look like ([registerIcons], [symbolProperties], [geoJson]); each
/// host of one supplies only *which* frame to show.
///
/// [namespace] scopes the MapLibre source/layer ids, so a mark's own layer and
/// the radar overlay can each own a mount without colliding over one id. The
/// baked icons deliberately stay on shared ids: they are style-global,
/// identical, and registering one set twice would only cost memory.
abstract class SnapshotMarkOverlay<S extends Object> {
  SnapshotMarkOverlay({required String namespace, required this.logName})
    : _sourceId = '$namespace-src',
      _layerId = '$namespace-lyr';

  /// What the marks are called in the log.
  final String logName;

  /// The same for their icons.
  @protected
  String get iconLogName => logName;

  final String _sourceId;
  final String _layerId;

  static const Map<String, dynamic> _empty = {
    'type': 'FeatureCollection',
    'features': <dynamic>[],
  };

  final Map<String, S> _cache = {};
  List<String> _orderedIds = const [];
  Map<String, int> _indexById = const {};
  bool _mounted = false;
  // Baked bitmaps carry the corrected colours painted into them, so they
  // must be re-baked when the setting moves — see [VisionCache].
  bool _imagesReady = false;
  ColorVision? _imagesVision;
  String? _shownFrameId;
  bool _emptyOnMap = true;

  /// Available snapshot times (Unix seconds, ascending).
  Future<Result<List<int>>> history();

  /// The snapshot at [second] (Unix seconds).
  @protected
  Future<Result<S>> fetch(int second);

  /// Bakes the marks' icons and registers them with the style.
  @protected
  Future<void> registerIcons(MapLibreMapController controller);

  /// The symbol layer that draws the features of [geoJson].
  @protected
  SymbolLayerProperties symbolProperties();

  /// One feature per mark in [snapshot].
  @protected
  Map<String, dynamic> geoJson(S snapshot);

  /// Whether [snapshot] is known to put nothing on the map, so a later empty
  /// frame need not be written over it.
  @protected
  bool drawsNothing(S snapshot) => false;

  /// Makes ready what the marks need before a frame is drawn: the icons, and
  /// whatever else a subclass places them with.
  @protected
  Future<void> prepareMarks(MapLibreMapController controller) =>
      _ensureImages(controller);

  /// Registers the frame set (Unix-second ids, chronological) and warms the
  /// newest few so the first show is instant.
  Future<void> prepare(
    MapLibreMapController controller,
    List<String> frameIds,
  ) async {
    _orderedIds = List<String>.of(frameIds);
    _indexById = {
      for (var i = 0; i < _orderedIds.length; i++) _orderedIds[i]: i,
    };
    await prepareMarks(controller);
    await _ensureSource(controller);
    if (_orderedIds.isNotEmpty) {
      await _fetchIntoCache(_orderedIds.last);
      final start = _orderedIds.length > 3 ? _orderedIds.length - 3 : 0;
      for (var i = start; i < _orderedIds.length - 1; i++) {
        unawaited(_fetchIntoCache(_orderedIds[i]));
      }
    }
  }

  /// Draws [frameId]'s marks.
  Future<void> show(
    MapLibreMapController controller,
    String frameId, {
    bool scrubbing = false,
  }) async {
    // Same frame already on screen — a scrub settle re-shows the same frame.
    // The cache check matters: a failed fetch leaves [_shownFrameId] set (with
    // an empty payload on screen), and the data may land in the cache later —
    // that frame must still be (re)shown.
    if (_shownFrameId == frameId && _cache.containsKey(frameId)) return;
    await prepareMarks(controller);
    await _ensureSource(controller);

    var snapshot = _cache[frameId];
    if (snapshot == null) {
      if (scrubbing) return;
      snapshot = await _fetchIntoCache(frameId);
      if (snapshot == null) {
        if (!_emptyOnMap) {
          try {
            await controller.setGeoJsonSource(_sourceId, _empty);
            _emptyOnMap = true;
          } catch (_) {}
        }
        _shownFrameId = frameId;
        return;
      }
    }

    try {
      await controller.setGeoJsonSource(_sourceId, geoJson(snapshot));
      _shownFrameId = frameId;
      _emptyOnMap = drawsNothing(snapshot);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, '$logName show $frameId');
    }

    if (!scrubbing) {
      final i = _indexById[frameId];
      if (i != null) {
        for (final j in [i - 1, i + 1]) {
          if (j >= 0 && j < _orderedIds.length) {
            unawaited(_fetchIntoCache(_orderedIds[j]));
          }
        }
      }
    }
  }

  /// Mounts the layer with no marks on it — for a host whose current frame has
  /// no snapshot near enough to be honest about. Clearing the features rather
  /// than removing the layer keeps "the overlay is on, there is nothing to
  /// draw" distinct from "the overlay is off".
  Future<void> showEmpty(MapLibreMapController controller) async {
    await _ensureImages(controller);
    await _ensureSource(controller);
    _shownFrameId = null;
    if (_emptyOnMap) return;
    try {
      await controller.setGeoJsonSource(_sourceId, _empty);
      _emptyOnMap = true;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, '$logName clear features');
    }
  }

  Future<void> clear(MapLibreMapController controller) async {
    await _removeFromMap(controller);
    _mounted = false;
    _shownFrameId = null;
    _emptyOnMap = true;
  }

  void onStyleReset() {
    _mounted = false;
    _imagesReady = false;
    _shownFrameId = null;
    _emptyOnMap = true;
  }

  Future<S?> _fetchIntoCache(String frameId) async {
    final existing = _cache[frameId];
    if (existing != null) return existing;
    final sec = int.tryParse(frameId);
    if (sec == null) return null;
    final result = await fetch(sec);
    return result.when(
      ok: (snapshot) {
        _cache[frameId] = snapshot;
        // Bound memory — keep ~40 frames: drop the oldest (ids are Unix
        // seconds), never the frame that is on screen.
        while (_cache.length > 40) {
          String? oldestId;
          var oldestSec = 0x7FFFFFFFFFFFFFFF;
          for (final id in _cache.keys) {
            if (id == _shownFrameId) continue;
            final s = int.parse(id);
            if (s < oldestSec) {
              oldestSec = s;
              oldestId = id;
            }
          }
          if (oldestId == null) break;
          _cache.remove(oldestId);
        }
        return snapshot;
      },
      err: (failure) {
        Log.warning('$logName frame $frameId: ${failure.message}');
        return null;
      },
    );
  }

  Future<void> _ensureImages(MapLibreMapController controller) async {
    if (_imagesReady && _imagesVision == AppColorVision.current) return;
    _imagesVision = AppColorVision.current;
    try {
      await registerIcons(controller);
      _imagesReady = true;
    } catch (error, stackTrace) {
      // Style reload may leave images; retry next show.
      Log.handle(error, stackTrace, '$iconLogName addImage');
    }
  }

  Future<void> _ensureSource(MapLibreMapController controller) async {
    if (_mounted) return;
    await _removeFromMap(controller);
    await controller.addSource(
      _sourceId,
      GeojsonSourceProperties(data: _empty),
    );
    await controller.addSymbolLayer(
      _sourceId,
      _layerId,
      symbolProperties(),
      enableInteraction: false,
    );
    _mounted = true;
  }

  Future<void> _removeFromMap(MapLibreMapController controller) async {
    try {
      await controller.removeLayer(_layerId);
    } catch (_) {}
    try {
      await controller.removeSource(_sourceId);
    } catch (_) {}
  }
}
