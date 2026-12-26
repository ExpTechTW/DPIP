/// The Deep Dive engineering deck's cover.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_slides/highlight_slide_parts.dart';
import 'package:material_ui/material_ui.dart';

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

    return HighlightPageScroll(
      key: const ValueKey('highlight-cover-advanced'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              HighlightAccentPill(icon: Icons.code_outlined, label: badgeLabel),
              const HighlightSpanPill(label: 'v26.4 → 27.1'),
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
          Divider(height: 1, thickness: 0.8, color: highlightHairline(colors)),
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
                color: highlightHairline(colors).withValues(alpha: 0.6),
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
