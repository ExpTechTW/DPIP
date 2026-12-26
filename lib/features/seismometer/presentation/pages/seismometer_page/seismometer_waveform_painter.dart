/// Paints the seismometer's three-axis trace.
library;

import 'dart:math' as math;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/seismometer/presentation/seismometer_controller.dart';
import 'package:material_ui/material_ui.dart';

const _traceStroke = 1.5;

/// Full-scale gal for a trace whose largest absolute sample is [peak].
///
/// The result is at least 1, then the next 1, 2 or 5 times a power of ten
/// at or above [peak], so every sample fits a tick the label can show.
@visibleForTesting
double seismometerTraceScale(double peak) {
  if (!peak.isFinite || peak <= 1) return 1;
  final exponent = (math.log(peak) / math.ln10).floor();
  final magnitude = math.pow(10, exponent).toDouble();
  final mantissa = peak / magnitude;
  final step = mantissa <= 1
      ? 1.0
      : mantissa <= 2
      ? 2.0
      : mantissa <= 5
      ? 5.0
      : 10.0;
  return step * magnitude;
}

/// Caches the 3 axis labels ('X', 'Y', 'Z') and the current scale tick label so
/// 50 Hz waveform repaints do not allocate and lay out 6 [TextPainter]s/frame.
final class SeismometerWaveformLabels {
  TextStyle? _style;
  TextDirection? _direction;
  List<TextPainter>? _axes;
  String? _tickText;
  TextPainter? _tickPainter;

  void _syncStyle(TextStyle style, TextDirection direction) {
    if (_style == style && _direction == direction) return;
    _disposeAll();
    _style = style;
    _direction = direction;
    _axes = [
      for (final name in const ['X', 'Y', 'Z'])
        TextPainter(
          text: TextSpan(text: name, style: style),
          textDirection: direction,
          maxLines: 1,
        )..layout(),
    ];
  }

  TextPainter axis(int index, TextStyle style, TextDirection direction) {
    _syncStyle(style, direction);
    return _axes![index];
  }

  TextPainter tick(String text, TextStyle style, TextDirection direction) {
    _syncStyle(style, direction);
    if (_tickText != text || _tickPainter == null) {
      _tickPainter?.dispose();
      _tickText = text;
      _tickPainter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        maxLines: 1,
      )..layout();
    }
    return _tickPainter!;
  }

  void _disposeAll() {
    final axes = _axes;
    if (axes != null) {
      for (final p in axes) {
        p.dispose();
      }
      _axes = null;
    }
    _tickPainter?.dispose();
    _tickPainter = null;
    _tickText = null;
  }

  void dispose() => _disposeAll();
}

/// Three bands, X then Y then Z, sharing one symmetric gal scale.
///
/// Newest sample sits on the right. A full buffer spans the width, which
/// is 30 s at 50 Hz. An empty buffer draws only the center lines.
class SeismometerWaveformPainter extends CustomPainter {
  SeismometerWaveformPainter({
    required this.waveform,
    required Listenable repaint,
    required this.labels,
    required this.xColor,
    required this.yColor,
    required this.zColor,
    required this.lineColor,
    required this.labelStyle,
    required this.textDirection,
  }) : builtLength = waveform.length,
       super(repaint: repaint);

  final SeismicWaveform waveform;
  final SeismometerWaveformLabels labels;

  /// [waveform.length] when this painter was created.
  ///
  /// [SeismometerController.stop] clears the buffer without notifying the
  /// repaint listenable, so the next build compares this snapshot.
  final int builtLength;
  final Color xColor;
  final Color yColor;
  final Color zColor;
  final Color lineColor;
  final TextStyle labelStyle;
  final TextDirection textDirection;

  static final Paint _linePaint = Paint()..strokeWidth = 1;
  static final Paint _tracePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = _traceStroke
    ..strokeJoin = StrokeJoin.bevel
    ..strokeCap = StrokeCap.round;
  static final Paint _dotPaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final band = size.height / 3;
    _linePaint.color = lineColor;
    final length = waveform.length;
    final scale = length == 0 ? 1.0 : seismometerTraceScale(waveform.peakAbs());
    final tickPainter = length == 0
        ? null
        : labels.tick(_tickLabel(scale), labelStyle, textDirection);
    final halfBandOverScale = (band * 0.5) / scale;
    for (var index = 0; index < 3; index++) {
      final top = band * index;
      final center = top + band * 0.5;
      canvas.drawLine(
        Offset(0, center),
        Offset(size.width, center),
        _linePaint,
      );
      if (length == 0) continue;
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, top, size.width, band));
      _drawTrace(canvas, size, index, center, halfBandOverScale, length);
      canvas.restore();
      labels
          .axis(index, labelStyle, textDirection)
          .paint(canvas, Offset(AppSpacing.xs, top + AppSpacing.xs));
      tickPainter!.paint(
        canvas,
        Offset(
          size.width - AppSpacing.xs - tickPainter.width,
          top + AppSpacing.xs,
        ),
      );
    }
  }

  Color _color(int axis) => switch (axis) {
    0 => xColor,
    1 => yColor,
    _ => zColor,
  };

  void _drawTrace(
    Canvas canvas,
    Size size,
    int axis,
    double center,
    double yScale,
    int length,
  ) {
    final color = _color(axis);
    if (length == 1) {
      final sample = axis == 0
          ? waveform.h1(0)
          : (axis == 1 ? waveform.h2(0) : waveform.v(0));
      final y = center - sample * yScale;
      _dotPaint.color = color;
      canvas.drawCircle(Offset(size.width, y), _traceStroke, _dotPaint);
      return;
    }
    const span = SeismicWaveform.capacity - 1;
    final step = size.width / span;
    final startX = size.width - (length - 1) * step;
    final path = Path();
    var started = false;
    waveform.visitAxisSlices(axis, (buffer, start, end, baseIndex) {
      var x = startX + baseIndex * step;
      for (var k = start; k < end; k++) {
        final y = center - buffer[k] * yScale;
        if (!started) {
          path.moveTo(x, y);
          started = true;
        } else {
          path.lineTo(x, y);
        }
        x += step;
      }
    });
    _tracePaint.color = color;
    canvas.drawPath(path, _tracePaint);
  }

  @override
  bool shouldRebuildSemantics(
    covariant SeismometerWaveformPainter oldDelegate,
  ) => false;

  @override
  bool shouldRepaint(covariant SeismometerWaveformPainter oldDelegate) =>
      oldDelegate.builtLength != builtLength ||
      oldDelegate.xColor != xColor ||
      oldDelegate.yColor != yColor ||
      oldDelegate.zColor != zColor ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.textDirection != textDirection;
}

String _tickLabel(double scale) {
  final whole = scale.roundToDouble();
  final text = (scale - whole).abs() < 0.05
      ? whole.toStringAsFixed(0)
      : scale.toStringAsFixed(1);
  return '\u00b1$text gal';
}
