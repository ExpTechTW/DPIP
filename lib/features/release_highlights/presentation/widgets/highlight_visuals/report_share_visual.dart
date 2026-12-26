/// The `report_share` highlight: the native Rust earthquake-report picture.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/highlight_mini_tag.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';
import 'package:dpip/shared/widgets/intensity/intensity_badge.dart';
import 'package:material_ui/material_ui.dart';

/// Draws exact aspect-ratio blueprints directly from `EqShareFormat`
/// (`1080×1350`, `1080×1920`, `1920×1080`) alongside `EarthquakeShareSheet`'s
/// controls and live `ReportPicture.nativeVersion()`.
class ReportShareVisual extends StatelessWidget {
  const ReportShareVisual({super.key});

  static String? _cachedNativeVersion;
  static bool _probedNative = false;

  static String _engineBadge() {
    if (!_probedNative) {
      _probedNative = true;
      _cachedNativeVersion = ReportPicture.nativeVersion().valueOrNull;
    }
    final ver = _cachedNativeVersion;
    return (ver == null || ver.isEmpty)
        ? 'eq-report-pic · Rust FFI'
        : 'eq-report-pic $ver';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _formatFrames(colors),
        const SizedBox(height: AppSpacing.md),
        _shareActions(l10n),
        const SizedBox(height: AppSpacing.sm),
        Text(
          _engineBadge(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  /// Three exact aspect-ratio frames driven by EqShareFormat dimensions.
  Widget _formatFrames(ColorScheme colors) {
    return SizedBox(
      height: 146,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            flex: 10,
            child: _FormatBlueprint(
              format: EqShareFormat.information4By5,
              ratioLabel: '4:5',
              highlighted: true,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IntensityBadge(
                    label: '4',
                    color: IntensityColors.discrete(4),
                    size: 30,
                  ),
                  const SizedBox(height: 6),
                  _SkeletonLine(
                    widthFactor: 0.72,
                    color: colors.outlineVariant,
                  ),
                  const SizedBox(height: 4),
                  _SkeletonLine(
                    widthFactor: 0.54,
                    color: colors.outlineVariant,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            flex: 9,
            child: _FormatBlueprint(
              format: EqShareFormat.story9By16,
              ratioLabel: '9:16',
              highlighted: true,
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: Icon(
                        Icons.public_outlined,
                        size: 20,
                        color: colors.primary.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                  _SkeletonLine(
                    widthFactor: 0.80,
                    color: colors.outlineVariant,
                  ),
                  const SizedBox(height: 4),
                  _SkeletonLine(
                    widthFactor: 0.55,
                    color: colors.outlineVariant,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            flex: 12,
            child: _FormatBlueprint(
              format: EqShareFormat.landscape16By9,
              ratioLabel: '16:9',
              highlighted: false,
              child: Row(
                children: [
                  Expanded(
                    child: Center(
                      child: Icon(
                        Icons.map_outlined,
                        size: 18,
                        color: colors.onSurfaceVariant.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _SkeletonLine(
                          widthFactor: 0.82,
                          color: colors.outlineVariant,
                        ),
                        const SizedBox(height: 4),
                        _SkeletonLine(
                          widthFactor: 0.62,
                          color: colors.outlineVariant,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Real EarthquakeShareSheet map modes & export actions.
  Widget _shareActions(AppLocalizations l10n) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        HighlightMiniTag(icon: Icons.grid_view, label: l10n.reportShareCluster),
        HighlightMiniTag(
          icon: Icons.circle_outlined,
          label: l10n.reportShareStations,
        ),
        HighlightMiniTag(
          icon: Icons.layers_outlined,
          label: l10n.reportShareTowns,
        ),
        HighlightMiniTag(
          icon: Icons.copy_outlined,
          label: l10n.reportShareCopy,
        ),
        HighlightMiniTag(
          icon: Icons.download_outlined,
          label: l10n.reportShareSave,
        ),
        HighlightMiniTag(icon: Icons.ios_share, label: l10n.reportShareSend),
      ],
    );
  }
}

class _FormatBlueprint extends StatelessWidget {
  const _FormatBlueprint({
    required this.format,
    required this.ratioLabel,
    required this.highlighted,
    required this.child,
  });

  final EqShareFormat format;
  final String ratioLabel;
  final bool highlighted;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: AspectRatio(
            aspectRatio: format.width / format.height,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark ? colors.surfaceContainerHigh : colors.surface,
                borderRadius: AppRadius.small,
                border: Border.all(
                  color: highlighted
                      ? colors.primary.withValues(alpha: 0.55)
                      : colors.outlineVariant.withValues(alpha: 0.55),
                  width: highlighted ? 1.1 : 0.8,
                ),
              ),
              child: child,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          ratioLabel,
          style: theme.textTheme.labelSmall?.copyWith(
            color: highlighted ? colors.primary : colors.onSurface,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          '${format.width}×${format.height}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 9.5,
            color: colors.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _SkeletonLine extends StatelessWidget {
  const _SkeletonLine({required this.widthFactor, required this.color});

  final double widthFactor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: 4,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}
