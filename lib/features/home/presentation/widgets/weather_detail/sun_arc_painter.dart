import 'package:dpip/shared/astro/sun_day_curve.dart';
import 'package:material_ui/material_ui.dart';

/// The solar tile's day curve over a dashed horizon, with the sun at the
/// current hour.
class HomeSunArcPainter extends CustomPainter {
  const HomeSunArcPainter({
    required this.altitudesDeg,
    required this.nowHourFraction,
    required this.nowAltitudeDeg,
    required this.accent,
    required this.foreground,
    required this.horizonColor,
  });

  final List<double> altitudesDeg;
  final double nowHourFraction;
  final double nowAltitudeDeg;
  final Color accent;
  final Color foreground;
  final Color horizonColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (altitudesDeg.length < 2 || size.width <= 0 || size.height <= 0) return;

    final curve =
        SunDayCurve(altitudesDeg, size: size, padTop: 10.0, padBottom: 8.0)
          ..paint(
            canvas,
            sunColor: accent,
            nightColor: foreground.withValues(alpha: 0.28),
            horizonColor: horizonColor,
            sunStroke: 2.2,
            nightStroke: 1.5,
          );

    // Live sun orb marker at current Taipei hour.
    final now = curve.pointAt(nowHourFraction, nowAltitudeDeg);
    final isDay = nowAltitudeDeg >= 0;
    final orbColor = isDay ? accent : foreground.withValues(alpha: 0.72);
    canvas.drawCircle(
      now,
      9.0,
      Paint()..color = orbColor.withValues(alpha: 0.26),
    );
    canvas.drawCircle(now, 4.8, Paint()..color = foreground);
    canvas.drawCircle(now, 2.8, Paint()..color = orbColor);
  }

  @override
  bool shouldRepaint(covariant HomeSunArcPainter old) =>
      old.altitudesDeg != altitudesDeg ||
      old.nowHourFraction != nowHourFraction ||
      old.nowAltitudeDeg != nowAltitudeDeg ||
      old.accent != accent ||
      old.foreground != foreground ||
      old.horizonColor != horizonColor;
}
