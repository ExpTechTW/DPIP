import 'dart:io';

import 'package:dpip/core/geo/track/location_track.dart';
import 'package:dpip/core/geo/track/track_timeline.dart';
import 'package:dpip/core/geo/track/track_timeline_entry.dart';
import 'package:flutter_test/flutter_test.dart';

import 'location_track_fixture.dart';

void main() {
  group('TrackTimelineBuilder', () {
    test('empty input produces empty timeline', () {
      final timeline = TrackTimelineBuilder().build();
      expect(timeline.isEmpty, isTrue);
      expect(timeline.stayCount, 0);
      expect(timeline.tripCount, 0);
      expect(timeline.totalDistanceKm, 0);
      expect(timeline.activeDays, 0);
    });

    test('segments stays and trips with inferred travel modes', () {
      final builder = TrackTimelineBuilder();
      // 2026-10-16 00:00 UTC = 08:00 Taipei.
      final t0 = DateTime.utc(2026, 10, 16).millisecondsSinceEpoch ~/ 1000;

      // Stay 1: Home for 45 minutes (~25.0330, 121.5654).
      for (var m = 0; m <= 45; m += 15) {
        builder.add(t0 + m * 60, 250330, 1215654);
      }
      // Trip 1: Drive ~5.5 km north in 10 minutes (~33 km/h → driving).
      for (var m = 1; m <= 10; m++) {
        builder.add(t0 + (45 + m) * 60, 250330 + m * 50, 1215654);
      }
      // Stay 2: Office for 3 hours (even with a long silence in between).
      builder.add(t0 + 55 * 60, 250830, 1215654);
      builder.add(t0 + 235 * 60, 250831, 1215655);

      // Trip 2: Short walk ~0.5 km in 8 minutes (~3.75 km/h → walking).
      for (var m = 1; m <= 8; m++) {
        builder.add(t0 + (235 + m) * 60, 250831 + m * 6, 1215655);
      }
      // Stay 3: Lunch for 30 minutes.
      builder.add(t0 + 243 * 60, 250879, 1215655);
      builder.add(t0 + 273 * 60, 250879, 1215655);

      final timeline = builder.build();
      expect(timeline.stayCount, 3);
      expect(timeline.tripCount, 2);
      expect(timeline.activeDays, 1);
      expect(timeline.totalDistanceKm, greaterThan(5.5));
      expect(timeline.entries, hasLength(5));

      expect(timeline.entries[0], isA<TrackStayEntry>());
      final trip1 = (timeline.entries[1] as TrackTripEntry).trip;
      expect(trip1.mode, TrackTravelMode.driving);
      expect(trip1.path.length, greaterThanOrEqualTo(2));

      expect(timeline.entries[2], isA<TrackStayEntry>());
      final stay2 = (timeline.entries[2] as TrackStayEntry).stay;
      expect(stay2.duration, greaterThanOrEqualTo(const Duration(hours: 3)));
      expect(
        stay2.duration,
        lessThanOrEqualTo(const Duration(hours: 3, minutes: 5)),
      );

      final trip2 = (timeline.entries[3] as TrackTripEntry).trip;
      expect(trip2.mode, TrackTravelMode.walking);

      expect(timeline.entries[4], isA<TrackStayEntry>());
    });

    test('recording gap between distant points does not fabricate a trip', () {
      final builder = TrackTimelineBuilder();
      final t0 = DateTime.utc(2026, 10, 16).millisecondsSinceEpoch ~/ 1000;
      // Morning ping in Taipei.
      builder.add(t0, 250330, 1215654);
      // 4 hours later in Taichung (~130 km away) — past the 2h gap limit.
      builder.add(t0 + 4 * 3600, 241477, 1206736);

      final timeline = builder.build();
      expect(timeline.tripCount, 0);
      expect(timeline.stayCount, 2);
      expect(timeline.totalDistanceKm, 0);
    });

    test('single fix is preserved as one stay so timeline is not empty', () {
      final builder = TrackTimelineBuilder();
      final t0 = DateTime.utc(2026, 10, 16).millisecondsSinceEpoch ~/ 1000;
      builder.add(t0, 250330, 1215654);

      final timeline = builder.build();
      expect(timeline.stayCount, 1);
      expect(timeline.tripCount, 0);
      expect(timeline.entries.single, isA<TrackStayEntry>());
    });

    test('caps entries to maxEntries while keeping full window totals', () {
      final builder = TrackTimelineBuilder(maxEntries: 4);
      final t0 = DateTime.utc(2026, 10, 16).millisecondsSinceEpoch ~/ 1000;
      // Six isolated pings separated by 3 hours each → 6 stays.
      for (var i = 0; i < 6; i++) {
        builder.add(t0 + i * 3 * 3600, 250000 + i * 100, 1215000);
      }
      final timeline = builder.build();
      expect(timeline.stayCount, 6);
      expect(timeline.entries, hasLength(4));
    });
  });

  group('TrackTimeline.readWithDigest', () {
    test('respects upper bound `to` when reading a single past day', () async {
      final dir = Directory.systemTemp.createTempSync('track_timeline_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/location_track.db';
      final day1Start = DateTime.utc(2026, 10, 14, 16); // Oct 15 00:00 Taipei
      final day2Start = DateTime.utc(2026, 10, 15, 16); // Oct 16 00:00 Taipei
      writeTrackFixture(path, [
        (day1Start.millisecondsSinceEpoch ~/ 1000 + 3600, 25.0330, 121.5654),
        (day1Start.millisecondsSinceEpoch ~/ 1000 + 5400, 25.0330, 121.5654),
        (day2Start.millisecondsSinceEpoch ~/ 1000 + 3600, 24.1477, 120.6736),
      ]);

      final track = LocationTrack.at(path)!;
      addTearDown(track.close);
      final result = await TrackTimeline.readWithDigest(
        track,
        day1Start,
        to: day2Start,
      );
      expect(result.digest.fixes, 2);
      expect(result.timeline.stayCount, 1);
      expect(result.timeline.stays.single.latitude, closeTo(25.0330, 1e-4));
    });
  });
}
