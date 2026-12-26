/// Live EEW alert section for the home sheet — the highest-priority card on the
/// dashboard, shown only while an alert is actually active.
///
/// Consumes the feed through its **core** supertype [RealtimeNotifier] (which
/// `earthquakeProviders` also registers), so this feature never imports the
/// earthquake feature's presentation — same seam the map's RTS layer uses. The
/// card's numbers come from the shared domain math (`estimateLocalShaking`), the
/// same source the earthquake monitor's card uses, so the two can't drift.
///
/// Gated on feed liveness as well as alert presence: a stale/offline feed's
/// alerts may no longer describe the current situation, and a safety feed that
/// aged out must never present its last snapshot as now — so a stale/offline
/// feed shows [EewFeedDownNotice] instead of any alert, and never nothing,
/// which would read as calm. Calm (a live feed with no alert, or one still
/// making its first connection) renders nothing at all, so the sheet's
/// ordinary layout is untouched outside an earthquake.
///
/// A cancelled alert is shown as cancelled — a neutral card with no severity
/// border, no local estimate and no countdown — and only while nothing still
/// in progress outranks it.
library;

import 'dart:async';

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/realtime_notifier.dart';
import 'package:dpip/core/realtime/realtime_state.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_local_estimate.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_priority.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:dpip/shared/widgets/async/second_ticker.dart';
import 'package:dpip/shared/widgets/eew/eew_cancelled_notice.dart';
import 'package:dpip/shared/widgets/eew/eew_estimate_tile.dart';
import 'package:dpip/shared/widgets/eew/eew_feed_down_notice.dart';
import 'package:dpip/shared/widgets/intensity/intensity_badge.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// A live EEW alert block: a small header row and the primary alert's card.
/// Tapping the card opens the full earthquake monitor ([AppRoutes.eew]).
class HomeEewSection extends StatelessWidget {
  const HomeEewSection({
    super.key,
    this.reveal = 0,
    this.sky,
    this.weatherMode = WeatherMode.auto,
  });

  final double reveal;
  final Color? sky;
  final WeatherMode weatherMode;

  /// Whether this section renders anything right now — the same check
  /// [build] gates on, exposed so `HomeContent` can decide whether to
  /// reserve a gap after it without re-deriving (and risking drifting from)
  /// the same liveness condition.
  static bool isActive(BuildContext context) =>
      // `select`, not `watch`: the caller (`HomeContent`'s scroll-driven panel
      // builder) only needs the boolean, and a plain watch rebuilt that whole
      // panel on every EEW serial update. Same answer, rebuilt only when the
      // answer flips.
      context.select<RealtimeNotifier<List<Eew>>, bool>((controller) {
        final state = controller.state;
        if (EewFeedDownNotice.isDown(state.status)) return true;
        final alerts = state.data;
        return state.status == RealtimeStatus.live &&
            alerts != null &&
            alerts.isNotEmpty;
      });

  @override
  Widget build(BuildContext context) {
    final (:status, :alerts) = context
        .select<
          RealtimeNotifier<List<Eew>>,
          ({RealtimeStatus status, List<Eew>? alerts})
        >((c) => (status: c.state.status, alerts: c.state.data));
    // A feed that has aged past live never shows its alerts — the stale case
    // must not masquerade as a current alert — but it does not go quiet
    // either: calm renders nothing, so a silent dead feed would read as calm.
    if (EewFeedDownNotice.isDown(status)) {
      return EewFeedDownNotice(status: status);
    }
    // No alert — render nothing.
    if (status != RealtimeStatus.live || alerts == null || alerts.isEmpty) {
      return const SizedBox.shrink();
    }
    return _EewSectionBody(
      alerts: alerts,
      palette: HomeWeatherPalette.resolve(
        Theme.of(context).colorScheme,
        reveal: reveal,
        sky: sky,
        weatherMode: weatherMode,
      ),
    );
  }
}

class _EewSectionBody extends StatelessWidget {
  const _EewSectionBody({required this.alerts, required this.palette});

  final List<Eew> alerts;
  final HomeWeatherPalette palette;

  @override
  Widget build(BuildContext context) {
    // No section header outside the card: the space between the sheet's cards
    // is the scroll-dimmed weather sky (`_SheetSky`), not a
    // surface, and it is dimmed precisely so the solid plates carry the
    // reading. Bare theme-ink text there is unreadable in the light theme —
    // near-black `onSurface` on a 45 %-dimmed sky. The title lives inside the
    // card instead, exactly like every sibling section's.
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.pushNamed(AppRoutes.eew),
        child: _EewAlertCard(alerts: alerts, palette: palette),
      ),
    );
  }
}

/// The home sheet's alert card — a condensed version of the monitor page's
/// `EewCard`, sharing its domain math. The S-wave countdown ticks against the
/// calibrated [AppTime] clock and stops updating on dispose.
///
/// Shows one alert: the most relevant of [alerts] to where the user is
/// ([rankEews]) — re-chosen every tick, because "whose S wave has not arrived
/// yet" changes with the clock, not with the feed.
class _EewAlertCard extends StatefulWidget {
  const _EewAlertCard({required this.alerts, required this.palette});

  final List<Eew> alerts;
  final HomeWeatherPalette palette;

  @override
  State<_EewAlertCard> createState() => _EewAlertCardState();
}

class _EewAlertCardState extends State<_EewAlertCard> with SecondTicker {
  /// The home shell wraps hidden tabs in `TickerMode(enabled: false)`; a
  /// Timer is not a Ticker, so without this gate the countdown kept rebuilding
  /// behind whichever tab the user switched to during an alert.
  @override
  bool get secondTickerActive => TickerMode.valuesOf(context).enabled;

  /// The CWA P/S travel-time table once it resolves — the countdown settles on
  /// the table's arrival time the moment it loads (see [estimateLocalShaking]).
  SeismicTravelTimeTable? _table;

  /// The user's GPS fix, resolved once on mount — the estimate is for where
  /// the user actually is, not the selected township's centroid.
  LatLng? _fix;

  /// The countdown the last build showed — what the ticks are aligned to.
  SWaveCountdown? _countdown;

  @override
  bool secondTickerShouldContinue(DateTime now) =>
      _countdown != null && !_countdown!.arrivedAt(now);

  /// Redraw exactly when the seconds shown change — on whole seconds before
  /// the arrival, not of the clock — so "arrived" lands on the instant.
  @override
  Duration secondTickerDelay(DateTime now) =>
      _countdown?.untilNextChangeAt(now) ?? super.secondTickerDelay(now);

  @override
  void initState() {
    super.initState();
    context.read<Future<SeismicTravelTimeTable>>().then((table) {
      if (mounted) setState(() => _table = table);
    });
    context.read<LocationService>().currentFix().then((fix) {
      if (mounted && fix != null) {
        setState(() => _fix = LatLng(fix.lat, fix.lng));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    // The observer point is the user's GPS fix when one is available, else the
    // selected township's centroid — same resolution the home weather uses.
    // 全國 (or 所在地 without a GPS fix) has no point to estimate for, so the
    // local tiles drop rather than invent one.
    final code = context.select<RegionStore, String?>((s) => s.selectedCode);
    final town = code == null
        ? null
        : context.read<TownDirectory>().byCode(code);
    final observer = _fix ?? (town == null ? null : LatLng(town.lat, town.lng));
    // The ranking estimates each alert at the observer anyway, so the chosen
    // one's estimate is reused rather than computed twice. A cancelled event
    // has none — computing one would put a number on screen for an earthquake
    // the agency has just said is not happening — and ranks last, so it is
    // shown only when nothing still in progress is left.
    final now = secondTickerNow();
    final primary = rankEews(
      widget.alerts,
      now: now,
      observer: observer,
      table: _table,
    ).first;
    final alert = primary.alert;
    final info = alert.info;
    final cancelled = alert.isCancelled;
    final estimate = primary.estimate;

    final originUtc = DateTime.fromMillisecondsSinceEpoch(info.time);
    final maxIntensity = Intensity.displayForReport(info.max, originUtc);
    final countdown = primary.countdown;
    if (countdown != _countdown) {
      _countdown = countdown;
      realignSecondTicker();
    }
    final arrived = countdown != null && countdown.arrivedAt(now);

    return Card(
      color: widget.palette.cardFill,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.medium,
        // Unlike the 地震頁 list (every row is already an EEW card, so the
        // colour would be redundant), this one sits on the home dashboard
        // among unrelated sections — it needs to stand out on its own, so it
        // keeps the severity border the map monitor's card also carries.
        side: BorderSide(
          color: cancelled
              ? colors.outline
              : IntensityColors.discrete(maxIntensity.colorLevel),
          width: 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  cancelled
                      ? Icons.cancel_outlined
                      : Icons.warning_amber_outlined,
                  size: 18,
                  color: cancelled ? widget.palette.secondary : colors.error,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.eewTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: widget.palette.foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  l10n.eewSerial(alert.serial),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: widget.palette.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: Text(
                    info.location,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: widget.palette.foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                if (cancelled)
                  const EewCancelledTag()
                else
                  IntensityBadge(
                    label: maxIntensity.label,
                    color: IntensityColors.discrete(maxIntensity.colorLevel),
                    size: 32,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.eewSummary(
                info.magnitude.toStringAsFixed(1),
                info.depth.toStringAsFixed(0),
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: widget.palette.secondary,
              ),
            ),
            if (cancelled) ...[
              const SizedBox(height: AppSpacing.sm),
              const EewCancelledNotice(),
            ] else if (estimate != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: EewEstimateTile(
                      label: l10n.eewLocalIntensity,
                      value: Intensity.label(estimate.scale),
                      background: IntensityColors.discrete(estimate.scale),
                      foreground: IntensityColors.onDiscrete(estimate.scale),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: EewEstimateTile(
                      label: l10n.eewSWave,
                      value: arrived
                          ? l10n.eewArrived
                          : l10n.eewCountdown(
                              countdown?.secondsLeftAt(now) ?? 0,
                            ),
                      background: EewEstimateTile.alertRed(),
                      foreground: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
