/// The device's own movement history, drawn on the map.
///
/// A sheet layer, like the mesh nodes: no frames, no raster timeline, and
/// nothing fetched — it reads the file the native background-location path
/// writes (`LocationTrackStore` on both platforms) and draws it with a
/// Google-Maps-Timeline-style cased route, stay pins, and selection focus.
/// The sheet carries the day navigator, time range, chronological timeline,
/// storage summary, and the one statement this layer must never bury: the
/// history exists only on this phone.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/geo/geo_math.dart';
import 'package:dpip/core/geo/town/town_boundaries.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/geo/track/location_track.dart';
import 'package:dpip/core/geo/track/track_csv.dart';
import 'package:dpip/core/geo/track/track_digest.dart';
import 'package:dpip/core/geo/track/track_timeline.dart';
import 'package:dpip/core/geo/track/track_timeline_entry.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/platform/background/background_location.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/map/presentation/location_track/location_track_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/camera/camera_fit.dart';
import 'package:dpip/shared/map/layers/map_layer.dart';
import 'package:dpip/shared/widgets/day_header.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

/// The windows the sheet offers. [week] is the default: long enough to show a
/// routine, short enough to decode in a blink on any phone.
enum TrackRange { today, week, month, all }

/// Result of importing and merging a `.csv.gz` (or `.csv`) track file.
sealed class TrackImportOutcome {
  const TrackImportOutcome();
}

final class TrackImportMerged extends TrackImportOutcome {
  const TrackImportMerged({required this.added, required this.total});

  final int added;
  final int total;
}

final class TrackImportEmpty extends TrackImportOutcome {
  const TrackImportEmpty();
}

final class TrackImportFailed extends TrackImportOutcome {
  const TrackImportFailed();
}

/// The instant [range] starts at, given the calibrated [now].
///
/// [TrackRange.today] is the Taipei calendar day — the same fixed +8 wall clock
/// every other date in the app is read in — and [TrackRange.all] is the epoch,
/// which is older than any fix.
DateTime trackRangeStart(TrackRange range, DateTime now) => switch (range) {
  TrackRange.today => _taipeiMidnight(now),
  TrackRange.week => now.toUtc().subtract(const Duration(days: 7)),
  TrackRange.month => now.toUtc().subtract(const Duration(days: 30)),
  TrackRange.all => DateTime.utc(1970),
};

DateTime _taipeiMidnight(DateTime now) {
  final wall = AppTime.taipei(now);
  return _taipeiDayStartUtc(DateTime(wall.year, wall.month, wall.day));
}

/// UTC instant of 00:00 Taipei time on the calendar date [day].
DateTime _taipeiDayStartUtc(DateTime day) => DateTime.utc(
  day.year,
  day.month,
  day.day,
).subtract(const Duration(hours: 8));

/// What the sheet shows: whether anything has ever been recorded, what is
/// stored, the map digest, and the segmented chronological timeline.
@immutable
class LocationTrackSnapshot {
  const LocationTrackSnapshot({
    required this.recorded,
    required this.range,
    this.selectedDay,
    this.fixes = 0,
    this.bytes = 0,
    this.oldest,
    this.digest = TrackDigest.empty,
    this.timeline = TrackTimeline.empty,
  });

  /// False on a fresh install, on a device that never allowed background
  /// location, and right after a clear — the sheet's empty state.
  final bool recorded;

  /// The window [digest] covers when [selectedDay] is null.
  final TrackRange range;

  /// Non-null when viewing a specific historical Taipei calendar day.
  final DateTime? selectedDay;

  /// Every fix in the file, whatever the window.
  final int fixes;

  /// The file's size on disk.
  final int bytes;

  /// The oldest fix still in the file.
  final DateTime? oldest;

  /// The selected window, thinned for drawing.
  final TrackDigest digest;

  /// Stays and trips segmented from the selected window.
  final TrackTimeline timeline;
}

/// Summarises the fixes at or after `from` — [TrackDigest.read] in the app; a
/// test can hand in one that does not spawn an isolate.
typedef TrackDigestReader = Future<TrackDigest> Function(
  LocationTrack track,
  DateTime from,
);

class LocationTrackMapLayer with MapLayerDefaults implements MapLayer {
  LocationTrackMapLayer(
    this._backgroundLocation, {
    Future<LocationTrack?> Function()? open,
    TrackDigestReader? digest,
    DateTime Function()? now,
    this._townDirectory,
    Future<TownBoundaries>? townBoundaries,
  }) : _open = open ?? LocationTrack.open,
       _customDigest = digest,
       _now = now ?? (() => AppTime.utc) {
    if (townBoundaries != null) {
      unawaited(
        townBoundaries.then(
          (value) => _townBoundaries = value,
          onError: (Object error, StackTrace stackTrace) {
            Log.handle(error, stackTrace, 'location track town boundaries');
          },
        ),
      );
    }
  }

  final BackgroundLocationService _backgroundLocation;
  final Future<LocationTrack?> Function() _open;
  final TrackDigestReader? _customDigest;
  final TownDirectory? _townDirectory;
  TownBoundaries? _townBoundaries;

  /// Calibrated now — [AppTime.utc] in the app, a fixed instant in a test so
  /// "today" does not depend on when the suite runs.
  final DateTime Function() _now;

  /// Wire id. Also what the picker groups by (see `categoryOf`).
  static const String layerId = 'location-track';

  static const String _sourceId = 'location-track-src';
  static const String _casingId = 'location-track-casing';
  static const String _lineId = 'location-track-line';
  static const String _dotId = 'location-track-dot';
  static const String _stayId = 'location-track-stay';
  static const String _selectedLineCasingId = 'location-track-selected-casing';
  static const String _selectedLineId = 'location-track-selected-line';
  static const String _selectedStayHaloId = 'location-track-selected-stay-halo';
  static const String _selectedStayId = 'location-track-selected-stay';
  static const String _latestHaloId = 'location-track-latest-halo';
  static const String _latestId = 'location-track-latest';

  /// How many shades the age ramp is cut into.
  ///
  /// Strokes are grouped into this many features rather than one feature each:
  /// a stroke's coordinates are about 40 bytes of GeoJSON, a feature wrapper
  /// around them another 80, so grouping cuts the upload to roughly a third.
  /// Eight steps of a ramp that already fades by opacity are not visibly
  /// different from a continuous one.
  static const int _shades = 8;

  // Colours are getters, not `static const`: the colour-vision transform is not
  // a compile-time constant. The legend converts the same hexes, so the key
  // names the line it points at under every correction.

  /// Classic Timeline route blue — crisp against both light and dark neutral
  /// base maps and cleanly distinct from warning reds/ambers.
  static const Color _newRawColor = Color(0xFF1A73E8);
  static const Color _oldRawColor = Color(0xFF7BAAF7);

  static String get _newColor => '#1A73E8'.vision;
  static String get _oldColor => '#7BAAF7'.vision;
  static String get _highlightColor => '#0B57D0'.vision;
  static String get _strokeColor => '#FFFFFF'.vision;

  static const double _oldOpacity = 0.45;
  static const double _newOpacity = 0.96;

  /// The time range picked in the sheet (when [selectedDay] is null).
  final ValueNotifier<TrackRange> range = ValueNotifier(TrackRange.week);

  /// A specific historical Taipei calendar day, or null when using [range].
  final ValueNotifier<DateTime?> selectedDay = ValueNotifier(null);

  /// Currently focused stay/trip id from the timeline list or map tap.
  final ValueNotifier<String?> selectedEntryId = ValueNotifier(null);

  /// The latest load, or null before the first one finishes.
  final ValueNotifier<LocationTrackSnapshot?> snapshot = ValueNotifier(null);

  /// A load or a clear is running. The map keeps showing the previous drawing
  /// until the new one is ready, so this is what the sheet shows instead.
  final ValueNotifier<bool> busy = ValueNotifier(false);

  MapLibreMapController? _controller;
  LocationTrack? _track;
  bool _added = false;
  bool _surfaceVisible = true;

  /// Bumped by every load and by [clear]; a load that finds it moved on drops
  /// its result instead of drawing over a newer one.
  int _generation = 0;

  /// What the last load read, to skip a foreground refresh that would only
  /// redraw the same thing.
  Object? _loadedSignature;

  /// Serial lane for the map writes — a range change landing while a refresh
  /// is drawing must not interleave two `setGeoJsonSource` calls.
  Future<void> _ops = Future<void>.value();

  /// The camera is fitted once per activation, not on every refresh: a fix
  /// arriving while the user is looking at their own street must not throw the
  /// map back out to the whole track.
  bool _framed = false;
  bool _wantFrame = false;
  Size? _frameViewport;
  double _frameTopInset = 0;
  double _frameBottomInset = 0;

  /// Calibrated current UTC time, exposed so the sheet formats "Today" and
  /// day-stepping against the same clock the layer queries with.
  DateTime get currentUtc => _now();

  /// Current Taipei calendar day.
  DateTime get todayTaipei => taipeiCalendarDay(_now());

  /// The Taipei calendar day shown by the day navigator.
  DateTime get activeDay => selectedDay.value ?? todayTaipei;

  /// Whether the layer is currently showing a single calendar day.
  bool get isSingleDay =>
      selectedDay.value != null || range.value == TrackRange.today;

  /// Resolves a coordinate to an offline Taiwan administrative name
  /// (e.g. `臺北市 大安區`), or null when outside Taiwan or unavailable.
  String? resolvePlaceName(double latitude, double longitude) {
    final directory = _townDirectory;
    if (directory == null) return null;
    final boundaries = _townBoundaries;
    if (boundaries != null) {
      final code = boundaries.codeAt(latitude, longitude);
      final exact = directory.byCode(code);
      if (exact != null) return exact.fullName;
    }
    return directory.nearest(latitude, longitude)?.fullName;
  }

  @override
  String get id => layerId;

  @override
  IconData get icon => Icons.route_outlined;

  @override
  String label(BuildContext context) =>
      AppLocalizations.of(context).mapLayerLocationTrack;

  @override
  String? subtitle(BuildContext context) =>
      AppLocalizations.of(context).mapLayerLocationTrackSubtitle;

  @override
  bool get usesTimeline => false;

  /// How much of the map the sheet covers at rest. The sheet measures it —
  /// see [LocationTrackSheet] — and writes it back here for the scaffold's
  /// framing.
  double peekExtent = LocationTrackSheet.fallbackPeekExtent;

  @override
  double get bottomChromeFraction => peekExtent;

  @override
  Future<void> render(MapLibreMapController controller) async {
    _controller = controller;
    // Mounted with whatever was read last, so coming back to the layer — or a
    // theme change rebuilding the style — shows the track at once instead of
    // an empty map while the file is read again.
    await _enqueue(() => _mount(controller));
    // Not awaited. `render` runs on the scaffold's serial lane, and reading a
    // long history can take seconds on a slow phone: a layer switch or a
    // base-map toggle queued behind it would wait that long. The read draws
    // through this layer's own lane when it lands; after a style rebuild it
    // finds the file unchanged and reads nothing.
    unawaited(_load(frame: !_framed, onlyIfChanged: true));
  }

  /// The most recent load, finished or not — for a test to wait on.
  @visibleForTesting
  Future<void> get pending => _pending;
  Future<void> _pending = Future<void>.value();

  /// Picks another preset window and fits the camera to it — a deliberate
  /// choice of what to look at, unlike a background refresh.
  Future<void> selectRange(TrackRange next) async {
    if (selectedDay.value == null && range.value == next) return;
    selectedDay.value = null;
    selectedEntryId.value = null;
    range.value = next;
    await _load(frame: true);
  }

  /// Picks one specific Taipei calendar day (like Google Maps Timeline's
  /// day picker) and fits the camera to it.
  Future<void> selectDay(DateTime day) async {
    final normalized = DateTime(day.year, day.month, day.day);
    final today = todayTaipei;
    if (normalized.isAfter(today)) return;
    if (normalized == today) {
      await selectRange(TrackRange.today);
      return;
    }
    if (selectedDay.value == normalized) return;
    selectedDay.value = normalized;
    selectedEntryId.value = null;
    range.value = TrackRange.today;
    await _load(frame: true);
  }

  /// Steps the day navigator backward (`-1`) or forward (`+1`).
  Future<void> stepDay(int delta) async {
    final base = isSingleDay ? activeDay : todayTaipei;
    final target = DateTime(base.year, base.month, base.day + delta);
    if (target.isAfter(todayTaipei)) return;
    await selectDay(target);
  }

  /// Focuses or unfocuses a stay or trip from the timeline list, highlighting
  /// it on the map and animating the camera to frame it cleanly above the sheet.
  void selectEntry(TrackTimelineEntry? entry) {
    final nextId = entry == null || selectedEntryId.value == entry.id
        ? null
        : entry.id;
    selectedEntryId.value = nextId;
    final current = snapshot.value;
    final controller = _controller;
    if (controller != null && current != null) {
      unawaited(
        _enqueue(
          () => _draw(
            controller,
            current.digest,
            timeline: current.timeline,
            selectedId: nextId,
          ),
        ),
      );
    }
    if (nextId == null) {
      _frame();
      return;
    }
    switch (entry!) {
      case TrackStayEntry(:final stay):
        // Frame a ~350 m box around the stay so it lands centered in the
        // visible map band above the bottom sheet.
        const pad = 0.0018;
        _frameBounds((
          south: stay.latitude - pad,
          west: stay.longitude - pad,
          north: stay.latitude + pad,
          east: stay.longitude + pad,
        ), maxZoom: 15.5);
      case TrackTripEntry(:final trip):
        _frameBounds(trip.bounds, maxZoom: 15.5);
    }
  }

  /// Re-frames the camera to the whole active window and clears any selection.
  void recenter() {
    if (selectedEntryId.value != null) {
      selectEntry(null);
    } else {
      _frame();
    }
  }

  @override
  Future<void> onMapTap(LatLng latLng, MapLibreMapController controller) async {
    final stays = snapshot.value?.timeline.stays;
    if (stays == null || stays.isEmpty) return;
    final zoom = controller.cameraPosition?.zoom ?? 12.0;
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
    if (best == null) {
      if (selectedEntryId.value != null) {
        selectEntry(null);
      }
      return;
    }
    selectEntry(TrackStayEntry(best));
  }

  /// Re-reads the file when something in it may have changed: new fixes
  /// recorded while the app was in the background, or the day rolling over
  /// under "today". A refresh that would read the same thing reads nothing.
  Future<void> refresh() => _load(frame: false, onlyIfChanged: true);

  /// Deletes the whole history (after the sheet's confirmation), redraws, and
  /// answers whether the file really is empty now.
  ///
  /// Through [BackgroundLocationService.clearTrack], never a file delete from
  /// here: the native recorder holds the database open, and only it can empty
  /// the file without leaving an unlinked inode it keeps writing into. That
  /// call logs a failure rather than throwing, so the answer comes from
  /// re-reading the file — "cleared" is said only when it is true.
  Future<bool> clearTrack() async {
    busy.value = true;
    try {
      await _backgroundLocation.clearTrack();
    } finally {
      _loadedSignature = null;
      selectedDay.value = null;
      selectedEntryId.value = null;
      await _load(frame: false);
    }
    return !(snapshot.value?.recorded ?? false);
  }

  /// Exports the entire on-device history into a `.csv.gz` file inside
  /// [directory] on a background isolate.
  ///
  /// Returns `(path, count)` when at least one fix was written, or null when
  /// nothing is recorded or the export fails.
  Future<({String path, int count})?> exportTrackCsvGzTo(
    Directory directory,
  ) async {
    busy.value = true;
    try {
      final track = await _ensureTrack();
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
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'location track export csv.gz');
      return null;
    } finally {
      busy.value = false;
    }
  }

  /// Opens the platform document picker for selecting a `.csv.gz` or `.csv`
  /// track file to merge.
  Future<String?> pickTrackFile() => _backgroundLocation.pickTrackFile();

  /// Parses [inputPath] (`.csv.gz` or `.csv`) off the UI isolate, merges it
  /// into the native `LocationTrackStore`, and reloads the map + timeline.
  Future<TrackImportOutcome> importTrackFile(String inputPath) async {
    busy.value = true;
    Directory? tempDir;
    try {
      tempDir = await Directory.systemTemp.createTemp('dpip-track-merge-');
      final batchPath = '${tempDir.path}/batch.bin';
      final parsed = await prepareTrackMergeBatch(
        inputPath: inputPath,
        batchOutputPath: batchPath,
      );
      if (parsed == 0) return const TrackImportEmpty();

      final merged = await _backgroundLocation.mergeTrack(batchPath);
      if (merged == null) return const TrackImportFailed();

      _loadedSignature = null;
      selectedEntryId.value = null;
      await _load(frame: true);
      return TrackImportMerged(added: merged.added, total: merged.total);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'location track import csv.gz');
      return const TrackImportFailed();
    } finally {
      busy.value = false;
      if (tempDir != null) {
        try {
          await tempDir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  /// The map band the sheet leaves visible, for the camera fit. The sheet
  /// measures it, because only the sheet knows how much it covers.
  void rememberFrameMetrics({
    required Size viewport,
    required double topInset,
    required double bottomInset,
  }) {
    _frameViewport = viewport;
    _frameTopInset = topInset;
    _frameBottomInset = bottomInset;
    if (_wantFrame) _frame();
  }

  Future<void> _load({required bool frame, bool onlyIfChanged = false}) =>
      _pending = _read(frame: frame, onlyIfChanged: onlyIfChanged);

  Future<void> _read({required bool frame, required bool onlyIfChanged}) async {
    final generation = ++_generation;
    busy.value = true;
    try {
      final track = await _ensureTrack();
      if (generation != _generation) return;
      final current = range.value;
      final day = selectedDay.value;
      if (track == null) {
        _loadedSignature = null;
        await _publish(
          LocationTrackSnapshot(
            recorded: false,
            range: current,
            selectedDay: day,
          ),
          generation,
        );
        return;
      }
      final stats = await track.stats();
      if (generation != _generation) return;
      // The window is compared in the units the file is stamped in: the
      // native writers stamp each fix with the device clock, so the calibrated
      // start (and end, for a specific historical day) is moved by the
      // device's known offset before it is compared.
      final DateTime from;
      final DateTime? to;
      if (day != null) {
        final start = _taipeiDayStartUtc(day);
        from = start.subtract(AppTime.calibratedTimeOffset);
        to = start
            .add(const Duration(days: 1))
            .subtract(AppTime.calibratedTimeOffset);
      } else {
        from = trackRangeStart(
          current,
          _now(),
        ).subtract(AppTime.calibratedTimeOffset);
        to = null;
      }
      final signature = (
        current,
        day,
        stats.fixes,
        stats.bytes,
        stats.oldest,
        // An hour's resolution: a rolling window that moved by minutes is not
        // worth re-reading a year of history for.
        from.millisecondsSinceEpoch ~/ Duration.millisecondsPerHour,
      );
      if (onlyIfChanged && signature == _loadedSignature) return;
      if (stats.fixes == 0) {
        _loadedSignature = signature;
        await _publish(
          LocationTrackSnapshot(
            recorded: false,
            range: current,
            selectedDay: day,
          ),
          generation,
        );
        return;
      }

      final TrackDigest digest;
      final TrackTimeline timeline;
      final customDigest = _customDigest;
      if (customDigest != null) {
        digest = await customDigest(track, from);
        if (generation != _generation) return;
        final builder = TrackTimelineBuilder();
        LocationTrack.scan(track.path, from, builder.add, to: to);
        timeline = builder.build();
      } else {
        final window = await TrackTimeline.readWithDigest(track, from, to: to);
        digest = window.digest;
        timeline = window.timeline;
      }
      if (generation != _generation) return;
      _loadedSignature = signature;
      // Clear stale selection if the entry no longer exists in the new window.
      if (timeline.byId(selectedEntryId.value) == null) {
        selectedEntryId.value = null;
      }
      await _publish(
        LocationTrackSnapshot(
          recorded: true,
          range: current,
          selectedDay: day,
          fixes: stats.fixes,
          bytes: stats.bytes,
          oldest: stats.oldest,
          digest: digest,
          timeline: timeline,
        ),
        generation,
      );
      if (frame && !digest.isEmpty) {
        _framed = true;
        _wantFrame = true;
        _frame();
      }
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'location track layer load');
    } finally {
      if (generation == _generation) busy.value = false;
    }
  }

  /// The open track, opening it on first use. Two loads that both find it
  /// closed share one open rather than leaving a second connection behind.
  /// Absent is not cached: the file appears the first time the native side
  /// records a fix, and the next load should find it.
  Future<LocationTrack?> _ensureTrack() async {
    final open = _track;
    if (open != null) return open;
    final opening = _opening ??= _open();
    try {
      return _track = await opening;
    } finally {
      _opening = null;
    }
  }

  Future<LocationTrack?>? _opening;

  Future<void> _publish(LocationTrackSnapshot next, int generation) async {
    // A clear (or a newer load) that lands between the caller's generation
    // check and this call must not leave a draw behind on a cleared map.
    if (generation != _generation) return;
    snapshot.value = next;
    final controller = _controller;
    if (controller == null) return;
    await _enqueue(
      () => _draw(
        controller,
        next.digest,
        timeline: next.timeline,
        selectedId: selectedEntryId.value,
      ),
    );
  }

  Future<void> _mount(MapLibreMapController controller) async {
    await _removeFromMap(controller);
    final current = snapshot.value;
    await controller.addSource(
      _sourceId,
      GeojsonSourceProperties(
        data: trackGeoJson(
          current?.digest,
          timeline: current?.timeline,
          selectedEntryId: selectedEntryId.value,
        ),
      ),
    );
    // Crisp white casing under the route — the visual signature that makes
    // Google Maps Timeline strokes read cleanly over grey road lines.
    await controller.addLineLayer(
      _sourceId,
      _casingId,
      LineLayerProperties(
        lineColor: _strokeColor,
        lineOpacity: _ramp(0.35, 0.85),
        lineWidth: const [
          Expressions.interpolate,
          ['linear'],
          [Expressions.zoom],
          6,
          4.5,
          12,
          6.5,
          16,
          8.5,
        ],
        lineCap: 'round',
        lineJoin: 'round',
        lineSortKey: [Expressions.get, 'r'],
      ),
      filter: _kindIs('line'),
      enableInteraction: false,
    );
    await controller.addLineLayer(
      _sourceId,
      _lineId,
      LineLayerProperties(
        lineColor: _ramp(_oldColor, _newColor),
        lineOpacity: _ramp(_oldOpacity, _newOpacity),
        lineWidth: const [
          Expressions.interpolate,
          ['linear'],
          [Expressions.zoom],
          6,
          2.4,
          12,
          4.0,
          16,
          5.6,
        ],
        lineCap: 'round',
        lineJoin: 'round',
        // Newer strokes on top, so today's route is never hidden under the
        // faded one from last month that runs along the same street.
        lineSortKey: [Expressions.get, 'r'],
      ),
      filter: _kindIs('line'),
      enableInteraction: false,
    );
    await controller.addCircleLayer(
      _sourceId,
      _dotId,
      CircleLayerProperties(
        circleRadius: 3.5,
        circleColor: _ramp(_oldColor, _newColor),
        circleOpacity: _ramp(_oldOpacity, _newOpacity),
        circleStrokeColor: _strokeColor,
        circleStrokeWidth: 1.2,
      ),
      filter: _kindIs('dot'),
      enableInteraction: false,
    );
    // Stay pins: white-filled circles ringed in route blue, matching Google
    // Maps Timeline's visited-place markers.
    await controller.addCircleLayer(
      _sourceId,
      _stayId,
      CircleLayerProperties(
        circleRadius: const [
          Expressions.interpolate,
          ['linear'],
          [Expressions.zoom],
          6,
          4.0,
          12,
          5.5,
          16,
          7.0,
        ],
        circleColor: _strokeColor,
        circleStrokeColor: _newColor,
        circleStrokeWidth: 2.5,
      ),
      filter: _kindIs('stay'),
      enableInteraction: false,
    );
    // Selected trip highlight (drawn above the base route and stay pins).
    await controller.addLineLayer(
      _sourceId,
      _selectedLineCasingId,
      LineLayerProperties(
        lineColor: _strokeColor,
        lineOpacity: 0.95,
        lineWidth: const [
          Expressions.interpolate,
          ['linear'],
          [Expressions.zoom],
          6,
          7.5,
          12,
          9.5,
          16,
          12.0,
        ],
        lineCap: 'round',
        lineJoin: 'round',
      ),
      filter: _kindIs('selected-trip'),
      enableInteraction: false,
    );
    await controller.addLineLayer(
      _sourceId,
      _selectedLineId,
      LineLayerProperties(
        lineColor: _highlightColor,
        lineOpacity: 1.0,
        lineWidth: const [
          Expressions.interpolate,
          ['linear'],
          [Expressions.zoom],
          6,
          4.2,
          12,
          6.0,
          16,
          8.0,
        ],
        lineCap: 'round',
        lineJoin: 'round',
      ),
      filter: _kindIs('selected-trip'),
      enableInteraction: false,
    );
    // Selected stay focus halo + emphasized pin.
    await controller.addCircleLayer(
      _sourceId,
      _selectedStayHaloId,
      CircleLayerProperties(
        circleRadius: 16.0,
        circleColor: _newColor,
        circleOpacity: 0.24,
      ),
      filter: _kindIs('selected-stay'),
      enableInteraction: false,
    );
    await controller.addCircleLayer(
      _sourceId,
      _selectedStayId,
      CircleLayerProperties(
        circleRadius: 8.5,
        circleColor: _highlightColor,
        circleStrokeColor: _strokeColor,
        circleStrokeWidth: 3.0,
      ),
      filter: _kindIs('selected-stay'),
      enableInteraction: false,
    );
    // Latest position: Google Maps blue dot with soft halo.
    await controller.addCircleLayer(
      _sourceId,
      _latestHaloId,
      CircleLayerProperties(
        circleRadius: 13.0,
        circleColor: _newColor,
        circleOpacity: 0.2,
      ),
      filter: _kindIs('latest'),
      enableInteraction: false,
    );
    await controller.addCircleLayer(
      _sourceId,
      _latestId,
      CircleLayerProperties(
        circleRadius: 7.0,
        circleColor: _newColor,
        circleStrokeColor: _strokeColor,
        circleStrokeWidth: 2.5,
      ),
      filter: _kindIs('latest'),
      enableInteraction: false,
    );
    _added = true;
  }

  Future<void> _draw(
    MapLibreMapController controller,
    TrackDigest digest, {
    TrackTimeline? timeline,
    String? selectedId,
  }) async {
    if (!_added || !identical(controller, _controller)) return;
    try {
      await controller.setGeoJsonSource(
        _sourceId,
        trackGeoJson(digest, timeline: timeline, selectedEntryId: selectedId),
      );
    } catch (error, stackTrace) {
      // The style can reload underneath us; the next render re-adds.
      Log.handle(error, stackTrace, 'location track draw');
    }
  }

  /// Fits the camera to the window's fixes, once the sheet has said how much
  /// of the map it covers.
  void _frame() {
    final bounds = snapshot.value?.digest.bounds;
    if (bounds == null) return;
    _frameBounds(bounds, maxZoom: 15);
  }

  void _frameBounds(TrackBounds bounds, {required double maxZoom}) {
    final controller = _controller;
    final viewport = _frameViewport;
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
      topInset: _frameTopInset,
      bottomInset: _frameBottomInset,
      minZoom: mapMinZoom,
      // A track that never left one block would otherwise fit to street level
      // and look like a map with nothing on it.
      maxZoom: maxZoom,
    );
    if (fit == null) return;
    _wantFrame = false;
    unawaited(
      controller
          .animateCamera(CameraUpdate.newLatLngZoom(fit.target, fit.zoom))
          .catchError((Object error, StackTrace stackTrace) {
            Log.handle(error, stackTrace, 'location track camera fit');
            return null;
          }),
    );
  }

  @override
  void onSurfaceVisibility(bool visible) {
    final returned = visible && !_surfaceVisible;
    _surfaceVisible = visible;
    // Back from the background (or another tab): the native side may have
    // recorded fixes in the meantime.
    if (returned && _controller != null) unawaited(refresh());
  }

  @override
  Widget buildSheet(BuildContext context) => LocationTrackSheet(layer: this);

  @override
  Widget buildLegend(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MapLegendCard(
      child: SymbolLegend(
        items: [
          SymbolLegendItem(
            swatch: LineSwatch(
              color: _newRawColor.vision,
              width: 3.2,
              opacity: _newOpacity,
              casingColor: Colors.white.vision,
              casingWidth: 5.2,
              casingOpacity: 0.85,
            ),
            label: l10n.locationTrackLegendNewer,
          ),
          SymbolLegendItem(
            swatch: LineSwatch(
              color: _oldRawColor.vision,
              width: 3.0,
              opacity: _oldOpacity,
              casingColor: Colors.white.vision,
              casingWidth: 5.0,
              casingOpacity: 0.45,
            ),
            label: l10n.locationTrackLegendOlder,
          ),
          SymbolLegendItem(
            swatch: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: Colors.white.vision,
                shape: BoxShape.circle,
                border: Border.all(color: _newRawColor.vision, width: 2.5),
              ),
            ),
            label: l10n.locationTrackLegendStay,
          ),
          SymbolLegendItem(
            swatch: LegendDot(
              color: _newRawColor.vision,
              size: 12,
              borderWidth: 2,
            ),
            label: l10n.locationTrackLegendLatest,
          ),
        ],
      ),
    );
  }

  @override
  Future<void> clear(MapLibreMapController controller) async {
    _generation++;
    _framed = false;
    _wantFrame = false;
    busy.value = false;
    await _enqueue(() => _removeFromMap(controller));
    _controller = null;
    _loadedSignature = null;
    // The connection is the pool's isolate; there is no reason to keep it
    // while nobody is looking at the track. An open still in flight would
    // land after this and leave one behind, so it is waited out first.
    await _opening;
    final track = _track;
    _track = null;
    await track?.close();
  }

  @override
  void onStyleReset() {
    _added = false;
    _controller = null;
  }

  Future<void> _removeFromMap(MapLibreMapController controller) async {
    if (!_added) return;
    _added = false;
    for (final layerId in [
      _latestId,
      _latestHaloId,
      _selectedStayId,
      _selectedStayHaloId,
      _selectedLineId,
      _selectedLineCasingId,
      _stayId,
      _dotId,
      _lineId,
      _casingId,
    ]) {
      try {
        await controller.removeLayer(layerId);
      } catch (_) {
        // Not present — the style may have been rebuilt under us.
      }
    }
    try {
      await controller.removeSource(_sourceId);
    } catch (_) {
      // Same.
    }
  }

  Future<void> _enqueue(Future<void> Function() op) {
    final next = _ops.then((_) => op());
    _ops = next.catchError((Object error, StackTrace stackTrace) {
      Log.handle(error, stackTrace, 'location track map op');
    });
    return _ops;
  }

  static List<Object> _ramp(Object old, Object fresh) => [
    Expressions.interpolate,
    ['linear'],
    [Expressions.get, 'r'],
    0,
    old,
    1,
    fresh,
  ];

  static List<Object> _kindIs(String kind) => [
    Expressions.equal,
    [Expressions.get, 'kind'],
    kind,
  ];
}

/// The feature collection for [digest] — strokes and lone dots grouped into
/// [LocationTrackMapLayer._shades] shades of age, stay pins, optional selected
/// entry highlight, and the last position.
///
/// `r` is the recency within the window, 0 for its oldest fix and 1 for its
/// newest; the layer's paint ramps run on it. Relative rather than absolute
/// age, so every window uses the whole ramp: "today" fades across the day and
/// "all" across the years.
@visibleForTesting
Map<String, dynamic> trackGeoJson(
  TrackDigest? digest, {
  TrackTimeline? timeline,
  String? selectedEntryId,
}) {
  final features = <Map<String, dynamic>>[];
  final first = digest?.first;
  final latest = digest?.latest;
  if (digest != null && first != null && latest != null) {
    const shades = LocationTrackMapLayer._shades;
    final start = first.time.millisecondsSinceEpoch;
    final span = latest.time.millisecondsSinceEpoch - start;
    int shadeOf(DateTime time) {
      if (span <= 0) return shades - 1;
      final r = (time.millisecondsSinceEpoch - start) / span;
      return (r * shades).floor().clamp(0, shades - 1);
    }

    final lines = List.generate(shades, (_) => <List<List<double>>>[]);
    for (final segment in digest.segments) {
      lines[shadeOf(segment.time)].add([
        [segment.fromLongitude, segment.fromLatitude],
        [segment.toLongitude, segment.toLatitude],
      ]);
    }
    final dots = List.generate(shades, (_) => <List<double>>[]);
    for (final dot in digest.dots) {
      dots[shadeOf(dot.time)].add([dot.longitude, dot.latitude]);
    }
    for (var shade = 0; shade < shades; shade++) {
      // The middle of the shade's band, so the oldest band is not drawn as
      // faint as a single fix at the very start of the window would be.
      final r = (shade + 0.5) / shades;
      if (lines[shade].isNotEmpty) {
        features.add({
          'type': 'Feature',
          'geometry': {'type': 'MultiLineString', 'coordinates': lines[shade]},
          'properties': {'kind': 'line', 'r': r},
        });
      }
      if (dots[shade].isNotEmpty) {
        features.add({
          'type': 'Feature',
          'geometry': {'type': 'MultiPoint', 'coordinates': dots[shade]},
          'properties': {'kind': 'dot', 'r': r},
        });
      }
    }

    // Add stay pins when timeline segmentation is available.
    if (timeline != null && timeline.stays.isNotEmpty) {
      features.add({
        'type': 'Feature',
        'geometry': {
          'type': 'MultiPoint',
          'coordinates': [
            for (final stay in timeline.stays) [stay.longitude, stay.latitude],
          ],
        },
        'properties': {'kind': 'stay', 'r': 1},
      });
    }

    // Highlight the currently selected stay or trip on top of the base track.
    final selected = timeline?.byId(selectedEntryId);
    if (selected is TrackStayEntry) {
      features.add({
        'type': 'Feature',
        'geometry': {
          'type': 'Point',
          'coordinates': [selected.stay.longitude, selected.stay.latitude],
        },
        'properties': {'kind': 'selected-stay', 'r': 1},
      });
    } else if (selected is TrackTripEntry && selected.trip.path.length >= 2) {
      features.add({
        'type': 'Feature',
        'geometry': {
          'type': 'LineString',
          'coordinates': [
            for (final (lat, lng) in selected.trip.path) [lng, lat],
          ],
        },
        'properties': {'kind': 'selected-trip', 'r': 1},
      });
    }

    features.add({
      'type': 'Feature',
      'geometry': {
        'type': 'Point',
        'coordinates': [latest.longitude, latest.latitude],
      },
      'properties': {'kind': 'latest', 'r': 1},
    });
  }
  return {'type': 'FeatureCollection', 'features': features};
}
