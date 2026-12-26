/// The tappable points of the typhoon map, and the forecast behind the tapped
/// one.
library;

import 'package:dpip/features/typhoon/domain/cyclone_identity.dart';
import 'package:dpip/features/typhoon/domain/typhoon_track.dart';

/// A tappable storm waypoint parsed from the overlay geojson.
typedef TyphoonStormPoint = ({
  double lat,
  double lng,
  String? label,
  String? cycloneKey,
  String kind,
});

/// Nearest [TrackForecast] to a tapped label's coordinates (for sheet detail).
TrackForecast? forecastAtStormPoint(
  String? label, {
  required List<TyphoonStormPoint> points,
  required TrackPayload? track,
  required TyphoonTrack? selectedTrack,
}) {
  if (label == null) return null;
  TyphoonStormPoint? point;
  for (final p in points) {
    if (p.label == label) {
      point = p;
      break;
    }
  }
  if (point == null) return null;
  final byKey = point.cycloneKey == null
      ? null
      : trackForKey(track, point.cycloneKey!);
  final forecasts =
      byKey?.forecast ??
      selectedTrack?.forecast ??
      [
        for (final c in (track?.cyclones ?? const <TyphoonTrack>[]))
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

/// Refills [points] with the storm centres and forecast points in [geo].
void readTyphoonStormPoints(
  Map<String, dynamic> geo,
  List<TyphoonStormPoint> points,
) {
  points.clear();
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
    points.add((
      lat: lat.toDouble(),
      lng: lng.toDouble(),
      label: properties is Map ? properties['label'] as String? : null,
      cycloneKey: properties is Map ? properties['cyclone'] as String? : null,
      kind: kind as String,
    ));
  }
}
