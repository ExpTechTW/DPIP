/// One coast or station on the tsunami sheet, with the wave height there.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/map/presentation/tsunami/tsunami_band_palette.dart';
import 'package:dpip/features/tsunami/domain/tsunami_report.dart';
import 'package:dpip/shared/color_hex.dart';
import 'package:material_ui/material_ui.dart';

/// One coastal entry: the area or station, its height chip, and the time.
class TsunamiCoastalRow extends StatelessWidget {
  const TsunamiCoastalRow({
    super.key,
    required this.title,
    required this.chip,
    required this.trailing,
    this.subtitle,
    this.band,
  });

  final String title;
  final String? subtitle;

  /// The chip's text — a height, in CWA's words or localised.
  final String chip;

  /// The band the chip is coloured by; null keeps it neutral.
  final TsunamiWaveBand? band;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.bodyLarge),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  trailing,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          _HeightChip(text: chip, band: band),
        ],
      ),
    );
  }
}

/// The height chip: the band's colour, or a neutral surface when the height
/// could not be placed on the scale.
///
/// Ink follows the fill — white reads on every band except the yellow one,
/// which is why the legacy app darkened it there and this does the same.
class _HeightChip extends StatelessWidget {
  const _HeightChip({required this.text, this.band});

  final String text;
  final TsunamiWaveBand? band;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final fill = switch (band) {
      final band? =>
        colorFromHexRgb(TsunamiBandPalette.of(band)) ??
            colors.surfaceContainerHighest,
      null => colors.surfaceContainerHighest,
    };
    final ink = switch (band) {
      TsunamiWaveBand.from30cm => const Color(0xFF202020),
      null => colors.onSurfaceVariant,
      _ => Colors.white,
    };
    return Container(
      constraints: const BoxConstraints(minWidth: 68),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppSpacing.sm),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: theme.textTheme.labelLarge?.copyWith(
          color: ink,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
