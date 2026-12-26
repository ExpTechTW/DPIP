/// One forecast card on the typhoon map.
library;

import 'dart:ui' show FontFeature, ImageFilter;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/map/presentation/typhoon/callouts/forecast_callout_data.dart';
import 'package:dpip/shared/widgets/frosted_surface.dart'
    show mapChromeBlursBackdrop;
import 'package:material_ui/material_ui.dart';

/// The card of one forecast point: its lead time over its figures.
class ForecastCalloutCard extends StatelessWidget {
  const ForecastCalloutCard({
    super.key,
    required this.data,
    required this.selected,
  });

  static final ImageFilter _blur = ImageFilter.blur(sigmaX: 12, sigmaY: 12);

  final ForecastCalloutData data;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final border = selected
        ? colors.tertiary
        : colors.outline.withValues(alpha: 0.35);

    // One filter for every card: [ImageFilter] has no value equality, so a
    // fresh one per build recomposited each card's backdrop on every
    // reprojection. Android draws the card flat — the blur cannot reach a
    // platform-view map there, or costs a whole-scene re-raster per map frame
    // (see [mapChromeBlursBackdrop]).
    return ClipRRect(
      borderRadius: AppRadius.small,
      child: BackdropFilter(
        filter: _blur,
        enabled: mapChromeBlursBackdrop,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: 0.88),
            borderRadius: AppRadius.small,
            border: Border.all(color: border, width: selected ? 1.5 : 1),
            boxShadow: [
              BoxShadow(
                color: colors.shadow.withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Accent header
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.tertiaryContainer.withValues(alpha: 0.75),
                  border: Border(
                    bottom: BorderSide(
                      color: colors.tertiary.withValues(alpha: 0.35),
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.sm,
                    AppSpacing.xs + 2,
                    AppSpacing.sm,
                    AppSpacing.xs + 2,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule_outlined,
                        size: 14,
                        color: colors.onTertiaryContainer,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          data.title,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.onTertiaryContainer,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.sm,
                  AppSpacing.xs,
                  AppSpacing.sm,
                  AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final row in data.rows)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            SizedBox(
                              width: 68,
                              child: Text(
                                row.label,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                row.value,
                                textAlign: TextAlign.end,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colors.onSurface,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (data.note != null) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Divider(
                          height: 1,
                          color: colors.outline.withValues(alpha: 0.3),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Text(
                          data.note!,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.tertiary,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
