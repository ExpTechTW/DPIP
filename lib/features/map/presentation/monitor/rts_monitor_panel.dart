/// The 強震監視器 overlay UI: the active EEW alert as a card (tap to cycle
/// through more than one, same as the report replay page's map overlay) above
/// a bottom freshness strip showing the feed status, the snapshot time, and the
/// live latency (ms). The intensity legend lives on the scaffold via
/// [MapLayer.buildLegend].
library;

import 'dart:async';

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/build/demo_flags.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/realtime_notifier.dart';
import 'package:dpip/core/realtime/realtime_state.dart';
import 'package:dpip/core/settings/eew_spoken_announcement_settings.dart';
import 'package:dpip/core/settings/map_layer_visibility_controller.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/speech/speech_service.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_local_estimate.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_priority.dart';
import 'package:dpip/features/earthquake/domain/eew/monitor_eew_announcement_controller.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/earthquake/domain/rts/rts.dart';
import 'package:dpip/features/map/presentation/monitor/monitor_eew_card.dart';
import 'package:dpip/features/map/presentation/pages/map_page.dart';
import 'package:dpip/features/map/presentation/waveform/waveform_layer.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/base_map.dart';
import 'package:dpip/shared/map/camera/map_camera_handoff.dart';
import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:dpip/shared/seismic/spoken_intensity.dart';
import 'package:dpip/shared/widgets/eew/alert_cycle_chip.dart';
import 'package:dpip/shared/widgets/eew/eew_feed_down_notice.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The RTS layer's overlay, laid over the full map (via the scaffold's
/// `buildSheet` slot): the active EEW alert card above a freshness strip at
/// the bottom. Small so the map stays visible and interactive above it.
class RtsMonitorPanel extends StatefulWidget {
  const RtsMonitorPanel({
    super.key,
    required this.feed,
    required this.eew,
    required this.eewIndex,
  });

  final RealtimeNotifier<Rts> feed;
  final RealtimeNotifier<List<Eew>> eew;

  /// Which active alert the card shows — owned by [RtsMapLayer], not this
  /// widget, because the map's own area fill has to track the same
  /// selection (see `RtsMapLayer._updateAreaFill`).
  final ValueNotifier<int> eewIndex;

  /// Roughly how much of the map height the bottom status strip covers at rest.
  /// Declared (not measured) because the strip is a floating overlay, not a
  /// bounded child the scaffold can size; the map subtracts it when framing.
  static const double bottomStripFraction = 0.1;

  /// …and the whole stack (status strip + the single alert card) while an
  /// alert is active — deliberate framing subtracts this so an epicentre is
  /// never framed behind its own alert.
  static const double expandedBottomFraction = 0.45;

  @override
  State<RtsMonitorPanel> createState() => _RtsMonitorPanelState();
}

class _RtsMonitorPanelState extends State<RtsMonitorPanel>
    with WidgetsBindingObserver {
  /// Whether the map tab is the shell's visible one. The RTS feed keeps
  /// notifying at ~1 Hz behind other tabs (the polling itself must continue —
  /// it is a safety feed), but rebuilding a hidden panel for every poll is
  /// work nobody sees; a hidden notify becomes a no-op and the panel catches
  /// up in one build on return.
  bool _visible = true;
  VisibleTab? _visibleTab;
  MonitorEewAnnouncementController? _announcement;

  /// The user's on/off switch for the announcement, watched so flipping it
  /// takes effect on the alert already on screen rather than the next one.
  EewSpokenAnnouncementSettings? _speechSettings;
  AppLocalizations? _l10n;
  String _languageTag = 'zh-TW';
  AppLifecycleState? _lifecycleState;
  bool _demoWarningSubmitted = false;

  /// Where the listener is, for choosing which alert to speak: the OS's last
  /// cached fix once one has been read, the selected township until then.
  /// Speech cannot wait on a live GPS fix, and neither can the choice.
  LatLng? _lastFix;

  /// The CWA travel-time table once loaded, so the alert chosen to speak is
  /// judged on the same arrival the cards count down to.
  SeismicTravelTimeTable? _table;

  final ValueNotifier<int> _statusTick = ValueNotifier(0);
  final ValueNotifier<int> _eewTick = ValueNotifier(0);

  void _onFeed() {
    if (_visible && mounted) _statusTick.value++;
  }

  void _onEew() {
    _syncAnnouncement();
    if (_visible && mounted) {
      _eewTick.value++;
      _statusTick.value++;
    }
  }

  void _onEewIndex() {
    if (_visible && mounted) _eewTick.value++;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycleState = WidgetsBinding.instance.lifecycleState;
    widget.feed.addListener(_onFeed);
    widget.eew.addListener(_onEew);
    widget.eewIndex.addListener(_onEewIndex);
  }

  @override
  void didUpdateWidget(RtsMonitorPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.feed, widget.feed)) {
      oldWidget.feed.removeListener(_onFeed);
      widget.feed.addListener(_onFeed);
    }
    if (!identical(oldWidget.eew, widget.eew)) {
      oldWidget.eew.removeListener(_onEew);
      widget.eew.addListener(_onEew);
    }
    if (!identical(oldWidget.eewIndex, widget.eewIndex)) {
      oldWidget.eewIndex.removeListener(_onEewIndex);
      widget.eewIndex.addListener(_onEewIndex);
    }
    _syncAnnouncement();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _l10n = AppLocalizations.of(context);
    _languageTag = Localizations.localeOf(context).toLanguageTag();
    _announcement ??= _createAnnouncementController();
    final visibleTab = VisibleTabScope.of(context);
    if (!identical(visibleTab, _visibleTab)) {
      _visibleTab?.removeListener(_syncVisibility);
      _visibleTab = visibleTab;
      visibleTab?.addListener(_syncVisibility);
      _syncVisibility();
    }
    final speechSettings = context.read<EewSpokenAnnouncementSettings?>();
    if (!identical(speechSettings, _speechSettings)) {
      _speechSettings?.removeListener(_syncAnnouncement);
      _speechSettings = speechSettings;
      speechSettings?.addListener(_syncAnnouncement);
    }
    _syncAnnouncement();
  }

  MonitorEewAnnouncementController? _createAnnouncementController() {
    // Nullable reads keep this leaf widget independently testable; the app's
    // core provider list always supplies both services.
    final speech = context.read<SpeechService?>();
    final notifications = context.read<NotificationService?>();
    if (speech == null || notifications == null) return null;
    final location = context.read<LocationService>();
    unawaited(
      location.lastKnownFix().then((fix) {
        if (fix != null) _lastFix = LatLng(fix.lat, fix.lng);
      }),
    );
    context.read<Future<SeismicTravelTimeTable>>().then((table) {
      _table = table;
    });
    return MonitorEewAnnouncementController(
      speech,
      notifications.foregroundEewGate,
      (alert) async {
        // A warning cannot wait on a live GPS timeout. Use the OS's recent
        // cached fix; when none is fresh enough, announce the EEW max instead.
        final fix = await location.lastKnownFix();
        if (fix == null) {
          return (scale: alert.info.max.clamp(0, 9), isLocal: false);
        }
        _lastFix = LatLng(fix.lat, fix.lng);
        final estimate = estimateLocalShaking(alert, LatLng(fix.lat, fix.lng));
        return (scale: estimate.scale, isLocal: true);
      },
      // The same choice the Home card makes: the alert whose S wave is still
      // on its way to the listener, then the strongest there, then the newest.
      primary: (alerts) => primaryEew(
        alerts,
        now: AppTime.utc,
        observer: _rankObserver(),
        table: _table,
      )!,
    );
  }

  /// [_lastFix], or the selected township's centroid without one.
  LatLng? _rankObserver() {
    final fix = _lastFix;
    if (fix != null || !mounted) return fix;
    final code = context.read<RegionStore>().selectedCode;
    final town = code == null
        ? null
        : context.read<TownDirectory>().byCode(code);
    return town == null ? null : LatLng(town.lat, town.lng);
  }

  void _syncVisibility() {
    final visible = _visibleTab?.isOnScreen(MapPage.tabIndex) ?? true;
    if (visible == _visible) return;
    _visible = visible;
    _syncAnnouncement();
    // Coming back: catch up both subtrees in one frame.
    if (visible && mounted) {
      _eewTick.value++;
      _statusTick.value++;
    }
  }

  /// Sound must use a stricter visibility check than rendering. This widget
  /// can be mounted before the shell installs [VisibleTabScope], and treating
  /// that transient state as visible would announce an alert from a map branch
  /// the user has not opened yet.
  bool get _isMonitorOnScreen =>
      _visibleTab?.isOnScreen(MapPage.tabIndex) ?? false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
    _syncAnnouncement();
  }

  void _syncAnnouncement() {
    final controller = _announcement;
    final l10n = _l10n;
    if (controller == null || l10n == null) return;
    final foreground =
        _lifecycleState == null || _lifecycleState == AppLifecycleState.resumed;
    // Absent provider means a test that supplied none — stay silent, matching
    // the default. Switching off deactivates the controller, which stops any
    // phrase in flight and releases the notification the gate was holding, so
    // the warning sound is never delayed by a setting the user just turned off.
    final speechEnabled = _speechSettings?.enabled ?? false;
    controller.setActive(speechEnabled && _isMonitorOnScreen && foreground);
    controller.update(
      widget.eew.state,
      languageTag: _languageTag,
      format: (estimate) {
        final intensity = spokenIntensityLabel(estimate.scale, _languageTag);
        return estimate.isLocal
            ? l10n.eewSpokenLocalIntensity(intensity)
            : l10n.eewSpokenMaxIntensity(intensity);
      },
    );
    _submitDemoWarning(l10n);
  }

  void _submitDemoWarning(AppLocalizations l10n) {
    final foreground =
        _lifecycleState == null || _lifecycleState == AppLifecycleState.resumed;
    if (!kMonitorDemoSoundEnabled ||
        _demoWarningSubmitted ||
        !_isMonitorOnScreen ||
        !foreground) {
      return;
    }
    final state = widget.eew.state;
    final alerts = state.data?.uncancelled;
    if (state.status != RealtimeStatus.live ||
        alerts == null ||
        alerts.isEmpty) {
      return;
    }
    _demoWarningSubmitted = true;
    final intensity = spokenIntensityLabel(
      alerts.first.info.max.clamp(0, 9),
      _languageTag,
    );
    unawaited(
      context.read<NotificationService>().showDebugEewWarning(
        title: l10n.mapLayerMonitor,
        body: l10n.eewSpokenMaxIntensity(intensity),
      ),
    );
  }

  /// Whether the monitor is watching and sees nothing: a live frame with no
  /// station alerting, and no EEW.
  bool get _calm {
    final RealtimeState(:status, data: frame) = widget.feed.state;
    return status == RealtimeStatus.live &&
        frame != null &&
        !frame.stations.values.any((station) => station.alert) &&
        (widget.eew.state.data?.isEmpty ?? true);
  }

  @override
  void dispose() {
    widget.feed.removeListener(_onFeed);
    widget.eew.removeListener(_onEew);
    widget.eewIndex.removeListener(_onEewIndex);
    _statusTick.dispose();
    _eewTick.dispose();
    _visibleTab?.removeListener(_syncVisibility);
    _speechSettings?.removeListener(_syncAnnouncement);
    WidgetsBinding.instance.removeObserver(this);
    _announcement?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ValueListenableBuilder<int>(
                valueListenable: _eewTick,
                builder: (context, _, _) => _EewAlert(
                  eew: widget.eew,
                  index: widget.eewIndex.value,
                  onCycle: (next) => widget.eewIndex.value = next,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ValueListenableBuilder<int>(
                valueListenable: _statusTick,
                builder: (context, _, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_calm) const _SpectrogramHint(),
                    _StatusBar(state: widget.feed.state, eew: widget.eew),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Felt something?" — the way from a calm monitor to the spectrogram layer,
/// where shaking that alerted no station may still show. Nothing when the user
/// hid that layer.
class _SpectrogramHint extends StatelessWidget {
  const _SpectrogramHint();

  @override
  Widget build(BuildContext context) {
    // Nullable, as this leaf's other reads are.
    final hidden = context.select<MapLayerVisibilityController?, bool>(
      (v) => v?.isHidden(WaveformMapLayer.layerId) ?? false,
    );
    if (hidden) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: TextButton.icon(
        style: TextButton.styleFrom(
          backgroundColor: colors.surface.withValues(alpha: 0.94),
          visualDensity: VisualDensity.compact,
        ),
        onPressed: () => context.read<MapCameraHandoff>().request(
          BaseMap.taiwanBounds,
          layerId: WaveformMapLayer.layerId,
        ),
        iconAlignment: IconAlignment.end,
        icon: const Icon(Icons.arrow_forward),
        label: Text(AppLocalizations.of(context).monitorSpectrogramHint),
      ),
    );
  }
}

/// One active EEW alert as a card — tapping it cycles through the rest of the
/// active set (parallel earthquakes, overlapping reports), same UX as the
/// report replay page's map overlay. Renders nothing when calm or when the
/// feed has aged past live — a stale alert must never be presented as a
/// current one.
class _EewAlert extends StatelessWidget {
  const _EewAlert({
    required this.eew,
    required this.index,
    required this.onCycle,
  });

  final RealtimeNotifier<List<Eew>> eew;

  /// Which alert to show; clamped modulo the active count below, so a report
  /// leaving the set mid-cycle can't point past the list.
  final int index;

  /// Reports the next index to show once the card is tapped.
  final ValueChanged<int> onCycle;

  @override
  Widget build(BuildContext context) {
    final state = eew.state;
    final alerts = state.data;
    if (state.status != RealtimeStatus.live ||
        alerts == null ||
        alerts.isEmpty) {
      return const SizedBox.shrink();
    }
    final current = index % alerts.length;
    return MonitorEewCard(
      alert: alerts[current],
      trailing: alerts.length > 1
          ? AlertCycleChip(position: current + 1, count: alerts.length)
          : null,
      onTap: alerts.length > 1
          ? () => onCycle((current + 1) % alerts.length)
          : null,
    );
  }
}

/// A compact bottom card: status dot + title + the snapshot time, then the live
/// latency in milliseconds (or the feed status word when not live) — and,
/// under that, a line saying the EEW feed is down whenever it is stale or
/// offline, since the dot and the latency describe the RTS feed alone. While
/// an EEW alert is active it turns red-on-`errorContainer` as a whole — the
/// legacy monitor's `MorphingSheet` did the same (`borderColor`/
/// `backgroundColor` on `activeEew.isNotEmpty`, binary rather than scaled by
/// severity) — so the strip reads as urgent even collapsed, not just the card
/// above it. A cancelled alert does not count: the strip goes back to calm the
/// moment nothing still in progress is left.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.state, required this.eew});

  final RealtimeState<Rts> state;
  final RealtimeNotifier<List<Eew>> eew;

  /// Formats `HH:mm:ss` without `DateFormat` parsing overhead at 1 Hz.
  static String _formatClock(DateTime wall) {
    String two(int v) => v < 10 ? '0$v' : '$v';
    return '${two(wall.hour)}:${two(wall.minute)}:${two(wall.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final hasActiveEew =
        eew.state.status == RealtimeStatus.live &&
        (eew.state.data?.hasUncancelled ?? false);

    final time = state.data?.time ?? 0;
    final hasData = time != 0;

    // Snapshot wall-clock (UTC+8) and the feed's latency behind the SNTP-
    // corrected clock — both on the server clock, so the lag is device-skew
    // immune. Latency floored at 0 against sub-sync jitter.
    final dataTime = hasData
        ? _formatClock(
            AppTime.taipei(
              DateTime.fromMillisecondsSinceEpoch(time, isUtc: true),
            ),
          )
        : null;
    final raw = AppTime.utc.millisecondsSinceEpoch - time;
    final int? delayMs = hasData ? (raw < 0 ? 0 : raw) : null;

    // Freshness is spoken as text (not colour alone, for colour-blind users).
    // Only a *live* feed shows a latency (green < 1 s, orange < 2 s, red beyond);
    // stale/offline/connecting show the status word instead.
    final (
      Color dot,
      String trailing,
      Color trailingColor,
    ) = switch (state.status) {
      RealtimeStatus.live => (
        Colors.green,
        delayMs == null ? l10n.monitorWaiting : l10n.monitorDelay('$delayMs'),
        _delayColor(delayMs),
      ),
      RealtimeStatus.stale => (Colors.amber, l10n.feedStale, colors.tertiary),
      RealtimeStatus.offline => (Colors.red, l10n.feedOffline, colors.error),
      RealtimeStatus.connecting => (
        Colors.grey,
        l10n.feedConnecting,
        colors.onSurfaceVariant,
      ),
    };

    final onTint = hasActiveEew ? colors.onErrorContainer : null;
    // The strip names the RTS feed's state only; the EEW feed has one of its
    // own, and with it down the empty space above the strip — no alert card
    // — would otherwise read as "no earthquake".
    final eewStatus = eew.state.status;
    final eewDown = EewFeedDownNotice.isDown(eewStatus);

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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              LegendDot(color: dot),
              const SizedBox(width: AppSpacing.sm),
              // Yields to the trailing readouts so a long locale or large text scale
              // ellipsises the title instead of overflowing the row.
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
              if (dataTime != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Text(
                  dataTime,
                  maxLines: 1,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: onTint ?? colors.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
              const SizedBox(width: AppSpacing.sm),
              Text(
                trailing,
                maxLines: 1,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: onTint ?? trailingColor,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          if (eewDown) ...[
            const SizedBox(height: AppSpacing.xs),
            EewFeedDownNotice.inline(status: eewStatus),
          ],
        ],
      ),
    );
  }

  /// The latency reading's colour by how far behind the feed is: green under
  /// 1 s, orange under 2 s, red beyond.
  Color _delayColor(int? ms) {
    if (ms == null) return Colors.grey;
    if (ms < 1000) return Colors.green;
    if (ms < 2000) return Colors.orange;
    return Colors.red;
  }
}
