import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/more/presentation/widgets/more_card_style.dart';
import 'package:dpip/features/more/presentation/widgets/more_icon_chip.dart';
import 'package:dpip/shared/navigation/open_external_link.dart';
import 'package:material_ui/material_ui.dart';

/// Data for one compact external link card in [MoreLinkGrid].
typedef MoreLinkEntry = ({
  IconData icon,
  String title,
  String host,
  String url,
});

/// Two-column Bento grid of external destination cards.
///
/// Uses [IntrinsicHeight] per pair rather than a fixed-extent [GridView] so
/// cards stay equal height in each row while growing naturally at larger text
/// scales without clipping or overflow.
class MoreLinkGrid extends StatelessWidget {
  const MoreLinkGrid({super.key, required this.items});

  final List<MoreLinkEntry> items;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: AppSpacing.sm));
      final first = items[i];
      final second = i + 1 < items.length ? items[i + 1] : null;
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _MoreLinkCard(entry: first)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: second == null
                    ? const SizedBox.shrink()
                    : _MoreLinkCard(entry: second),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Column(children: rows),
    );
  }
}

class _MoreLinkCard extends StatelessWidget {
  const _MoreLinkCard({required this.entry});

  final MoreLinkEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: moreCardSurface(colors),
      shape: moreCardShape(colors),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openExternalLink(context, entry.url),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  MoreIconChip(
                    icon: entry.icon,
                    accent: false,
                    size: 32,
                    iconSize: 17,
                  ),
                  const Spacer(),
                  Icon(
                    Icons.open_in_new,
                    size: 14,
                    color: colors.onSurfaceVariant.withValues(alpha: 0.55),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm + 2),
              Text(
                entry.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                entry.host,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
