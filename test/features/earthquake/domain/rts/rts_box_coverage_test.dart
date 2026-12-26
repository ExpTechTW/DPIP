import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_box_coverage.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_box_grid.dart';
import 'package:flutter_test/flutter_test.dart';

/// Synthetic table: the S wave is 47.5 km out after 19 s.
const SeismicTravelTimeTable _table = SeismicTravelTimeTable({
  0: [(p: 1, r: 5, s: 2), (p: 10, r: 50, s: 20)],
});

final DateTime _origin = DateTime.utc(2026);

Eew _alert({int status = 0}) => Eew(
  agency: 'CWA',
  id: 'a',
  serial: 1,
  status: status,
  isFinal: false,
  info: EewInfo(
    time: _origin.millisecondsSinceEpoch,
    longitude: 121.5,
    latitude: 23.5,
    depth: 0,
    magnitude: 6,
    location: '花蓮縣',
    max: 4,
  ),
);

/// A closed 0.1° box whose south-west corner is at [lon], [lat].
List<List<double>> _box(double lon, double lat) => [
  [lon, lat],
  [lon + 0.1, lat],
  [lon + 0.1, lat + 0.1],
  [lon, lat + 0.1],
  [lon, lat],
];

void main() {
  final grid = RtsBoxGrid({
    // Within about 15 km of the epicentre, and about 110 km north of it.
    1: _box(121.5, 23.5),
    2: _box(121.5, 24.5),
  });

  (List<(int, List<List<double>>)>, String) survivors({
    Map<int, int> boxes = const {1: 4, 2: 3},
    List<Eew>? alerts,
    SeismicTravelTimeTable? travelTime = _table,
    Duration after = const Duration(seconds: 19),
  }) => rtsSurvivingBoxes(
    grid,
    boxes: boxes,
    alerts: alerts ?? [_alert()],
    travelTime: travelTime,
    now: _origin.add(after),
  );

  test('drops the box the S wave has passed and keeps the other', () {
    final (boxes, signature) = survivors();
    expect(boxes, [(3, grid.rings[2]!)]);
    expect(signature, '2:3,');
  });

  test('keeps every box before the wave, without a table, or when the '
      'alert was cancelled', () {
    expect(survivors(after: Duration.zero).$2, '1:4,2:3,');
    expect(survivors(after: const Duration(seconds: -1)).$2, '1:4,2:3,');
    expect(survivors(travelTime: null).$2, '1:4,2:3,');
    expect(survivors(alerts: [_alert(status: 3)]).$2, '1:4,2:3,');
  });

  test('skips an id the grid does not hold', () {
    expect(survivors(boxes: const {9: 4}).$1, isEmpty);
  });

  test('the collection carries each ring with its level', () {
    final collection = rtsBoxCollection([(3, grid.rings[2]!)]);
    final feature = (collection['features'] as List).single as Map;
    expect(feature['geometry'], {
      'type': 'Polygon',
      'coordinates': [grid.rings[2]],
    });
    expect(feature['properties'], {'i': 3});
  });
}
