/// The arithmetic behind the review's GPS card.
///
/// The scan itself is a blocking file walk on a background isolate and is
/// covered by the track's own tests; what matters here is what it adds up to:
/// a distance that ignores GPS jumps and long silences, the extreme points, and
/// the ~1 km cells the "places visited" count is made of.
library;

import 'package:dpip/features/year_review/domain/track_stats.dart';
import 'package:flutter_test/flutter_test.dart';

/// Degrees to the ten-thousandth units the track stores.
int e4(double degrees) => (degrees * 10000).round();

void main() {
  group('haversineKm', () {
    test('one degree of longitude at the equator', () {
      expect(haversineKm(0, 0, 0, 1), closeTo(111.195, 0.01));
    });

    test('0.01° east at Taiwan\'s latitude is about 1 km', () {
      expect(
        haversineKm(25.033, 121.5654, 25.033, 121.5754),
        closeTo(1.008, 0.01),
      );
    });

    test('the same point is zero', () {
      expect(haversineKm(23.5, 120.9, 23.5, 120.9), 0);
    });
  });

  test('no fix at all is no summary', () {
    expect(TrackStatsAccumulator().build(), isNull);
  });

  test('a plausible segment is counted', () {
    final stats = TrackStatsAccumulator()
      ..add(0, e4(25.0330), e4(121.5654))
      ..add(3600, e4(25.0330), e4(121.5754)); // 1 km east over an hour

    final summary = stats.build()!;
    expect(summary.totalKm, closeTo(1.008, 0.01));
    expect(summary.fixCount, 2);
    expect(summary.distinctPlaces, 2);
  });

  test('a GPS jump is dropped, not counted as travel', () {
    final stats = TrackStatsAccumulator()
      ..add(0, e4(25.0), e4(121.0))
      ..add(10, e4(25.1), e4(122.0)); // ~100 km in ten seconds

    expect(stats.build()!.totalKm, 0);
  });

  test('a jump does not poison the segment after it', () {
    final stats = TrackStatsAccumulator()
      ..add(0, e4(25.0), e4(121.0))
      ..add(10, e4(25.1), e4(122.0)) // dropped
      ..add(3610, e4(25.1), e4(122.001)); // 0.1 km on from where it jumped to

    final summary = stats.build()!;
    expect(summary.totalKm, closeTo(0.101, 0.01));
    expect(summary.fixCount, 3);
  });

  test('a silence longer than six hours is dropped', () {
    final stats = TrackStatsAccumulator()
      ..add(0, e4(25.0), e4(121.0))
      ..add(7 * 3600, e4(25.0010), e4(121.0)); // ~111 m, but after seven hours

    expect(stats.build()!.totalKm, 0);
  });

  test('the extreme points are the extremes of every fix', () {
    final stats = TrackStatsAccumulator()
      ..add(0, e4(25.0), e4(121.0))
      ..add(60, e4(25.5), e4(120.5))
      ..add(120, e4(24.5), e4(121.5));

    final summary = stats.build()!;
    expect(summary.northernmost!.latitude, 25.5);
    expect(summary.northernmost!.longitude, 120.5);
    expect(summary.southernmost!.latitude, 24.5);
    expect(summary.southernmost!.longitude, 121.5);
    expect(summary.easternmost!.longitude, 121.5);
    expect(summary.easternmost!.latitude, 24.5);
    expect(summary.westernmost!.longitude, 120.5);
    expect(summary.westernmost!.latitude, 25.5);
  });

  test('places are ~1 km cells, and neighbours share one', () {
    final stats = TrackStatsAccumulator()
      ..add(0, e4(25.0), e4(121.0000))
      ..add(60, e4(25.0), e4(121.0010)) // same cell
      ..add(120, e4(25.0), e4(121.0100)); // next cell east

    expect(stats.build()!.distinctPlaces, 2);
  });

  test('the busiest month is the one with the most distance', () {
    final january = DateTime.utc(2026, 1, 15).millisecondsSinceEpoch ~/ 1000;
    final march = DateTime.utc(2026, 3, 15).millisecondsSinceEpoch ~/ 1000;

    final stats = TrackStatsAccumulator()
      ..add(january, e4(25.0), e4(121.0))
      ..add(january + 3600, e4(25.0), e4(121.002))
      ..add(march, e4(25.0), e4(121.0))
      ..add(march + 3600, e4(25.0), e4(121.03));

    // March's single segment is the longer one.
    expect(stats.build()!.busiestMonth, 3);
  });

  test('a month is Taipei\'s, not UTC\'s', () {
    // 2026-01-31 16:30 UTC is 2026-02-01 00:30 in Taipei.
    final seconds =
        DateTime.utc(2026, 1, 31, 16, 30).millisecondsSinceEpoch ~/ 1000;

    final stats = TrackStatsAccumulator()
      ..add(seconds, e4(25.0), e4(121.0))
      ..add(seconds + 3600, e4(25.0), e4(121.01));

    expect(stats.build()!.busiestMonth, 2);
  });
}
