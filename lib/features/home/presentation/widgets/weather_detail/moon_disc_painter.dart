import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The moon tile's disc, lit as the phase angle says.
class HomeMoonDiscPainter extends CustomPainter {
  const HomeMoonDiscPainter({
    required this.phaseAngle,
    required this.litColor,
    required this.glowColor,
    required this.unlitColor,
    required this.rimColor,
  });

  final double phaseAngle;
  final Color litColor;
  final Color glowColor;
  final Color unlitColor;
  final Color rimColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) / 2 - 2;

    // Subtle soft glow behind lit moon.
    canvas.drawCircle(
      center,
      r + 1.5,
      Paint()..color = glowColor.withValues(alpha: 0.14),
    );

    // Base unlit lunar sphere.
    canvas.drawCircle(center, r, Paint()..color = unlitColor);

    // Build exact illuminated crescent / quarter / gibbous / full path.
    final angle = ((phaseAngle % (2 * math.pi)) + 2 * math.pi) % (2 * math.pi);
    final waxing = angle <= math.pi;
    final cosPhase = math.cos(angle);

    const steps = 28;
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final t = -math.pi / 2 + math.pi * (i / steps);
      final cosT = math.cos(t);
      final sinT = math.sin(t);
      final x = center.dx + (waxing ? r * cosT : -r * cosT);
      final y = center.dy + r * sinT;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    for (var i = steps; i >= 0; i--) {
      final t = -math.pi / 2 + math.pi * (i / steps);
      final cosT = math.cos(t);
      final sinT = math.sin(t);
      final x =
          center.dx + (waxing ? r * cosPhase * cosT : -r * cosPhase * cosT);
      final y = center.dy + r * sinT;
      path.lineTo(x, y);
    }
    path.close();

    canvas.drawPath(
      path,
      Paint()..color = Color.lerp(litColor, glowColor, 0.16)!,
    );

    // Crisp lunar limb rim.
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = rimColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant HomeMoonDiscPainter old) =>
      old.phaseAngle != phaseAngle ||
      old.litColor != litColor ||
      old.glowColor != glowColor ||
      old.unlitColor != unlitColor ||
      old.rimColor != rimColor;
}
