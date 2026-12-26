/// The two shapes a movement track is cut into while it is read, and the
/// flat-earth geometry that tells them apart.
library;

import 'dart:math' as math;

import 'package:dpip/core/geo/geo_math.dart';
import 'package:dpip/core/geo/track/track_timeline_entry.dart';

/// Consecutive fixes near one anchor: a stay if it lasts, a passing point on a
/// trip if it does not.
class TrackCluster {
  TrackCluster(this.startTime, this.anchorLat, this.anchorLng)
    : endTime = startTime,
      lastLat = anchorLat,
      lastLng = anchorLng,
      _sumLat = anchorLat,
      _sumLng = anchorLng,
      count = 1;

  final int startTime;
  final double anchorLat;
  final double anchorLng;

  int endTime;
  double lastLat;
  double lastLng;
  double _sumLat;
  double _sumLng;
  int count;

  double get meanLat => _sumLat / count;
  double get meanLng => _sumLng / count;

  void extend(int time, double lat, double lng) {
    if (time > endTime) endTime = time;
    lastLat = lat;
    lastLng = lng;
    _sumLat += lat;
    _sumLng += lng;
    count++;
  }
}

/// A trip being built up fix by fix: its length, its box and its polyline.
class TrackTripAccumulator {
  TrackTripAccumulator(this.startTime, double lat, double lng)
    : endTime = startTime,
      _lastLat = lat,
      _lastLng = lng,
      south = lat,
      west = lng,
      north = lat,
      east = lng,
      points = [(lat, lng)];

  final int startTime;
  int endTime;
  double _lastLat;
  double _lastLng;
  double south;
  double west;
  double north;
  double east;
  double distanceKm = 0;
  final List<(double, double)> points;

  void addPoint(int time, double lat, double lng) {
    if (time > endTime) endTime = time;
    distanceKm += _distanceKm(_lastLat, _lastLng, lat, lng);
    _lastLat = lat;
    _lastLng = lng;
    if (lat < south) south = lat;
    if (lat > north) north = lat;
    if (lng < west) west = lng;
    if (lng > east) east = lng;
    // Keep vertex growth bounded even on a marathon multi-hour trip.
    if (points.length < 512) {
      points.add((lat, lng));
    } else if (points.length == 512) {
      // Compact in place by taking every second point, keeping endpoints.
      final last = points.last;
      var write = 0;
      for (var i = 0; i < points.length; i += 2) {
        points[write++] = points[i];
      }
      if (points[write - 1] != last) points[write++] = last;
      points.length = write;
      points.add((lat, lng));
    }
  }
}

/// The mode a trip of [distanceKm] over [seconds] looks like, by its average
/// speed.
TrackTravelMode inferTravelMode(double distanceKm, int seconds) {
  if (seconds <= 0 || distanceKm < 0.05) return TrackTravelMode.walking;
  final speedKmh = distanceKm / (seconds / 3600.0);
  if (speedKmh < 7.5) return TrackTravelMode.walking;
  if (speedKmh < 22.0) return TrackTravelMode.cycling;
  return TrackTravelMode.driving;
}

/// At most [limit] of [points], evenly spaced and both ends kept.
List<(double, double)> downsamplePath(
  List<(double, double)> points,
  int limit,
) {
  if (points.length <= limit) return List.unmodifiable(points);
  final result = <(double, double)>[points.first];
  final step = (points.length - 1) / (limit - 1);
  for (var i = 1; i < limit - 1; i++) {
    result.add(points[(i * step).round()]);
  }
  result.add(points.last);
  return List.unmodifiable(result);
}

/// Whether two points lie within [radiusDeg] degrees of latitude of each
/// other; [radiusDegSq] is its square, so that a scan computes it once.
bool withinRadius(
  double lat1,
  double lng1,
  double lat2,
  double lng2,
  double radiusDeg,
  double radiusDegSq,
) {
  final dLat = lat2 - lat1;
  if (dLat.abs() > radiusDeg) return false;
  final cosLat = math.cos(degToRad((lat1 + lat2) * 0.5));
  final dLng = (lng2 - lng1) * cosLat;
  return dLat * dLat + dLng * dLng <= radiusDegSq;
}

double _distanceKm(double lat1, double lng1, double lat2, double lng2) {
  final dLat = lat2 - lat1;
  final cosLat = math.cos(degToRad((lat1 + lat2) * 0.5));
  final dLng = (lng2 - lng1) * cosLat;
  return math.sqrt(dLat * dLat + dLng * dLng) * kKmPerDegree;
}
