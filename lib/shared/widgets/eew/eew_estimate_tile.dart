/// One EEW estimate tile — a small label over a bold value, on a tonal or
/// fixed background. Every EEW alert card across features (the earthquake
/// monitor, report replay, map overlay, and home sheet) renders its local-
/// intensity/S-wave-countdown pair through [EewEstimateTiles], so the colours
/// can't drift between them the way they used to when each card kept its own
/// copy.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:material_ui/material_ui.dart';

class EewEstimateTile extends StatelessWidget {
  const EewEstimateTile({
    super.key,
    required this.label,
    required this.value,
    required this.background,
    required this.foreground,
  });

  final String label;
  final String value;
  final Color background;
  final Color foreground;

  /// The S-wave alert tile's background: a fixed vivid red regardless of app
  /// theme or arrival state — M3's dark-mode `error` role is a pale pink for
  /// contrast, which reads as calm rather than urgent for a safety-critical
  /// warning.
  static Color alertRed() => _alertRed;

  /// Resolved once. `AppTheme.scheme` runs `ColorScheme.fromSeed` — a full
  /// HCT tonal-palette derivation, milliseconds on a low-end phone — and this
  /// used to run it on every build of every EEW card, i.e. once a second per
  /// card for the whole countdown. The seed, brightness and contrast are all
  /// fixed here, so the answer never changes.
  static final Color _alertRed = AppTheme.scheme(Brightness.light).error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.small,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: foreground.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The pair every EEW card shows for the user's own spot: the estimated local
/// intensity beside the S-wave countdown.
class EewEstimateTiles extends StatelessWidget {
  const EewEstimateTiles({
    super.key,
    required this.scale,
    required this.arrived,
    required this.secondsLeft,
  });

  /// Estimated local intensity, on the discrete scale.
  final int scale;

  /// Whether the S wave has arrived — then [secondsLeft] is not shown.
  final bool arrived;
  final int secondsLeft;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: EewEstimateTile(
            label: l10n.eewLocalIntensity,
            value: Intensity.label(scale),
            background: IntensityColors.discrete(scale),
            foreground: IntensityColors.onDiscrete(scale),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: EewEstimateTile(
            label: l10n.eewSWave,
            value: arrived ? l10n.eewArrived : l10n.eewCountdown(secondsLeft),
            background: EewEstimateTile.alertRed(),
            foreground: Colors.white,
          ),
        ),
      ],
    );
  }
}
