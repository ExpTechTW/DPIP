import 'package:dpip/shared/charts/smooth_curve_path.dart';
import 'package:material_ui/material_ui.dart';

/// The tide's height over one day as a curve about its mean line, with the
/// water below it filled. The painter that uses it draws the mean line at
/// [midY] and its own marker for the present, at [pointAt].
class TideDayCurve {
  /// Lays [metres], evenly spaced over the day, out in [size], with [pad] left
  /// free above and below the scale.
  TideDayCurve(this.metres, {required this.size, required this.pad}) {
    for (final m in metres) {
      if (m.abs() > _maxAbs) _maxAbs = m.abs();
    }
  }

  final List<double> metres;
  final Size size;
  final double pad;

  double _maxAbs = 0.25;

  /// The mean line.
  double get midY => size.height / 2;

  double _yFor(double v) {
    final amp = size.height / 2 - pad;
    return midY - (v / _maxAbs).clamp(-1.0, 1.0) * amp;
  }

  /// Where the tide is at [hourFraction] (0 to 24) and height [value].
  Offset pointAt(double hourFraction, double value) =>
      Offset((hourFraction.clamp(0.0, 24.0) / 24.0) * size.width, _yFor(value));

  /// Paints the curve [stroke] wide over water that fades from [fillTop] to
  /// [fillBottom], both opacities of [color].
  void paint(
    Canvas canvas, {
    required Color color,
    required double stroke,
    required double fillTop,
    required double fillBottom,
  }) {
    final stepX = size.width / (metres.length - 1);
    final path = smoothCurvePath([
      for (var i = 0; i < metres.length; i++)
        Offset(i * stepX, _yFor(metres[i])),
    ]);

    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: fillTop),
            color.withValues(alpha: fillBottom),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }
}
