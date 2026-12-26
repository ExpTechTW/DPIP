/// The `ai_seismometer` highlight: the AI assistant and the phone seismometer.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/ai_seismometer_painters.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/highlight_mini_tag.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:dpip/shared/widgets/intensity/intensity_badge.dart';
import 'package:material_ui/material_ui.dart';

/// Shows DPIP's 3-band `X / Y / Z` seismograph layout, the exact JMA 1996
/// frequency-weighting curve (`JmaIntensityCalculator`), and real AI Chat
/// prompt / MCP architecture.
class AiSeismometerVisual extends StatelessWidget {
  const AiSeismometerVisual({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _seismometerPanel(theme, l10n),
        const SizedBox(height: AppSpacing.sm + 2),
        // Real AI Chat suggestion chips + MCP grounding path.
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            HighlightMiniTag(
              icon: Icons.chat_bubble_outline,
              label: l10n.aiChatSuggestionQuakes,
            ),
            HighlightMiniTag(
              icon: Icons.chat_bubble_outline,
              label: l10n.aiChatSuggestionRain,
            ),
            HighlightMiniTag(
              icon: Icons.chat_bubble_outline,
              label: l10n.aiChatSuggestionTyphoon,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            const Expanded(
              child: _FlowNode(icon: Icons.sensors_outlined, label: 'DPIP'),
            ),
            Icon(Icons.arrow_forward, size: 14, color: colors.primary),
            const Expanded(
              child: _FlowNode(
                icon: Icons.smart_toy_outlined,
                label: 'AI · MCP',
                highlighted: true,
              ),
            ),
            Icon(Icons.arrow_forward, size: 14, color: colors.primary),
            const Expanded(
              child: _FlowNode(icon: Icons.lock_outline, label: 'Keystore'),
            ),
          ],
        ),
      ],
    );
  }

  /// Real Seismometer header + 3-axis X/Y/Z layout + JMA 1996 curve.
  Widget _seismometerPanel(ThemeData theme, AppLocalizations l10n) {
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final panelBg = isDark ? colors.surfaceContainerHigh : colors.surface;
    final panelBorder = colors.outlineVariant.withValues(alpha: 0.45);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: panelBg,
        borderRadius: AppRadius.small,
        border: Border.all(color: panelBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IntensityBadge(
                label: '0',
                color: IntensityColors.discrete(0),
                size: 26,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.seismometerTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '50 Hz · 60 s · X / Y / Z',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: colors.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 66,
            child: Row(
              children: [
                // Left: 3-band X/Y/Z resting baselines matching SeismometerWaveformPainter.
                Expanded(
                  flex: 10,
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: ThreeAxisBaselinePainter(
                      xColor: colors.primary,
                      yColor: colors.tertiary,
                      zColor: colors.secondary,
                      gridColor: colors.outlineVariant.withValues(alpha: 0.45),
                      labelColor: colors.onSurfaceVariant,
                      fontFamily: theme.textTheme.labelSmall?.fontFamily,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // Right: Exact JMA 1996 frequency-weighting curve W(f).
                Expanded(
                  flex: 11,
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: JmaFilterCurvePainter(
                      strokeColor: colors.primary,
                      gridColor: colors.outlineVariant.withValues(alpha: 0.4),
                      labelColor: colors.onSurfaceVariant,
                      fontFamily: theme.textTheme.labelSmall?.fontFamily,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FlowNode extends StatelessWidget {
  const _FlowNode({
    required this.icon,
    required this.label,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: highlighted
            ? colors.primary.withValues(alpha: 0.14)
            : colors.surfaceContainerHigh,
        borderRadius: AppRadius.small,
        border: Border.all(
          color: highlighted
              ? colors.primary.withValues(alpha: 0.5)
              : colors.outlineVariant.withValues(alpha: 0.4),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 14,
            color: highlighted ? colors.primary : colors.onSurfaceVariant,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: highlighted ? colors.primary : colors.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
