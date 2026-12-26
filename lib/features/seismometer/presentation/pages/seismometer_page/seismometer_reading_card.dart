/// The seismometer's intensity reading.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/seismometer/presentation/seismometer_controller.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:dpip/shared/widgets/intensity/intensity_badge.dart';
import 'package:material_ui/material_ui.dart';

const _absent = '\u2014';
const _intensitySize = 96.0;
const _sessionBadgeSize = 32.0;

/// The current instrumental intensity, what the sensor is doing, and the
/// session's highest reading.
class SeismometerReadingCard extends StatelessWidget {
  const SeismometerReadingCard({super.key, required this.controller});

  final SeismometerController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final latest = controller.latest;
    final level = latest == null ? null : Intensity.toScale(latest.intensity);
    final status = _status(l10n);
    return Material(
      color: colors.surfaceContainer,
      borderRadius: AppRadius.large,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _badge(level, _intensitySize, colors),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.seismometerIntensity,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    latest == null
                        ? _absent
                        : latest.intensity.toStringAsFixed(2),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (status != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(status, style: theme.textTheme.bodyMedium),
                  ],
                  if (controller.phase == SeismometerPhase.buffering) ...[
                    const SizedBox(height: AppSpacing.sm),
                    LinearProgressIndicator(value: controller.bufferProgress),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  _SessionMax(controller: controller),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _status(AppLocalizations l10n) => switch (controller.phase) {
    SeismometerPhase.idle => null,
    SeismometerPhase.calibrating => l10n.seismometerCalibrating(
      controller.calibrationRemainingSeconds,
    ),
    SeismometerPhase.buffering => l10n.seismometerBuffering(
      (controller.bufferProgress * 100).round().clamp(0, 100),
    ),
    SeismometerPhase.measuring => l10n.seismometerMeasuring,
    SeismometerPhase.unavailable => l10n.seismometerUnavailable,
  };
}

class _SessionMax extends StatelessWidget {
  const _SessionMax({required this.controller});

  final SeismometerController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final session = controller.sessionMax;
    final level = session == null ? null : Intensity.toScale(session.intensity);
    return Row(
      children: [
        Expanded(
          child: Text(
            l10n.seismometerSessionMax,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        _badge(level, _sessionBadgeSize, colors),
        const SizedBox(width: AppSpacing.sm),
        Text(
          session == null ? _absent : session.intensity.toStringAsFixed(2),
          style: theme.textTheme.titleSmall?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

Widget _badge(int? level, double size, ColorScheme colors) {
  return IntensityBadge(
    label: level == null ? _absent : Intensity.label(level),
    color: level == null
        ? colors.surfaceContainerHighest
        : IntensityColors.discrete(level),
    size: size,
  );
}
