import 'package:dpip/app/theme/app_caution.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/more/presentation/widgets/more_icon_chip.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/open_external_link.dart';
import 'package:material_ui/material_ui.dart';

/// A navigable row into an in-app screen — leading icon, title, chevron.
class MoreTile extends StatelessWidget {
  const MoreTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.alert = false,
    this.caution = false,
    this.accent = true,
    this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// Marks the row with a yellow exclamation mark: not broken, but set in a
  /// way the user should keep in mind — the location set by hand.
  final bool caution;

  /// Marks the row with the same dot the shell uses, for something the user
  /// should act on. Off for every row that is merely a destination.
  final bool alert;

  /// Uses the subtle primary squircle wash by default; set false for quieter
  /// metadata rows (such as legal/license links) so they pair with external
  /// rows inside the same group.
  final bool accent;

  /// Replaces the chevron. A row that *does* something rather than going
  /// somewhere passes its own — a chevron on it promises a page that never
  /// opens.
  final Widget? trailing;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final chip = MoreIconChip(icon: icon, accent: accent);
    final Widget leading;
    if (caution) {
      leading = Badge(
        backgroundColor: AppCaution.container(context),
        label: Semantics(
          label: AppLocalizations.of(context).locationModeManualBadge,
          child: Icon(
            Icons.priority_high_rounded,
            size: 12,
            color: AppCaution.onContainer(context),
          ),
        ),
        child: chip,
      );
    } else {
      leading = alert ? Badge(child: chip) : chip;
    }
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 2,
      ),
      horizontalTitleGap: AppSpacing.md,
      leading: leading,
      title: Text(
        title,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
      trailing:
          trailing ??
          Icon(
            Icons.chevron_right,
            size: 20,
            color: colors.onSurfaceVariant.withValues(alpha: 0.65),
          ),
      onTap: onTap,
    );
  }
}

/// A row that opens an external website in the browser — leading icon, title,
/// the host as a subtitle (so the destination is visible), and an
/// open-in-new affordance.
class MoreLinkTile extends StatelessWidget {
  const MoreLinkTile({
    super.key,
    required this.icon,
    required this.title,
    required this.host,
    required this.url,
  });

  final IconData icon;
  final String title;
  final String host;
  final String url;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 2,
      ),
      horizontalTitleGap: AppSpacing.md,
      leading: MoreIconChip(icon: icon, accent: false),
      title: Text(
        title,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        host,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
      trailing: Icon(
        Icons.open_in_new,
        size: 16,
        color: colors.onSurfaceVariant.withValues(alpha: 0.65),
      ),
      onTap: () => _open(context),
    );
  }

  Future<void> _open(BuildContext context) => openExternalLink(context, url);
}
