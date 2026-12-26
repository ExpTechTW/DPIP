/// The 強震監視器 status strip: whether the RTS feed is live, the time of its
/// snapshot, and how far behind it is.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/realtime_notifier.dart';
import 'package:dpip/core/realtime/realtime_state.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/rts/rts.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/eew/eew_feed_down_notice.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:material_ui/material_ui.dart';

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
class MonitorStatusBar extends StatelessWidget {
  const MonitorStatusBar({super.key, required this.state, required this.eew});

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

    final (dot, trailing, trailingColor) = _readout(l10n, colors, delayMs);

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
          _feedRow(
            l10n,
            theme,
            onTint: onTint,
            dot: dot,
            dataTime: dataTime,
            trailing: trailing,
            trailingColor: trailingColor,
          ),
          if (eewDown) ...[
            const SizedBox(height: AppSpacing.xs),
            EewFeedDownNotice.inline(status: eewStatus),
          ],
        ],
      ),
    );
  }

  /// The status dot, what stands at the end of the row, and its colour.
  ///
  /// Freshness is spoken as text (not colour alone, for colour-blind users).
  /// Only a *live* feed shows a latency (green < 1 s, orange < 2 s, red beyond);
  /// stale/offline/connecting show the status word instead.
  (Color, String, Color) _readout(
    AppLocalizations l10n,
    ColorScheme colors,
    int? delayMs,
  ) => switch (state.status) {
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

  /// Dot, title, snapshot time, and the latency or the status word. [onTint]
  /// overrides every text colour while the strip is tinted for an alert.
  Widget _feedRow(
    AppLocalizations l10n,
    ThemeData theme, {
    required Color? onTint,
    required Color dot,
    required String? dataTime,
    required String trailing,
    required Color trailingColor,
  }) {
    final colors = theme.colorScheme;
    return Row(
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
