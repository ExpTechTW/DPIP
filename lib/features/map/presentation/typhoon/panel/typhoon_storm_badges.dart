/// The two small marks beside the storm's name on the typhoon sheet: its CWA
/// serial and its intensity class.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/typhoon/domain/typhoon_intensity.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Low-key CWA serial badge (TY 4 / TD 14) on the sheet hero — the storm's
/// catalogue number is secondary to its name, so it renders as a quiet pill
/// rather than part of the display typography.
class TyphoonSerialBadge extends StatelessWidget {
  const TyphoonSerialBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppSpacing.lg),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// The storm's CWA intensity class, in that class' colour.
class TyphoonIntensityChip extends StatelessWidget {
  const TyphoonIntensityChip({super.key, required this.intensity});

  final TyphoonIntensity intensity;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final label = switch (intensity) {
      TyphoonIntensity.td => l10n.typhoonIntensityTd,
      TyphoonIntensity.mild => l10n.typhoonIntensityMild,
      TyphoonIntensity.moderate => l10n.typhoonIntensityModerate,
      TyphoonIntensity.intense => l10n.typhoonIntensityIntense,
    };
    final color = Color(
      int.parse(intensity.colorHex.substring(1), radix: 16) + 0xFF000000,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: AppRadius.small,
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
