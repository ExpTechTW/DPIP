/// The detection boxes a seismic monitor draws: which of them the S wave has
/// not swept past yet, and their GeoJSON. Shared by the live monitor and the
/// report replay, each on its own clock.
library;

import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_box_grid.dart';

typedef _SWaveCover = ({double metres, DistanceWithin reach});

/// One polygon per lit box in [boxes] (id → intensity), joined against the
/// static [grid] for its geometry — dropping any box the S-wave has already
/// fully swept past at [now] (see [_isBoxFullyCovered]) so it stops blinking
/// instead of blinking forever once it's no longer live information.
///
/// Returned with their signature — the surviving ids with their intensities,
/// in order — which is everything the geometry depends on, since a ring is a
/// function of its id alone. Each map compares it against what it already
/// holds, and an equal signature means an identical upload.
(List<(int, List<List<double>>)>, String) rtsSurvivingBoxes(
  RtsBoxGrid grid, {
  required Map<int, int> boxes,
  required List<Eew> alerts,
  required SeismicTravelTimeTable? travelTime,
  required DateTime now,
}) {
  final covers = travelTime == null
      ? const <_SWaveCover>[]
      : _sWaveCovers(alerts, travelTime, now);
  final surviving = <(int, List<List<double>>)>[];
  final signature = StringBuffer();
  for (final entry in boxes.entries) {
    final ring = grid.rings[entry.key];
    if (ring == null) continue;
    if (_isBoxFullyCovered(ring, covers)) continue;
    signature
      ..write(entry.key)
      ..write(':')
      ..write(entry.value)
      ..write(',');
    surviving.add((entry.value, ring));
  }
  return (surviving, signature.toString());
}

/// The collection for the boxes [rtsSurvivingBoxes] kept — built only when
/// their signature differs from what the map holds, which during an alert is
/// a handful of times against several checks a second.
Map<String, dynamic> rtsBoxCollection(List<(int, List<List<double>>)> boxes) =>
    {
      'type': 'FeatureCollection',
      'features': [
        for (final (level, ring) in boxes)
          {
            'type': 'Feature',
            'geometry': {
              'type': 'Polygon',
              'coordinates': [ring],
            },
            'properties': {'i': level},
          },
      ],
    };

/// Metres per degree of latitude for the bounding reject in
/// [_isBoxFullyCovered], rounded *down* from the 111 319.5 of the sphere
/// [LatLng.distanceTo] measures on: it can then only under-estimate the gap,
/// and never rejects a corner the exact distance would have accepted.
const double _metresPerLatDegree = 111300;

/// One active alert's S-wave disc. Built once per call and shared by every
/// box: the radius does not depend on the box, and the haversine test
/// ([DistanceWithin]) keeps the epicentre's cosine instead of reallocating a
/// coordinate per corner.
///
/// A cancelled alert's wave sweeps nothing: its boxes stay live readings.
List<_SWaveCover> _sWaveCovers(
  List<Eew> alerts,
  SeismicTravelTimeTable table,
  DateTime now,
) {
  final covers = <_SWaveCover>[];
  for (final eew in alerts.uncancelled) {
    final info = eew.info;
    final elapsed = now.difference(
      DateTime.fromMillisecondsSinceEpoch(info.time, isUtc: true),
    );
    if (elapsed.isNegative) continue;
    final radiusKm = table.waveRadius(info.depth, elapsed).s;
    if (radiusKm <= 0) continue;
    final metres = radiusKm * 1000;
    covers.add((metres: metres, reach: DistanceWithin(info.latlng, metres)));
  }
  return covers;
}

/// Whether every corner of [ring] is already within some active alert's
/// S-wave radius — ported from the legacy monitor's `checkBoxSkip`, which
/// dropped a detection box from the map (not just its blink) the instant
/// the wavefront had fully swept past it, since by then it's a stale
/// reading rather than live shaking data.
bool _isBoxFullyCovered(List<List<double>> ring, List<_SWaveCover> covers) {
  // The first four points are the box's corners (the fifth closes the ring).
  // An index loop rather than `take(4).every(…)`: the same short-circuit,
  // without an iterable and a closure per box per alert per check.
  final corners = ring.length < 4 ? ring.length : 4;
  for (final cover in covers) {
    var allCornersCovered = true;
    for (var k = 0; k < corners; k++) {
      final point = ring[k];
      final lat = point[1];
      // Bounding reject before the haversine: the great-circle distance is
      // never shorter than the meridional (latitude-only) leg, so a corner
      // whose latitude gap alone exceeds the radius cannot be inside. Most
      // corners fail here.
      if ((lat - cover.reach.latitude).abs() * _metresPerLatDegree >
              cover.metres ||
          !cover.reach.contains(lat, point[0])) {
        allCornersCovered = false;
        break;
      }
    }
    if (allCornersCovered) return true;
  }
  return false;
}
