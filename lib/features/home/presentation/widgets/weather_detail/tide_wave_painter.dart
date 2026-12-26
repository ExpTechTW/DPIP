import 'package:dpip/shared/astro/tide_day_curve.dart';
import 'package:material_ui/material_ui.dart';

/// The tide tile's day curve around its mean line, with the current value.
class HomeTideWavePainter extends CustomPainter {
  const HomeTideWavePainter({
    required this.metres,
    required this.nowHourFraction,
    required this.nowMetres,
    required this.accent,
    required this.foreground,
    required this.midlineColor,
  });

  final List<double> metres;
  final double nowHourFraction;
  final double nowMetres;
  final Color accent;
  final Color foreground;
  final Color midlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (metres.length < 2 || size.width <= 0 || size.height <= 0) return;

    final curve = TideDayCurve(metres, size: size, pad: 6.0);

    // Mean equilibrium line.
    canvas.drawLine(
      Offset(0, curve.midY),
      Offset(size.width, curve.midY),
      Paint()
        ..color = midlineColor
        ..strokeWidth = 0.8,
    );

    curve.paint(
      canvas,
      color: accent,
      stroke: 1.9,
      fillTop: 0.28,
      fillBottom: 0.02,
    );

    final now = curve.pointAt(nowHourFraction, nowMetres);
    canvas.drawCircle(now, 4.0, Paint()..color = foreground);
    canvas.drawCircle(now, 2.2, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant HomeTideWavePainter old) =>
      old.metres != metres ||
      old.nowHourFraction != nowHourFraction ||
      old.nowMetres != nowMetres ||
      old.accent != accent ||
      old.foreground != foreground ||
      old.midlineColor != midlineColor;
}
