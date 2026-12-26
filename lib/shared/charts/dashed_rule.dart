import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Draws a dashed horizontal line at [y] from the left edge to [width]: the
/// zero line under a day curve.
void paintDashedRule(
  Canvas canvas, {
  required double y,
  required double width,
  required Color color,
}) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = 1.0;
  const dash = 5.0;
  const gap = 4.0;
  for (var x = 0.0; x < width; x += dash + gap) {
    canvas.drawLine(Offset(x, y), Offset(math.min(x + dash, width), y), paint);
  }
}
