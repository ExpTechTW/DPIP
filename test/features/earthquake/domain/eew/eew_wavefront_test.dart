import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_wavefront.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:flutter_test/flutter_test.dart';

/// Synthetic 0-km table: P reaches 5 km in 1 s, S in 2 s; at 5 s both fronts
/// interpolate well inside the table.
const SeismicTravelTimeTable _table = SeismicTravelTimeTable({
  0: [(p: 1, r: 5, s: 2), (p: 10, r: 50, s: 20)],
});

Eew _alert({
  String id = 'a',
  required DateTime origin,
  double longitude = 121.5,
  double latitude = 23.5,
  String location = '花蓮縣',
  int max = 4,
  int status = 0,
}) => Eew(
  agency: 'CWA',
  id: id,
  serial: 1,
  status: status,
  isFinal: false,
  info: EewInfo(
    time: origin.millisecondsSinceEpoch,
    longitude: longitude,
    latitude: latitude,
    depth: 10,
    magnitude: 6.0,
    location: location,
    max: max,
  ),
);

/// The overlay as both monitors build it: the radii first, then the features.
Map<String, dynamic> eewWaveGeoJson(
  List<Eew> alerts,
  SeismicTravelTimeTable? table,
  DateTime now,
) => eewWavefrontGeoJson(alerts, eewWavefrontRings(alerts, table, now));

bool _isAlertFeature(Map<String, dynamic> feature) =>
    feature['properties']['alert'] == 1;

void main() {
  test('a cancelled alert draws neither rings nor a cross', () {
    final origin = DateTime.utc(2026, 1, 1);
    final live = _alert(id: 'live', origin: origin);
    final geo = eewWaveGeoJson(
      [
        _alert(id: 'gone', origin: origin, longitude: 120).copyWith(status: 3),
        live,
      ],
      _table,
      origin.add(const Duration(seconds: 5)),
    );
    final features = geo['features'] as List;
    // Only the live alert's three ring features and its cross.
    expect(features, hasLength(4));
    final cross = features.singleWhere((f) => f['properties']['type'] == 'x');
    expect(cross['geometry']['coordinates'], [121.5, 23.5]);

    final onlyCancelled = eewWaveGeoJson(
      [live.copyWith(status: 2)],
      _table,
      origin.add(const Duration(seconds: 5)),
    );
    expect(onlyCancelled['features'], isEmpty);
  });

  test('no alerts renders an empty collection', () {
    final geo = eewWaveGeoJson(const [], _table, DateTime.utc(2026, 1, 1));
    expect(geo['features'], isEmpty);
  });

  test(
    'the epicentre cross renders even before the travel-time table resolves',
    () {
      final geo = eewWaveGeoJson(
        [_alert(origin: DateTime.utc(2026, 1, 1))],
        null,
        DateTime.utc(2026, 1, 1, 0, 0, 5),
      );
      final features = geo['features'] as List;
      expect(features, hasLength(1));
      expect(features.single['properties']['type'], 'x');
    },
  );

  test('an alert past its origin draws the P/S rings and the cross', () {
    final origin = DateTime.utc(2026, 1, 1);
    final geo = eewWaveGeoJson(
      [_alert(origin: origin)],
      _table,
      origin.add(const Duration(seconds: 5)),
    );
    final features = geo['features'] as List;
    expect(features, hasLength(4));
    expect(features.map((f) => f['properties']['type']).toSet(), {
      'p-line',
      's-fill',
      's-line',
      'x',
    });
  });

  test('S-wave features carry alert=1 only for a 警報 (status 1) — a 預警 with '
      'max intensity 5弱 and above still paints as ordinary', () {
    final origin = DateTime.utc(2026, 1, 1);
    final alert = eewWaveGeoJson(
      [_alert(origin: origin, status: 1, max: 4)],
      _table,
      origin.add(const Duration(seconds: 5)),
    );
    final alertFeatures = (alert['features'] as List)
        .whereType<Map<String, dynamic>>()
        .where(
          (f) =>
              f['properties']['type'] == 's-line' ||
              f['properties']['type'] == 's-fill',
        );
    expect(alertFeatures, isNotEmpty);
    expect(alertFeatures.every(_isAlertFeature), isTrue);

    final forecast = eewWaveGeoJson(
      [_alert(origin: origin, status: 0, max: 6)],
      _table,
      origin.add(const Duration(seconds: 5)),
    );
    final forecastFeatures = (forecast['features'] as List)
        .whereType<Map<String, dynamic>>()
        .where(
          (f) =>
              f['properties']['type'] == 's-line' ||
              f['properties']['type'] == 's-fill',
        );
    expect(forecastFeatures, isNotEmpty);
    expect(forecastFeatures.any(_isAlertFeature), isFalse);
  });

  test('a not-yet-originated report draws only the cross — no wavefront that '
      'hasn’t started', () {
    final origin = DateTime.utc(2026, 1, 1);
    final geo = eewWaveGeoJson(
      [_alert(origin: origin.add(const Duration(seconds: 60)))],
      _table,
      origin,
    );
    final features = geo['features'] as List;
    expect(features, hasLength(1));
    expect(features.single['properties']['type'], 'x');
  });

  test('every active alert renders (multi-report)', () {
    final origin = DateTime.utc(2026, 1, 1);
    final geo = eewWaveGeoJson(
      [
        _alert(id: 'a', origin: origin, longitude: 121.0),
        _alert(id: 'b', origin: origin, longitude: 122.0),
      ],
      _table,
      origin.add(const Duration(seconds: 5)),
    );
    final features = geo['features'] as List;
    expect(features, hasLength(8));
    expect(features.where((f) => f['properties']['type'] == 'x'), hasLength(2));
  });
}
