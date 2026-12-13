/// Full-page editorial overview slides and full-page technical deep-dive
/// specification pages for release-highlight decks.
///
/// Pages breathe directly on the scaffold canvas (no outer floating card
/// frame), pairing full-width authentic visual specimens with crisp typography.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals.dart';
import 'package:material_ui/material_ui.dart';

/// The tag of the active locale, e.g. `zh_Hant`, `en`.
String localeTagOf(BuildContext context) =>
    Localizations.localeOf(context).toLanguageTag().replaceAll('-', '_');

/// Material icon for a card's [ReleaseHighlightCard.icon] name.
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

Color _hairline(ColorScheme colors) => colors.outlineVariant.withValues(
  alpha: colors.brightness == Brightness.dark ? 0.30 : 0.48,
);

// ---------------------------------------------------------------------------
// Overview deck: full-page cover + full-page authentic feature pages
// ---------------------------------------------------------------------------

/// Full-page cover (page 0) for the Overview deck — bold editorial version
/// header paired with a clean two-column index to jump to any feature page.
class ReleaseHighlightCoverSlide extends StatelessWidget {
  const ReleaseHighlightCoverSlide({
    super.key,
    required this.deck,
    required this.badgeLabel,
    required this.onSelectCard,
  });

  final HighlightDeck deck;
  final String badgeLabel;
  final ValueChanged<int> onSelectCard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tag = localeTagOf(context);

    return _FullPageScroll(
      key: const ValueKey('highlight-cover-normal'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _AccentPill(icon: Icons.auto_awesome_outlined, label: badgeLabel),
              const _SpanPill(label: '26.4 → 27.1'),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Semantics(
            header: true,
            child: Text(
              localized(deck.title, tag),
              style: theme.textTheme.headlineLarge?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                height: 1.16,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          Text(
            localized(deck.subtitle, tag),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.55,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          for (var i = 0; i < deck.cards.length; i += 2) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm + 2),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _CoverBentoTile(
                      index: i + 1,
                      card: deck.cards[i],
                      tag: tag,
                      onTap: () => onSelectCard(i),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm + 2),
                  Expanded(
                    child: i + 1 < deck.cards.length
                        ? _CoverBentoTile(
                            index: i + 2,
                            card: deck.cards[i + 1],
                            tag: tag,
                            onTap: () => onSelectCard(i + 1),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CoverBentoTile extends StatelessWidget {
  const _CoverBentoTile({
    required this.index,
    required this.card,
    required this.tag,
    required this.onTap,
  });

  final int index;
  final ReleaseHighlightCard card;
  final String tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Material(
      color: isDark ? colors.surfaceContainer : colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.medium,
        side: BorderSide(color: _hairline(colors), width: 0.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox.square(
                    dimension: 32,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(
                          alpha: isDark ? 0.16 : 0.10,
                        ),
                        borderRadius: AppRadius.small,
                      ),
                      child: Icon(
                        highlightIcon(card.icon),
                        size: 17,
                        color: colors.primary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    index.toString().padLeft(2, '0'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant.withValues(alpha: 0.7),
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm + 2),
              Text(
                localized(card.title, tag),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-page Overview feature slide: leads with editorial heading, full-width
/// authentic live/native visual showcase, concise takeaway, and compact tags.
class ReleaseHighlightOverviewSlide extends StatelessWidget {
  const ReleaseHighlightOverviewSlide({
    super.key,
    required this.card,
    required this.step,
    required this.totalSteps,
    this.deepDiveLabel,
    this.onOpenDeepDive,
  });

  final ReleaseHighlightCard card;
  final int step;
  final int totalSteps;
  final String? deepDiveLabel;
  final VoidCallback? onOpenDeepDive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final tag = localeTagOf(context);
    final headline = card.headline == null
        ? null
        : localized(card.headline!, tag);
    final body = card.body == null ? null : localized(card.body!, tag);
    final visual = buildHighlightVisual(card: card, localeTag: tag);
    final stepText =
        '${step.toString().padLeft(2, '0')} / ${totalSteps.toString().padLeft(2, '0')}';

    return _FullPageScroll(
      key: ValueKey('highlight-slide-${card.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 34,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(
                      alpha: isDark ? 0.16 : 0.10,
                    ),
                    borderRadius: AppRadius.small,
                  ),
                  child: Icon(
                    highlightIcon(card.icon),
                    size: 18,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              _StepBadge(text: stepText),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            header: true,
            child: Text(
              localized(card.title, tag),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                height: 1.2,
              ),
            ),
          ),
          if (visual != null) ...[
            const SizedBox(height: AppSpacing.lg),
            visual,
          ] else if (card.stat != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _StatCallout(
              stat: localized(card.stat!, tag),
              label: card.statLabel == null
                  ? null
                  : localized(card.statLabel!, tag),
            ),
          ],
          if (headline != null) ...[
            const SizedBox(height: AppSpacing.lg + 2),
            Text(
              headline,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ],
          if (body != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              body,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.58,
              ),
            ),
          ],
          if (card.highlights.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md + 2),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final item in card.highlights)
                  _HighlightChip(text: localized(item, tag)),
              ],
            ),
          ],
          if (deepDiveLabel != null && onOpenDeepDive != null) ...[
            const SizedBox(height: AppSpacing.xl),
            _DeepDiveBridgeRow(label: deepDiveLabel!, onTap: onOpenDeepDive!),
          ],
        ],
      ),
    );
  }
}

class _HighlightChip extends StatelessWidget {
  const _HighlightChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs + 3,
      ),
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceContainer : colors.surfaceContainerLow,
        borderRadius: AppRadius.small,
        border: Border.all(color: _hairline(colors), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: colors.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              text,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeepDiveBridgeRow extends StatelessWidget {
  const _DeepDiveBridgeRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Material(
      color: colors.primary.withValues(alpha: isDark ? 0.14 : 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.medium,
        side: BorderSide(
          color: colors.primary.withValues(alpha: isDark ? 0.34 : 0.24),
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Icon(Icons.code_outlined, size: 18, color: colors.primary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(Icons.arrow_forward, size: 18, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Deep-dive engineering deck: full-page cover + full-page specification slides
// ---------------------------------------------------------------------------

/// Full-page cover (page 0) for the separated Deep Dive engineering page.
class ReleaseHighlightTechCoverSlide extends StatelessWidget {
  const ReleaseHighlightTechCoverSlide({
    super.key,
    required this.deck,
    required this.badgeLabel,
    required this.onSelectCard,
  });

  final HighlightDeck deck;
  final String badgeLabel;
  final ValueChanged<int> onSelectCard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tag = localeTagOf(context);

    return _FullPageScroll(
      key: const ValueKey('highlight-cover-advanced'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _AccentPill(icon: Icons.code_outlined, label: badgeLabel),
              const _SpanPill(label: 'v26.4 → 27.1'),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Semantics(
            header: true,
            child: Text(
              localized(deck.title, tag),
              style: theme.textTheme.headlineLarge?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                height: 1.18,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          Text(
            localized(deck.subtitle, tag),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.55,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Divider(height: 1, thickness: 0.8, color: _hairline(colors)),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < deck.cards.length; i++) ...[
            _TechIndexRow(
              index: i + 1,
              card: deck.cards[i],
              tag: tag,
              onTap: () => onSelectCard(i),
            ),
            if (i < deck.cards.length - 1)
              Divider(
                height: 1,
                thickness: 0.6,
                indent: 40,
                color: _hairline(colors).withValues(alpha: 0.6),
              ),
          ],
        ],
      ),
    );
  }
}

class _TechIndexRow extends StatelessWidget {
  const _TechIndexRow({
    required this.index,
    required this.card,
    required this.tag,
    required this.onTap,
  });

  final int index;
  final ReleaseHighlightCard card;
  final String tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: AppRadius.small,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.sm + 2,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  index.toString().padLeft(2, '0'),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant.withValues(alpha: 0.7),
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              SizedBox.square(
                dimension: 30,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest.withValues(
                      alpha: isDark ? 0.65 : 0.78,
                    ),
                    borderRadius: AppRadius.small,
                  ),
                  child: Icon(
                    highlightIcon(card.icon),
                    size: 16,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  localized(card.title, tag),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: colors.onSurfaceVariant.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-page Deep Dive engineering spec slide — full implementation summary,
/// file paths, key/value technical details, and verifiable numbers.
class ReleaseHighlightTechSlide extends StatelessWidget {
  const ReleaseHighlightTechSlide({
    super.key,
    required this.card,
    required this.step,
    required this.totalSteps,
  });

  final ReleaseHighlightCard card;
  final int step;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final tag = localeTagOf(context);
    final body = card.body == null ? null : localized(card.body!, tag);
    final stepText =
        '${step.toString().padLeft(2, '0')} / ${totalSteps.toString().padLeft(2, '0')}';

    return _FullPageScroll(
      key: ValueKey('highlight-slide-${card.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 38,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest.withValues(
                      alpha: isDark ? 0.72 : 0.85,
                    ),
                    borderRadius: AppRadius.small,
                  ),
                  child: Icon(
                    highlightIcon(card.icon),
                    size: 19,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              _StepBadge(text: stepText),
            ],
          ),
          const SizedBox(height: AppSpacing.md + 2),
          Semantics(
            header: true,
            child: Text(
              localized(card.title, tag),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.35,
                height: 1.24,
              ),
            ),
          ),
          if (body != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              body,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.65,
              ),
            ),
          ],
          if (card.details.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            _TechnicalDetails(details: card.details, tag: tag),
          ],
          if (card.stats.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            _StatRows(stats: card.stats, tag: tag),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared full-page layout & typography pieces
// ---------------------------------------------------------------------------

/// Edge-to-edge full-page scroll surface directly on the scaffold canvas (no
/// outer boxed card frame).
class _FullPageScroll extends StatelessWidget {
  const _FullPageScroll({super.key, required this.child});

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

class _AccentPill extends StatelessWidget {
  const _AccentPill({required this.icon, required this.label});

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

class _SpanPill extends StatelessWidget {
  const _SpanPill({required this.label});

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

class _StepBadge extends StatelessWidget {
  const _StepBadge({required this.text});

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

class _StatCallout extends StatelessWidget {
  const _StatCallout({required this.stat, this.label});

  final String stat;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md + 2,
      ),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: AppRadius.medium,
        border: Border.all(
          color: colors.primary.withValues(alpha: isDark ? 0.30 : 0.22),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            stat,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (label != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              label!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TechnicalDetails extends StatelessWidget {
  const _TechnicalDetails({required this.details, required this.tag});

  final List<HighlightDetail> details;
  final String tag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceContainer : colors.surfaceContainerLow,
        borderRadius: AppRadius.medium,
        border: Border.all(color: _hairline(colors), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < details.length; i++) ...[
            if (i > 0) ...[
              const SizedBox(height: AppSpacing.sm + 2),
              Divider(height: 1, thickness: 0.7, color: _hairline(colors)),
              const SizedBox(height: AppSpacing.sm + 2),
            ],
            Text(
              localized(details[i].key, tag),
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              localized(details[i].value, tag),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurface,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatRows extends StatelessWidget {
  const _StatRows({required this.stats, required this.tag});

  final List<HighlightStat> stats;
  final String tag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md + 2,
        vertical: AppSpacing.sm + 2,
      ),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: isDark ? 0.12 : 0.06),
        borderRadius: AppRadius.medium,
        border: Border.all(
          color: colors.primary.withValues(alpha: isDark ? 0.28 : 0.18),
          width: 0.8,
        ),
      ),
      child: Column(
        children: [
          for (var i = 0; i < stats.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 0.7,
                color: colors.primary.withValues(alpha: isDark ? 0.2 : 0.14),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      localized(stats[i].label, tag),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Flexible(
                    child: Text(
                      localized(stats[i].value, tag),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
