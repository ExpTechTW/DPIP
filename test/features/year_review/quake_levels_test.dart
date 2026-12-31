/// The earthquake section's per-level lists.
///
/// The catalogue's `intensity` is the report's nationwide maximum, so the only
/// way to know what the user's *city* felt is to ask per level
/// (`cityMinInt: k, cityMaxInt: k`) and count the answers. Two things follow
/// and are pinned here: the distribution is exactly those counts, and one failed
/// level fails the whole distribution rather than rendering a chart with a
/// missing bar — a chart that lies by omission is worse than a blank.
library;

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/storage/usage_store.dart';
import 'package:dpip/core/storage/weather_day_store.dart';
import 'package:dpip/core/geo/town_boundaries.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/features/earthquake/domain/earthquake_report.dart';
import 'package:dpip/features/earthquake/domain/partial_earthquake_report.dart';
import 'package:dpip/features/earthquake/domain/report_list_query.dart';
import 'package:dpip/features/earthquake/domain/report_repository.dart';
import 'package:dpip/features/year_review/data/year_review_repository_impl.dart';
import 'package:dpip/features/year_review/domain/year_review.dart';
import 'package:flutter_test/flutter_test.dart';

/// A catalogue whose every page is full, however far it is read.
class _EndlessReports extends _FakeReports {
  _EndlessReports() : super(const {});

  @override
  Future<Result<List<PartialEarthquakeReport>>> list({
    int limit = 30,
    int page = 1,
    ReportListQuery query = ReportListQuery.empty,
  }) async => Ok([for (var i = 0; i < limit; i++) _report('$page-$i', 1, 1)]);
}

/// Answers the felt pass with everything, and each level pass with its own
/// list — exactly the shape the real catalogue has.
class _FakeReports implements ReportRepository {
  _FakeReports(this.byLevel, {this.failLevel});

  final Map<int, List<PartialEarthquakeReport>> byLevel;

  /// The one level whose request fails, for the honesty test.
  final int? failLevel;

  @override
  Future<Result<List<PartialEarthquakeReport>>> list({
    int limit = 30,
    int page = 1,
    ReportListQuery query = ReportListQuery.empty,
  }) async {
    final min = query.cityMinInt;
    if (min == null) return const Ok([]);
    if (query.cityMaxInt == null) {
      // The felt pass: everything at 1 or above.
      return Ok([for (final rows in byLevel.values) ...rows]);
    }
    if (min == failLevel) {
      return const Err(NetworkFailure('the level request failed'));
    }
    return Ok(byLevel[min] ?? const []);
  }

  @override
  Future<Result<EarthquakeReport>> get(String id) async =>
      throw UnimplementedError('not used by the review');

  @override
  Future<Result<bool>> hasReplayAt(int timestamp) async => const Ok(false);
}

/// A report felt at [cityIntensity] in the user's city, [month] of 2026.
PartialEarthquakeReport _report(
  String id,
  int cityIntensity,
  int month, {
  int day = 10,
  double magnitude = 5,
}) => PartialEarthquakeReport(
  id: id,
  longitude: 121.6,
  latitude: 23.9,
  location: '花蓮縣近海',
  depth: 12,
  magnitude: magnitude,
  // The report's own intensity is the nationwide maximum; the fake keeps it
  // above the city's so a mix-up would be visible.
  intensity: 7,
  time: DateTime.utc(2026, month, day).millisecondsSinceEpoch,
  trem: 100,
  md5: 'md5-$id',
);

/// The township table the places card would draw with — one township covering
/// the map box. The quake tests never reach it (there is no track), and a valid
/// table costs less than explaining why it is absent.
Future<TownBoundaries> _boundaries() async => TownBoundaries.fromDecoded({
  'A': {
    'b': [119.3, 21.8, 122.1, 25.4],
    'p': [
      [
        [119.3, 21.8, 122.1, 21.8, 122.1, 25.4, 119.3, 25.4],
      ],
    ],
  },
});

Future<QuakeSummary?> _quakesOf(_FakeReports reports) async {
  final repository = YearReviewRepositoryImpl(
    const UsageStore(null),
    reports,
    () async => '臺北市',
    const WeatherDayStore(null),
    _boundaries(),
    TownDirectory(const {}),
  );
  final review = await repository.load(2026);
  return review.valueOrNull?.quakes;
}

void main() {
  test('each level is counted, and the highest is the maximum', () async {
    final quakes = await _quakesOf(
      _FakeReports({
        1: [_report('a', 1, 2)],
        3: [_report('b', 3, 3, day: 5), _report('c', 3, 3, day: 20)],
        4: [_report('d', 4, 7)],
      }),
    );

    expect(quakes, isNotNull);
    expect(quakes!.feltCount, 4);
    expect(quakes.distribution, {1: 1, 3: 2, 4: 1});
    expect(quakes.maxIntensity, 4);
    expect(
      quakes.strongest?.id,
      'd',
      reason: 'the strongest is the top level\'s report at the city intensity',
    );
    expect(quakes.strongest?.intensity, 4);
    expect(quakes.monthly, [
      0,
      1,
      2,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      0,
    ], reason: 'counts by Taipei month: February, March twice, July');
  });

  test('the most recent report carries its own level', () async {
    final quakes = await _quakesOf(
      _FakeReports({
        2: [_report('old', 2, 4, day: 1)],
        5: [_report('newer', 5, 4, day: 2)],
      }),
    );

    expect(quakes!.feltCount, 2);
    expect(quakes.latest?.id, 'newer');
    expect(quakes.latest?.intensity, 5);
    expect(quakes.maxIntensity, 5);
  });

  test('one failed level nulls the distribution, not the count', () async {
    final quakes = await _quakesOf(
      _FakeReports({
        2: [_report('a', 2, 5)],
        3: [_report('b', 3, 6)],
      }, failLevel: 3),
    );

    expect(quakes!.feltCount, 2, reason: 'the felt pass succeeded');
    expect(quakes.distribution, isNull);
    expect(quakes.maxIntensity, isNull);
    expect(quakes.strongest, isNull);
    expect(
      quakes.latest,
      isNotNull,
      reason: 'which quake was the most recent is still known',
    );
    expect(
      quakes.latest?.intensity,
      isNull,
      reason: 'how hard it was is not, so the chip is hidden',
    );
    expect(quakes.monthly, [0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0]);
  });

  test('a list cut off at the page limit is no count at all', () async {
    expect(await _quakesOf(_EndlessReports()), isNull);
  });

  test('no felt report is an empty distribution, not a null one', () async {
    final quakes = await _quakesOf(_FakeReports(const {}));

    expect(quakes!.feltCount, 0);
    expect(quakes.distribution, isEmpty);
    expect(quakes.maxIntensity, isNull);
    expect(quakes.strongest, isNull);
    expect(quakes.latest, isNull);
    expect(quakes.monthly, List<int>.filled(12, 0));
  });
}
