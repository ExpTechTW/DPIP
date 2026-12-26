/// The movement track against the map's viewport: the camera fits above the
/// sheet, and the stay that a tap lands on.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:dpip/core/geo/geo_math.dart';
import 'package:dpip/core/geo/track/track_timeline_entry.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/shared/map/camera/camera_fit.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

/// Fits the camera to a part of the track, inside the band the sheet leaves
/// visible.
class LocationTrackFraming {
  LocationTrackFraming({required this.minZoom});

  /// How far out the map can go.
  final double minZoom;

  Size? _viewport;
  double _topInset = 0;
  double _bottomInset = 0;

  /// A fit was asked for and has not run yet — the sheet may not have measured
  /// the map by then. Any fit that runs clears it.
  bool wanted = false;

  /// The map band the sheet leaves visible, for the camera fit. The sheet
  /// measures it, because only the sheet knows how much it covers.
  void remember({
    required Size viewport,
    required double topInset,
    required double bottomInset,
  }) {
    _viewport = viewport;
    _topInset = topInset;
    _bottomInset = bottomInset;
  }

  /// Animates [controller] to [bounds]; does nothing without a map, or before
  /// the sheet has measured it.
  void fit(
    MapLibreMapController? controller,
    TrackBounds bounds, {
    required double maxZoom,
  }) {
    final viewport = _viewport;
    if (controller == null || viewport == null) return;
    final safe = safeFitBounds(
      LatLngBounds(
        southwest: LatLng(bounds.south, bounds.west),
        northeast: LatLng(bounds.north, bounds.east),
      ),
    );
    if (safe == null) return;
    final fit = boundsFitCamera(
      safe,
      viewport: viewport,
      topInset: _topInset,
      bottomInset: _bottomInset,
      minZoom: minZoom,
      // A track that never left one block would otherwise fit to street level
      // and look like a map with nothing on it.
      maxZoom: maxZoom,
    );
    if (fit == null) return;
    wanted = false;
    unawaited(
      controller
          .animateCamera(CameraUpdate.newLatLngZoom(fit.target, fit.zoom))
          .catchError((Object error, StackTrace stackTrace) {
            Log.handle(error, stackTrace, 'location track camera fit');
            return null;
          }),
    );
  }
}

/// A ~350 m box around [stay], so it lands centered in the visible map band
/// above the bottom sheet.
TrackBounds stayBounds(TrackStay stay) {
  const pad = 0.0018;
  return (
    south: stay.latitude - pad,
    west: stay.longitude - pad,
    north: stay.latitude + pad,
    east: stay.longitude + pad,
  );
}

/// The one of [stays] that a tap at [latLng] means, or null.
TrackStay? stayNear(
  List<TrackStay> stays,
  LatLng latLng, {
  required double zoom,
}) {
  // Scale hit radius with zoom so tapping a pin feels consistent at both
  // island scale and street scale.
  final hitDeg = (18.0 / math.pow(2, (zoom - 8).clamp(0, 10))) / kKmPerDegree;
  final cosLat = math.cos(degToRad(latLng.latitude));
  TrackStay? best;
  var bestSq = hitDeg * hitDeg;
  for (final stay in stays) {
    final dLat = stay.latitude - latLng.latitude;
    if (dLat.abs() >= hitDeg) continue;
    final dLng = (stay.longitude - latLng.longitude) * cosLat;
    final sq = dLat * dLat + dLng * dLng;
    if (sq < bestSq) {
      bestSq = sq;
      best = stay;
    }
  }
  return best;
}
