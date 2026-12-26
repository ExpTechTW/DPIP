/// Where the monitor's township colours come from: the model when it can
/// answer, the attenuation formula whenever it cannot.
///
/// The fallback is the safety property. The model is fetched on first use and
/// may be missing, still loading, or fail to score one quake — and in every
/// one of those cases an alert must still colour the island rather than leave
/// it blank.
///
/// The legend's ceiling is the other property: whatever the wash paints has to
/// have a row beside it, and the wash is scored here rather than taken from the
/// warning's reported maximum.
library;

import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_town_levels.dart';
import 'package:flutter_test/flutter_test.dart';

class _Model implements MlIntensityEstimator {
  _Model(this.answer);

  final Map<String, int>? answer;

  @override
  bool get ready => answer != null;

  @override
  Future<bool> prepare() async => ready;

  @override
  Future<Map<String, int>?> townLevels(EewInfo info) async => answer;
}

const _quake = EewInfo(
  time: 0,
  longitude: 121.6,
  latitude: 23.9,
  depth: 10,
  magnitude: 6.5,
  location: '',
  max: 6,
);

const _centroids = {'970': LatLng(23.98, 121.6), '100': LatLng(25.04, 121.52)};

void main() {
  test('the model\'s levels when it answers', () async {
    final estimate = await eewTownLevels(
      _quake,
      model: _Model({'970': 7}),
      centroids: _centroids,
    );

    expect(estimate.fromModel, isTrue);
    expect(estimate.levels, {'970': 7});
  });

  test('the formula when the model cannot answer, or there is none', () async {
    for (final model in [_Model(null), null]) {
      final estimate = await eewTownLevels(
        _quake,
        model: model,
        centroids: _centroids,
      );

      expect(estimate.fromModel, isFalse);
      expect(estimate.levels.keys, containsAll(['970', '100']));
      expect(estimate.levels['970']!, greaterThan(estimate.levels['100']!));
    }
  });

  test('the highest painted level ignores townships left transparent', () {
    expect(highestPaintedLevel(const {}), isNull);
    expect(highestPaintedLevel(const {'970': 0, '100': 0}), isNull);
    expect(highestPaintedLevel(const {'970': 7, '100': 3, '630': 0}), 7);
  });

  test('the legend ceiling covers both reported and painted levels', () {
    expect(legendCeiling(), isNull);
    expect(legendCeiling(reportedMax: 5), 5);
    expect(legendCeiling(paintedMax: 6), 6);
    expect(legendCeiling(reportedMax: 5, paintedMax: 6), 6);
    expect(legendCeiling(reportedMax: 6, paintedMax: 5), 6);
  });

  Eew alert(String id, {int status = 0, int max = 6}) => Eew(
    agency: 'CWA',
    id: id,
    serial: 3,
    status: status,
    isFinal: false,
    info: _quake.copyWith(max: max),
  );

  test('the highest reported level ignores cancelled alerts', () {
    expect(highestReportedLevel(const []), isNull);
    expect(highestReportedLevel([alert('a', status: 3)]), isNull);
    expect(
      highestReportedLevel([
        alert('a', max: 3),
        alert('b', max: 12),
        alert('c', status: 2, max: 9),
      ]),
      9,
    );
    expect(highestReportedLevel([alert('a', max: 3), alert('b', max: 4)]), 4);
  });

  test('the wash follows the alert the card shows, wrapping round', () {
    final alerts = [alert('a'), alert('b', status: 3)];
    expect(eewForWash(const [], 0), isNull);
    expect(eewForWash(alerts, 0), alerts[0]);
    expect(eewForWash(alerts, 1), isNull, reason: 'cancelled');
    expect(eewForWash(alerts, 2), alerts[0]);
  });

  test('the wash key moves with the alert, its serial and the model', () {
    final shown = alert('a');
    expect(eewWashKey(null, modelReady: true), isNull);
    expect(eewWashKey(shown, modelReady: false), 'a:3:false');
    expect(eewWashKey(shown, modelReady: true), 'a:3:true');
    expect(eewWashKey(shown.copyWith(serial: 4), modelReady: true), 'a:4:true');
  });
}
