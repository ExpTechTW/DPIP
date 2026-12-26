/// 地震重播 — replays the RTS (強震監測) + EEW feeds at real-time (1x) speed
/// from a fixed point in the past, opened from a report's "重播" chip.
///
/// Unlike the legacy app (which toggled its one global data singleton into a
/// "replay mode" that changed what every consumer's `currentTime` meant),
/// this page owns one page-scoped [ReplaySession] — never touching the shared
/// live `rtsChannel`/`eewChannel` other features watch, so replaying history
/// can never leak into the live monitor. A standalone map (own [BaseMap], no
/// layer switcher or sheet) mirrors [ReportDetailPage]'s `_ReportMapDetail`,
/// since the layering gate forbids importing `features/map`'s layer widgets
/// from here.
library;

import 'dart:async';

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/models/lat_lng.dart' as geo;
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/network/region/region_selection.dart';
import 'package:dpip/core/notifications/foreground_eew_announcement_gate.dart';
import 'package:dpip/core/platform/device/render_tier.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/realtime_service.dart';
import 'package:dpip/core/realtime/realtime_state.dart';
import 'package:dpip/core/realtime/replay_clock.dart';
import 'package:dpip/core/settings/eew_cwa_only_settings.dart';
import 'package:dpip/core/settings/eew_spoken_announcement_settings.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/speech/speech_service.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_local_estimate.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_priority.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_town_levels.dart';
import 'package:dpip/features/earthquake/domain/eew/monitor_eew_announcement_controller.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_alert_tracker.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_box_grid.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_station_mark.dart';
import 'package:dpip/features/earthquake/domain/rts/seismic_station.dart';
import 'package:dpip/features/earthquake/domain/rts/trem_station_repository.dart';
import 'package:dpip/features/earthquake/presentation/eew_realtime_controller.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_list_page.dart'
    show ReportListPage;
import 'package:dpip/features/earthquake/presentation/rts_realtime_controller.dart';
import 'package:dpip/features/earthquake/presentation/widgets/eew_card.dart';
import 'package:dpip/features/earthquake/presentation/widgets/replay_eew_notice.dart';
import 'package:dpip/features/earthquake/replay_eew_probe.dart';
import 'package:dpip/features/earthquake/replay_session.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/color_hex.dart';
import 'package:dpip/shared/map/base/base_map.dart';
import 'package:dpip/shared/map/base/basemap_overlay_sync.dart';
import 'package:dpip/shared/map/base/map_compass.dart';
import 'package:dpip/shared/map/base/map_style.dart'
    show MapColors, countyFillLayerId, townFillLayerId, townLabelLayerId;
import 'package:dpip/shared/map/base/map_town_labels.dart';
import 'package:dpip/shared/map/camera/camera_fit.dart';
import 'package:dpip/shared/map/geo_circle.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_overlay_controller.dart';
import 'package:dpip/shared/map/scaffold/map_immersive.dart';
import 'package:dpip/shared/map/scaffold/map_immersive_chrome.dart';
import 'package:dpip/shared/map/scaffold/monitor_map_stack.dart';
import 'package:dpip/shared/map/wavefront_cadence.dart';
import 'package:dpip/shared/map/wavefront_ring.dart';
import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:dpip/shared/seismic/spoken_intensity.dart';
import 'package:dpip/shared/widgets/eew/alert_cycle_chip.dart';
import 'package:dpip/shared/widgets/intensity/intensity_legend.dart';
import 'package:dpip/shared/widgets/intensity/intensity_ranking_card.dart';
import 'package:dpip/shared/widgets/map/collapsible_map_legend.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Replays RTS + EEW starting at [replayTimestamp] (Unix ms).
class ReportReplayPage extends StatefulWidget {
  const ReportReplayPage({super.key, required this.replayTimestamp});

  final int replayTimestamp;

  @override
  State<ReportReplayPage> createState() => _ReportReplayPageState();
}

class _ReportReplayPageState extends State<ReportReplayPage> {
  late final ReplaySession _session;

  /// The boxes each replayed frame lights and the minute-long township
  /// ranking — the same logic the live monitor runs, fed from this session.
  final RtsAlertTracker _alerts = RtsAlertTracker();

  /// Bumped on a fixed cadence so the displayed clock, the EEW countdown, and
  /// the box-coverage check keep advancing independent of whether a poll
  /// actually changed the underlying feed data (a realtime channel only emits
  /// on a real transition). The wave-front rings redraw on their own, faster
  /// cadence instead — see `_ReplayMapState._wavefrontTicker`.
  final ValueNotifier<int> _tick = ValueNotifier(0);

  /// The replay clock's whole second, for the status bar — it shows `HH:mm:ss`
  /// and nothing finer, so rebuilding it on every 5 Hz [_tick] redrew the same
  /// digits four times out of five. Assigned only when the second changes.
  final ValueNotifier<int> _clockSecond = ValueNotifier(0);

  /// The highest level the replay's wash paints — the legend's ceiling. The
  /// estimate belongs to the map ([_ReplayMapState._updateAreaFill]; the
  /// legend lives up here beside the back button), so it is written back the
  /// same way [_tick] travels down.
  final ValueNotifier<int?> _paintedMaxLevel = ValueNotifier(null);

  void _syncClockSecond() {
    final second = _session.clock.now().millisecondsSinceEpoch ~/ 1000;
    if (second == _clockSecond.value) return;
    _clockSecond.value = second;
  }

  Timer? _ticker;

  /// Which active alert the single EEW card currently shows — tapping the card
  /// advances it through the alert set (modulo the count in the builder).
  int _eewIndex = 0;

  /// What the three samples said about EEW for this event, once they answer.
  /// `null` until then, and `undecided` when a sample failed — a dead request
  /// must never be read as "no data".
  final ValueNotifier<ReplayEewVerdict?> _eewVerdict = ValueNotifier(null);

  /// The app-wide immersive toggle, borrowed from the map tab for the length
  /// of this route. The shell draws the bottom nav bar for every branch,
  /// including this nested one, so a page-local flag could hide the replay's
  /// own chrome while leaving the bar on screen. The controller is reset on
  /// entry and exit so the map tab and the replay never inherit each other's
  /// mode.
  late final MapImmersiveController _immersive;

  void _onImmersiveChanged() {
    if (mounted) setState(() {});
  }

  /// Speaks each new report's estimated intensity while the replay runs, the
  /// same way the live monitor does — a replay that stayed silent would not be
  /// a replay of what the user would have heard.
  MonitorEewAnnouncementController? _announcement;
  EewSpokenAnnouncementSettings? _speechSettings;
  AppLocalizations? _l10n;
  String _languageTag = 'zh-Hant';

  /// False while nobody is looking — backgrounded or on another tab — so the
  /// announcement idles together with the polling (see [_applyActivity]).
  ///
  /// Starts false rather than true: [ActiveWhileVisible] only reports after
  /// the first frame, and [didChangeDependencies] runs before it. Guessing
  /// "visible" in that gap is the mistake `RtsMonitorPanel._isMonitorOnScreen`
  /// already guards against — sound needs a stricter check than rendering, so
  /// an unanswered visibility question has to mean silence.
  bool _resumed = false;

  @override
  void initState() {
    super.initState();
    // The notifier itself, not `context`: this closure is called from inside a
    // fetch, which can still be in flight when the page unmounts — and a
    // `context.read` there throws "State no longer has a context". Capturing
    // the app-scoped instance keeps the point of the closure (each fetch reads
    // the setting *fresh*, so toggling it mid-replay takes effect on the next
    // poll) without outliving anything.
    final cwaOnly = context.read<EewCwaOnlySettings>();
    _session = ReplaySession(
      context.read<ApiClient>(),
      context.read<RealtimeService>().clock,
      widget.replayTimestamp,
      cwaOnly: () => cwaOnly.enabled,
      mlIntensity: context.read<MlIntensityEstimator>(),
    )..start();
    _session.eew.addListener(_syncAnnouncement);
    // Started once per page, in parallel with the replay: three instants of
    // the event are enough to say "not detected", so the answer is kept for
    // as long as this page lives. Nothing outlives the page — opening the
    // replay again asks the same three instants again.
    final origin = DateTime.fromMillisecondsSinceEpoch(
      widget.replayTimestamp,
      isUtc: true,
    ).add(replayLeadIn);
    unawaited(
      ReplayEewProbe(
        context.read<ApiClient>(),
        origin: origin,
        cwaOnly: () => cwaOnly.enabled,
      ).run().then((verdict) {
        if (mounted) _eewVerdict.value = verdict;
      }),
    );
    _immersive = context.read<MapImmersiveController>()
      ..addListener(_onImmersiveChanged);
    // A replay opens with its controls, whatever the map tab was left in.
    if (_immersive.value) _immersive.exit();
    _startTicker();
  }

  /// Runs or idles the polling and the UI tick to match whether anyone is
  /// actually looking — the [ActiveWhileVisible] around the body decides that.
  ///
  /// Both sides are idempotent (the channels' `resume`/`pause` and
  /// [_startTicker] tolerate being called when already in that state), so this
  /// can be driven from either the foreground or the on-screen signal without
  /// tracking which one moved.
  ///
  /// The session's channels live outside `RealtimeService` — a replay must not
  /// look like a live feed — so the service's own lifecycle pause never reaches
  /// them and this page has to stop them itself. Waiting for [dispose] is not
  /// enough: `MainShell` pops this route when the user leaves the data tab, but
  /// go_router freezes the exit transition the moment the branch deactivates,
  /// so `dispose` does not run until the user comes *back*. Until then the
  /// replay would keep polling twice a second for a page nobody can see.
  ///
  /// The spoken announcement follows the same signal: a replay nobody is
  /// looking at must not keep talking either.
  void _applyActivity(bool active) {
    if (active) {
      _startTicker();
      _session.resume();
    } else {
      _ticker?.cancel();
      _ticker = null;
      _session.pause();
    }
    _resumed = active;
    _syncAnnouncement();
  }

  void _startTicker() {
    _ticker ??= Timer.periodic(const Duration(milliseconds: 200), (_) {
      _tick.value++;
      _syncClockSecond();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _l10n = AppLocalizations.of(context);
    _languageTag = Localizations.localeOf(context).toLanguageTag();
    _announcement ??= _createAnnouncementController();
    final speechSettings = context.read<EewSpokenAnnouncementSettings?>();
    if (!identical(speechSettings, _speechSettings)) {
      _speechSettings?.removeListener(_syncAnnouncement);
      _speechSettings = speechSettings;
      speechSettings?.addListener(_syncAnnouncement);
    }
    _syncAnnouncement();
  }

  MonitorEewAnnouncementController? _createAnnouncementController() {
    // Nullable reads keep the page testable without the app's provider list —
    // both of them, not just the speech one. A test that supplies a
    // SpeechService is exactly the test that wants to reach this code, and a
    // non-null read here would throw on it unless it also stood up a
    // LocationService it has no interest in.
    final speech = context.read<SpeechService?>();
    if (speech == null) return null;
    final location = context.read<LocationService?>();
    unawaited(
      location?.lastKnownFix().then((fix) {
        if (fix != null) _rankObserver = geo.LatLng(fix.lat, fix.lng);
      }),
    );
    return MonitorEewAnnouncementController(
      speech,
      // A gate of this page's own, never NotificationService's. A replay
      // produces no notification to sequence, and borrowing the shared one
      // would let a phrase about a historical earthquake hold back the sound
      // of a real alert that arrives while the replay is playing.
      ForegroundEewAnnouncementGate(),
      (alert) async {
        // No service or no cached fix both mean the same thing here: nothing
        // to estimate a local intensity from, so announce the alert's max.
        final fix = await location?.lastKnownFix();
        if (fix == null) {
          return (scale: alert.info.max.clamp(0, 9), isLocal: false);
        }
        final estimate = estimateLocalShaking(
          alert,
          geo.LatLng(fix.lat, fix.lng),
        );
        return (scale: estimate.scale, isLocal: true);
      },
      // The live monitor's choice, judged on the replay's own timeline: an
      // arrival is "still to come" against the replay clock, not real now.
      primary: (alerts) => primaryEew(
        alerts,
        now: _session.clock.now(),
        observer: _rankObserver,
      )!,
    );
  }

  /// The listener's last cached fix, for choosing which alert to speak.
  geo.LatLng? _rankObserver;

  void _syncAnnouncement() {
    final controller = _announcement;
    final l10n = _l10n;
    if (controller == null || l10n == null) return;
    controller.setActive((_speechSettings?.enabled ?? false) && _resumed);
    controller.update(
      _session.eew.state,
      languageTag: _languageTag,
      format: (estimate) {
        final intensity = spokenIntensityLabel(estimate.scale, _languageTag);
        return estimate.isLocal
            ? l10n.eewSpokenLocalIntensity(intensity)
            : l10n.eewSpokenMaxIntensity(intensity);
      },
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _tick.dispose();
    _session.eew.removeListener(_syncAnnouncement);
    _eewVerdict.dispose();
    _speechSettings?.removeListener(_syncAnnouncement);
    _announcement?.dispose();
    _clockSecond.dispose();
    _immersive.removeListener(_onImmersiveChanged);
    if (_immersive.value) _immersive.exit();
    _paintedMaxLevel.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final immersive = _immersive.value;
    return ActiveWhileVisible(
      tabIndex: ReportListPage.tabIndex,
      onActiveChanged: _applyActivity,
      child: PopScope(
        // While immersive the first back gesture belongs to the mode, not to
        // the route: a user who hid the back chip must not have to find the
        // exit chip to avoid leaving the replay.
        canPop: !immersive,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _immersive.exit();
        },
        child: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: _ReplayMap(
                  stationRepository: context.read<TremStationRepository>(),
                  travelTimeTable: context
                      .read<Future<SeismicTravelTimeTable>>(),
                  boxGrid: context.read<Future<RtsBoxGrid>>(),
                  rts: _session.rts,
                  alerts: _alerts,
                  eew: _session.eew,
                  tick: _tick,
                  clock: _session.clock,
                  eewIndex: _eewIndex,
                  paintedMaxLevel: _paintedMaxLevel,
                  immersive: immersive,
                  onImmersive: _immersive.enter,
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                child: MapImmersiveChrome(
                  hidden: immersive,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Back and legend share one row, and both are the
                          // shared [MapChipButton] so the whole top edge — back,
                          // legend, and the base-map chip on the right — is one
                          // height. A bare [IconButton] back was the tallest thing
                          // on screen (its padded tap target is 48px) and read as
                          // a different app's control sitting next to ours.
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              MapChipButton(
                                icon: Icons.arrow_back,
                                tooltip: MaterialLocalizations.of(context)
                                    .backButtonTooltip,
                                active: false,
                                onTap: () => context.pop(),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              // The replay surface is the 強震監視器 frozen in time —
                              // the same intensity legend the live monitor carries,
                              // switching to the EEW felt-scale while an alert is up
                              // (the legacy monitor did exactly this on active EEW).
                              //
                              // Collapsible, and collapsed to a chip to start with,
                              // exactly as [MapScaffold] mounts every layer's legend:
                              // this page is a full-screen map too, and an
                              // eleven-row scale pinned open covers the north-west
                              // corner of the island for the whole replay. The wrap
                              // sits *outside* the mode swap on purpose — an alert
                              // arriving mid-replay changes the scale being shown,
                              // not whether the user asked to see it.
                              CollapsibleMapLegend(
                                legend: ListenableBuilder(
                                  listenable: Listenable.merge([
                                    _session.eew,
                                    _paintedMaxLevel,
                                  ]),
                                  builder: (context, _) {
                                    final alerts =
                                        _session.eew.alerts.uncancelled;
                                    final alertMax = alerts.isEmpty
                                        ? null
                                        : alerts
                                              .map(
                                                (alert) =>
                                                    alert.info.max.clamp(0, 9),
                                              )
                                              .reduce((a, b) => a > b ? a : b);
                                    final maxEewLevel = legendCeiling(
                                      reportedMax: alertMax,
                                      paintedMax: _paintedMaxLevel.value,
                                    );
                                    return MapLegendCard(
                                      child: IntensityLegend(
                                        mode: alerts.isNotEmpty
                                            ? IntensityLegendMode.eew
                                            : IntensityLegendMode.rts,
                                        maxEewLevel: maxEewLevel,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          ListenableBuilder(
                            listenable: _session.rts,
                            builder: (context, _) {
                              final towns = context.read<TownDirectory>();
                              return IntensityRankingCard(
                                entries: [
                                  for (final row in _alerts.ranking(
                                    towns.byCode,
                                  ))
                                    (name: row.name, level: row.level),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: MapImmersiveChrome(
                  hidden: immersive,
                  slide: const Offset(0, 0.25),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ListenableBuilder(
                            listenable: Listenable.merge([
                              _session.eew,
                              _eewVerdict,
                            ]),
                            builder: (context, _) {
                              final alerts = _session.eew.alerts;
                              final slot = replayEewSlot(
                                hasAlerts: alerts.isNotEmpty,
                                feed: _session.eew.state,
                                verdict: _eewVerdict.value,
                              );
                              if (slot != ReplayEewSlot.card) {
                                return ReplayEewNotice(slot: slot);
                              }
                              // One card at a time — tapping cycles through the
                              // active alerts (parallel earthquakes, overlapping
                              // reports) instead of stacking every one on screen.
                              // The index is clamped by modulo, so a report leaving
                              // the active set mid-replay can't point past the list.
                              final index = _eewIndex % alerts.length;
                              final eew = alerts[index];
                              return _EewAlertCard(
                                eew: eew,
                                clock: () => _session.clock.now(),
                                position: index + 1,
                                count: alerts.length,
                                onTap: alerts.length > 1
                                    ? () => setState(
                                        () => _eewIndex =
                                            (_eewIndex + 1) % alerts.length,
                                      )
                                    : null,
                              );
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          _ReplayStatusBar(
                            clock: _session.clock,
                            second: _clockSecond,
                            rts: _session.rts,
                            eew: _session.eew,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // The one control left in immersive mode, above every card the
              // replay can draw — and in the same corner the map tab puts it.
              Positioned(
                top: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: MapImmersiveExitChip(
                      immersive: immersive,
                      onExit: _immersive.exit,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef _SWaveCover = ({double radiusKm, geo.DistanceWithin reach});

/// The map surface: RTS station dots + EEW epicentre/P-S wave circles, on the
/// app's shared [BaseMap]. Own MapLibre source/layer setup — a slimmed port of
/// `RtsMapLayer`'s station rendering plus new wave-circle rendering, since
/// that layer lives in `features/map` and can't be imported here.
class _ReplayMap extends StatefulWidget {
  const _ReplayMap({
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
  State<_ReplayMap> createState() => _ReplayMapState();
}

class _ReplayMapState extends State<_ReplayMap> {
  /// Every source/layer/image id this map owns — `replay-rts-circle`,
  /// `replay-eew-epicenter` and the rest, derived from the `replay` prefix so
  /// they can never collide with the live monitor's `rts-` stack. The shape and
  /// paint of the stack are [addMonitorLayers], shared with that monitor.
  static const MonitorLayerIds _ids = replayMonitorIds;

  MapLibreMapController? _controller;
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
    final controller = _controller;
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
  /// independent of the page's own slower [_ReportReplayPageState._tick]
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

  /// Feeds the Flutter [MapCompass] needle — camera heading, ° clockwise from
  /// north, kept in sync from [BaseMap.onCameraMove].
  final ValueNotifier<double> _bearing = ValueNotifier(0);

  /// The three base-map toggles — OSM detailed map, terrain relief, township
  /// names — persisted through the same [SettingKeys] the map tab writes, so
  /// a choice made here is in force on every surface (and survives an app
  /// restart, the settings table being sqlite-backed).
  final ValueNotifier<bool> _showTerrain = ValueNotifier(true);
  final ValueNotifier<bool> _showTownLabels = ValueNotifier(true);
  late final GsiOverlayController _gsi;
  late final SettingsStore _settings;
  final BasemapOverlaySync _basemapSync = BasemapOverlaySync();

  /// Whether the initial style bakes terrain — mirrors the persisted OSM
  /// state at mount (OSM-first styles omit the DEM, see [BaseMap]).
  late final bool _initialOsmEnabled;

  bool _styleLoaded = false;

  /// Serialises basemap-overlay syncs so two rapid toggles cannot interleave
  /// native add/remove calls on the same controller.
  Future<void> _syncChain = Future<void>.value();

  @override
  void initState() {
    super.initState();
    _settings = context.read<SettingsStore>();
    _showTerrain.value = _settings.getBool(SettingKeys.mapShowTerrain) ?? true;
    _showTownLabels.value =
        _settings.getBool(SettingKeys.mapShowTownLabels) ?? true;
    _initialOsmEnabled = _settings.getBool(SettingKeys.mapGsiEnabled) ?? false;
    _gsi = GsiOverlayController(
      _settings,
      mutuallyExclusiveTerrain: _showTerrain,
    );
    _gsi.addListener(_onGsiChanged);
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
  /// does not dispose this route (see [_ReportReplayPageState._applyActivity]),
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
    _gsi.removeListener(_onGsiChanged);
    _gsi.dispose();
    _showTerrain.dispose();
    _showTownLabels.dispose();
    _bearing.dispose();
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
      final controller = _controller;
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
      final controller = _controller;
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

  void _onMapCreated(MapLibreMapController controller) {
    _controller = controller;
  }

  void _onGsiChanged() {
    // The controller cleared [_showTerrain] itself when OSM turned on (the
    // vector overlay brings its own land surface); mirror the result.
    _syncBasemapOverlays();
  }

  void _setShowTerrain(bool value) {
    // Inverse edge of [GsiOverlayController.setEnabled]: terrain on → OSM off.
    if (value && _gsi.enabled) _gsi.setEnabled(false);
    if (_showTerrain.value == value) return;
    _showTerrain.value = value;
    unawaited(_settings.setBool(SettingKeys.mapShowTerrain, value));
    _syncBasemapOverlays();
  }

  void _setShowTownLabels(bool value) {
    if (_showTownLabels.value == value) return;
    _showTownLabels.value = value;
    unawaited(_settings.setBool(SettingKeys.mapShowTownLabels, value));
    _applyTownLabelVisibility();
  }

  /// Pushes the township-label choice onto a live map. The base style's
  /// `town-label` layer survives style reloads, which reset it to visible, so
  /// this also runs after every [_onStyleLoaded] to re-assert the choice.
  void _applyTownLabelVisibility() {
    final controller = _controller;
    if (controller == null) return;
    unawaited(
      controller
          .setLayerVisibility(townLabelLayerId, _showTownLabels.value)
          .catchError((Object e, StackTrace st) {
            Log.handle(e, st, 'Failed to sync the township labels');
          }),
    );
  }

  void _syncBasemapOverlays() {
    final controller = _controller;
    if (!mounted || controller == null || !_styleLoaded) return;
    final brightness = Theme.of(context).brightness;
    // Pinned to the LB region the user picked, so the OSM/DEM copies come from
    // the same host as the basemap style (see [staticLbOrigin]).
    final region = context.read<RegionSelection>().lb;
    _syncChain = _syncChain.then(
      (_) => _basemapSync.sync(
        controller,
        showTerrain: () => _showTerrain.value,
        gsi: _gsi,
        brightness: brightness,
        region: region,
        stillCurrent: () =>
            mounted && identical(controller, _controller) && _styleLoaded,
      ),
    );
  }

  /// Re-points the camera north, keeping centre / zoom. Mirrors
  /// [MapScaffold._resetNorth]: the needle is settled directly because a
  /// programmatic move may not emit a final north-up camera event.
  void _resetNorth() {
    final controller = _controller;
    if (controller == null) return;
    final position = controller.cameraPosition;
    if (position == null) return;
    _bearing.value = 0;
    unawaited(
      controller.moveCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: position.target,
            zoom: position.zoom,
            bearing: 0,
            tilt: 0,
          ),
        ),
      ),
    );
  }

  Future<void> _onStyleLoaded() async {
    final controller = _controller;
    if (controller == null) return;
    _styleLoaded = true;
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
    _frameTaiwan();
    // A style (re)load wipes every runtime overlay and resets the base
    // style's township-label layer to visible — re-assert the saved choices.
    _applyTownLabelVisibility();
    _basemapSync.onStyleLoaded(bakedTerrain: !_initialOsmEnabled);
    _syncBasemapOverlays();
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
    // A box's S-wave coverage (see [_isBoxFullyCovered]) grows continuously,
    // so it has to be re-evaluated here too — not just on [_onRts] — or a box
    // stops blinking only whenever the next poll happens to land, well after
    // the wavefront actually crossed it. The wavefront itself redraws on its
    // own, faster ticker ([_wavefrontTicker]) — this cadence is plenty for a
    // coverage check nobody times to the millisecond.
    unawaited(_updateBox());
  }

  Future<void> _updateRts() async {
    final controller = _controller;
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
  /// blink is [_setupBlink]'s job.
  Future<void> _updateBox() async {
    final controller = _controller;
    final grid = _boxGrid;
    if (controller == null || !_ready || grid == null) return;
    final hasBox = widget.alerts.alerting;
    if (!hasBox) return;
    final (boxes, signature) = _survivingBoxes(grid);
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
      await controller.setGeoJsonSource(_ids.boxSource, _boxCollection(boxes));
    } catch (_) {
      // Source/layer not on the map yet (mid style-reload) — the next update
      // retries; the claim is dropped because the write never landed.
      _boxSignature = null;
    }
  }

  /// The feature set [_ids.boxSource] last received — the box ids that survived
  /// the coverage check with their intensities, in feed order (see
  /// [_survivingBoxes]). Null whenever the source has just been (re)created, so
  /// the first upload after a style load always lands.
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
    final controller = _controller;
    if (controller == null || !_ready) return;
    if (_eewUpdating) return;
    _eewUpdating = true;
    try {
      // A cancelled alert draws nothing (see [_eewGeoJson]), so a set of only
      // cancelled alerts clears the overlay the way an empty one does.
      final empty = !widget.eew.alerts.hasUncancelled;
      // Nothing to draw and nothing drawn — skip the per-tick round trip.
      if (empty && _eewSourceEmpty) return;
      final now = widget.clock.now();
      final rings = _wavefrontRings(now);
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
            empty ? monitorEmptyCollection : _eewGeoJsonFromRings(rings),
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

  /// Tints the whole island by estimated shaking while an EEW alert is up —
  /// the legacy monitor's county/town fill behaviour, from the same township
  /// levels the live monitor uses ([eewTownLevels]: ML v1 once it is loaded,
  /// the attenuation formula until then). The base style's own `town` fill layer is
  /// recoloured with a `match` on each township's `CODE`, so the felt-intensity
  /// wash reads over the base map without a second geometry source; when the
  /// alerts clear the wash is cleared. The county fill underneath stays the
  /// opaque grey island throughout — the wash is transparent wherever the
  /// estimate reads 0, and something has to be opaque over Taiwan there.
  ///
  /// With two simultaneous quakes this must use whichever alert
  /// [_ReplayMap.eewIndex] currently selects (the same one the card above is
  /// showing), not just the newest. Recomputed only when *that* alert's
  /// id/serial changes — keying on the selected alert alone (not the whole
  /// set) means cycling the card, with the set otherwise unchanged, still
  /// invalidates the cache; the 368-town estimate is cheap but the platform
  /// churn isn't, so a repeat is skipped.
  String? _areaFillKey() {
    final alerts = widget.eew.alerts;
    final shown = alerts.isEmpty
        ? null
        : alerts[widget.eewIndex % alerts.length];
    final selected = shown == null || shown.isCancelled ? null : shown;
    return selected == null
        ? null
        : '${selected.id}:${selected.serial}:${_mlIntensity?.ready ?? false}';
  }

  Future<void> _updateAreaFill(MapLibreMapController controller) async {
    final alerts = widget.eew.alerts;
    final shown = alerts.isEmpty
        ? null
        : alerts[widget.eewIndex % alerts.length];
    // The card is showing a cancelled alert: there is no shaking to tint.
    final selected = shown == null || shown.isCancelled ? null : shown;
    final model = _mlIntensity;
    // The model arriving mid-replay repaints the same serial from its levels.
    final key = selected == null
        ? null
        : '${selected.id}:${selected.serial}:${model?.ready ?? false}';
    if (key == _fillEewKey) return;
    _fillEewKey = key;

    final baseFill = MapColors.of(Theme.of(context).brightness).fill;
    try {
      // The opaque grey island is this layer's job in *every* state, alert or
      // not, so it is restored before the branch rather than hidden under the
      // wash. Hiding it during an alert left nothing opaque over Taiwan
      // wherever the estimate reads 0 — the wash falls back to transparent
      // there — and the EEW S-wave disc, anchored below [landLayerId] so it
      // washes open sea only, came through the island instead.
      await controller.setLayerProperties(
        countyFillLayerId,
        FillLayerProperties(fillColor: baseFill, fillOpacity: 1),
      );
      if (selected == null) {
        // Back to the baked default. This layer is the wash and nothing else:
        // with no alert up it paints nothing, so the OSM detailed ground —
        // which mounts directly beneath it — keeps showing. The grey island is
        // [countyFillLayerId]'s job, restored just above.
        widget.paintedMaxLevel.value = null;
        await controller.setLayerProperties(
          townFillLayerId,
          const FillLayerProperties(fillColor: '#00000000', fillOpacity: 0),
        );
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
      final entries = <Object>[];
      estimate.levels.forEach((code, level) {
        if (level > 0) {
          entries.add(int.parse(code));
          entries.add(IntensityColors.discrete(level).toHexRgb());
        }
      });
      if (entries.isEmpty) return;

      await controller.setLayerProperties(
        townFillLayerId,
        FillLayerProperties(
          fillColor: <Object>[
            'match',
            ['get', 'CODE'],
            ...entries,
            // Transparent, not the palette grey: a township the estimate puts
            // at 0 has to leave whatever is under it showing — the OSM
            // detailed ground when that layer is on, the county fill's grey
            // when it is not. Falling back to grey painted a flat sheet over
            // the detailed map everywhere the shaking was 0.
            'rgba(0, 0, 0, 0)',
          ],
          fillOpacity: 1,
        ),
      );
    } catch (_) {
      // Layers gone mid style-reload — the next update re-applies.
    }
  }

  Map<String, dynamic> _rtsGeoJson() {
    final eventLit = widget.alerts.alerting;
    final eewActive = widget.eew.alerts.hasUncancelled;
    _dotsDrawnForEew = eewActive;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final features = <Map<String, dynamic>>[];
    for (final entry in widget.rts.stations.entries) {
      final station = _stations[entry.key];
      if (station == null) continue;
      final data = entry.value;
      final mark = rtsStationMark(
        data,
        eventLit: eventLit,
        eewActive: eewActive,
      );
      if (mark == null) continue;
      features.add({
        'type': 'Feature',
        'geometry': {
          'type': 'Point',
          'coordinates': [station.longitude, station.latitude],
        },
        'properties': {
          'i': mark.colorValue,
          // Sort key for both the dot and the badge layer, so a stronger
          // reading always draws over a weaker one.
          'sort': data.intensity,
          'label': '${entry.key}\n${data.intensity.toStringAsFixed(1)}',
          // The badge is a fuller circle drawn over the same dot, never a
          // shape swap (see [MonitorLayerIds.stationBadge]).
          'icon': mark.kind == RtsStationMarkKind.badge
              ? monitorBadgeIcon(mark.level, dark: dark)
              : '',
          'grey': mark.kind == RtsStationMarkKind.grey ? 1 : 0,
        },
      });
    }
    return {'type': 'FeatureCollection', 'features': features};
  }

  /// One polygon per box id present in the live feed's `rts.box`, joined
  /// against the static [grid] for its geometry — dropping any box the
  /// S-wave has already fully swept past (see [_isBoxFullyCovered]) so it
  /// stops blinking instead of blinking forever once it's no longer live
  /// information.
  ///
  /// Returned with their signature — every surviving box id and its
  /// intensity, in order — cheap enough to build on every call and exact
  /// enough that an equal signature means an identical upload: a box's
  /// geometry is a function of its id alone (the static grid), so id +
  /// intensity is everything the feature carries. The collection itself is
  /// built only when that signature changes (see [_boxCollection]).
  (List<(int, List<List<double>>)>, String) _survivingBoxes(RtsBoxGrid grid) {
    final table = _travelTimeTable;
    final now = widget.clock.now();
    final covers = table == null
        ? const <_SWaveCover>[]
        : _sWaveCovers(table, now);
    final surviving = <(int, List<List<double>>)>[];
    final signature = StringBuffer();
    for (final entry in widget.alerts.areas.boxes.entries) {
      final ring = grid.rings[entry.key];
      if (ring == null) continue;
      if (_isBoxFullyCovered(ring, covers)) continue;
      signature
        ..write(entry.key)
        ..write(':')
        ..write(entry.value)
        ..write(';');
      surviving.add((entry.value, ring));
    }
    return (surviving, signature.toString());
  }

  /// The collection for the boxes [_survivingBoxes] kept. Built only when
  /// their signature differs from what the map holds.
  static Map<String, dynamic> _boxCollection(
    List<(int, List<List<double>>)> boxes,
  ) => {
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

  /// Kilometres per degree of latitude along a meridian, rounded *down* from
  /// the 111.3195 km/° of [geo.LatLng.distanceTo]'s sphere. See
  /// [_isBoxFullyCovered] — the rounding direction is what keeps the reject
  /// exact.
  static const double _kmPerDegreeLatitude = 111.3;

  /// One active alert's S-wave disc, shared by every box this tick. The
  /// radius does not depend on the box.
  List<_SWaveCover> _sWaveCovers(SeismicTravelTimeTable table, DateTime now) {
    final covers = <_SWaveCover>[];
    for (final eew in widget.eew.alerts.uncancelled) {
      final info = eew.info;
      final elapsed = now.difference(
        DateTime.fromMillisecondsSinceEpoch(info.time, isUtc: true),
      );
      if (elapsed.isNegative) continue;
      final radiusKm = table.waveRadius(info.depth, elapsed).s;
      if (radiusKm <= 0) continue;
      covers.add((
        radiusKm: radiusKm,
        reach: geo.DistanceWithin(info.latlng, radiusKm * 1000),
      ));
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
    // without an iterable and a closure per box per alert per tick.
    final corners = ring.length < 4 ? ring.length : 4;
    for (final cover in covers) {
      var allCornersCovered = true;
      for (var k = 0; k < corners; k++) {
        final point = ring[k];
        // Exact bounding reject before the haversine: the great-circle
        // distance is never shorter than the meridional (latitude-only)
        // leg, so a corner whose latitude gap alone exceeds the radius
        // cannot be inside. The multiplier is rounded below the sphere's
        // true km/°, so this can only under-estimate that leg — it never
        // rejects a corner the haversine would have accepted. This runs
        // 4 × boxes × alerts at 5 Hz, and most corners fail here.
        if ((point[1] - cover.reach.latitude).abs() * _kmPerDegreeLatitude >
                cover.radiusKm ||
            !cover.reach.contains(point[1], point[0])) {
          allCornersCovered = false;
          break;
        }
      }
      if (allCornersCovered) return true;
    }
    return false;
  }

  /// Epicentre cross + P/S wave-front rings, radii from the bundled CWA
  /// travel-time table (same source the legacy app's `calcWaveRadius` used) —
  /// recomputed every tick so the rings keep expanding even between polls.
  /// No rings render until [_travelTimeTable] resolves (near-instant, but
  /// async since it's an asset load).
  List<WavefrontRing> _wavefrontRings(DateTime now) {
    final table = _travelTimeTable;
    final rings = <WavefrontRing>[];
    for (final eew in widget.eew.alerts.uncancelled) {
      final info = eew.info;
      var p = 0.0;
      var s = 0.0;
      if (table != null) {
        final elapsed = now.difference(
          DateTime.fromMillisecondsSinceEpoch(info.time, isUtc: true),
        );
        if (!elapsed.isNegative) {
          final radius = table.waveRadius(info.depth, elapsed);
          p = radius.p * 1000;
          s = radius.s * 1000;
        }
      }
      rings.add(
        WavefrontRing(
          id: '${eew.id}:${eew.serial}',
          pMetres: p,
          sMetres: s,
          latitude: info.latitude,
        ),
      );
    }
    return rings;
  }

  /// Properties for an S-wave feature: `alert` (1 only for a 警報 — [Eew.isWarning],
  /// the `status == 1` split TREM-Lite paints on) drives the S-wave fill/line
  /// paint — 警報 rings render red, 預警 rings orange.
  Map<String, dynamic> _sWaveProperties(String type, Eew eew) => {
    'type': type,
    'alert': eew.isWarning ? 1 : 0,
  };

  Map<String, dynamic> _eewGeoJsonFromRings(List<WavefrontRing> rings) {
    final features = <Map<String, dynamic>>[];
    var ringIdx = 0;
    // A cancelled alert draws nothing: its rings would show a wave the agency
    // has just said is not coming.
    for (final eew in widget.eew.alerts.uncancelled) {
      final info = eew.info;
      final center = info.latlng;
      final ring = rings[ringIdx++];

      if (ring.pMetres > 0) {
        addCircleFeatures(
          features,
          center,
          ring.pMetres,
          lineProperties: const {'type': 'p-line'},
        );
      }
      if (ring.sMetres > 0) {
        addCircleFeatures(
          features,
          center,
          ring.sMetres,
          fillProperties: _sWaveProperties('s-fill', eew),
          lineProperties: _sWaveProperties('s-line', eew),
        );
      }
      features.add({
        'type': 'Feature',
        'geometry': {
          'type': 'Point',
          'coordinates': [info.longitude, info.latitude],
        },
        'properties': {'type': 'x'},
      });
    }
    return {'type': 'FeatureCollection', 'features': features};
  }

  void _frameTaiwan() {
    _frameBounds(BaseMap.taiwanBounds);
  }

  void _frameBounds(LatLngBounds targetBounds) {
    final controller = _controller;
    if (controller == null || !mounted) return;
    final bounds = safeFitBounds(targetBounds);
    if (bounds == null) return;
    final size = MediaQuery.sizeOf(context);
    final fit = boundsFitCamera(
      bounds,
      viewport: size,
      topInset: MediaQuery.paddingOf(context).top,
      bottomInset: 96,
    );
    if (fit == null) return;
    controller.moveCamera(CameraUpdate.newLatLngZoom(fit.target, fit.zoom));
  }

  @override
  Widget build(BuildContext context) {
    return ActiveWhileVisible(
      tabIndex: ReportListPage.tabIndex,
      onActiveChanged: _applyTickers,
      child: GsiOverlayScope(
        controller: _gsi,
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
                includeTerrainInStyle: !_initialOsmEnabled,
                onMapCreated: _onMapCreated,
                onStyleLoaded: () => unawaited(_onStyleLoaded()),
                onCameraMove: (position) => _bearing.value = position.bearing,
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
                              showTownLabels: _showTownLabels,
                              onShowTownLabelsChanged: _setShowTownLabels,
                              showTerrain: _showTerrain,
                              onShowTerrainChanged: _setShowTerrain,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        MapCompass(bearing: _bearing, onPressed: _resetNorth),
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

/// The replay's EEW alert card — one alert at a time, tapping cycles through
/// the active set (see the count chip). Wraps the same [EewCardContent] the
/// earthquake monitor's [EewCard] uses (same feature, so no layering issue)
/// in its own bordered, tappable frame, so the header/tiles can't drift
/// between the two; the countdown ticks against the replay's own clock so a
/// historical alert counts down from its timeline, not real now.
class _EewAlertCard extends StatelessWidget {
  const _EewAlertCard({
    required this.eew,
    required this.clock,
    required this.position,
    required this.count,
    this.onTap,
  });

  final Eew eew;

  /// The instant the S-wave countdown is measured against — the replay clock.
  final DateTime Function() clock;

  /// This alert's 1-based position within [count]; the chip only shows when
  /// there is more than one alert to cycle through.
  final int position;

  /// The number of currently-active alerts.
  final int count;

  /// Advances to the next alert; null when it is the only one.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final originUtc = DateTime.fromMillisecondsSinceEpoch(eew.info.time);
    final maxIntensity = Intensity.displayForReport(eew.info.max, originUtc);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      color: colors.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.medium,
        // The border reads off the same discrete scale as the badge — a
        // calm/low reading stays close to the neutral outline it replaces,
        // a severe one is unmistakable before you even read the number.
        side: BorderSide(
          color: IntensityColors.discrete(maxIntensity.colorLevel),
          width: 2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: EewCardContent(
            eew: eew,
            clock: clock,
            trailing: count > 1
                ? AlertCycleChip(position: position, count: count)
                : null,
          ),
        ),
      ),
    );
  }
}

/// Bottom status card: a freshness dot, the replay clock (tinted orange, the
/// legacy "this is replay, not live" signal), the RTS feed's status word when
/// not healthy, and an EEW alert count when one is active. While an alert is
/// active the whole strip turns red-on-`errorContainer` — the legacy
/// monitor's `MorphingSheet` did the same (`borderColor`/`backgroundColor` on
/// `activeEew.isNotEmpty`, binary rather than scaled by severity) — so it
/// reads as urgent even collapsed, not just the card above it.
class _ReplayStatusBar extends StatefulWidget {
  const _ReplayStatusBar({
    required this.clock,
    required this.second,
    required this.rts,
    required this.eew,
  });

  final ReplayClock clock;

  /// [clock]'s whole second — the finest thing this bar displays, so it is
  /// what the bar rebuilds on (see `_ReportReplayPageState._clockSecond`).
  final ValueNotifier<int> second;
  final RtsRealtimeController rts;
  final EewRealtimeController eew;

  @override
  State<_ReplayStatusBar> createState() => _ReplayStatusBarState();
}

class _ReplayStatusBarState extends State<_ReplayStatusBar> {
  /// One subscription for the life of the bar. Building a fresh
  /// [Listenable.merge] inside the per-second clock builder attached and
  /// detached both feeds on every tick.
  late Listenable _feeds = Listenable.merge([widget.rts, widget.eew]);

  @override
  void didUpdateWidget(covariant _ReplayStatusBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.rts, widget.rts) ||
        !identical(oldWidget.eew, widget.eew)) {
      _feeds = Listenable.merge([widget.rts, widget.eew]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: widget.second,
      builder: (context, _, _) => ListenableBuilder(
        listenable: _feeds,
        builder: (context, _) => _buildContent(context),
      ),
    );
  }

  static final DateFormat _clockFormat = DateFormat('HH:mm:ss');

  Widget _buildContent(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final taipeiTime = AppTime.taipei(widget.clock.now());
    final timeText = _clockFormat.format(taipeiTime);

    // RTS snapshots age out of the server long before the EEW history does, so
    // an old enough event replays as alerts over a map with no shaking on it.
    // That feed is not broken and saying "連線中斷" reads as a broken app —
    // the replay is running, there is just nothing recorded that far back.
    final (Color dot, String? statusWord) = widget.rts.isMissingHistory
        ? (Colors.orange, l10n.feedReplaying)
        : switch (widget.rts.status) {
            RealtimeStatus.live => (Colors.green, null),
            RealtimeStatus.stale => (Colors.amber, l10n.feedStale),
            RealtimeStatus.offline => (Colors.red, l10n.feedOffline),
            RealtimeStatus.connecting => (Colors.grey, l10n.feedConnecting),
          };

    final alertCount = widget.eew.alerts.length;
    final hasActiveEew = alertCount > 0;
    final onTint = hasActiveEew ? colors.onErrorContainer : null;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: hasActiveEew
            ? colors.errorContainer.withValues(alpha: 0.94)
            : colors.surface.withValues(alpha: 0.94),
        borderRadius: AppRadius.medium,
        border: hasActiveEew ? Border.all(color: colors.error, width: 2) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 12,
          ),
        ],
      ),
      child: Row(
        children: [
          LegendDot(color: dot),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              l10n.mapLayerMonitor,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: onTint,
              ),
            ),
          ),
          if (alertCount > 0) ...[
            const SizedBox(width: AppSpacing.sm),
            Icon(Icons.warning_amber, size: 16, color: colors.error),
            const SizedBox(width: 2),
            Text(
              '$alertCount',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(width: AppSpacing.sm),
          Text(
            timeText,
            maxLines: 1,
            style: theme.textTheme.labelMedium?.copyWith(
              color: onTint ?? Colors.orange,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (statusWord != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(
              statusWord,
              maxLines: 1,
              style: theme.textTheme.labelMedium?.copyWith(
                color: onTint ?? colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
