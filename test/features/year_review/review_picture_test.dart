/// What a shared picture is given, and the path it may draw.
///
/// These are privacy rules as much as formatting ones: the document built here
/// is everything that can end up in a picture that leaves the device.
library;

import 'dart:convert';

import 'package:dpip/features/year_review/domain/review_picture.dart';
import 'package:dpip/features/year_review/domain/track_stats.dart';
import 'package:dpip/features/year_review/domain/year_review.dart';
import 'package:flutter_test/flutter_test.dart';

int e4(double degrees) => (degrees * 10000).round();

/// Unix seconds of a Taipei wall-clock time in 2026.
int taipei(int month, int day, [int hour = 12, int minute = 0]) =>
    DateTime.utc(2026, month, day, hour - 8, minute).millisecondsSinceEpoch ~/
    1000;

const _path = MonthPath(
  month: 11,
  km: 42.5,
  segments: [
    [
      TrackPoint(latitude: 25.03, longitude: 121.54),
      TrackPoint(latitude: 25.04, longitude: 121.57),
    ],
  ],
);

YearReview _review({MonthPath? lastMonth = _path}) => YearReview(
  year: 2026,
  usage: UsageSummary(
    opens: 128,
    activeDays: 96,
    foregroundMinutes: 430,
    busiestHour: 21,
    hours: [for (var hour = 0; hour < 24; hour++) hour],
    screens: const ['home'],
    recordingSince: DateTime.utc(2026),
    recorded: true,
  ),
  track: TrackSummary(
    totalKm: 2637.4,
    distinctPlaces: 214,
    fixCount: 5120,
    busiestMonth: 7,
    lastMonth: lastMonth,
    northernmost: const TrackPoint(latitude: 25.2987, longitude: 121.5371),
  ),
  places: const PlacesSummary(
    top: [
      PlaceStay(
        townCode: '970',
        cityName: '花蓮縣',
        townName: '花蓮市',
        hours: 812.5,
      ),
    ],
    townCount: 3,
    countyCount: 2,
    visitedTownCodes: {'970', '103', '100'},
    counties: {'臺北市', '花蓮縣'},
    overnightTown: '臺北市 中正區',
  ),
  quakes: const QuakeSummary(
    feltCount: 0,
    maxIntensity: null,
    city: '高雄市',
    monthly: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  ),
);

void main() {
  group('reviewPictureInput', () {
    test('carries no stay, home city or exact position', () {
      for (final card in ReviewPictureCard.values) {
        final text = utf8.decode(reviewPictureInput(_review(), card));
        expect(text, isNot(contains('中正區')), reason: card.name);
        expect(text, isNot(contains('812.5')), reason: card.name);
        expect(text, isNot(contains('高雄市')), reason: card.name);
        expect(text, isNot(contains('25.2987')), reason: card.name);
      }
    });

    test('lists the townships visited, not in order of time spent', () {
      final json = jsonDecode(
        utf8.decode(reviewPictureInput(_review(), ReviewPictureCard.summary)),
      ) as Map<String, dynamic>;
      expect(json['places'], {
        'counties': ['臺北市', '花蓮縣'],
        'town_codes': ['100', '103', '970'],
      });
    });

    test('puts the movement only in the picture that draws it', () {
      for (final card in ReviewPictureCard.values) {
        final json = jsonDecode(
          utf8.decode(reviewPictureInput(_review(), card)),
        ) as Map<String, dynamic>;
        final month = (json['track'] as Map)['last_month'];
        if (card == ReviewPictureCard.track) {
          expect(month, {
            'month': 11,
            'km': 42.5,
            'segments': [
              [
                [25.03, 121.54],
                [25.04, 121.57],
              ],
            ],
          });
        } else {
          expect(month, isNull, reason: card.name);
        }
      }
    });
  });

  group('reviewPictureCards', () {
    test('offers only what there is data for', () {
      expect(reviewPictureCards(_review()), ReviewPictureCard.values);
      expect(reviewPictureCards(_review(lastMonth: null)), [
        ReviewPictureCard.summary,
        ReviewPictureCard.usage,
        ReviewPictureCard.places,
      ]);
      expect(reviewPictureCards(const YearReview(year: 2026)), isEmpty);
    });
  });

  test('lastFinishedMonth is within the year and over', () {
    expect(lastFinishedMonth(2026, DateTime.utc(2026, 12, 28)), 11);
    expect(lastFinishedMonth(2026, DateTime.utc(2027, 1, 2)), 12);
    expect(lastFinishedMonth(2026, DateTime.utc(2027, 6)), 12);
    expect(lastFinishedMonth(2026, DateTime.utc(2026, 1, 31)), isNull);
    expect(lastFinishedMonth(2026, DateTime.utc(2025, 12)), isNull);
  });

  group('the month path', () {
    MonthPath? pathOf(List<(int, double, double)> fixes) {
      final stats = TrackStatsAccumulator(pathMonth: 11);
      for (final (seconds, lat, lng) in fixes) {
        stats.add(seconds, e4(lat), e4(lng));
      }
      return stats.build()?.lastMonth;
    }

    List<List<(double, double)>> points(MonthPath? path) => [
      for (final segment in path!.segments)
        [for (final point in segment) (point.latitude, point.longitude)],
    ];

    test('is the ~1 km cells of that month alone', () {
      final path = pathOf([
        (taipei(10, 31, 23, 50), 25.0512, 121.5012),
        (taipei(11, 1, 0, 10), 25.0333, 121.5654),
        (taipei(11, 1, 0, 20), 25.0341, 121.5661), // same two cells
        (taipei(11, 1, 0, 40), 25.0433, 121.5754),
        (taipei(12, 1, 0, 10), 25.0833, 121.6054),
      ]);
      expect(path!.month, 11);
      expect(points(path), [
        [(25.03, 121.57), (25.04, 121.58)],
      ]);
      expect(path.km, greaterThan(1));
    });

    test('breaks at a silence, a GPS jump and the edge of the map', () {
      final path = pathOf([
        (taipei(11, 2, 8), 25.03, 121.50),
        (taipei(11, 2, 9), 25.05, 121.52),
        (taipei(11, 2, 18), 24.15, 120.68), // nine hours later
        (taipei(11, 2, 19), 24.17, 120.70),
        (taipei(11, 2, 19, 1), 22.60, 120.30), // 170 km in a minute
        (taipei(11, 2, 19, 2), 24.17, 120.70),
        (taipei(11, 2, 20), 24.20, 120.72),
        (taipei(11, 2, 23), 26.90, 121.00), // off the map
        (taipei(11, 3, 2), 24.20, 120.72),
        (taipei(11, 3, 3), 24.22, 120.74),
      ]);
      expect(points(path), [
        [(25.03, 121.50), (25.05, 121.52)],
        [(24.15, 120.68), (24.17, 120.70)],
        [(24.17, 120.70), (24.20, 120.72)],
        [(24.20, 120.72), (24.22, 120.74)],
      ]);
    });

    test('a month in one place has nothing to draw', () {
      expect(
        pathOf([
          (taipei(11, 2, 8), 25.0301, 121.5001),
          (taipei(11, 2, 9), 25.0302, 121.5002),
        ]),
        isNull,
      );
    });

    test('is thinned to what the renderer accepts, keeping both ends', () {
      final start = taipei(11, 1, 0);
      final path = pathOf([
        for (var i = 0; i < 45000; i++)
          (start + i * 40, i.isEven ? 25.03 : 25.04, 121.50),
        (start + 45000 * 40, 25.05, 121.51),
      ]);
      final segment = path!.segments.single;
      expect(
        segment.length,
        inInclusiveRange(10000, TrackStatsAccumulator.maxPathPoints),
      );
      expect(segment.first.latitude, 25.03);
      expect(segment.last.latitude, 25.05);
    });
  });
}
