/// What the typhoon map opens on and frames: the storm nearest Taiwan, and the
/// bounds that hold it.
library;

import 'dart:math' as math;

import 'package:dpip/core/models/lat_lng.dart' as geo;
import 'package:dpip/features/typhoon/domain/cyclone_identity.dart';
import 'package:dpip/features/typhoon/domain/typhoon_cyclone.dart';
import 'package:dpip/features/typhoon/domain/typhoon_overlay.dart';
import 'package:dpip/features/typhoon/domain/typhoon_potential.dart';
import 'package:dpip/features/typhoon/domain/typhoon_track.dart';
import 'package:dpip/shared/map/base/base_map.dart';
import 'package:dpip/shared/map/camera/camera_fit.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// Stable key of the cyclone nearest Taiwan (index first, else track).
String? cycloneKeyNearestTaiwan(CycloneIndex? index, TrackPayload? track) {
  const origin = geo.LatLng(23.7, 121.0);
  if (index != null && index.cyclones.isNotEmpty) {
    final i = indexOfNearestCyclone(index.cyclones, origin: origin);
    if (i >= 0) return cycloneKey(index.cyclones[i]);
  }
  final tracks = track?.cyclones;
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
LatLngBounds? typhoonFocusBounds({
  required TyphoonTrack? track,
  required TyphoonCyclone? summary,
  required PotentialPayload? potential,
}) {
  final points = <LatLng>[
    BaseMap.taiwanBounds.southwest,
    BaseMap.taiwanBounds.northeast,
  ];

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
      for (final p in potential?.cyclones ?? const <TyphoonPotential>[]) {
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
