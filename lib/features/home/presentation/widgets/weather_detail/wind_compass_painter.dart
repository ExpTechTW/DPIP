import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The wind tile's compass: ring, ticks, north notch and an arrowhead at
/// [bearingDegrees].
class HomeWindCompassPainter extends CustomPainter {
  const HomeWindCompassPainter({
    required this.bearingDegrees,
    required this.foreground,
    required this.secondary,
    required this.accent,
    required this.ringColor,
  });

  final double? bearingDegrees;
  final Color foreground;
  final Color secondary;
  final Color accent;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 2;

    // Outer subtle ring.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 24 compass ticks.
    final tickPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.0;
    for (var i = 0; i < 24; i++) {
      final angle = (i * 15 - 90) * math.pi / 180;
      final isCardinal = i % 6 == 0;
      final inner = radius - (isCardinal ? 6.5 : 3.5);
      tickPaint.color = isCardinal
          ? secondary.withValues(alpha: 0.72)
          : secondary.withValues(alpha: 0.28);
      tickPaint.strokeWidth = isCardinal ? 1.5 : 0.9;
      canvas.drawLine(
        Offset(
          center.dx + inner * math.cos(angle),
          center.dy + inner * math.sin(angle),
        ),
        Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        ),
        tickPaint,
      );
    }

    // North notch marker at 12 o'clock.
    final northTip = Offset(center.dx, center.dy - radius - 0.5);
    final northPath = Path()
      ..moveTo(northTip.dx, northTip.dy)
      ..lineTo(northTip.dx - 2.6, northTip.dy + 4.8)
      ..lineTo(northTip.dx + 2.6, northTip.dy + 4.8)
      ..close();
    canvas.drawPath(
      northPath,
      Paint()..color = secondary.withValues(alpha: 0.8),
    );

    if (bearingDegrees == null) return;
    final rad = (bearingDegrees! - 90) * math.pi / 180;
    final cosA = math.cos(rad);
    final sinA = math.sin(rad);
    final perpX = -sinA;
    final perpY = cosA;

    // Directional arrowhead on the perimeter pointing to the wind bearing.
    final tipR = radius - 1;
    final baseR = radius - 9.5;
    final arrow = Path()
      ..moveTo(center.dx + tipR * cosA, center.dy + tipR * sinA)
      ..lineTo(
        center.dx + baseR * cosA + 4.2 * perpX,
        center.dy + baseR * sinA + 4.2 * perpY,
      )
      ..lineTo(
        center.dx + baseR * cosA - 4.2 * perpX,
        center.dy + baseR * sinA - 4.2 * perpY,
      )
      ..close();
    canvas.drawPath(arrow, Paint()..color = accent);

    // Opposite tail dot.
    final tailR = radius - 4;
    canvas.drawCircle(
      Offset(center.dx - tailR * cosA, center.dy - tailR * sinA),
      2.3,
      Paint()..color = foreground.withValues(alpha: 0.65),
    );
  }

  @override
  bool shouldRepaint(covariant HomeWindCompassPainter old) =>
      old.bearingDegrees != bearingDegrees ||
      old.foreground != foreground ||
      old.secondary != secondary ||
      old.accent != accent ||
      old.ringColor != ringColor;
}
