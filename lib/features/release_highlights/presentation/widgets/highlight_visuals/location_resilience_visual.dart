/// The `location_resilience` highlight: the dual-region backend.
library;

import 'package:dpip/app/theme/app_caution.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/network/region/api_region.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/highlight_mini_tag.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Reads directly from `LbRegion`, `CoreRegion`, and `ApiTier`
/// (`core/network/region/api_region.dart`) plus `AppCaution` styling.
class LocationResilienceVisual extends StatelessWidget {
  const LocationResilienceVisual({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final redundantCount = ApiTier.values.where((t) => t.isRedundant).length;
    final totalTiers = ApiTier.values.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // LB multi-active pair straight from LbRegion.values.
        _RegionPairRow(
          tierLabel: 'LB',
          leftHost: 'api.lb-${LbRegion.tpe1.code}',
          leftCity: LbRegion.tpe1.label,
          rightHost: 'api.lb-${LbRegion.khh1.code}',
          rightCity: LbRegion.khh1.label,
        ),
        const SizedBox(height: AppSpacing.sm),
        // Core multi-active pair straight from CoreRegion.values.
        _RegionPairRow(
          tierLabel: 'CORE',
          leftHost: 'api.core-${CoreRegion.tnn1.code}',
          leftCity: CoreRegion.tnn1.label,
          rightHost: 'api.core-${CoreRegion.tyo1.code}',
          rightCity: CoreRegion.tyo1.label,
        ),
        const SizedBox(height: AppSpacing.sm + 2),
        // Authentic AppCaution manual-location banner (matches MorePage).
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: AppCaution.container(context),
            borderRadius: AppRadius.small,
          ),
          child: Row(
            children: [
              Icon(
                Icons.location_off_outlined,
                size: 16,
                color: AppCaution.onContainer(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.locationModeManualBadge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppCaution.onContainer(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '7d',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppCaution.onContainer(context),
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            HighlightMiniTag(
              icon: Icons.dns_outlined,
              label: '$redundantCount / $totalTiers ApiTier',
            ),
            const HighlightMiniTag(
              icon: Icons.favorite_border,
              label: '3d heartbeat',
            ),
            HighlightMiniTag(
              icon: Icons.notifications_paused_outlined,
              label: l10n.locationModeWarningDismiss(7),
            ),
          ],
        ),
      ],
    );
  }
}

class _RegionPairRow extends StatelessWidget {
  const _RegionPairRow({
    required this.tierLabel,
    required this.leftHost,
    required this.leftCity,
    required this.rightHost,
    required this.rightCity,
  });

  final String tierLabel;
  final String leftHost;
  final String leftCity;
  final String rightHost;
  final String rightCity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final tileBg = isDark ? colors.surfaceContainerHigh : colors.surface;
    final tileBorder = colors.outlineVariant.withValues(alpha: 0.45);

    Widget node(String host, String city) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: tileBg,
          borderRadius: AppRadius.small,
          border: Border.all(color: tileBorder, width: 0.8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    city,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 1),
            Text(
              host,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 9.5,
                color: colors.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );

    return Row(
      children: [
        SizedBox(
          width: 42,
          child: Text(
            tierLabel,
            maxLines: 1,
            softWrap: false,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w800,
              fontSize: 10,
            ),
          ),
        ),
        node(leftHost, leftCity),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Icon(Icons.swap_horiz, size: 16, color: colors.primary),
        ),
        node(rightHost, rightCity),
      ],
    );
  }
}
