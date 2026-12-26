/// The on-device track file behind the movement-track layer: one window of it
/// for the map, or all of it for an export.
library;

import 'dart:io';

import 'package:dpip/core/geo/track/location_track.dart';
import 'package:dpip/core/geo/track/track_csv.dart';
import 'package:dpip/core/geo/track/track_digest.dart';
import 'package:dpip/core/geo/track/track_timeline.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/map/presentation/location_track/location_track_state.dart';

/// Summarises the fixes at or after `from` — [TrackDigest.read] in the app; a
/// test can hand in one that does not spawn an isolate.
typedef TrackDigestReader = Future<TrackDigest> Function(
  LocationTrack track,
  DateTime from,
);

/// A stretch of the history; [to] is null for "until the newest fix".
typedef TrackWindow = ({DateTime from, DateTime? to});

/// Opens the track file on first use and reads from it.
class LocationTrackReader {
  LocationTrackReader({
    required this._open,
    required this._digest,
    required this._now,
  });

  final Future<LocationTrack?> Function() _open;

  /// Null in the app, which reads the digest and the timeline in one pass.
  final TrackDigestReader? _digest;

  /// Calibrated now.
  final DateTime Function() _now;

  LocationTrack? _track;
  Future<LocationTrack?>? _opening;

  /// The open track, opening it on first use. Two loads that both find it
  /// closed share one open rather than leaving a second connection behind.
  /// Absent is not cached: the file appears the first time the native side
  /// records a fix, and the next load should find it.
  Future<LocationTrack?> ensureOpen() async {
    final open = _track;
    if (open != null) return open;
    final opening = _opening ??= _open();
    try {
      return _track = await opening;
    } finally {
      _opening = null;
    }
  }

  /// Closes the file.
  ///
  /// The connection is the pool's isolate; there is no reason to keep it
  /// while nobody is looking at the track. An open still in flight would
  /// land after this and leave one behind, so it is waited out first.
  Future<void> close() async {
    await _opening;
    final track = _track;
    _track = null;
    await track?.close();
  }

  /// What [range] covers now — or all of [day], when one is picked.
  ///
  /// The window is compared in the units the file is stamped in: the
  /// native writers stamp each fix with the device clock, so the calibrated
  /// start (and end, for a specific historical day) is moved by the
  /// device's known offset before it is compared.
  TrackWindow windowOf(TrackRange range, DateTime? day) {
    final DateTime from;
    final DateTime? to;
    if (day != null) {
      final start = taipeiDayStartUtc(day);
      from = start.subtract(AppTime.calibratedTimeOffset);
      to = start
          .add(const Duration(days: 1))
          .subtract(AppTime.calibratedTimeOffset);
    } else {
      from = trackRangeStart(
        range,
        _now(),
      ).subtract(AppTime.calibratedTimeOffset);
      to = null;
    }
    return (from: from, to: to);
  }

  /// Reads one window of [track] for the map and the timeline; null when
  /// [isCurrent] turned false on the way, and nobody wants the answer.
  Future<({TrackDigest digest, TrackTimeline timeline})?> read(
    LocationTrack track,
    TrackWindow window, {
    required bool Function() isCurrent,
  }) async {
    final (:from, :to) = window;
    final readDigest = _digest;
    if (readDigest != null) {
      final digest = await readDigest(track, from);
      if (!isCurrent()) return null;
      final builder = TrackTimelineBuilder();
      LocationTrack.scan(track.path, from, builder.add, to: to);
      return (digest: digest, timeline: builder.build());
    }
    return TrackTimeline.readWithDigest(track, from, to: to);
  }

  /// Writes the whole history into a `.csv.gz` file inside [directory], on a
  /// background isolate; null when nothing is recorded.
  Future<({String path, int count})?> exportTo(Directory directory) async {
    final track = await ensureOpen();
    if (track == null) return null;
    final wall = AppTime.taipei(_now());
    final stamp =
        '${wall.year.toString().padLeft(4, '0')}'
        '${wall.month.toString().padLeft(2, '0')}'
        '${wall.day.toString().padLeft(2, '0')}';
    final outputPath = '${directory.path}/dpip-track-$stamp.csv.gz';
    final count = await exportTrackCsvGz(
      dbPath: track.path,
      outputPath: outputPath,
    );
    if (count == 0) {
      try {
        File(outputPath).deleteSync();
      } catch (_) {}
      return null;
    }
    return (path: outputPath, count: count);
  }
}
