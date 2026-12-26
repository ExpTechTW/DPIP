/// The status strip at the foot of the report replay: feed freshness, the
/// replay clock and the alert count.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/realtime_state.dart';
import 'package:dpip/core/realtime/replay_clock.dart';
import 'package:dpip/features/earthquake/presentation/eew_realtime_controller.dart';
import 'package:dpip/features/earthquake/presentation/rts_realtime_controller.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:material_ui/material_ui.dart';

/// Bottom status card: a freshness dot, the replay clock (tinted orange, the
/// legacy "this is replay, not live" signal), the RTS feed's status word when
/// not healthy, and an EEW alert count when one is active. While an alert is
/// active the whole strip turns red-on-`errorContainer` — the legacy
/// monitor's `MorphingSheet` did the same (`borderColor`/`backgroundColor` on
/// `activeEew.isNotEmpty`, binary rather than scaled by severity) — so it
/// reads as urgent even collapsed, not just the card above it.
class ReplayStatusBar extends StatefulWidget {
  const ReplayStatusBar({
    super.key,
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
  State<ReplayStatusBar> createState() => _ReplayStatusBarState();
}

class _ReplayStatusBarState extends State<ReplayStatusBar> {
  /// One subscription for the life of the bar. Building a fresh
  /// [Listenable.merge] inside the per-second clock builder attached and
  /// detached both feeds on every tick.
  late Listenable _feeds = Listenable.merge([widget.rts, widget.eew]);

  @override
  void didUpdateWidget(covariant ReplayStatusBar oldWidget) {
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

  Widget _buildContent(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final taipeiTime = AppTime.taipei(widget.clock.now());
    final timeText = clockSecondsFormat.format(taipeiTime);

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
