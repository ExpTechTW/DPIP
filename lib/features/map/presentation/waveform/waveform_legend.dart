/// What the colours of the spectrogram layer's dots mean.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/map/presentation/waveform/waveform_colors.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:material_ui/material_ui.dart';

/// The ramp with its ends in words, strong at the top like the other layers'
/// scales, and the hollow dot of a station without data.
class WaveformLegend extends StatelessWidget {
  const WaveformLegend({super.key});

  static const double _rampHeight = 64;
  static const double _swatch = 10;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final style = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return MapLegendCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xs,
        children: [
          IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.sm,
              children: [
                Container(
                  width: _swatch,
                  constraints: const BoxConstraints(minHeight: _rampHeight),
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.small,
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: WaveformColors.ramp,
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(l10n.waveformStrong, style: style),
                    Text(l10n.waveformUsual, style: style),
                  ],
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.sm,
            children: [
              Container(
                width: _swatch,
                height: _swatch,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: WaveformColors.noData, width: 2),
                ),
              ),
              Text(l10n.waveformDotEmpty, style: style),
            ],
          ),
        ],
      ),
    );
  }
}
