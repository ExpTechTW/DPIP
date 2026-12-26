/// The forecast card's temperature curve: the series it draws, its painter and
/// the axis beside it.
library;

import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:material_ui/material_ui.dart';

/// The temperatures of one forecast, with their lowest and highest.
class ForecastTemperatureSeries {
  const ForecastTemperatureSeries._(this.temps, this.min, this.max);

  /// The series of [points], which must not be empty.
  factory ForecastTemperatureSeries.of(List<WeatherForecastPoint> points) {
    final temps = List<double>.filled(points.length, 0, growable: false);
    var min = points.first.temperature;
    var max = min;
    for (var i = 0; i < points.length; i++) {
      final temperature = points[i].temperature;
      temps[i] = temperature;
      if (temperature < min) min = temperature;
      if (temperature > max) max = temperature;
    }
    return ForecastTemperatureSeries._(temps, min, max);
  }

  final List<double> temps;
  final double min;
  final double max;
}

/// Smooth monotone cubic curve across the 24h temperature series with a soft
/// vertical gradient wash and a glowing marker on [selected].
class ForecastTemperatureCurvePainter extends CustomPainter {
  ForecastTemperatureCurvePainter({
    required this.temps,
    required this.min,
    required this.max,
    required this.selected,
    required this.opacity,
    required this.line,
    required this.mark,
  });

  final List<double> temps;
  final double min;
  final double max;
  final int selected;
  final double opacity;
  final Color line;
  final Color mark;

  static final Paint _fillPaint = Paint();
  static final Paint _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static final Paint _guidePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;
  static final Paint _markPaint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    if (temps.isEmpty || opacity <= 0 || size.height <= 0) return;
    final invSpan = 1.0 / ((max - min).abs() < 0.01 ? 1.0 : max - min);
    final n = temps.length;
    // Keep horizontal inset equal to the halo radius and vertical inset so
    // peaks and the selected marker never clip flat against the box edge.
    const padX = 6.0;
    final padY = (size.height * 0.18).clamp(2.0, 8.0);
    final usableW = (size.width - padX * 2).clamp(0.0, size.width);
    final usableH = (size.height - padY * 2).clamp(0.0, size.height);
    final xStep = n == 1 ? 0.0 : usableW / (n - 1);
    double xAt(int i) => n == 1 ? size.width * 0.5 : padX + xStep * i;
    double yAt(int i) =>
        padY + usableH * (1.0 - ((temps[i] - min) * invSpan).clamp(0.0, 1.0));

    final xs = List<double>.generate(n, xAt, growable: false);
    final ys = List<double>.generate(n, yAt, growable: false);

    final path = _curvePath(xs, ys);
    final fillPath = Path.from(path)
      ..lineTo(xs.last, size.height)
      ..lineTo(xs.first, size.height)
      ..close();
    final effectiveLine = opacity >= 1.0
        ? line
        : line.withValues(alpha: line.a * opacity);
    final effectiveMark = opacity >= 1.0
        ? mark
        : mark.withValues(alpha: mark.a * opacity);

    _fillPaint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        line.withValues(alpha: 0.28 * opacity),
        line.withValues(alpha: 0.0),
      ],
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, _fillPaint);
    canvas.drawPath(path, _linePaint..color = effectiveLine);

    final idx = selected.clamp(0, n - 1);
    final markAt = Offset(xs[idx], ys[idx]);
    // Subtle vertical drop guide from the selected point to the chip row below.
    canvas.drawLine(
      Offset(markAt.dx, markAt.dy + 5),
      Offset(markAt.dx, size.height),
      _guidePaint..color = line.withValues(alpha: 0.26 * opacity),
    );
    canvas.drawCircle(
      markAt,
      7.0,
      _markPaint..color = line.withValues(alpha: 0.22 * opacity),
    );
    canvas.drawCircle(markAt, 4.2, _markPaint..color = effectiveMark);
    canvas.drawCircle(markAt, 2.2, _markPaint..color = effectiveLine);
  }

  /// A smooth monotone-clamped cubic spline through the points, so curves flow
  /// naturally without overshooting past actual highs/lows.
  static Path _curvePath(List<double> xs, List<double> ys) {
    final n = xs.length;
    final path = Path()..moveTo(xs[0], ys[0]);
    if (n == 2) {
      path.lineTo(xs[1], ys[1]);
    } else if (n > 2) {
      for (var i = 0; i < n - 1; i++) {
        final x0 = xs[i];
        final y0 = ys[i];
        final x1 = xs[i + 1];
        final y1 = ys[i + 1];
        final prevY = i == 0 ? y0 : ys[i - 1];
        final nextY = i + 2 >= n ? y1 : ys[i + 2];
        final m0 = (y1 - prevY) * 0.5;
        final m1 = (nextY - y0) * 0.5;
        final seg = y1 - y0;
        // Clamp tangents to preserve monotonicity at extrema.
        final t0 = (seg == 0 || (m0 * seg) < 0)
            ? 0.0
            : m0.clamp(-seg.abs() * 1.5, seg.abs() * 1.5);
        final t1 = (seg == 0 || (m1 * seg) < 0)
            ? 0.0
            : m1.clamp(-seg.abs() * 1.5, seg.abs() * 1.5);
        final dx = (x1 - x0) / 3.0;
        path.cubicTo(x0 + dx, y0 + t0 / 3.0, x1 - dx, y1 - t1 / 3.0, x1, y1);
      }
    }
    return path;
  }

  /// The section owns one series per immutable forecast, so identity means the
  /// values are unchanged and avoids a 24-element comparison on every scroll
  /// frame.
  @override
  bool shouldRepaint(covariant ForecastTemperatureCurvePainter old) =>
      old.selected != selected ||
      old.opacity != opacity ||
      old.line != line ||
      old.mark != mark ||
      old.min != min ||
      old.max != max ||
      !identical(old.temps, temps);
}

/// The temperature curve's axis: its highest value at the top and its lowest at
/// the bottom, each with the unit, level with where the painter draws them —
/// the painter insets the line by up to 8 px top and bottom, which is where a
/// small label's centre falls when the two are pushed to the ends.
class ForecastTemperatureAxis extends StatelessWidget {
  const ForecastTemperatureAxis({
    super.key,
    required this.high,
    required this.low,
    required this.color,
  });

  final String high;
  final String low;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: color,
      fontWeight: FontWeight.w600,
      height: 1.2,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // Held at the chart's own scale, like the curve's height: scaled up with
    // the text step, the two labels outgrow the 46 px they share and stop
    // lining up with the points they name. The same numbers stay readable at
    // any size in the title row, and in the semantics label above.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(high, style: style, maxLines: 1),
          Text(low, style: style, maxLines: 1),
        ],
      ),
    );
  }
}
