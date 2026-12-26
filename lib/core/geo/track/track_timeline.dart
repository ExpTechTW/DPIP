/// Offline timeline segmentation of the local movement track into stays
/// (places lingered at) and trips (continuous movements between them).
///
/// Everything is derived purely from the on-device SQLite fixes — no network
/// reverse geocoding, no cloud inference — so the track stays local-only while
/// still reading like a day-by-day travel timeline.
library;

import 'dart:collection';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:dpip/core/geo/geo_math.dart';
import 'package:dpip/core/geo/track/location_track.dart';
import 'package:dpip/core/geo/track/track_digest.dart';
import 'package:dpip/core/logging/log.dart';

/// Rough movement mode inferred locally from average speed — only for picking
/// a familiar timeline icon (walk / cycle / drive), never claiming ground truth.
enum TrackTravelMode { walking, cycling, driving }

/// A geographic bounding box, matching [TrackDigest.bounds].
typedef TrackBounds = ({double south, double west, double north, double east});

/// A place the device lingered at (or an isolated fix with gaps on both sides).
class TrackStay {
  const TrackStay({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.latitude,
    required this.longitude,
    required this.fixes,
  });

  final String id;
  final DateTime startTime;
  final DateTime endTime;
  final double latitude;
  final double longitude;
  final int fixes;

  Duration get duration => endTime.difference(startTime);
}

/// One continuous movement between two stays (or a standalone outing).
class TrackTrip {
  const TrackTrip({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.distanceKm,
    required this.mode,
    required this.path,
    required this.bounds,
  });

  final String id;
  final DateTime startTime;
  final DateTime endTime;
  final double distanceKm;
  final TrackTravelMode mode;

  /// Downsampled `(latitude, longitude)` polyline for map highlighting.
  final List<(double, double)> path;
  final TrackBounds bounds;

  Duration get duration => endTime.difference(startTime);
}

/// One item on the chronological timeline — either a stay or a trip.
sealed class TrackTimelineEntry {
  const TrackTimelineEntry();

  String get id;
  DateTime get startTime;
  DateTime get endTime;
}

final class TrackStayEntry extends TrackTimelineEntry {
  const TrackStayEntry(this.stay);

  final TrackStay stay;

  @override
  String get id => stay.id;

  @override
  DateTime get startTime => stay.startTime;

  @override
  DateTime get endTime => stay.endTime;
}

final class TrackTripEntry extends TrackTimelineEntry {
  const TrackTripEntry(this.trip);

  final TrackTrip trip;

  @override
  String get id => trip.id;

  @override
  DateTime get startTime => trip.startTime;

  @override
  DateTime get endTime => trip.endTime;
}

/// Bounded summary + timeline entries for one track window.
class TrackTimeline {
  const TrackTimeline({
    required this.entries,
    required this.totalDistanceKm,
    required this.totalMovingDuration,
    required this.totalStayDuration,
    required this.stayCount,
    required this.tripCount,
    required this.activeDays,
  });

  static const empty = TrackTimeline(
    entries: [],
    totalDistanceKm: 0,
    totalMovingDuration: Duration.zero,
    totalStayDuration: Duration.zero,
    stayCount: 0,
    tripCount: 0,
    activeDays: 0,
  );

  /// Chronological entries (oldest first), capped at
  /// [TrackTimelineBuilder.defaultMaxEntries] newest items so a multi-year
  /// "all" query never holds unbounded UI rows.
  final List<TrackTimelineEntry> entries;

  /// Totals over the **entire** window (not truncated by `maxEntries`).
  final double totalDistanceKm;
  final Duration totalMovingDuration;
  final Duration totalStayDuration;
  final int stayCount;
  final int tripCount;

  /// Distinct Taipei calendar days that have at least one fix in the window.
  final int activeDays;

  bool get isEmpty => entries.isEmpty;

  /// All stays in [entries], in chronological order.
  List<TrackStay> get stays => [
    for (final entry in entries)
      if (entry is TrackStayEntry) entry.stay,
  ];

  /// Looks up an entry by its [TrackTimelineEntry.id], or null.
  TrackTimelineEntry? byId(String? id) {
    if (id == null) return null;
    for (final entry in entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  /// Reads both [TrackDigest] and [TrackTimeline] in a single background
  /// isolate scan of [track] over `[from, to)` so the map and the sheet never
  /// scan the SQLite file twice.
  static Future<({TrackDigest digest, TrackTimeline timeline})> readWithDigest(
    LocationTrack track,
    DateTime from, {
    DateTime? to,
    int budget = TrackDigestBuilder.defaultBudget,
    Duration gap = TrackDigestBuilder.defaultGap,
  }) async {
    final path = track.path;
    try {
      return await Isolate.run(
        () => _readWindow(path, from, to, budget, gap),
        debugName: 'location track window',
      );
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'reading location track timeline');
      return (digest: TrackDigest.empty, timeline: empty);
    }
  }
}

({TrackDigest digest, TrackTimeline timeline}) _readWindow(
  String path,
  DateTime from,
  DateTime? to,
  int budget,
  Duration gap,
) {
  final digestBuilder = TrackDigestBuilder(budget: budget, gap: gap);
  final timelineBuilder = TrackTimelineBuilder(gap: gap);
  LocationTrack.scan(path, from, (seconds, latE4, lngE4) {
    digestBuilder.add(seconds, latE4, lngE4);
    timelineBuilder.add(seconds, latE4, lngE4);
  }, to: to);
  return (digest: digestBuilder.build(), timeline: timelineBuilder.build());
}

/// Streams fixes in oldest-first and segments them into stays and trips.
class TrackTimelineBuilder {
  TrackTimelineBuilder({
    this.stayRadiusKm = defaultStayRadiusKm,
    this.minStayDuration = defaultMinStayDuration,
    this.gap = TrackDigestBuilder.defaultGap,
    this.maxEntries = defaultMaxEntries,
  });

  /// Maximum distance from a stay's anchor still considered the same place.
  static const double defaultStayRadiusKm = 0.15;

  /// Shortest linger promoted to a stay rather than folded into a trip.
  static const Duration defaultMinStayDuration = Duration(minutes: 10);

  /// Maximum entries kept in [TrackTimeline.entries] (newest survive).
  static const int defaultMaxEntries = 200;

  /// Maximum vertices kept per trip polyline for map highlighting.
  static const int _maxTripVertices = 64;

  /// Tiny jitter trips below both distance and duration are dropped.
  static const double _minTripDistanceKm = 0.03;

  final double stayRadiusKm;
  final Duration minStayDuration;
  final Duration gap;
  final int maxEntries;

  late final double _stayRadiusDeg = stayRadiusKm / kKmPerDegree;
  late final double _stayRadiusDegSq = _stayRadiusDeg * _stayRadiusDeg;
  late final int _gapSeconds = gap.inSeconds;
  late final int _minStaySeconds = minStayDuration.inSeconds;

  final Set<int> _taipeiDays = {};
  final Queue<TrackTimelineEntry> _entries = Queue();

  double _totalDistanceKm = 0;
  int _totalMovingSeconds = 0;
  int _totalStaySeconds = 0;
  int _stayCount = 0;
  int _tripCount = 0;
  int _nextId = 0;
  int _fixes = 0;

  _Cluster? _cluster;
  _TripAcc? _trip;

  /// Adds one fix in the native store's units (Unix seconds, lat/lng × 1e4).
  void add(int seconds, int latE4, int lngE4) {
    _fixes++;
    // Taipei calendar day index (UTC+8, no DST).
    _taipeiDays.add((seconds + 8 * 3600) ~/ 86400);

    final lat = latE4 / _scale;
    final lng = lngE4 / _scale;

    final cluster = _cluster;
    if (cluster == null) {
      _cluster = _Cluster(seconds, lat, lng);
      return;
    }

    if (_withinRadius(
      cluster.anchorLat,
      cluster.anchorLng,
      lat,
      lng,
      _stayRadiusDeg,
      _stayRadiusDegSq,
    )) {
      cluster.extend(seconds, lat, lng);
      return;
    }

    // Moved beyond stay radius: decide whether the previous cluster was a real
    // stay or merely part of an ongoing movement.
    final clusterDuration = (cluster.endTime - cluster.startTime).abs();
    final stepGap = (seconds - cluster.endTime).abs();

    if (clusterDuration >= _minStaySeconds) {
      // Finalize any trip leading into this stay.
      if (_trip != null) {
        _trip!.addPoint(cluster.startTime, cluster.meanLat, cluster.meanLng);
        _flushTrip();
      }
      _emitStay(
        startTime: cluster.startTime,
        endTime: cluster.endTime,
        lat: cluster.meanLat,
        lng: cluster.meanLng,
        fixes: cluster.count,
      );
      if (stepGap <= _gapSeconds) {
        _trip = _TripAcc(cluster.endTime, cluster.meanLat, cluster.meanLng)
          ..addPoint(seconds, lat, lng);
      }
    } else {
      // Passing cluster (< minStayDuration).
      if (_trip == null) {
        if (stepGap <= _gapSeconds) {
          _trip = _TripAcc(
            cluster.startTime,
            cluster.anchorLat,
            cluster.anchorLng,
          );
          if (cluster.count > 1) {
            _trip!.addPoint(cluster.endTime, cluster.lastLat, cluster.lastLng);
          }
          _trip!.addPoint(seconds, lat, lng);
        } else {
          // Isolated visit before a long recording gap — keep it visible.
          _emitStay(
            startTime: cluster.startTime,
            endTime: cluster.endTime,
            lat: cluster.meanLat,
            lng: cluster.meanLng,
            fixes: cluster.count,
          );
        }
      } else {
        final gapIntoCluster = (cluster.startTime - _trip!.endTime).abs();
        if (gapIntoCluster <= _gapSeconds) {
          _trip!.addPoint(
            cluster.startTime,
            cluster.anchorLat,
            cluster.anchorLng,
          );
          if (cluster.count > 1) {
            _trip!.addPoint(cluster.endTime, cluster.lastLat, cluster.lastLng);
          }
        } else {
          _flushTrip();
        }
        if (stepGap <= _gapSeconds) {
          _trip ??= _TripAcc(cluster.endTime, cluster.lastLat, cluster.lastLng);
          _trip!.addPoint(seconds, lat, lng);
        } else {
          _flushTrip();
        }
      }
    }

    _cluster = _Cluster(seconds, lat, lng);
  }

  /// Finalizes the stream and returns the [TrackTimeline].
  TrackTimeline build() {
    if (_fixes == 0) return TrackTimeline.empty;

    final cluster = _cluster;
    if (cluster != null) {
      final clusterDuration = (cluster.endTime - cluster.startTime).abs();
      if (clusterDuration >= _minStaySeconds) {
        if (_trip != null) {
          _trip!.addPoint(cluster.startTime, cluster.meanLat, cluster.meanLng);
          _flushTrip();
        }
        _emitStay(
          startTime: cluster.startTime,
          endTime: cluster.endTime,
          lat: cluster.meanLat,
          lng: cluster.meanLng,
          fixes: cluster.count,
        );
      } else if (_trip != null) {
        final gapIntoCluster = (cluster.startTime - _trip!.endTime).abs();
        if (gapIntoCluster <= _gapSeconds) {
          _trip!.addPoint(cluster.endTime, cluster.lastLat, cluster.lastLng);
          _flushTrip();
        } else {
          _flushTrip();
          _emitStay(
            startTime: cluster.startTime,
            endTime: cluster.endTime,
            lat: cluster.meanLat,
            lng: cluster.meanLng,
            fixes: cluster.count,
          );
        }
      } else {
        // Every fix stayed at one spot for < minStayDuration (e.g., a single
        // ping): still record that spot so the timeline is not blank.
        _emitStay(
          startTime: cluster.startTime,
          endTime: cluster.endTime,
          lat: cluster.meanLat,
          lng: cluster.meanLng,
          fixes: cluster.count,
        );
      }
    } else {
      _flushTrip();
    }

    return TrackTimeline(
      entries: List.unmodifiable(_entries),
      totalDistanceKm: _totalDistanceKm,
      totalMovingDuration: Duration(seconds: _totalMovingSeconds),
      totalStayDuration: Duration(seconds: _totalStaySeconds),
      stayCount: _stayCount,
      tripCount: _tripCount,
      activeDays: _taipeiDays.length,
    );
  }

  void _emitStay({
    required int startTime,
    required int endTime,
    required double lat,
    required double lng,
    required int fixes,
  }) {
    final start = math.min(startTime, endTime);
    final end = math.max(startTime, endTime);
    // Merge adjacent stays within the same radius when no trip separated them.
    if (_entries.isNotEmpty && _entries.last is TrackStayEntry) {
      final prev = (_entries.last as TrackStayEntry).stay;
      if (_withinRadius(
        prev.latitude,
        prev.longitude,
        lat,
        lng,
        _stayRadiusDeg,
        _stayRadiusDegSq,
      )) {
        final prevStart = prev.startTime.millisecondsSinceEpoch ~/ 1000;
        final prevEnd = prev.endTime.millisecondsSinceEpoch ~/ 1000;
        final mergedStart = math.min(prevStart, start);
        final mergedEnd = math.max(prevEnd, end);
        _totalStaySeconds -= (prevEnd - prevStart);
        _totalStaySeconds += (mergedEnd - mergedStart);
        final totalFixes = prev.fixes + fixes;
        final merged = TrackStay(
          id: prev.id,
          startTime: _instant(mergedStart),
          endTime: _instant(mergedEnd),
          latitude: (prev.latitude * prev.fixes + lat * fixes) / totalFixes,
          longitude: (prev.longitude * prev.fixes + lng * fixes) / totalFixes,
          fixes: totalFixes,
        );
        _entries.removeLast();
        _entries.addLast(TrackStayEntry(merged));
        return;
      }
    }

    _stayCount++;
    _totalStaySeconds += (end - start);
    _pushEntry(
      TrackStayEntry(
        TrackStay(
          id: 'stay-${_nextId++}',
          startTime: _instant(start),
          endTime: _instant(end),
          latitude: lat,
          longitude: lng,
          fixes: fixes,
        ),
      ),
    );
  }

  void _flushTrip() {
    final trip = _trip;
    _trip = null;
    if (trip == null || trip.distanceKm < _minTripDistanceKm) return;

    final start = math.min(trip.startTime, trip.endTime);
    final end = math.max(trip.startTime, trip.endTime);
    final seconds = end - start;
    _tripCount++;
    _totalDistanceKm += trip.distanceKm;
    _totalMovingSeconds += seconds;

    _pushEntry(
      TrackTripEntry(
        TrackTrip(
          id: 'trip-${_nextId++}',
          startTime: _instant(start),
          endTime: _instant(end),
          distanceKm: trip.distanceKm,
          mode: _inferMode(trip.distanceKm, seconds),
          path: _downsample(trip.points, _maxTripVertices),
          bounds: (
            south: trip.south,
            west: trip.west,
            north: trip.north,
            east: trip.east,
          ),
        ),
      ),
    );
  }

  void _pushEntry(TrackTimelineEntry entry) {
    _entries.addLast(entry);
    while (_entries.length > maxEntries) {
      _entries.removeFirst();
    }
  }

  static TrackTravelMode _inferMode(double distanceKm, int seconds) {
    if (seconds <= 0 || distanceKm < 0.05) return TrackTravelMode.walking;
    final speedKmh = distanceKm / (seconds / 3600.0);
    if (speedKmh < 7.5) return TrackTravelMode.walking;
    if (speedKmh < 22.0) return TrackTravelMode.cycling;
    return TrackTravelMode.driving;
  }

  static List<(double, double)> _downsample(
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

  static bool _withinRadius(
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

  static double _distanceKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final dLat = lat2 - lat1;
    final cosLat = math.cos(degToRad((lat1 + lat2) * 0.5));
    final dLng = (lng2 - lng1) * cosLat;
    return math.sqrt(dLat * dLat + dLng * dLng) * kKmPerDegree;
  }

  static const double _scale = 10000;

  static DateTime _instant(int seconds) =>
      DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
}

class _Cluster {
  _Cluster(this.startTime, this.anchorLat, this.anchorLng)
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

class _TripAcc {
  _TripAcc(this.startTime, double lat, double lng)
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
    distanceKm += TrackTimelineBuilder._distanceKm(
      _lastLat,
      _lastLng,
      lat,
      lng,
    );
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
