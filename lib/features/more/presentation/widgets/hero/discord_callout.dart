import 'package:dpip/features/more/presentation/widgets/hero/hero_card_row.dart';
import 'package:dpip/features/more/presentation/widgets/more_card_style.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/open_external_link.dart';
import 'package:material_ui/material_ui.dart';

/// The page's second call to action after `SupportCallout`.
///
/// Deliberately one step down: the same badge-and-label row as that
/// callout, but a flat secondary container with no gradient and no shadow. That
/// is what makes the ranking legible — if this card also glowed, neither would
/// lead.
class DiscordCallout extends StatelessWidget {
  const DiscordCallout({super.key});

  static const String _url = 'https://exptech.com.tw/dc';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Material(
      color: colors.secondaryContainer,
      shape: moreCardShape(
        colors,
        borderColor: colors.secondary.withValues(alpha: isDark ? 0.28 : 0.20),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openExternalLink(context, _url),
        child: HeroCardRow(
          badge: HeroCardBadge(
            icon: Icons.discord,
            fill: colors.secondary,
            ink: colors.onSecondary,
          ),
          label: l10n.moreDiscord,
          ink: colors.onSecondaryContainer,
          arrowColor: colors.onSecondaryContainer.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}
