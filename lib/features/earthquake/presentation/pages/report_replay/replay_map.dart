/// The report replay's map: the stations, detection boxes, EEW wave fronts and
/// estimated-shaking wash, each redrawn as the replayed feeds move.
library;

import 'dart:async';

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/models/lat_lng.dart' as geo;
import 'package:dpip/core/platform/device/render_tier.dart';
import 'package:dpip/core/realtime/replay_clock.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_town_levels.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_wavefront.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_alert_tracker.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_box_coverage.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_box_grid.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_station_geojson.dart';
import 'package:dpip/features/earthquake/domain/rts/seismic_station.dart';
import 'package:dpip/features/earthquake/domain/rts/trem_station_repository.dart';
import 'package:dpip/features/earthquake/presentation/eew_realtime_controller.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_list_page.dart'
    show ReportListPage;
import 'package:dpip/features/earthquake/presentation/rts_realtime_controller.dart';
import 'package:dpip/features/earthquake/presentation/widgets/report_basemap.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/base_map.dart';
import 'package:dpip/shared/map/base/intensity_wash.dart';
import 'package:dpip/shared/map/base/map_compass.dart';
import 'package:dpip/shared/map/base/map_town_labels.dart';
import 'package:dpip/shared/map/geo_circle.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_overlay_controller.dart';
import 'package:dpip/shared/map/scaffold/map_immersive_chrome.dart';
import 'package:dpip/shared/map/scaffold/monitor_map_stack.dart';
import 'package:dpip/shared/map/wavefront_cadence.dart';
import 'package:dpip/shared/map/wavefront_ring.dart';
import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The map surface: RTS station dots + EEW epicentre/P-S wave circles, on the
/// app's shared [BaseMap]. Own MapLibre source/layer setup — a slimmed port of
/// `RtsMapLayer`'s station rendering plus new wave-circle rendering, since
/// that layer lives in `features/map` and can't be imported here.
class ReplayMap extends StatefulWidget {
  const ReplayMap({
    super.key,
    required this.stationRepository,
    required this.travelTimeTable,
    required this.boxGrid,
    required this.rts,
    required this.alerts,
    required this.eew,
    required this.tick,
    required this.clock,
    required this.eewIndex,
    required this.paintedMaxLevel,
    required this.immersive,
    required this.onImmersive,
  });

  final TremStationRepository stationRepository;

  /// The bundled CWA P/S travel-time table (asset load) — resolved once and
  /// cached in state; wave circles don't render until it's ready.
  final Future<SeismicTravelTimeTable> travelTimeTable;

  /// The bundled RTS box grid (asset load) — resolved once and cached in
  /// state; the box overlay doesn't render until it's ready.
  final Future<RtsBoxGrid> boxGrid;
  final RtsRealtimeController rts;

  /// Lit areas and the ranking, owned by the page (which shows the ranking)
  /// and fed here on every frame.
  final RtsAlertTracker alerts;
  final EewRealtimeController eew;
  final ValueNotifier<int> tick;
  final ReplayClock clock;

  /// Which active alert the card above is currently showing — the ground
  /// tint has to track the same selection (see `_ReplayMapState._updateAreaFill`),
  /// so with two simultaneous quakes it follows whichever one the card is
  /// showing, not always the newest.
  final int eewIndex;

  /// The highest level painted by the wash, for the page's legend.
  final ValueNotifier<int?> paintedMaxLevel;

  /// Whether the replay is in immersive mode. The map hides its own top-right
  /// chrome with the rest of the page's.
  final bool immersive;

  /// Enters the mode from the map's own chip.
  final VoidCallback onImmersive;

  @override
  State<ReplayMap> createState() => _ReplayMapState();
}

class _ReplayMapState extends State<ReplayMap> with ReportBasemap {
  /// Every source/layer/image id this map owns — `replay-rts-circle`,
  /// `replay-eew-epicenter` and the rest, derived from the `replay` prefix so
  /// they can never collide with the live monitor's `rts-` stack. The shape and
  /// paint of the stack are [addMonitorLayers], shared with that monitor.
  static const MonitorLayerIds _ids = replayMonitorIds;

  Map<String, SeismicStation> _stations = const {};
  bool _stationsFetching = false;
  bool _stationsRefreshed = false;
  bool _ready = false;
  SeismicTravelTimeTable? _travelTimeTable;
  RtsBoxGrid? _boxGrid;

  /// The township directory, for the whole-island estimated-shaking tint.
  late final TownDirectory _directory = context.read<TownDirectory>();

  /// Its centroids, for the formula until the model is ready — built once.
  Map<String, geo.LatLng>? _centroids;

  /// ML v1 township estimates, downloaded the first time a monitor opens.
  late final MlIntensityEstimator? _mlIntensity = context
      .read<MlIntensityEstimator?>();

  /// Loads the model and repaints the wash from it once it is ready.
  Future<void> _prepareModel() async {
    final model = _mlIntensity;
    if (model == null || model.ready) return;
    if (!await model.prepare() || !mounted) return;
    final controller = mapController;
    if (controller != null && _ready) await _updateAreaFill(controller);
  }

  /// The EEW id/serial combo the town/county fill is currently tinted for —
  /// recomputing the 368-town estimate every tick is wasteful when nothing
  /// changed, so the fill only updates when this key does.
  String? _fillEewKey;

  /// Legacy-style blink: while a large event's detection boxes are on the map
  /// they (and the EEW epicentre cross) toggle visibility on a 1 s cadence so
  /// they stand out from the static replay surface — ported from the legacy
  /// monitor's `_setupBlinkTimer`.
  Timer? _blinkTimer;
  bool _boxVisible = true;
  bool _epicenterVisible = true;

  /// Redraws the EEW wave-front rings at close to display-refresh rate —
  /// independent of the page's own slower `_ReportReplayPageState._tick`
  /// (which only needs to be fast enough for the status clock, the EEW
  /// countdown, and the box-coverage check). The ring is real polygon
  /// geometry ([circleFeature]), not a `circle-radius` paint property MapLibre
  /// can tween on its own, so this is what stands between a silky-smooth
  /// expansion and a visibly stepped one. Runs only while there is something
  /// to draw or to clear ([_syncWavefrontTicker]): most of a replay has no
  /// alert up, and sixty idle wakeups a second kept a phone's CPU from ever
  /// settling for the whole of it. A low-end phone runs it slower — see
  /// [wavefrontTick].
  Timer? _wavefrontTicker;

  /// [_wavefrontTicker]'s interval: full rate until the device tier is known.
  Duration _wavefrontTick = wavefrontTick(RenderTier.high);

  @override
  void initState() {
    super.initState();
    widget.rts.addListener(_onRts);
    unawaited(_prepareModel());
    widget.eew.addListener(_onEewChange);
    widget.tick.addListener(_onTick);
    // An injected tier is a test's; the app probes the device.
    (context.read<Future<RenderTier>?>() ?? deviceRenderTier()).then((tier) {
      final tick = wavefrontTick(tier);
      if (!mounted || tick == _wavefrontTick) return;
      _wavefrontTick = tick;
      _wavefrontTicker?.cancel();
      _wavefrontTicker = null;
      _syncWavefrontTicker();
    });
    widget.travelTimeTable.then((table) {
      if (!mounted) return;
      _travelTimeTable = table;
      unawaited(_updateEew());
    });
    widget.boxGrid.then((grid) {
      if (!mounted) return;
      _boxGrid = grid;
      widget.alerts.place(grid: grid);
      // Lit boxes also declutter the station dots, so both redraw.
      unawaited(_updateRts());
      unawaited(_updateBox());
    });
  }

  /// Whether anyone is looking, as reported by the [ActiveWhileVisible] around
  /// the map. Kept because the style may finish loading while hidden, and
  /// [_onStyleLoaded] must not start the timers behind the user's back.
  bool _active = true;

  /// Runs or pauses the 1 Hz blink and the 60 Hz wave-front ticker.
  ///
  /// Neither is worth a frame while the page is off screen, and leaving the tab
  /// does not dispose this route (see `_ReportReplayPageState._applyActivity`),
  /// so without this they would keep writing to a native map surface the user
  /// switched away from. Restarting resets the blink phase, which is invisible.
  void _applyTickers(bool active) {
    _active = active;
    if (active) {
      if (_ready) {
        _syncBlinkTimer();
        _syncWavefrontTicker();
      }
    } else {
      _blinkTimer?.cancel();
      _blinkTimer = null;
      _wavefrontTicker?.cancel();
      _wavefrontTicker = null;
    }
  }

  @override
  void dispose() {
    widget.rts.removeListener(_onRts);
    widget.eew.removeListener(_onEewChange);
    widget.tick.removeListener(_onTick);
    _blinkTimer?.cancel();
    _wavefrontTicker?.cancel();
    super.dispose();
  }

  /// Whether [_updateEew] has anything to do: an alert to draw, or rings and
  /// a fill still on the map to clear.
  /// A cancelled alert has no wavefront, so it alone does not want one.
  bool get _wavefrontWanted =>
      widget.eew.alerts.hasUncancelled || !_eewSourceEmpty;

  /// Starts the wavefront ticker when the visible map has an alert to draw.
  /// It stops itself on the first tick with nothing left to draw or clear —
  /// the tick that used to return at once in [_updateEew] — so the clearing
  /// write when an alert leaves still lands, and a write that failed mid
  /// style-reload is still retried.
  void _syncWavefrontTicker() {
    if (!_active || !_ready || !_wavefrontWanted) {
      _wavefrontTicker?.cancel();
      _wavefrontTicker = null;
      return;
    }
    _wavefrontTicker ??= Timer.periodic(_wavefrontTick, (_) {
      if (!_wavefrontWanted) {
        _wavefrontTicker?.cancel();
        _wavefrontTicker = null;
        return;
      }
      unawaited(_updateEew());
    });
  }

  /// Toggles the detection boxes and the epicentre cross every second *only*
  /// while their data is present on a visible map, and hides them the moment
  /// both clear instead of waking every second while calm.
  void _syncBlinkTimer() {
    final hasBox = widget.alerts.alerting;
    final hasEew = widget.eew.alerts.hasUncancelled;
    if (!_active || !_ready || (!hasBox && !hasEew)) {
      _blinkTimer?.cancel();
      _blinkTimer = null;
      final controller = mapController;
      if (controller != null && _ready) {
        if (!hasBox && _boxVisible) {
          _boxVisible = false;
          unawaited(
            controller
                .setLayerVisibility(_ids.boxLine, false)
                .catchError((Object _) {}),
          );
        }
        if (!hasEew && _epicenterVisible) {
          _epicenterVisible = false;
          unawaited(
            controller
                .setLayerVisibility(_ids.eewEpicenter, false)
                .catchError((Object _) {}),
          );
        }
      }
      return;
    }
    _blinkTimer ??= Timer.periodic(const Duration(seconds: 1), (_) async {
      final controller = mapController;
      if (controller == null || !_ready) return;
      try {
        final boxNow = widget.alerts.alerting;
        if (boxNow) {
          _boxVisible = !_boxVisible;
          await controller.setLayerVisibility(_ids.boxLine, _boxVisible);
        } else if (_boxVisible) {
          _boxVisible = false;
          await controller.setLayerVisibility(_ids.boxLine, false);
        }

        final eewNow = widget.eew.alerts.hasUncancelled;
        if (eewNow) {
          _epicenterVisible = !_epicenterVisible;
          await controller.setLayerVisibility(
            _ids.eewEpicenter,
            _epicenterVisible,
          );
        } else if (_epicenterVisible) {
          _epicenterVisible = false;
          await controller.setLayerVisibility(_ids.eewEpicenter, false);
        }

        if (!boxNow && !eewNow) {
          _blinkTimer?.cancel();
          _blinkTimer = null;
        }
      } catch (_) {
        // Layers gone mid style-reload — the next blink retries.
      }
    });
  }

  Future<void> _onStyleLoaded() async {
    final controller = mapController;
    if (controller == null) return;
    styleLoaded = true;
    // A style (re)load recreates every source below empty — whatever the box
    // source held before is gone, so the next [_updateBox] must not skip.
    // The wavefront source is empty too; forgetting the radii would hold the
    // new source on the sub-pixel gate and leave the rings off the map.
    _boxSignature = null;
    _ringsOnMap.clear();
    _eewSourceEmpty = true;
    // The whole stack — sources, layers, badge icons, and the order they mount
    // in — is [addMonitorLayers], shared with the live monitor (`RtsMapLayer`).
    // This page used to carry its own hand-copied port, and the copies drifted
    // exactly where drift is invisible: a stacking change made on one surface
    // simply did not happen on the other, and nothing failed — the map just
    // looked wrong on one page.
    await addMonitorLayers(controller, _ids, logTag: 'replay');
    _ready = true;
    await _ensureStations();
    unawaited(_updateRts());
    unawaited(_updateBox());
    unawaited(_updateEew());
    // Through [_applyTickers], so a style that finishes loading while the tab
    // is already hidden does not start the two timers behind it.
    _applyTickers(_active);
    frameBounds(BaseMap.taiwanBounds, bottomInset: (_) => 96);
    reassertBasemap();
  }

  /// Places the stations: the copy saved on this device, then once the
  /// server's current list; the RTS feed carries only per-id readings, so dots
  /// can't be placed until one of them resolves.
  ///
  /// The live directory stands in for the one in force at the time of the
  /// event — the network keeps no history of it — so a station since moved is
  /// drawn where it is now, and one since retired is not drawn at all.
  Future<void> _ensureStations() async {
    if (_stationsFetching || _stationsRefreshed) return;
    _stationsFetching = true;
    try {
      if (_stations.isEmpty) {
        final saved = await widget.stationRepository.saved();
        if (saved != null) _useStations(saved);
      }
      final directory = (await widget.stationRepository.refresh()).valueOrNull;
      if (directory != null && directory.isNotEmpty) _useStations(directory);
      _stationsRefreshed = _stations.isNotEmpty;
    } finally {
      _stationsFetching = false;
    }
  }

  void _useStations(Map<String, SeismicStation> directory) {
    _stations = directory;
    widget.alerts.place(stations: directory);
  }

  /// Whether an EEW was out when the station dots on the map were drawn — an
  /// alert arriving or leaving changes which stations are drawn at all.
  bool _dotsDrawnForEew = false;

  void _onEewChange() {
    _syncWavefrontTicker();
    _syncBlinkTimer();
    if (widget.eew.alerts.hasUncancelled != _dotsDrawnForEew) {
      unawaited(_updateRts());
    }
  }

  void _onRts() {
    widget.alerts.track(widget.rts.state);
    _syncBlinkTimer();
    unawaited(_updateRts());
    unawaited(_updateBox());
  }

  void _onTick() {
    // A box's S-wave coverage (see [rtsSurvivingBoxes]) grows continuously,
    // so it has to be re-evaluated here too — not just on [_onRts] — or a box
    // stops blinking only whenever the next poll happens to land, well after
    // the wavefront actually crossed it. The wavefront itself redraws on its
    // own, faster ticker ([_wavefrontTicker]) — this cadence is plenty for a
    // coverage check nobody times to the millisecond.
    unawaited(_updateBox());
  }

  Future<void> _updateRts() async {
    final controller = mapController;
    if (controller == null || !_ready) return;
    if (_stations.isEmpty) await _ensureStations();
    try {
      await controller.setGeoJsonSource(_ids.stationSource, _rtsGeoJson());
    } catch (_) {
      // Source not on the map yet (mid style-reload) — the next update retries.
    }
  }

  /// Updates the box-grid overlay: a large event the feed reports at
  /// box-grid resolution (`rts.box` non-empty) draws the coloured grid cells
  /// *alongside* the per-station dots (not a replacement) — the box only
  /// covers the areas the event actually triggered, so stations outside it
  /// still carry live detail. Only geometry is pushed here; the visibility
  /// blink is [_syncBlinkTimer]'s job.
  Future<void> _updateBox() async {
    final controller = mapController;
    final grid = _boxGrid;
    if (controller == null || !_ready || grid == null) return;
    final hasBox = widget.alerts.alerting;
    if (!hasBox) return;
    final (boxes, signature) = rtsSurvivingBoxes(
      grid,
      boxes: widget.alerts.areas.boxes,
      alerts: widget.eew.alerts,
      travelTime: _travelTimeTable,
      now: widget.clock.now(),
    );
    // This runs at the page's 5 Hz tick as well as on every poll, and the
    // feature set only changes when the feed does or the S-wave sweeps
    // past a box — a handful of times per event. The signature is everything
    // the geometry depends on, so the collection is built only when it
    // differs. The same set was being re-serialised and re-uploaded a few
    // times a second in between.
    if (signature == _boxSignature) return;
    // Claimed before the await, not after: two in-flight writes land on the
    // platform channel in call order, so the later call's set is the one the
    // source ends up holding — and it must be the one recorded here.
    _boxSignature = signature;
    try {
      await controller.setGeoJsonSource(
        _ids.boxSource,
        rtsBoxCollection(boxes),
      );
    } catch (_) {
      // Source/layer not on the map yet (mid style-reload) — the next update
      // retries; the claim is dropped because the write never landed.
      _boxSignature = null;
    }
  }

  /// The feature set [_ids.boxSource] last received — the box ids that survived
  /// the coverage check with their intensities, in feed order (see
  /// [rtsSurvivingBoxes]). Null whenever the source has just been
  /// (re)created, so the first upload after a style load always lands.
  String? _boxSignature;

  /// Whether [_ids.eewSource] currently holds the empty collection — mirrors
  /// the live monitor's flag. The old blanket `alerts.isEmpty` skip made the
  /// one *clearing* write unreachable: once the replayed alert expired, the
  /// last P/S wavefront rings and the county shaking fill stayed frozen on
  /// the map for the rest of the replay.
  bool _eewSourceEmpty = true;

  /// Radii last written to the EEW source. A sub-pixel step does not replace
  /// them; the upload that does uses the replay clock's current radii.
  final Map<String, WavefrontRing> _ringsOnMap = {};

  /// Whether an [_updateEew] write is still on the platform channel. The
  /// wavefront ticker does not wait for the previous write to land, so
  /// without this a slow frame let several ring uploads queue up behind each
  /// other — each one a full polygon set the map would render in turn, none
  /// of them the current one.
  bool _eewUpdating = false;

  Future<void> _updateEew() async {
    final controller = mapController;
    if (controller == null || !_ready) return;
    if (_eewUpdating) return;
    _eewUpdating = true;
    try {
      // A cancelled alert draws nothing (see [eewWavefrontGeoJson]), so a set of only
      // cancelled alerts clears the overlay the way an empty one does.
      final empty = !widget.eew.alerts.hasUncancelled;
      // Nothing to draw and nothing drawn — skip the per-tick round trip.
      if (empty && _eewSourceEmpty) return;
      final now = widget.clock.now();
      final rings = eewWavefrontRings(widget.eew.alerts, _travelTimeTable, now);
      // A sub-pixel step skips the ring upload only. The area fill below
      // follows the card's selected alert, and cycling the card changes it
      // while every ring stands still.
      final upload =
          empty ||
          wavefrontUploadDue(
            next: rings,
            onMap: _ringsOnMap,
            zoom: controller.cameraPosition?.zoom,
          );
      if (upload) {
        try {
          await controller.setGeoJsonSource(
            _ids.eewSource,
            empty
                ? monitorEmptyCollection
                : eewWavefrontGeoJson(widget.eew.alerts, rings),
          );
          _eewSourceEmpty = empty;
          if (empty) {
            _ringsOnMap.clear();
          } else {
            _ringsOnMap
              ..clear()
              ..addEntries(rings.map((ring) => MapEntry(ring.id, ring)));
          }
        } catch (_) {
          // Source not on the map yet (mid style-reload) — the next update
          // retries; the flag is untouched because the write never landed.
        }
      }
      if (_areaFillKey() != _fillEewKey) {
        await _updateAreaFill(controller);
      }
    } finally {
      _eewUpdating = false;
    }
  }

  /// Tints the whole island by estimated shaking while an EEW alert is up (see
  /// [paintIntensityWash]), from the same township levels the live monitor
  /// uses ([eewTownLevels]: ML v1 once it is loaded, the attenuation formula
  /// until then); when the alerts clear the wash is cleared.
  ///
  /// With two simultaneous quakes this must use whichever alert
  /// [ReplayMap.eewIndex] currently selects (the same one the card above is
  /// showing), not just the newest. Recomputed only when *that* alert's
  /// id/serial changes — keying on the selected alert alone (not the whole
  /// set) means cycling the card, with the set otherwise unchanged, still
  /// invalidates the cache; the 368-town estimate is cheap but the platform
  /// churn isn't, so a repeat is skipped.
  String? _areaFillKey() => eewWashKey(
    eewForWash(widget.eew.alerts, widget.eewIndex),
    modelReady: _mlIntensity?.ready ?? false,
  );

  Future<void> _updateAreaFill(MapLibreMapController controller) async {
    final selected = eewForWash(widget.eew.alerts, widget.eewIndex);
    final model = _mlIntensity;
    final key = eewWashKey(selected, modelReady: model?.ready ?? false);
    if (key == _fillEewKey) return;
    _fillEewKey = key;

    final brightness = Theme.of(context).brightness;
    try {
      await restoreIslandFill(controller, brightness);
      if (selected == null) {
        widget.paintedMaxLevel.value = null;
        await clearIntensityWash(controller);
        return;
      }

      final estimate = await eewTownLevels(
        selected.info,
        model: model,
        centroids: _centroids ??= {
          for (final town in _directory.all)
            town.code: geo.LatLng(town.lat, town.lng),
        },
      );
      // A newer alert, serial or the model itself took over while this one
      // was being scored — its own update paints, not this stale one.
      if (!mounted || key != _fillEewKey) return;
      widget.paintedMaxLevel.value = highestPaintedLevel(estimate.levels);
      await paintIntensityWash(controller, estimate.levels);
    } catch (_) {
      // Layers gone mid style-reload — the next update re-applies.
    }
  }

  Map<String, dynamic> _rtsGeoJson() {
    final eventLit = widget.alerts.alerting;
    final eewActive = widget.eew.alerts.hasUncancelled;
    _dotsDrawnForEew = eewActive;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return rtsStationGeoJson(
      widget.rts.stations,
      _stations,
      eventLit: eventLit,
      eewActive: eewActive,
      badgeIcons: monitorBadgeIcons(dark: dark),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ActiveWhileVisible(
      tabIndex: ReportListPage.tabIndex,
      onActiveChanged: _applyTickers,
      child: GsiOverlayScope(
        controller: gsi,
        child: Stack(
          children: [
            Positioned.fill(
              child: BaseMap(
                // GPS on: the map shows the user's position, and the EEW cards'
                // local-intensity tiles resolve against the current location the
                // same way the legacy monitor's did.
                showUserLocation: true,
                compassEnabled: false,
                // This route is retained inside the data branch while another tab
                // is selected, so the surface needs the branch index to know when
                // to idle its native render loop — the same reason the
                // [ActiveWhileVisible] above stops this page's timers.
                tabIndex: ReportListPage.tabIndex,
                includeTerrainInStyle: !initialOsmEnabled,
                onMapCreated: onMapCreated,
                onStyleLoaded: () => unawaited(_onStyleLoaded()),
                onCameraMove: (position) => bearing.value = position.bearing,
              ),
            ),
            // Base-map options (OSM detailed map / terrain relief / township
            // names) and the immersive toggle, above the compass — the same
            // chrome the 強震監視器 carries in the map tab, persisted to the
            // shared settings store. No sheet here, so the controls stay up
            // for the whole replay.
            Positioned(
              top: 0,
              right: 0,
              child: MapImmersiveChrome(
                hidden: widget.immersive,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MapChipButton(
                              icon: Icons.fullscreen,
                              tooltip: AppLocalizations.of(context)
                                  .mapImmersive,
                              active: false,
                              onTap: widget.onImmersive,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            MapBasemapMenu(
                              showTownLabels: showTownLabels,
                              onShowTownLabelsChanged: setShowTownLabels,
                              showTerrain: showTerrain,
                              onShowTerrainChanged: setShowTerrain,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        MapCompass(bearing: bearing, onPressed: resetNorth),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
