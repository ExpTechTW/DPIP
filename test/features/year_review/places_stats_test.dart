/// The places card's arithmetic: dwell per cell, then townships.
///
/// Two rules decide everything and neither is visible on the card: the time
/// between two fixes belongs to where the device was *before* the gap (and is
/// capped, so a phone in a drawer is not a week in one township), and only the
/// small hours count as having slept somewhere. A wrong cap or a reversed
/// attribution would still draw a plausible-looking map.
library;

import 'package:dpip/features/year_review/domain/places_stats.dart';
import 'package:dpip/features/year_review/domain/track_stats.dart';
import 'package:flutter_test/flutter_test.dart';

/// The cell a coordinate falls in, in the accumulator's units.
int _cell(double lat, double lng) =>
    TrackStatsAccumulator.cellKey((lat * 10000).round(), (lng * 10000).round());

/// A township lookup driven by an explicit cell → code table.
String? Function(double, double) _lookup(Map<int, String> byCell) =>
    (lat, lng) {
      for (final entry in byCell.entries) {
        final (cellLat, cellLng) = TrackStatsAccumulator.cellCentre(entry.key);
        if (cellLat == lat && cellLng == lng) return entry.value;
      }
      return null;
    };

/// Names derived from the code, so the county count is checkable at a glance.
PlaceTown? _town(String code) =>
    (code: code, cityName: 'county-${code[0]}', townName: 'town-$code');

/// Seconds at a Taipei hour, in the Unix seconds the track stores.
int _taipei(int year, int month, int day, int hour) =>
    DateTime.utc(year, month, day, hour).millisecondsSinceEpoch ~/ 1000 -
    8 * 3600;

void main() {
  test('a cell centre is within half a cell of every point in it', () {
    // The key rounds, so the centre is the index itself. A centre shifted by
    // half a cell resolved border fixes to the neighbouring township.
    for (final (latE4, lngE4) in [
      (250330, 1215650), // just under a rounding boundary
      (250349, 1215649),
      (250351, 1215651), // just over it
      (226270, 1203010),
    ]) {
      final (lat, lng) = TrackStatsAccumulator.cellCentre(
        TrackStatsAccumulator.cellKey(latE4, lngE4),
      );
      expect((lat - latE4 / 1e4).abs(), lessThanOrEqualTo(0.005 + 1e-9));
      expect((lng - lngE4 / 1e4).abs(), lessThanOrEqualTo(0.005 + 1e-9));
    }
  });

  group('TrackStatsAccumulator dwell', () {
    test('the gap is credited to the cell the device was already in', () {
      final accumulator = TrackStatsAccumulator()
        ..add(_taipei(2026, 3, 2, 12), 250050, 1210050)
        ..add(_taipei(2026, 3, 2, 13), 250050, 1211050);

      final first = _cell(25.005, 121.005);
      final second = _cell(25.005, 121.105);
      expect(accumulator.dwellByCell[first], 3600);
      expect(
        accumulator.dwellByCell[second],
        isNull,
        reason: 'nothing has been spent in the new cell yet',
      );
    });

    test('a gap over six hours is capped, not banked', () {
      final accumulator = TrackStatsAccumulator()
        ..add(_taipei(2026, 3, 2, 8), 250050, 1210050)
        ..add(_taipei(2026, 3, 2, 20), 250050, 1211050);

      expect(
        accumulator.dwellByCell[_cell(25.005, 121.005)],
        TrackStatsAccumulator.maxGapSeconds,
      );
    });

    test('only the small hours count as night', () {
      final night = TrackStatsAccumulator()
        // 02:00 → 02:30 Taipei.
        ..add(_taipei(2026, 3, 2, 2), 250050, 1210050)
        ..add(_taipei(2026, 3, 2, 2) + 1800, 250050, 1211050);

      expect(night.dwellByCell[_cell(25.005, 121.005)], 1800);
      expect(night.nightByCell[_cell(25.005, 121.005)], 1800);

      // The same gap at noon is dwell, and not night.
      final day = TrackStatsAccumulator()
        ..add(_taipei(2026, 3, 2, 12), 250050, 1210050)
        ..add(_taipei(2026, 3, 2, 12) + 1800, 250050, 1211050);

      expect(day.dwellByCell[_cell(25.005, 121.005)], 1800);
      expect(day.nightByCell, isEmpty);
    });
  });

  group('aggregatePlaces', () {
    test('nothing recorded is no summary', () {
      expect(
        aggregatePlaces(
          dwellByCell: const {},
          nightByCell: const {},
          codeAt: (_, _) => 'A',
          townOf: _town,
        ),
        isNull,
      );
    });

    test('the five longest stays come first, and the rest are counted', () {
      final dwell = {
        _cell(25.0, 121.0): 6000,
        _cell(24.0, 121.0): 5400,
        _cell(23.0, 121.0): 4800,
        _cell(22.5, 121.0): 4200,
        _cell(22.0, 121.0): 3600,
        _cell(21.9, 121.0): 3000,
      };
      // Six townships in five counties: C1 and C2 share a county, and no town
      // has enough time to be dropped from the count.
      final codes = {
        _cell(25.0, 121.0): 'A1',
        _cell(24.0, 121.0): 'B1',
        _cell(23.0, 121.0): 'C1',
        _cell(22.5, 121.0): 'C2',
        _cell(22.0, 121.0): 'D1',
        _cell(21.9, 121.0): 'E1',
      };

      final summary = aggregatePlaces(
        dwellByCell: dwell,
        nightByCell: const {},
        codeAt: _lookup(codes),
        townOf: _town,
      )!;

      expect(summary.top, hasLength(5));
      expect(summary.top.map((stay) => stay.townCode), [
        'A1',
        'B1',
        'C1',
        'C2',
        'D1',
      ], reason: 'E1 is the sixth township and does not fit');
      expect(summary.top.first.hours, closeTo(6000 / 3600, 0.001));
      expect(summary.townCount, 6);
      expect(summary.visitedTownCodes, hasLength(6));
      expect(
        summary.countyCount,
        5,
        reason: 'C1 and C2 are two townships of one county',
      );
    });

    test('a tie is broken by code, so the order is stable', () {
      final dwell = {_cell(25.0, 121.0): 3600, _cell(24.0, 121.0): 3600};
      final codes = {_cell(25.0, 121.0): 'B', _cell(24.0, 121.0): 'A'};

      final summary = aggregatePlaces(
        dwellByCell: dwell,
        nightByCell: const {},
        codeAt: _lookup(codes),
        townOf: _town,
      )!;
      expect(summary.top.map((stay) => stay.townCode), ['A', 'B']);
    });

    test('a cell at sea, or a code this build cannot name, is dropped', () {
      final dwell = {
        _cell(25.0, 121.0): 3600,
        _cell(25.0, 121.5): 7200, // no code
        _cell(24.0, 121.0): 1800, // code the directory does not know
      };
      final codes = {_cell(25.0, 121.0): 'A', _cell(24.0, 121.0): 'Z'};

      final summary = aggregatePlaces(
        dwellByCell: dwell,
        nightByCell: const {},
        codeAt: _lookup(codes),
        townOf: (code) => code == 'Z' ? null : _town(code),
      )!;
      expect(summary.townCount, 1);
      expect(summary.top.single.townCode, 'A');
      expect(summary.top.single.hours, 1);
    });

    test('the most nights names a township, and none names nothing', () {
      final dwell = {_cell(25.0, 121.0): 7200, _cell(24.0, 121.0): 3600};
      final night = {_cell(25.0, 121.0): 600, _cell(24.0, 121.0): 3600};
      final codes = {_cell(25.0, 121.0): 'A', _cell(24.0, 121.0): 'B'};

      final summary = aggregatePlaces(
        dwellByCell: dwell,
        nightByCell: night,
        codeAt: _lookup(codes),
        townOf: _town,
      )!;
      expect(
        summary.overnightTown,
        'county-B town-B',
        reason: 'the night went to B even though more time went to A',
      );

      final noNights = aggregatePlaces(
        dwellByCell: dwell,
        nightByCell: const {},
        codeAt: _lookup(codes),
        townOf: _town,
      )!;
      expect(noNights.overnightTown, isNull);
    });
  });
}
