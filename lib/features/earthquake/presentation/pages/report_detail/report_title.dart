/// The report's name on its detail page, collapsed and expanded.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Numbered/local-felt eyebrow over the short location, then [time] when given.
class ReportTitle extends StatelessWidget {
  const ReportTitle({
    super.key,
    required this.report,
    required this.locationWeight,
    this.time,
  });

  final EarthquakeReport report;
  final FontWeight locationWeight;

  /// The formatted origin time.
  final String? time;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          report.hasNumber
              ? l10n.reportDetailNumbered(report.number!)
              : l10n.reportDetailLocalFelt,
          style: theme.textTheme.labelMedium?.copyWith(color: colors.outline),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          report.shortLocation,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: locationWeight,
          ),
        ),
        if (time case final time?) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            time,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}
