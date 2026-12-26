/// The offline ephemeris readings behind the home weather highlight.
library;

import 'dart:math' as math;

import 'package:astro/astro.dart';

/// The sun, the tide and the moon over one place at one minute, with the
/// 24-hour curves of that local day, from DPIP's real offline astronomy engines
/// ([SunEvents], [TidalForcing], [MoonPhase]).
class LiveAstroSnapshot {
  const LiveAstroSnapshot._({
    required this.minuteKey,
    required this.lat,
    required this.lng,
    required this.placeLabel,
    required this.nowLocal,
    required this.nowFrac,
    required this.sunAltDeg,
    required this.sunEvents,
    required this.sunCurveDeg,
    required this.tideNow,
    required this.tideCurveM,
    required this.moon,
  });

  /// Computes the readings for [nowUtc] at [lat], [lng].
  factory LiveAstroSnapshot.at(
    DateTime nowUtc, {
    required int minuteKey,
    required double lat,
    required double lng,
    required String placeLabel,
  }) {
    final nowLocal = nowUtc.toLocal();
    final dayStartLocal = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final dayStartUtc = dayStartLocal.toUtc();
    final nowFrac =
        (nowLocal.hour * 60 + nowLocal.minute) / Duration.minutesPerDay;

    final sunEvents = SunEvents.of(dayStartUtc, latitude: lat, longitude: lng);
    final sunNow = SunEvents.lookFrom(nowUtc, latitude: lat, longitude: lng);
    final sunAltDeg = sunNow.altitude * 180 / math.pi;

    final sunCurveDeg = List<double>.generate(_samples + 1, (i) {
      final at = dayStartUtc.add(Duration(minutes: i * (1440 ~/ _samples)));
      return SunEvents.lookFrom(at, latitude: lat, longitude: lng).altitude *
          180 /
          math.pi;
    }, growable: false);

    final tideNow = TidalForcing.at(nowUtc, latitude: lat, longitude: lng);
    final tideCurveM = List<double>.generate(_samples + 1, (i) {
      final at = dayStartUtc.add(Duration(minutes: i * (1440 ~/ _samples)));
      return TidalForcing.at(
        at,
        latitude: lat,
        longitude: lng,
      ).equilibriumMetres;
    }, growable: false);

    final moon = MoonPhase.at(nowUtc);

    return LiveAstroSnapshot._(
      minuteKey: minuteKey,
      lat: lat,
      lng: lng,
      placeLabel: placeLabel,
      nowLocal: nowLocal,
      nowFrac: nowFrac.clamp(0.0, 1.0),
      sunAltDeg: sunAltDeg,
      sunEvents: sunEvents,
      sunCurveDeg: sunCurveDeg,
      tideNow: tideNow,
      tideCurveM: tideCurveM,
      moon: moon,
    );
  }

  static const int _samples = 48;

  final int minuteKey;
  final double lat;
  final double lng;
  final String placeLabel;
  final DateTime nowLocal;
  final double nowFrac;
  final double sunAltDeg;
  final SunEvents sunEvents;
  final List<double> sunCurveDeg;
  final TidalForcing tideNow;
  final List<double> tideCurveM;
  final MoonPhase moon;
}
