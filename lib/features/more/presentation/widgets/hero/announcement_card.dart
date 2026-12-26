import 'package:dpip/features/more/presentation/widgets/hero/hero_card_row.dart';
import 'package:dpip/features/more/presentation/widgets/more_card_style.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/open_external_link.dart';
import 'package:material_ui/material_ui.dart';

/// The news entry, directly under the two calls to action.
///
/// Not a call to action — it asks nothing of the user — so it carries none of
/// their weight: a flat neutral card, no gradient, no glow. It stays at the
/// top anyway, because announcements are how ExpTech reaches everyone at
/// once, and the row it replaced sat four deep in the links list.
class AnnouncementCard extends StatelessWidget {
  const AnnouncementCard({super.key});

  static const String _url = 'https://announcement.exptech.com.tw/';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: moreCardSurface(colors),
      shape: moreCardShape(colors),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openExternalLink(context, _url),
        child: HeroCardRow(
          badge: HeroCardBadge(
            icon: Icons.campaign_outlined,
            fill: colors.surfaceContainerHighest,
            ink: colors.onSurfaceVariant,
          ),
          label: l10n.moreAnnouncements,
          ink: colors.onSurface,
          arrowColor: colors.onSurfaceVariant.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}
