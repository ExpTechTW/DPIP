/// The Overview deck's feature slides.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_slides/highlight_slide_parts.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals.dart';
import 'package:material_ui/material_ui.dart';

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

    return HighlightPageScroll(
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
              HighlightStepBadge(text: stepText),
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
        border: Border.all(color: highlightHairline(colors), width: 0.8),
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
