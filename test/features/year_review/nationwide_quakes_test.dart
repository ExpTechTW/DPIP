/// The nationwide section: magnitude-4.0-or-larger reports, anywhere.
///
/// This is the one section that needs no city and no local history, so it is
/// pinned on its own: the count and the months are exactly the magnitude
/// pass, the strongest is the largest magnitude (a tie goes to the most
/// recent), and a truncated list is no count at all.
library;

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/storage/usage_store.dart';
import 'package:dpip/core/storage/weather_day_store.dart';
import 'package:dpip/core/geo/town_boundaries.dart';
import 'package:dpip/core/geo/town.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/features/earthquake/domain/earthquake_report.dart';
import 'package:dpip/features/earthquake/domain/partial_earthquake_report.dart';
import 'package:dpip/features/earthquake/domain/report_list_query.dart';
import 'package:dpip/features/earthquake/domain/report_repository.dart';
import 'package:dpip/features/year_review/data/year_review_repository_impl.dart';
import 'package:dpip/features/year_review/domain/year_review.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers the magnitude pass with [reports] and nothing else.
class _FakeReports implements ReportRepository {
  _FakeReports(this.reports, {this.counties = const {}, this.failing});

  final List<PartialEarthquakeReport> reports;

  /// County → the strongest intensity it felt.
  final Map<String, int> counties;

  /// The one county whose requests fail.
  final String? failing;

  @override
  Future<Result<List<PartialEarthquakeReport>>> list({
    int limit = 30,
    int page = 1,
    ReportListQuery query = ReportListQuery.empty,
  }) async {
    if (query.minMagnitude != null) return Ok(reports);
    final county = query.city;
    if (county == null) return const Ok([]);
    if (county == failing) return const Err(NetworkFailure('no answer'));
    return Ok([
      if ((counties[county] ?? 0) >= query.cityMinInt!) _report(county, 5, 1),
    ]);
  }

  @override
  Future<Result<EarthquakeReport>> get(String id) =>
      throw UnimplementedError('not used by the review');

  @override
  Future<Result<bool>> hasReplayAt(int timestamp) async => const Ok(false);
}

/// A catalogue whose every magnitude page is full, however far it is read.
class _EndlessReports extends _FakeReports {
  _EndlessReports() : super(const []);

  @override
  Future<Result<List<PartialEarthquakeReport>>> list({
    int limit = 30,
    int page = 1,
    ReportListQuery query = ReportListQuery.empty,
  }) async =>
      Ok([for (var i = 0; i < limit; i++) _report('n-$page-$i', 5.0, 3)]);
}

PartialEarthquakeReport _report(String id, double magnitude, int month) =>
    PartialEarthquakeReport(
      id: id,
      longitude: 121.6,
      latitude: 23.9,
      location: '花蓮縣近海',
      depth: 12,
      magnitude: magnitude,
      intensity: 7,
      time: DateTime.utc(2026, month, 10).millisecondsSinceEpoch,
      trem: 100,
      md5: 'md5-$id',
    );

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

/// One township in each of four counties.
final _towns = TownDirectory({
  for (final (code, city, level) in [
    ('100', '臺北', '市'),
    ('600', '嘉義', '市'),
    ('970', '花蓮', '縣'),
    ('880', '澎湖', '縣'),
  ])
    code: Town(
      code: code,
      city: city,
      cityLevel: level,
      town: '中',
      townLevel: '區',
      lat: 24,
      lng: 121,
    ),
});

Future<NationwideQuakeSummary?> _nationwideOf(ReportRepository reports) async {
  final repository = YearReviewRepositoryImpl(
    const UsageStore(null),
    reports,
    () async => null,
    const WeatherDayStore(null),
    _boundaries(),
    _towns,
  );
  final review = await repository.load(2026);
  return review.valueOrNull?.nationwideQuakes;
}

void main() {
  test('counts, months and the largest report', () async {
    final summary = await _nationwideOf(
      _FakeReports([
        _report('a', 4.2, 2),
        _report('b', 6.4, 7),
        _report('c', 5.1, 7),
      ]),
    );

    expect(summary, isNotNull);
    expect(summary!.count, 3);
    expect(summary.monthly, [
      0,
      1,
      0,
      0,
      0,
      0,
      2,
      0,
      0,
      0,
      0,
      0,
    ], reason: 'February once, July twice');
    expect(summary.strongest?.id, 'b');
    expect(summary.strongest?.magnitude, 6.4);
    expect(summary.strongest?.intensity, 7);
    expect(summary.points, hasLength(3));
    final first = summary.points.first;
    expect(first.latitude, 23.9);
    expect(first.longitude, 121.6);
    expect(first.intensity, 7);
  });

  test('each county has the strongest intensity it felt', () async {
    final summary = await _nationwideOf(
      _FakeReports(
        [_report('a', 5, 1)],
        counties: {'臺北市': 1, '嘉義市': 4, '花蓮縣': 9},
      ),
    );

    expect(summary?.countyIntensities, {
      '臺北市': 1,
      '嘉義市': 4,
      '花蓮縣': 9,
    }, reason: '澎湖縣 felt none');
  });

  test('one unread county leaves the map uncoloured, not the card', () async {
    final summary = await _nationwideOf(
      _FakeReports([_report('a', 5, 1)], counties: {'臺北市': 3}, failing: '花蓮縣'),
    );

    expect(summary?.count, 1);
    expect(summary?.countyIntensities, isNull);
  });

  test('a magnitude tie goes to the most recent report', () async {
    final summary = await _nationwideOf(
      _FakeReports([_report('old', 6.0, 3), _report('new', 6.0, 8)]),
    );

    expect(summary?.strongest?.id, 'new');
  });

  test('no magnitude-4.0 report is an empty count, not a refusal', () async {
    final summary = await _nationwideOf(_FakeReports(const []));

    expect(summary, isNotNull);
    expect(summary!.count, 0);
    expect(summary.monthly, List<int>.filled(12, 0));
    expect(summary.points, isEmpty);
    expect(summary.strongest, isNull);
  });

  test('a list cut off at the page limit is no count at all', () async {
    expect(await _nationwideOf(_EndlessReports()), isNull);
  });
}
