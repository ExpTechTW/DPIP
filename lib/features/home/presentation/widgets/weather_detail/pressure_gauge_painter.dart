import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The pressure tile's arc gauge, centred on [referenceHpa].
class HomePressureGaugePainter extends CustomPainter {
  const HomePressureGaugePainter({
    required this.pressure,
    required this.referenceHpa,
    required this.trackColor,
    required this.tickColor,
    required this.accent,
    required this.foreground,
  });

  static const double _halfSpanHpa = 40;
  static const double _startAngle = 150 * math.pi / 180;
  static const double _sweepAngle = 240 * math.pi / 180;

  final double? pressure;
  final double referenceHpa;
  final Color trackColor;
  final Color tickColor;
  final Color accent;
  final Color foreground;

  @override
  void paint(Canvas canvas, Size size) {
    final minHpa = referenceHpa - _halfSpanHpa;
    final maxHpa = referenceHpa + _halfSpanHpa;
    final radius = math.min(size.width * 0.44, size.height * 0.62);
    final center = Offset(size.width / 2, size.height * 0.64);
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Background arc track.
    canvas.drawArc(
      rect,
      _startAngle,
      _sweepAngle,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );

    // Subtle scale ticks.
    final tickPaint = Paint()
      ..color = tickColor.withValues(alpha: 0.35)
      ..strokeWidth = 1.0;
    for (var i = 0; i <= 8; i++) {
      final a = _startAngle + _sweepAngle * (i / 8);
      final rIn = radius - 8;
      final rOut = radius - 4.5;
      canvas.drawLine(
        Offset(center.dx + rIn * math.cos(a), center.dy + rIn * math.sin(a)),
        Offset(center.dx + rOut * math.cos(a), center.dy + rOut * math.sin(a)),
        tickPaint,
      );
    }

    // Standard atmospheric reference notch at 12 o'clock ([referenceHpa]).
    final stdA = _startAngle + _sweepAngle * 0.5;
    canvas.drawLine(
      Offset(
        center.dx + (radius - 6) * math.cos(stdA),
        center.dy + (radius - 6) * math.sin(stdA),
      ),
      Offset(
        center.dx + (radius + 4) * math.cos(stdA),
        center.dy + (radius + 4) * math.sin(stdA),
      ),
      Paint()
        ..color = tickColor.withValues(alpha: 0.75)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );

    if (pressure == null) return;
    final t = ((pressure! - minHpa) / (maxHpa - minHpa)).clamp(0.0, 1.0);
    canvas.drawArc(
      rect,
      _startAngle,
      _sweepAngle * t,
      false,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );

    final angle = _startAngle + _sweepAngle * t;
    final dot = Offset(
      center.dx + radius * math.cos(angle),
      center.dy + radius * math.sin(angle),
    );
    canvas.drawCircle(dot, 5.2, Paint()..color = foreground);
    canvas.drawCircle(dot, 2.8, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant HomePressureGaugePainter old) =>
      old.pressure != pressure ||
      old.referenceHpa != referenceHpa ||
      old.trackColor != trackColor ||
      old.tickColor != tickColor ||
      old.accent != accent ||
      old.foreground != foreground;
}
