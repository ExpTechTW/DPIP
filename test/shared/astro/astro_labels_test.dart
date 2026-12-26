/// The words the sky pages and the home cards share: one name per phase, and
/// compass points in the order the engine counts them.
library;

import 'dart:math' as math;

import 'package:astro/astro.dart';
import 'package:dpip/l10n/gen/app_localizations_en.dart';
import 'package:dpip/shared/astro/astro_labels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l10n = AppLocalizationsEn();

  test('every phase of the moon and of the tide has a name of its own', () {
    final moon = {for (final p in MoonPhaseName.values) moonPhaseName(l10n, p)};
    expect(moon, hasLength(MoonPhaseName.values.length));
    final tide = {for (final p in TidePhase.values) tidePhaseName(l10n, p)};
    expect(tide, hasLength(TidePhase.values.length));
  });

  test('the names belong to the phase asked for', () {
    expect(moonPhaseName(l10n, MoonPhaseName.newMoon), l10n.moonPhaseNew);
    expect(moonPhaseName(l10n, MoonPhaseName.fullMoon), l10n.moonPhaseFull);
    expect(tidePhaseName(l10n, TidePhase.spring), l10n.tideSpring);
    expect(tidePhaseName(l10n, TidePhase.neap), l10n.tideNeap);
  });

  test('the compass points follow compassIndex', () {
    String at(double degrees) =>
        compassPoints[Horizontal(
          altitude: 0,
          azimuth: degrees * math.pi / 180,
        ).compassIndex];
    expect(compassPoints, hasLength(16));
    expect(at(0), 'N');
    expect(at(22.5), 'NNE');
    expect(at(90), 'E');
    expect(at(180), 'S');
    expect(at(270), 'W');
    expect(at(355), 'N');
  });
}
