import 'package:dpip/app/theme/app_caution.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/location_mode.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/features/more/presentation/widgets/more_card_style.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/location/switch_to_auto_location.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The reminder that the location is set by hand, heading the notification
/// group.
///
/// Yellow, not red: nothing is broken, the user chose this. But the township
/// decides every alert the device gets, so the card names it, says what that
/// means and offers the way back. Its close button only quiets it for
/// [LocationMode.warningSnooze]; tapping the card opens the location settings.
class ManualLocationWarning extends StatelessWidget {
  const ManualLocationWarning({super.key, required this.town});

  final Town town;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final ink = AppCaution.onContainer(context);
    final isDark = theme.colorScheme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Material(
        color: AppCaution.container(context),
        shape: moreCardShape(
          theme.colorScheme,
          borderColor: ink.withValues(alpha: isDark ? 0.28 : 0.22),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.pushNamed(AppRoutes.locationMode),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Icon(Icons.warning_amber_rounded, color: ink),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Text(
                          l10n.locationModeManualBanner(town.fullName),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: ink,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: ink,
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => switchToAutoLocation(context),
                        icon: const Icon(Icons.gps_fixed),
                        label: Text(l10n.locationModeSwitchToAuto),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.locationModeWarningDismiss(
                    LocationMode.warningSnooze.inDays,
                  ),
                  color: ink,
                  icon: const Icon(Icons.close),
                  onPressed: () =>
                      context.read<LocationMode>().dismissWarning(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
