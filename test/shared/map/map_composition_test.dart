/// Which Android phones ask for Hybrid Composition, and which keep the default.
library;

import 'package:dpip/shared/map/map_composition.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

void main() {
  test('Android 10 and later ask for Hybrid Composition', () {
    for (final sdkInt in [29, 30, 33, 34, 36]) {
      expect(
        mapCompositionFor(sdkInt: sdkInt, isAndroid: true),
        AndroidComposition.hybridComposition,
        reason: 'API $sdkInt hands map frames to the system compositor',
      );
    }
  });

  test('Android 9 and earlier keep the virtual display', () {
    for (final sdkInt in [23, 26, 28]) {
      expect(
        mapCompositionFor(sdkInt: sdkInt, isAndroid: true),
        AndroidComposition.flutter,
        reason:
            'below API 29 Hybrid Composition copies every map frame through '
            'the CPU',
      );
    }
  });

  test('an unknown API level keeps the default', () {
    expect(
      mapCompositionFor(isAndroid: true),
      AndroidComposition.flutter,
      reason: 'never switch strategy on a reading we did not get',
    );
  });

  test('iOS is never affected', () {
    expect(
      mapCompositionFor(sdkInt: 34, isAndroid: false),
      AndroidComposition.flutter,
    );
  });
}
