/// The Deep Dive engineering deck's specification slides.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_slides/highlight_slide_parts.dart';
import 'package:material_ui/material_ui.dart';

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

    return HighlightPageScroll(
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
              HighlightStepBadge(text: stepText),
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
        border: Border.all(color: highlightHairline(colors), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < details.length; i++) ...[
            if (i > 0) ...[
              const SizedBox(height: AppSpacing.sm + 2),
              Divider(
                height: 1,
                thickness: 0.7,
                color: highlightHairline(colors),
              ),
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
