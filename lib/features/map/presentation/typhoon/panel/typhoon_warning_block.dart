/// The typhoon sheet's warning: the CAP bulletin CWA has out for the focused
/// storm.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_layer.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// CAP warning bulletin + affected counties.
class TyphoonWarningBlock extends StatelessWidget {
  const TyphoonWarningBlock({super.key, required this.layer});

  final TyphoonMapLayer layer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([
        layer.warning,
        layer.summary,
        layer.selectedCycloneKey,
      ]),
      builder: (context, _) {
        final warn = layer.matchedWarning;
        if (warn == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.errorContainer.withValues(alpha: 0.45),
              borderRadius: AppRadius.small,
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 20,
                        color: colors.onErrorContainer,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          l10n.typhoonWarningTitle,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.onErrorContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    warn.headline,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${warn.msgType} · ${warn.severity}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onErrorContainer.withValues(alpha: 0.8),
                    ),
                  ),
                  if (warn.sections.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    for (final s in warn.sections.take(3)) ...[
                      Text(
                        s.title,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(s.text, style: theme.textTheme.bodySmall),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                  ],
                  if (warn.areas.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      l10n.typhoonWarningAreas(
                        warn.areas.map((a) => a.name).join(', '),
                      ),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
