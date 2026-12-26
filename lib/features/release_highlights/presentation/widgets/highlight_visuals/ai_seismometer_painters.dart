/// The two plots of the phone seismometer highlight.
library;

import 'dart:math' as math;

import 'package:dpip/features/seismometer/domain/jma_intensity.dart';
import 'package:material_ui/material_ui.dart';

/// Three equal horizontal bands (`X`, `Y`, `Z`) at quiet `0.0 gal` resting
/// baseline — mirrors `SeismometerWaveformPainter`.
class ThreeAxisBaselinePainter extends CustomPainter {
  const ThreeAxisBaselinePainter({
    required this.xColor,
    required this.yColor,
    required this.zColor,
    required this.gridColor,
    required this.labelColor,
    this.fontFamily,
  });

  final Color xColor;
  final Color yColor;
  final Color zColor;
  final Color gridColor;
  final Color labelColor;
  final String? fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    final band = size.height / 3;
    final axes = [('X', xColor), ('Y', yColor), ('Z', zColor)];
    for (var i = 0; i < axes.length; i++) {
      final (axis, color) = axes[i];
      final top = band * i;
      final cy = top + band * (i == 0 ? 0.62 : 0.5);
      canvas.drawLine(
        Offset(16, cy),
        Offset(size.width, cy),
        Paint()
          ..color = color.withValues(alpha: 0.78)
          ..strokeWidth = 1.4,
      );
      if (i > 0) {
        canvas.drawLine(
          Offset(0, top),
          Offset(size.width, top),
          Paint()
            ..color = gridColor
            ..strokeWidth = 0.6,
        );
      }
      final tp = TextPainter(
        text: TextSpan(
          text: axis,
          style: TextStyle(
            color: labelColor,
            fontFamily: fontFamily,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(2, cy - tp.height / 2));
    }
    final tick = TextPainter(
      text: TextSpan(
        text: '±1 gal',
        style: TextStyle(
          color: labelColor,
          fontFamily: fontFamily,
          fontSize: 8.5,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tick.paint(canvas, Offset(size.width - tick.width - 2, 1));
  }

  @override
  bool shouldRepaint(covariant ThreeAxisBaselinePainter oldDelegate) =>
      oldDelegate.xColor != xColor ||
      oldDelegate.yColor != yColor ||
      oldDelegate.zColor != zColor;
}

/// Plots the exact JMA 1996 instrumental-intensity frequency-weighting filter
/// `W(f) = sqrt(1 - exp(-(2f)^3)) / sqrt(denom(0.1f)) / sqrt(f)` over log
/// frequency `0.1 Hz – 10 Hz` ([JmaIntensityCalculator.filterGain]).
class JmaFilterCurvePainter extends CustomPainter {
  const JmaFilterCurvePainter({
    required this.strokeColor,
    required this.gridColor,
    required this.labelColor,
    this.fontFamily,
  });

  final Color strokeColor;
  final Color gridColor;
  final Color labelColor;
  final String? fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    const fMin = 0.1;
    const fMax = 10.0;
    const maxGain = 1.35; // JMA W(f) peaks at ~1.22 around 0.56 Hz.
    final plotBottom = size.height - 13;
    final plotTop = 10.0;
    final plotHeight = math.max(1.0, plotBottom - plotTop);

    // Baseline and 1 Hz log midpoint gridline.
    canvas.drawLine(
      Offset(0, plotBottom),
      Offset(size.width, plotBottom),
      Paint()
        ..color = gridColor
        ..strokeWidth = 0.8,
    );
    final x1Hz = size.width * 0.5;
    canvas.drawLine(
      Offset(x1Hz, plotTop),
      Offset(x1Hz, plotBottom),
      Paint()
        ..color = gridColor
        ..strokeWidth = 0.7,
    );

    final stroke = Path();
    final fill = Path()..moveTo(0, plotBottom);
    const steps = 60;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      // Log-spaced frequency from 0.1 Hz (10^-1) to 10 Hz (10^1).
      final f = fMin * math.pow(fMax / fMin, t);
      final g = JmaIntensityCalculator.filterGain(f);
      final x = t * size.width;
      final y = plotBottom - (g / maxGain).clamp(0.0, 1.0) * plotHeight;
      if (i == 0) {
        stroke.moveTo(x, y);
      } else {
        stroke.lineTo(x, y);
      }
      fill.lineTo(x, y);
    }
    fill
      ..lineTo(size.width, plotBottom)
      ..close();

    canvas.drawPath(fill, Paint()..color = strokeColor.withValues(alpha: 0.14));
    canvas.drawPath(
      stroke,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );

    void paintText(
      String s,
      Offset o, {
      bool right = false,
      bool center = false,
    }) {
      final tp = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            color: labelColor,
            fontFamily: fontFamily,
            fontSize: 8.5,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = right
          ? o.dx - tp.width
          : center
          ? o.dx - tp.width / 2
          : o.dx;
      tp.paint(canvas, Offset(dx, o.dy));
    }

    paintText('JMA W(f)', const Offset(0, 0));
    paintText('0.1Hz', Offset(0, size.height - 10));
    paintText('1Hz', Offset(x1Hz, size.height - 10), center: true);
    paintText('10Hz', Offset(size.width, size.height - 10), right: true);
  }

  @override
  bool shouldRepaint(covariant JmaFilterCurvePainter oldDelegate) =>
      oldDelegate.strokeColor != strokeColor;
}
