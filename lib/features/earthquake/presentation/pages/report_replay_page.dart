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

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/models/lat_lng.dart' as geo;
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/notifications/foreground_eew_announcement_gate.dart';
import 'package:dpip/core/realtime/realtime_service.dart';
import 'package:dpip/core/settings/eew_cwa_only_settings.dart';
import 'package:dpip/core/settings/eew_spoken_announcement_settings.dart';
import 'package:dpip/core/speech/speech_service.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_priority.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_town_levels.dart';
import 'package:dpip/features/earthquake/domain/eew/monitor_eew_announcement_controller.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_alert_tracker.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_box_grid.dart';
import 'package:dpip/features/earthquake/domain/rts/trem_station_repository.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_list_page.dart'
    show ReportListPage;
import 'package:dpip/features/earthquake/presentation/pages/report_replay/replay_eew_alert_card.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_replay/replay_map.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_replay/replay_status_bar.dart';
import 'package:dpip/features/earthquake/presentation/widgets/replay_eew_notice.dart';
import 'package:dpip/features/earthquake/replay_eew_probe.dart';
import 'package:dpip/features/earthquake/replay_session.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/base_map.dart';
import 'package:dpip/shared/map/scaffold/map_immersive.dart';
import 'package:dpip/shared/map/scaffold/map_immersive_chrome.dart';
import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:dpip/shared/seismic/spoken_intensity.dart';
import 'package:dpip/shared/widgets/intensity/intensity_legend.dart';
import 'package:dpip/shared/widgets/intensity/intensity_ranking_card.dart';
import 'package:dpip/shared/widgets/map/collapsible_map_legend.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:go_router/go_router.dart';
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
  /// estimate belongs to the map (`_ReplayMapState._updateAreaFill`; the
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
        return spokenEewEstimate(
          alert,
          fix == null ? null : geo.LatLng(fix.lat, fix.lng),
        );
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
                child: ReplayMap(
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
                                    final alerts = _session.eew.alerts;
                                    final maxEewLevel = legendCeiling(
                                      reportedMax: highestReportedLevel(alerts),
                                      paintedMax: _paintedMaxLevel.value,
                                    );
                                    return MapLegendCard(
                                      child: IntensityLegend(
                                        mode: alerts.hasUncancelled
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
                              return ReplayEewAlertCard(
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
                          ReplayStatusBar(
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
