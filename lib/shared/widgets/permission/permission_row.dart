/// One grant on the permission checklist.
library;

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What a row says after a trip to Settings: the grant is still missing, or the
/// app cannot tell and the user has to look.
enum PermissionRowFeedback { stillNeeded, verifyManually }

/// The state of one grant, and the only action that can still change it.
class PermissionRow extends StatelessWidget {
  const PermissionRow({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.granted,
    required this.onGrant,
    this.advisory = false,
    this.loading = false,
    this.blocked = false,
    this.settingsAction = false,
    this.feedback,
    this.onTurnOff,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool granted;

  /// Grant handler; null disables the button (e.g. background before foreground).
  final Future<void> Function()? onGrant;

  /// A state the app cannot measure — it can only point at the screen where the
  /// user changes it. Such a row never shows a tick and never shows the
  /// unsatisfied styling, because both would be claims: a tick we cannot verify,
  /// or a permanent red mark for something that may already be fine. It offers
  /// the settings screen and says so, and [granted] is ignored.
  final bool advisory;
  final bool loading;
  final bool blocked;
  final bool settingsAction;
  final PermissionRowFeedback? feedback;

  /// A secondary action beside the tick: turning the thing off in the system
  /// settings. Only for a switch someone may well want off — the live
  /// presentation; every other granted row has nothing left to do.
  final Future<void> Function()? onTurnOff;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final feedbackText = switch (feedback) {
      PermissionRowFeedback.stillNeeded => l10n.permissionStillRequired,
      PermissionRowFeedback.verifyManually => l10n.permissionVerifyManually,
      null => null,
    };
    final feedbackColor = switch (feedback) {
      PermissionRowFeedback.stillNeeded => colors.error,
      PermissionRowFeedback.verifyManually => colors.tertiary,
      null => null,
    };
    final borderColor =
        feedbackColor ??
        (loading ? colors.primary : colors.outlineVariant.withValues(alpha: 0));
    final action = granted
        ? onTurnOff == null
              ? null
              : TextButton.icon(
                  onPressed: loading || blocked ? null : () => onTurnOff!(),
                  icon: const Icon(Icons.open_in_new),
                  label: Text(l10n.permissionTurnOff),
                )
        : onGrant == null
        ? null
        : settingsAction || advisory
        ? OutlinedButton.icon(
            onPressed: loading || blocked ? null : () => onGrant!(),
            icon: const Icon(Icons.open_in_new),
            label: Text(l10n.permissionOpenSettings),
          )
        : FilledButton.tonal(
            onPressed: loading || blocked ? null : () => onGrant!(),
            child: Text(l10n.onboardingGrant),
          );
    return AnimatedContainer(
      duration: AppMotion.fast,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: AppRadius.medium,
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: advisory ? colors.onSurfaceVariant : colors.primary,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (feedbackText != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        feedbackText,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: feedbackColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AnimatedSwitcher(
                duration: AppMotion.fast,
                child: loading
                    ? SizedBox.square(
                        key: const ValueKey('loading'),
                        dimension: 24,
                        child: Semantics(
                          label: l10n.commonLoading,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        ),
                      )
                    : granted
                    ? Icon(
                        Icons.check_circle,
                        key: const ValueKey('granted'),
                        color: colors.primary,
                      )
                    : feedback == PermissionRowFeedback.stillNeeded
                    ? Icon(
                        Icons.error_outline,
                        key: const ValueKey('stillNeeded'),
                        color: colors.error,
                      )
                    : const SizedBox.shrink(key: ValueKey('idle')),
              ),
            ],
          ),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(alignment: Alignment.centerRight, child: action),
          ],
        ],
      ),
    );
  }
}
