/// The Overview deck's cover.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_slides/highlight_slide_parts.dart';
import 'package:material_ui/material_ui.dart';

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

    return HighlightPageScroll(
      key: const ValueKey('highlight-cover-normal'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              HighlightAccentPill(
                icon: Icons.auto_awesome_outlined,
                label: badgeLabel,
              ),
              const HighlightSpanPill(label: '26.4 → 27.1'),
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
        side: BorderSide(color: highlightHairline(colors), width: 0.8),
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
