import 'dart:math' as math;

import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:material_ui/material_ui.dart';

/// The rain tile's chart: rain probability as bars, humidity as a line.
class HomeRainHumidityChartPainter extends CustomPainter {
  const HomeRainHumidityChartPainter({
    required this.points,
    required this.accent,
    required this.lineColor,
    required this.gridColor,
  });

  final List<WeatherForecastPoint> points;
  final Color accent;
  final Color lineColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) return;

    // Subtle 50% and 100% horizontal reference lines.
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.8;
    canvas.drawLine(
      Offset(0, size.height * 0.5),
      Offset(size.width, size.height * 0.5),
      gridPaint,
    );
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      gridPaint,
    );

    final count = points.length;
    final slotW = size.width / count;
    final barW = (slotW * 0.56).clamp(3.0, 12.0);

    // POP vertical bars.
    for (var i = 0; i < count; i++) {
      final pop = points[i].pop.clamp(0, 100) / 100.0;
      final barH = math.max(pop > 0 ? 3.0 : 1.5, pop * (size.height - 6));
      final cx = slotW * (i + 0.5);
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(cx - barW / 2, size.height - barH, barW, barH),
        topLeft: const Radius.circular(3),
        topRight: const Radius.circular(3),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..color = accent.withValues(
            alpha: pop >= 0.5
                ? 0.88
                : pop >= 0.2
                ? 0.52
                : 0.24,
          ),
      );
    }

    // Smooth humidity overlay line.
    if (count >= 2) {
      final path = Path();
      for (var i = 0; i < count; i++) {
        final hum = points[i].humidity.clamp(0, 100) / 100.0;
        final x = slotW * (i + 0.5);
        final y = size.height - 4 - hum * (size.height - 10);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          final prevHum = points[i - 1].humidity.clamp(0, 100) / 100.0;
          final px = slotW * (i - 0.5);
          final py = size.height - 4 - prevHum * (size.height - 10);
          final midX = (px + x) / 2;
          path.cubicTo(midX, py, midX, y, x, y);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = lineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant HomeRainHumidityChartPainter old) =>
      old.points != points ||
      old.accent != accent ||
      old.lineColor != lineColor ||
      old.gridColor != gridColor;
}
