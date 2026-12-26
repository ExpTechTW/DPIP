/// The instruments of the home weather highlight: the sun, tide and pressure
/// curves and the moon's disc.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// [samples], evenly spaced over the day, interpolated at the fraction [frac]
/// of it.
double _valueAt(List<double> samples, double frac) {
  final exactIdx = frac * (samples.length - 1);
  final idx0 = exactIdx.floor().clamp(0, samples.length - 2);
  final t = exactIdx - idx0;
  return samples[idx0] + (samples[idx0 + 1] - samples[idx0]) * t;
}

/// The open line through [points].
Path _lineThrough(List<Offset> points) {
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  for (final point in points.skip(1)) {
    path.lineTo(point.dx, point.dy);
  }
  return path;
}

/// The pen of every curve here.
Paint _curveStroke(Color color) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = 2.0
  ..strokeCap = StrokeCap.round;

/// Plots the real 24-hour solar elevation curve computed by `SunEvents.lookFrom`.
class SolarCurvePainter extends CustomPainter {
  const SolarCurvePainter({
    required this.altitudesDeg,
    required this.nowFrac,
    required this.accent,
    required this.horizonColor,
  });

  final List<double> altitudesDeg;
  final double nowFrac;
  final Color accent;
  final Color horizonColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (altitudesDeg.length < 2) return;
    double minDeg = altitudesDeg.first;
    double maxDeg = altitudesDeg.first;
    for (final d in altitudesDeg) {
      if (d < minDeg) minDeg = d;
      if (d > maxDeg) maxDeg = d;
    }
    final lo = math.min(minDeg, -10.0);
    final hi = math.max(maxDeg, 10.0);
    final span = math.max(1.0, hi - lo);
    double yOf(double deg) => size.height * (1 - (deg - lo) / span);

    // Horizon (0°).
    final horizonY = yOf(0).clamp(0.0, size.height);
    canvas.drawLine(
      Offset(0, horizonY),
      Offset(size.width, horizonY),
      Paint()
        ..color = horizonColor
        ..strokeWidth = 1,
    );

    final path = _lineThrough([
      for (var i = 0; i < altitudesDeg.length; i++)
        Offset(
          size.width * i / (altitudesDeg.length - 1),
          yOf(altitudesDeg[i]),
        ),
    ]);
    canvas.drawPath(path, _curveStroke(accent));

    // Live sun position along the real curve.
    final altNow = _valueAt(altitudesDeg, nowFrac);
    final pos = Offset(size.width * nowFrac, yOf(altNow));
    canvas.drawCircle(pos, 6, Paint()..color = accent.withValues(alpha: 0.28));
    canvas.drawCircle(pos, 3.3, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant SolarCurvePainter oldDelegate) =>
      oldDelegate.nowFrac != nowFrac ||
      oldDelegate.altitudesDeg != altitudesDeg;
}

/// Plots the real 24-hour astronomical tidal forcing curve from `TidalForcing`.
class TideCurvePainter extends CustomPainter {
  const TideCurvePainter({
    required this.metres,
    required this.nowFrac,
    required this.accent,
    required this.axisColor,
  });

  final List<double> metres;
  final double nowFrac;
  final Color accent;
  final Color axisColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (metres.length < 2) return;
    double maxAbs = 0.2;
    for (final m in metres) {
      maxAbs = math.max(maxAbs, m.abs());
    }
    final pad = maxAbs * 1.15;
    double yOf(double m) => size.height * (0.5 - (m / (2 * pad)));

    final zeroY = yOf(0);
    canvas.drawLine(
      Offset(0, zeroY),
      Offset(size.width, zeroY),
      Paint()
        ..color = axisColor
        ..strokeWidth = 0.9,
    );

    final points = [
      for (var i = 0; i < metres.length; i++)
        Offset(size.width * i / (metres.length - 1), yOf(metres[i])),
    ];
    final fill = Path()..moveTo(0, size.height);
    for (final point in points) {
      fill.lineTo(point.dx, point.dy);
    }
    fill
      ..lineTo(size.width, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.26),
            accent.withValues(alpha: 0.02),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(_lineThrough(points), _curveStroke(accent));

    final mNow = _valueAt(metres, nowFrac);
    final pos = Offset(size.width * nowFrac, yOf(mNow));
    canvas.drawCircle(
      pos,
      5.5,
      Paint()..color = accent.withValues(alpha: 0.28),
    );
    canvas.drawCircle(pos, 3.0, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant TideCurvePainter oldDelegate) =>
      oldDelegate.nowFrac != nowFrac || oldDelegate.metres != metres;
}

/// Paints the real lunar disc illumination geometry for [angle] (`0 = new`,
/// `π = full`, `2π = next new`) in northern-hemisphere orientation.
class MoonDiscPainter extends CustomPainter {
  const MoonDiscPainter({required this.angle});

  final double angle;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1.5;

    // Dark lunar disc.
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF1F3040));

    // Lit side using exact spherical terminator projection (`x = cos(angle) * r`).
    final waxing = angle < math.pi;
    final k = math.cos(angle); // +1 new, 0 quarter, -1 full
    final lit = Path();
    const steps = 48;
    for (var i = 0; i <= steps; i++) {
      final phi = -math.pi / 2 + math.pi * i / steps;
      final y = c.dy + math.sin(phi) * r;
      final limbX = c.dx + (waxing ? 1 : -1) * math.cos(phi) * r;
      if (i == 0) {
        lit.moveTo(limbX, y);
      } else {
        lit.lineTo(limbX, y);
      }
    }
    for (var i = steps; i >= 0; i--) {
      final phi = -math.pi / 2 + math.pi * i / steps;
      final y = c.dy + math.sin(phi) * r;
      final termX = c.dx + (waxing ? 1 : -1) * k * math.cos(phi) * r;
      lit.lineTo(termX, y);
    }
    lit.close();
    canvas.drawPath(lit, Paint()..color = const Color(0xFFF3EFE4));

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant MoonDiscPainter oldDelegate) =>
      oldDelegate.angle != angle;
}

/// Plots the real International Standard Atmosphere pressure-vs-altitude curve
/// `P(h) = 1013.25 * (1 - 2.25577e-5 * h)^5.25588` from 0 m to 3850 m (Yushan).
class IsaPressureCurvePainter extends CustomPainter {
  const IsaPressureCurvePainter({required this.accent, required this.muted});

  final Color accent;
  final Color muted;

  static double _isaHpa(double elevationM) =>
      1013.25 * math.pow(1 - 2.25577e-5 * elevationM, 5.25588);

  @override
  void paint(Canvas canvas, Size size) {
    const maxElev = 3850.0;
    const pMin = 600.0;
    const pMax = 1030.0;

    // The curve's point at the fraction [t] of the climb to [maxElev].
    Offset pointAt(double t) => Offset(
      t * size.width,
      size.height * (1 - (_isaHpa(t * maxElev) - pMin) / (pMax - pMin)),
    );

    const steps = 28;
    final path = _lineThrough([
      for (var i = 0; i <= steps; i++) pointAt(i / steps),
    ]);
    canvas.drawPath(path, _curveStroke(accent));

    // Mark sea level (1013 hPa) and Yushan station (~3850 m, 629 hPa).
    for (final t in [0.0, 1.0]) {
      canvas.drawCircle(pointAt(t), 3.0, Paint()..color = accent);
    }

    void paintLabel(String text, Offset origin, {bool alignRight = false}) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: muted,
            fontSize: 8.5,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(alignRight ? origin.dx - tp.width : origin.dx, origin.dy),
      );
    }

    paintLabel('1013 hPa', Offset(2, size.height - 11));
    paintLabel('629 hPa', Offset(size.width - 2, 0), alignRight: true);
  }

  @override
  bool shouldRepaint(covariant IsaPressureCurvePainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.muted != muted;
}
