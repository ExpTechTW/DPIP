import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Explains the intensity scales before and after the 2020 change.
Future<void> showIntensityScaleInfo(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  await showDialog<void>(
    context: context,
    useRootNavigator: true,
    builder: (context) {
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final bodyStyle = theme.textTheme.bodyMedium?.copyWith(
        color: colors.onSurfaceVariant,
        height: 1.45,
      );
      final headingStyle = theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
      );
      return AlertDialog(
        title: Text(l10n.reportFilterIntensityInfoTitle),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.reportFilterIntensityInfoIntro, style: bodyStyle),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.reportFilterIntensityInfoLegacyTitle,
                style: headingStyle,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.reportFilterIntensityInfoLegacyBody, style: bodyStyle),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.reportFilterIntensityInfoModernTitle,
                style: headingStyle,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.reportFilterIntensityInfoModernBody, style: bodyStyle),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.commonClose),
          ),
        ],
      );
    },
  );
}
