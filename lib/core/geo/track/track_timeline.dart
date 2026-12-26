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
import 'package:dpip/core/geo/track/track_segments.dart';
import 'package:dpip/core/geo/track/track_timeline_entry.dart';
import 'package:dpip/core/logging/log.dart';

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

  TrackCluster? _cluster;
  TrackTripAccumulator? _trip;

  /// Adds one fix in the native store's units (Unix seconds, lat/lng × 1e4).
  void add(int seconds, int latE4, int lngE4) {
    _fixes++;
    // Taipei calendar day index (UTC+8, no DST).
    _taipeiDays.add((seconds + 8 * 3600) ~/ 86400);

    final lat = latE4 / _scale;
    final lng = lngE4 / _scale;

    final cluster = _cluster;
    if (cluster == null) {
      _cluster = TrackCluster(seconds, lat, lng);
      return;
    }

    if (withinRadius(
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
      _closeStay(cluster, seconds, lat, lng, stepGap);
    } else {
      _closePassing(cluster, seconds, lat, lng, stepGap);
    }

    _cluster = TrackCluster(seconds, lat, lng);
  }

  /// The device left [cluster] after lingering there: a stay, and a new trip
  /// to the next fix unless [stepGap] seconds is too long to join them.
  void _closeStay(
    TrackCluster cluster,
    int seconds,
    double lat,
    double lng,
    int stepGap,
  ) {
    // Finalize any trip leading into this stay.
    if (_trip != null) {
      _trip!.addPoint(cluster.startTime, cluster.meanLat, cluster.meanLng);
      _flushTrip();
    }
    _emitStay(cluster);
    if (stepGap <= _gapSeconds) {
      _trip = TrackTripAccumulator(
        cluster.endTime,
        cluster.meanLat,
        cluster.meanLng,
      )..addPoint(seconds, lat, lng);
    }
  }

  /// The device left [cluster] before `minStayDuration`: a point on the way,
  /// joined to the trip before and after it where no recording gap is between.
  void _closePassing(
    TrackCluster cluster,
    int seconds,
    double lat,
    double lng,
    int stepGap,
  ) {
    if (_trip == null) {
      if (stepGap <= _gapSeconds) {
        _trip = TrackTripAccumulator(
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
        _emitStay(cluster);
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
        _trip ??= TrackTripAccumulator(
          cluster.endTime,
          cluster.lastLat,
          cluster.lastLng,
        );
        _trip!.addPoint(seconds, lat, lng);
      } else {
        _flushTrip();
      }
    }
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
        _emitStay(cluster);
      } else if (_trip != null) {
        final gapIntoCluster = (cluster.startTime - _trip!.endTime).abs();
        if (gapIntoCluster <= _gapSeconds) {
          _trip!.addPoint(cluster.endTime, cluster.lastLat, cluster.lastLng);
          _flushTrip();
        } else {
          _flushTrip();
          _emitStay(cluster);
        }
      } else {
        // Every fix stayed at one spot for < minStayDuration (e.g., a single
        // ping): still record that spot so the timeline is not blank.
        _emitStay(cluster);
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

  void _emitStay(TrackCluster cluster) {
    final lat = cluster.meanLat;
    final lng = cluster.meanLng;
    final fixes = cluster.count;
    final start = math.min(cluster.startTime, cluster.endTime);
    final end = math.max(cluster.startTime, cluster.endTime);
    // Merge adjacent stays within the same radius when no trip separated them.
    if (_entries.isNotEmpty && _entries.last is TrackStayEntry) {
      final prev = (_entries.last as TrackStayEntry).stay;
      if (withinRadius(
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
          mode: inferTravelMode(trip.distanceKm, seconds),
          path: downsamplePath(trip.points, _maxTripVertices),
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

  static const double _scale = 10000;

  static DateTime _instant(int seconds) =>
      DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
}
