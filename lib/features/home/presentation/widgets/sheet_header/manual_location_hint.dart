import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The line under 所在地's name while it is set by hand: what it is, and that a
/// tap goes back to the GPS. Drawn in the sheet's own secondary ink, which is
/// what stays legible over every sky.
class ManualLocationHint extends StatelessWidget {
  const ManualLocationHint({
    super.key,
    required this.color,
    required this.expanded,
  });

  final Color color;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style =
        (expanded ? theme.textTheme.labelLarge : theme.textTheme.labelMedium)
            ?.copyWith(color: color, fontWeight: FontWeight.w600);
    return InkWell(
      onTap: () => context.pushNamed(AppRoutes.locationMode),
      borderRadius: AppRadius.small,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.edit_location_alt_outlined,
              size: expanded ? 18 : 16,
              color: color,
            ),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                AppLocalizations.of(context).homeManualLocationHint,
                style: style,
              ),
            ),
            Icon(Icons.chevron_right, size: expanded ? 18 : 16, color: color),
          ],
        ),
      ),
    );
  }
}
