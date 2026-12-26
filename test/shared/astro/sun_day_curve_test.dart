/// The scale of the sun's day curve: the marker a painter puts on it has to
/// stand on the line.
library;

import 'package:dpip/shared/astro/sun_day_curve.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  SunDayCurve curve(List<double> altitudes) => SunDayCurve(
    altitudes,
    size: const Size(240, 100),
    padTop: 12,
    padBottom: 8,
  );

  test('a low sun is drawn on a scale of 45 degrees either way', () {
    final c = curve([-20, 30, -20]);
    expect(c.pointAt(0, 45), const Offset(0, 12));
    expect(c.pointAt(12, 0), const Offset(120, 52));
    expect(c.pointAt(24, -45), const Offset(240, 92));
  });

  test('a higher sun widens the scale instead of leaving the box', () {
    expect(curve([-45, 85, -45]).pointAt(12, 85), const Offset(120, 12));
  });

  test('an hour or an altitude off the scale stays at its edge', () {
    final c = curve([-20, 30, -20]);
    expect(c.pointAt(25, 60), const Offset(240, 12));
    expect(c.pointAt(-1, -60), const Offset(0, 92));
  });
}
