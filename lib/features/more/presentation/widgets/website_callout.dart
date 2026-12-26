import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/more/presentation/widgets/more_card_style.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/open_external_link.dart';
import 'package:material_ui/material_ui.dart';

/// The project's website, as a full-width tinted card above the menu.
///
/// Deliberately not a `MoreLinkTile`: five link rows read as a list of
/// destinations, and the official site should not be one row among them.
class WebsiteCallout extends StatelessWidget {
  const WebsiteCallout({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Material(
        color: colors.primaryContainer,
        shape: moreCardShape(
          colors,
          borderColor: colors.primary.withValues(alpha: isDark ? 0.28 : 0.20),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openExternalLink(context, 'https://exptech.dev/'),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 34,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.onPrimaryContainer.withValues(
                        alpha: isDark ? 0.14 : 0.10,
                      ),
                      borderRadius: AppRadius.small,
                    ),
                    child: Icon(
                      Icons.language_outlined,
                      size: 19,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.moreWebsiteTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'exptech.dev',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onPrimaryContainer.withValues(
                            alpha: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.open_in_new,
                  size: 16,
                  color: colors.onPrimaryContainer.withValues(alpha: 0.72),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
