/// The scale of the tide's day curve: the marker a painter puts on it has to
/// stand on the line.
library;

import 'package:dpip/shared/astro/tide_day_curve.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TideDayCurve curve(List<double> metres) =>
      TideDayCurve(metres, size: const Size(240, 100), pad: 10);

  test('a small tide is drawn on a scale of a quarter metre either way', () {
    final c = curve([-0.1, 0.2, -0.1]);
    expect(c.midY, 50);
    expect(c.pointAt(0, 0.25), const Offset(0, 10));
    expect(c.pointAt(12, 0), const Offset(120, 50));
    expect(c.pointAt(24, -0.25), const Offset(240, 90));
  });

  test('a larger tide widens the scale instead of leaving the box', () {
    expect(curve([0.2, -0.5]).pointAt(6, -0.5), const Offset(60, 90));
  });
}
