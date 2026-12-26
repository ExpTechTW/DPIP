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
import 'package:dpip/features/map/presentation/location_track/location_track_state.dart';
import 'package:dpip/features/map/presentation/location_track/track_layer/location_track_geojson.dart';
import 'package:dpip/features/map/presentation/location_track/track_layer/location_track_reader.dart';
import 'package:dpip/features/map/presentation/location_track/track_layer/location_track_style.dart';
import 'package:dpip/features/map/presentation/location_track/track_layer/location_track_viewport.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/layers/map_layer.dart';
import 'package:dpip/shared/widgets/day_header.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

class LocationTrackMapLayer with MapLayerDefaults implements MapLayer {
  LocationTrackMapLayer(
    this._backgroundLocation, {
    Future<LocationTrack?> Function()? open,
    TrackDigestReader? digest,
    DateTime Function()? now,
    this._townDirectory,
    Future<TownBoundaries>? townBoundaries,
  }) : _now = now ?? (() => AppTime.utc) {
    _reader = LocationTrackReader(
      open: open ?? LocationTrack.open,
      digest: digest,
      now: _now,
    );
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
  late final LocationTrackReader _reader;
  final TownDirectory? _townDirectory;
  TownBoundaries? _townBoundaries;

  /// Calibrated now — [AppTime.utc] in the app, a fixed instant in a test so
  /// "today" does not depend on when the suite runs.
  final DateTime Function() _now;

  /// Wire id. Also what the picker groups by (see `categoryOf`).
  static const String layerId = 'location-track';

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
  late final LocationTrackFraming _framing = LocationTrackFraming(
    minZoom: mapMinZoom,
  );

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
        _framing.fit(_controller, stayBounds(stay), maxZoom: 15.5);
      case TrackTripEntry(:final trip):
        _framing.fit(_controller, trip.bounds, maxZoom: 15.5);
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
    final best = stayNear(stays, latLng, zoom: zoom);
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
      return await _reader.exportTo(directory);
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
    _framing.remember(
      viewport: viewport,
      topInset: topInset,
      bottomInset: bottomInset,
    );
    if (_framing.wanted) _frame();
  }

  Future<void> _load({required bool frame, bool onlyIfChanged = false}) =>
      _pending = _read(frame: frame, onlyIfChanged: onlyIfChanged);

  Future<void> _read({required bool frame, required bool onlyIfChanged}) async {
    final generation = ++_generation;
    busy.value = true;
    try {
      final track = await _reader.ensureOpen();
      if (generation != _generation) return;
      final current = range.value;
      final day = selectedDay.value;
      if (track == null) {
        _loadedSignature = null;
        await _publishEmpty(current, day, generation);
        return;
      }
      final stats = await track.stats();
      if (generation != _generation) return;
      final window = _reader.windowOf(current, day);
      final signature = (
        current,
        day,
        stats.fixes,
        stats.bytes,
        stats.oldest,
        // An hour's resolution: a rolling window that moved by minutes is not
        // worth re-reading a year of history for.
        window.from.millisecondsSinceEpoch ~/ Duration.millisecondsPerHour,
      );
      if (onlyIfChanged && signature == _loadedSignature) return;
      if (stats.fixes == 0) {
        _loadedSignature = signature;
        await _publishEmpty(current, day, generation);
        return;
      }

      final read = await _reader.read(
        track,
        window,
        isCurrent: () => generation == _generation,
      );
      if (generation != _generation || read == null) return;
      final (:digest, :timeline) = read;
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
        _framing.wanted = true;
        _frame();
      }
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'location track layer load');
    } finally {
      if (generation == _generation) busy.value = false;
    }
  }

  Future<void> _publishEmpty(TrackRange range, DateTime? day, int generation) =>
      _publish(
        LocationTrackSnapshot(recorded: false, range: range, selectedDay: day),
        generation,
      );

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
    await addLocationTrackLayers(
      controller,
      trackGeoJson(
        current?.digest,
        timeline: current?.timeline,
        selectedEntryId: selectedEntryId.value,
      ),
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
      await setLocationTrackData(
        controller,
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
    _framing.fit(_controller, bounds, maxZoom: 15);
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
  Widget buildLegend(BuildContext context) => locationTrackLegend(context);

  @override
  Future<void> clear(MapLibreMapController controller) async {
    _generation++;
    _framed = false;
    _framing.wanted = false;
    busy.value = false;
    await _enqueue(() => _removeFromMap(controller));
    _controller = null;
    _loadedSignature = null;
    await _reader.close();
  }

  @override
  void onStyleReset() {
    _added = false;
    _controller = null;
  }

  Future<void> _removeFromMap(MapLibreMapController controller) async {
    if (!_added) return;
    _added = false;
    await removeLocationTrackLayers(controller);
  }

  Future<void> _enqueue(Future<void> Function() op) {
    final next = _ops.then((_) => op());
    _ops = next.catchError((Object error, StackTrace stackTrace) {
      Log.handle(error, stackTrace, 'location track map op');
    });
    return _ops;
  }
}
