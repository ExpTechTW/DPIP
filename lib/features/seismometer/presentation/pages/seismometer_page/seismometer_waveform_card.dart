/// The seismometer's live three-axis trace.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/seismometer/presentation/pages/seismometer_page/seismometer_waveform_painter.dart';
import 'package:dpip/features/seismometer/presentation/seismometer_controller.dart';
import 'package:material_ui/material_ui.dart';

const _traceHeight = 180.0;

/// The card the trace is painted on; repaints with the controller's
/// [SeismometerController.waveformRevision] without rebuilding.
class SeismometerWaveformCard extends StatefulWidget {
  const SeismometerWaveformCard({super.key, required this.controller});

  final SeismometerController controller;

  @override
  State<SeismometerWaveformCard> createState() => _WaveformCardState();
}

class _WaveformCardState extends State<SeismometerWaveformCard> {
  final SeismometerWaveformLabels _labels = SeismometerWaveformLabels();

  @override
  void dispose() {
    _labels.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final labelStyle =
        Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: colors.onSurfaceVariant) ??
        TextStyle(color: colors.onSurfaceVariant);
    return Material(
      color: colors.surfaceContainer,
      borderRadius: AppRadius.large,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: SizedBox(
          height: _traceHeight,
          width: double.infinity,
          child: RepaintBoundary(
            child: CustomPaint(
              willChange: true,
              painter: SeismometerWaveformPainter(
                waveform: widget.controller.waveform,
                repaint: widget.controller.waveformRevision,
                labels: _labels,
                xColor: colors.primary,
                yColor: colors.tertiary,
                zColor: colors.secondary,
                lineColor: colors.outline,
                labelStyle: labelStyle,
                textDirection: Directionality.of(context),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}
