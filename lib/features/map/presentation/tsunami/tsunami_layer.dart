/// CWA tsunami bulletin map layer: the source epicentre and every observed
/// coastal reading, banded by wave height, with the bulletin itself in a sheet.
library;

import 'dart:async';

import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/map/presentation/tsunami/tsunami_band_palette.dart';
import 'package:dpip/features/map/presentation/tsunami/tsunami_map_overlay.dart';
import 'package:dpip/features/map/presentation/tsunami/tsunami_panel.dart';
import 'package:dpip/features/tsunami/domain/tsunami_report.dart';
import 'package:dpip/features/tsunami/domain/tsunami_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/layers/map_layer.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

/// A sheet layer: one event, no frames and no timeline.
///
/// The map carries the two things a map is for — where the earthquake was, and
/// where the wave was measured — while the sheet carries the bulletin text and
/// the per-area heights.
///
/// **Predicted coasts.** As in the legacy page, the base style's own `tsunami`
/// vector layer (CWA's coast, one line per forecast region, keyed by
/// `AREANAME`) is recoloured by predicted height and blinked.
class TsunamiMapLayer with MapLayerDefaults implements MapLayer {
  TsunamiMapLayer(this.repository, {DateTime Function()? now})
    : _now = now ?? (() => AppTime.utc);

  final DateTime Function() _now;
  static const retention = Duration(days: 7);
  List<TsunamiBulletin> _index = const [];
  Timer? _expiry;
  AppLifecycleListener? _lifecycle;

  /// Which event's reports are on screen, so a switch to a different event can
  /// drop the previous bulletin instead of showing it under the new pills.
  int? _shownNumber;

  /// Set by [clear] so a fetch that was already in the air cannot re-arm the
  /// expiry timer, re-register the lifecycle listener, or re-publish state on a
  /// layer the map has taken off.
  bool _closed = false;

  /// One newest report per event, including the current event if any.
  final events = ValueNotifier<List<TsunamiBulletin>>(const []);

  /// History can be open before an event has been selected.
  final viewingHistory = ValueNotifier(false);
  final selectedEvent = ValueNotifier<int?>(null);

  Future<void> selectHistory() => _enqueue(() async {
    if (_closed) return;
    viewingHistory.value = true;
    // Opening History lands on its newest event: a tab with nothing selected
    // used to be a blank sheet with the picker below the thing that opened it.
    // Re-tapping the tab keeps the event the reader already picked.
    final history = historyEvents;
    final keep = history.any((item) => item.number == selectedEvent.value);
    if (!keep) {
      selectedEvent.value = history.isEmpty ? null : history.first.number;
    }
    selectedId.value = null;
    await _showEvent();
  });

  TsunamiBulletin? get currentEvent {
    if (events.value.isEmpty) return null;
    final latest = events.value.first;
    return _now().millisecondsSinceEpoch <
            latest.sent + retention.inMilliseconds
        ? latest
        : null;
  }

  List<TsunamiBulletin> get historyEvents => [
    for (final event in events.value)
      if (event.number != currentEvent?.number) event,
  ];

  Future<void> selectEvent(int? number) => _enqueue(() async {
    if (_closed) return;
    // Tapping the tab that is already selected is a no-op, not a refetch that
    // drops the report the reader is on.
    if (viewingHistory.value == (number != null) &&
        selectedEvent.value == number &&
        state.value is! Err) {
      return;
    }
    viewingHistory.value = number != null;
    selectedEvent.value = number;
    selectedId.value = null;
    await _showEvent();
  });

  void _scheduleExpiry() {
    _expiry?.cancel();
    if (_closed) return;
    final current = currentEvent;
    if (current == null) return;
    final remaining = Duration(
      milliseconds:
          current.sent +
          retention.inMilliseconds -
          _now().millisecondsSinceEpoch,
    );
    _expiry = Timer(remaining.isNegative ? Duration.zero : remaining, () {
      unawaited(_enqueue(_refreshAge));
    });
  }

  Future<void> _refreshAge() async {
    if (_closed) return;
    // Re-notify the picker even when the index itself has not changed.
    events.value = List.of(events.value);
    if (state.value is! Err &&
        events.value.isNotEmpty &&
        bulletins.value.isNotEmpty &&
        selectedEvent.value == null &&
        currentEvent == null) {
      await _showEvent();
    }
    _scheduleExpiry();
  }

  Future<void> _showEvent() async {
    if (_closed) return;
    final number = viewingHistory.value
        ? selectedEvent.value
        : currentEvent?.number;
    final list = [
      for (final item in _index)
        if (item.number == number) item,
    ];
    bulletins.value = list;
    if (list.isEmpty) {
      _shownNumber = number;
      selectedId.value = null;
      state.value = const Ok(null);
      final controller = _controller;
      if (controller != null) await _overlay.draw(controller, null);
      return;
    }
    // A different event must not keep the previous event's bulletin on screen
    // while its own is being fetched; reloading the same event keeps it.
    if (number != _shownNumber) state.value = null;
    _shownNumber = number;
    selectedId.value = list.any((item) => item.id == selectedId.value)
        ? selectedId.value
        : list.first.id;
    await _loadSelected();
  }

  /// Exposed so the sheet's retry and its report picker can drive the fetch
  /// they render.
  final TsunamiRepository repository;

  /// Latest fetch. `null` is "nothing fetched yet" (the panel shows its
  /// loading state and the map is empty); `Ok(null)` is **CWA has issued
  /// no current event** — not a failure and must not be shown as
  /// one; `Ok(report)` is the picked bulletin; `Err` is a failed fetch.
  final ValueNotifier<Result<TsunamiReport?>?> state = ValueNotifier(null);

  /// The newest event's reports, newest first — the sheet's 第N報 picker.
  final ValueNotifier<List<TsunamiBulletin>> bulletins = ValueNotifier(
    const [],
  );

  /// The report currently shown, or null when there is none to show. A notifier
  /// rather than a plain field because the picker's pills read it.
  final ValueNotifier<String?> selectedId = ValueNotifier(null);

  /// The bulletin currently on the map, or null.
  TsunamiReport? get report => state.value?.valueOrNull;

  /// Wire id, also the id a notification tap asks the map for
  /// (`notificationChannelMapLayers`).
  static const String layerId = 'tsunami';

  MapLibreMapController? _controller;

  late final TsunamiMapOverlay _overlay = TsunamiMapOverlay(() => _controller);

  /// Serial op lane, the same shape [DisasterMapLayer] uses: two report pills
  /// tapped in quick succession must not interleave their `setGeoJsonSource`
  /// calls, and the last tap wins because the fetch reads [_selectedId] when it
  /// starts rather than when it was queued.
  Future<void> _ops = Future<void>.value();

  @override
  String get id => layerId;

  @override
  IconData get icon => Icons.tsunami_outlined;

  @override
  String label(BuildContext context) =>
      AppLocalizations.of(context).mapLayerTsunami;

  @override
  bool get usesTimeline => false;

  @override
  double get bottomChromeFraction => TsunamiPanel.peekExtent;

  @override
  Future<void> render(MapLibreMapController controller) async {
    _closed = false;
    _controller = controller;
    await load();
  }

  /// Loads the event's report list and shows its newest report. Called on
  /// activation and by the sheet's retry button.
  Future<void> load() => _enqueue(_loadIndex);

  /// Shows another report of the same event — the sheet's 第N報 picker.
  Future<void> selectBulletin(String id) {
    selectedId.value = id;
    return _enqueue(_loadSelected);
  }

  Future<void> _loadIndex() async {
    final result = await repository.bulletins();
    // The map took this layer off while the index was in the air: publishing it
    // now would re-arm the timer and the lifecycle listener on a dead layer.
    if (_closed) return;
    final list = result.valueOrNull;
    if (list == null) {
      // A failed refresh must not leave the previous index able to present an
      // old event as current, so everything it fed is dropped together.
      _index = const [];
      events.value = const [];
      bulletins.value = const [];
      selectedEvent.value = null;
      viewingHistory.value = false;
      selectedId.value = null;
      _shownNumber = null;
      _expiry?.cancel();
      final controller = _controller;
      if (controller != null) await _overlay.draw(controller, null);
      state.value = Err(result.failureOrNull!);
      return;
    }
    _index = list;
    final seen = <int>{};
    events.value = [
      for (final item in _index)
        if (seen.add(item.number)) item,
    ];
    if (!events.value.any((item) => item.number == selectedEvent.value)) {
      selectedEvent.value = null;
      // A history selection the index no longer carries must not leave the
      // sheet on a History tab with nothing to show.
      viewingHistory.value = false;
    }
    _lifecycle ??= AppLifecycleListener(
      onResume: () => unawaited(_enqueue(_refreshAge)),
    );
    _scheduleExpiry();
    await _showEvent();
  }

  Future<void> _loadSelected() async {
    final id = selectedId.value;
    if (id == null) return;
    final result = await repository.report(id);
    // A newer tap landed while this fetch was in the air — its own run is
    // queued behind this one and will win; showing this result first would only
    // flash the wrong bulletin. `_closed` is the same guard after a teardown.
    if (_closed || id != selectedId.value) return;
    state.value = result;
    final controller = _controller;
    if (controller == null) return;
    await _overlay.draw(controller, result.valueOrNull);
  }

  @override
  Widget buildSheet(BuildContext context) => TsunamiPanel(layer: this);

  @override
  Widget buildLegend(BuildContext context) =>
      buildTsunamiLegend(AppLocalizations.of(context));

  @override
  void onSurfaceVisibility(bool visible) {
    if (visible) unawaited(_enqueue(_refreshAge));
    _overlay.setSurfaceVisible(visible);
  }

  @override
  Future<void> clear(MapLibreMapController controller) async {
    _closed = true;
    _expiry?.cancel();
    _lifecycle?.dispose();
    _lifecycle = null;
    await _overlay.remove(controller);
    _controller = null;
    _index = const [];
    events.value = const [];
    viewingHistory.value = false;
    selectedEvent.value = null;
    _shownNumber = null;
    state.value = null;
    bulletins.value = const [];
    selectedId.value = null;
  }

  @override
  void onStyleReset() {
    _overlay.onStyleReset();
    // The style reload dropped every runtime source and image; the bulletin
    // itself is untouched, and the scaffold's re-render re-adds them. Only the
    // controller is stale.
    _controller = null;
  }

  /// Queues [op] behind any load in flight, logging a failure instead of
  /// throwing it: a failed overlay op degrades the map, and the panel already
  /// has the error to show. Returning the chain (not the op) keeps a caller
  /// from having to handle an error that has nowhere useful to go.
  Future<void> _enqueue(Future<void> Function() op) {
    _ops = _ops.then((_) => op()).catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      Log.handle(error, stackTrace, 'tsunami layer op');
    });
    return _ops;
  }
}
