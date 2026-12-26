/// What every release-highlight slide is made of: how its text and icon are
/// looked up, the full-page frame it sits on, and the pills of its header.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// The tag of the active locale, e.g. `zh_Hant`, `en`.
String localeTagOf(BuildContext context) =>
    Localizations.localeOf(context).toLanguageTag().replaceAll('-', '_');

/// Material icon for a card's `ReleaseHighlightCard.icon` name.
IconData highlightIcon(String name) => switch (name) {
  'bolt' => Icons.bolt_outlined,
  'data_saver' => Icons.data_saver_on_outlined,
  'battery_saver' => Icons.battery_saver_outlined,
  'rocket_launch' => Icons.rocket_launch_outlined,
  'map' => Icons.map_outlined,
  'my_location' => Icons.my_location_outlined,
  'access_time' => Icons.access_time_outlined,
  'shield' => Icons.shield_outlined,
  'verified' => Icons.verified_outlined,
  'route' => Icons.alt_route_outlined,
  'stream' => Icons.stream_outlined,
  'storage' => Icons.storage_outlined,
  'layers' => Icons.layers_outlined,
  'query_stats' => Icons.query_stats_outlined,
  'rule' => Icons.rule_outlined,
  'receipt_long' => Icons.receipt_long_outlined,
  'straighten' => Icons.straighten_outlined,
  'bug_report' => Icons.bug_report_outlined,
  'notifications_active' => Icons.notifications_active_outlined,
  'wb_sunny' => Icons.wb_sunny_outlined,
  'crisis_alert' => Icons.crisis_alert_outlined,
  'share' => Icons.share_outlined,
  'timeline' => Icons.timeline_outlined,
  'smart_toy' => Icons.smart_toy_outlined,
  'vibration' => Icons.vibration_outlined,
  'auto_awesome' => Icons.auto_awesome_outlined,
  _ => Icons.question_mark_outlined,
};

/// The quiet hairline colour around a slide's tiles.
Color highlightHairline(ColorScheme colors) => colors.outlineVariant.withValues(
  alpha: colors.brightness == Brightness.dark ? 0.30 : 0.48,
);

/// Edge-to-edge full-page scroll surface directly on the scaffold canvas (no
/// outer boxed card frame).
class HighlightPageScroll extends StatelessWidget {
  const HighlightPageScroll({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.md,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      child: child,
    );
  }
}

/// A tinted pill naming the deck.
class HighlightAccentPill extends StatelessWidget {
  const HighlightAccentPill({
    super.key,
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: isDark ? 0.16 : 0.10),
        borderRadius: AppRadius.large,
        border: Border.all(
          color: colors.primary.withValues(alpha: isDark ? 0.32 : 0.22),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: colors.primary),
          const SizedBox(width: AppSpacing.xs + 2),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A neutral pill naming the versions the deck spans.
class HighlightSpanPill extends StatelessWidget {
  const HighlightSpanPill({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.72),
        borderRadius: AppRadius.large,
      ),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: colors.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Which slide of how many this is.
class HighlightStepBadge extends StatelessWidget {
  const HighlightStepBadge({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: AppRadius.large,
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          color: colors.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
