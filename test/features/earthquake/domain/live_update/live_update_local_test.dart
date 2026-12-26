/// The Live Update's local estimate is the app's own: [estimateLocalShaking]
/// over the bundled CWA travel-time table, giving exactly the numbers the
/// shared vectors (`test/fixtures/live_activity/payload_vectors.json`) carry
/// for their fixed location — the numbers the iOS widget's port has to match.
library;

import 'dart:convert';
import 'dart:io';

import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/core/notifications/live_update/live_update_presentation.dart';
import 'package:dpip/features/earthquake/data/eew/seismic_travel_time_source.dart';
import 'package:dpip/features/earthquake/data/live_update/live_update_estimator.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/earthquake/domain/live_update/live_update_local.dart';
import 'package:flutter_test/flutter_test.dart';

final _file = jsonDecode(
  File('test/fixtures/live_activity/payload_vectors.json').readAsStringSync(),
) as Map<String, dynamic>;
final _location = _file['location'] as Map<String, dynamic>;
final _observer = LatLng(
  _location['lat'] as double,
  _location['lng'] as double,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SeismicTravelTimeTable table;
  setUpAll(() async => table = await const SeismicTravelTimeSource().load());

  test('every shared vector estimates to the numbers it carries', () {
    for (final vector in _file['vectors'] as List) {
      vector as Map<String, dynamic>;
      final expected = vector['expected'] as Map<String, dynamic>;
      final push = LiveUpdatePush.parse(vector['lu'] as String)!;
      final estimate = needsLocalEstimate(push)
          ? liveUpdateLocalEstimate(push.report, _observer, table: table)
          : null;

      expect(
        estimate?.level,
        expected['appEstimateLevel'],
        reason: vector['name'] as String,
      );
      expect(
        estimate?.arrival.difference(push.report.originTime).inMilliseconds,
        expected['sWaveTravelMs'],
        reason: vector['name'] as String,
      );
      if (estimate != null) {
        expect(
          estimate.arrival.millisecondsSinceEpoch,
          expected['arrival'],
          reason: vector['name'] as String,
        );
      }
    }
  });

  test('a report without an epicentre has nothing to estimate', () {
    final cancel = LiveUpdatePush.parse(
      't|1|e|1795888115|1|2|4|1795888105|||||||||0',
    )!;
    expect(liveUpdateLocalEstimate(cancel.report, _observer), isNull);
  });

  group('the estimator', () {
    final push = LiveUpdatePush.parse(
      'c|1|u|1795888115|1|2|1|1795888105|23.95|121.71|花蓮縣近海|6.6|10|5',
    )!;

    test('estimates at the stored position over the table', () async {
      final estimator = EewLiveUpdateEstimator(
        table: () async => table,
        observer: () async => _observer,
      );
      expect(
        await estimator.estimate(push),
        liveUpdateLocalEstimate(push.report, _observer, table: table),
      );
    });

    test('no stored position, no estimate', () async {
      final estimator = EewLiveUpdateEstimator(
        table: () async => table,
        observer: () async => null,
      );
      expect(await estimator.estimate(push), isNull);
    });

    test('a table that will not load falls back, never fails', () async {
      final estimator = EewLiveUpdateEstimator(
        table: () async => throw StateError('no asset'),
        observer: () async => _observer,
      );
      final estimate = await estimator.estimate(push);
      expect(estimate?.level, isNotNull);
    });
  });
}
