import 'dart:math' as math;

import 'package:dpip/shared/charts/dashed_rule.dart';
import 'package:dpip/shared/charts/smooth_curve_path.dart';
import 'package:material_ui/material_ui.dart';

/// The sun's altitude over one day as a curve: a twilight band and a sunlit
/// dome over a dashed horizon, and a thin track below it. The painter that
/// uses it draws its own marker for the sun, at [pointAt].
class SunDayCurve {
  /// Lays [altitudesDeg], evenly spaced over the day, out in [size], with
  /// [padTop] and [padBottom] left free above and below the scale.
  SunDayCurve(
    this.altitudesDeg, {
    required this.size,
    required this.padTop,
    required this.padBottom,
  }) {
    for (final a in altitudesDeg) {
      if (a < _minAlt) _minAlt = a;
      if (a > _maxAlt) _maxAlt = a;
    }
  }

  final List<double> altitudesDeg;
  final Size size;
  final double padTop;
  final double padBottom;

  double _minAlt = -45.0;
  double _maxAlt = 45.0;

  late final double _usableH = size.height - padTop - padBottom;
  late final double _span = math.max(20.0, _maxAlt - _minAlt);

  double _yFor(double deg) =>
      padTop + (1 - ((deg - _minAlt) / _span).clamp(0.0, 1.0)) * _usableH;

  /// Where the sun is at [hourFraction] (0 to 24) and [altitudeDeg].
  Offset pointAt(double hourFraction, double altitudeDeg) => Offset(
    (hourFraction.clamp(0.0, 24.0) / 24.0) * size.width,
    _yFor(altitudeDeg),
  );

  /// Paints everything but the sun itself.
  void paint(
    Canvas canvas, {
    required Color sunColor,
    required Color nightColor,
    required Color horizonColor,
    required double sunStroke,
    required double nightStroke,
  }) {
    final horizonY = _yFor(0);

    // Subtle twilight band (0° to -6°).
    canvas.drawRect(
      Rect.fromLTRB(0, horizonY, size.width, _yFor(-6)),
      Paint()..color = sunColor.withValues(alpha: 0.08),
    );

    final stepX = size.width / (altitudesDeg.length - 1);
    final path = smoothCurvePath([
      for (var i = 0; i < altitudesDeg.length; i++)
        Offset(i * stepX, _yFor(altitudesDeg[i])),
    ]);

    // Above-horizon sunlit dome.
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, horizonY));
    final dome = Path.from(path)
      ..lineTo(size.width, horizonY)
      ..lineTo(0, horizonY)
      ..close();
    canvas.drawPath(
      dome,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            sunColor.withValues(alpha: 0.34),
            sunColor.withValues(alpha: 0.04),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, horizonY)),
    );
    canvas.drawPath(path, _stroke(sunColor, sunStroke));
    canvas.restore();

    // Below-horizon track.
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0, horizonY, size.width, size.height - horizonY),
    );
    canvas.drawPath(path, _stroke(nightColor, nightStroke));
    canvas.restore();

    paintDashedRule(
      canvas,
      y: horizonY,
      width: size.width,
      color: horizonColor,
    );
  }

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;
}
