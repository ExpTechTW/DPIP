import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:flutter_test/flutter_test.dart';

/// A full 60-sample rain array (the wire contract), with the first few entries
/// set to [leading] so a decode can be inspected.
List<dynamic> _rain60(List<int> leading) {
  final rain = List<int>.filled(60, 0);
  for (var i = 0; i < leading.length; i++) {
    rain[i] = leading[i];
  }
  return rain;
}

/// A trend whose first [n] minutes carry [values] then the rest of the hour is
/// dry — controls both the peak and where the rain stops.
RainHourTrend _trend(List<double> values) => RainHourTrend(
  startSecond: 0,
  mm: [...values, ...List<double>.filled(60 - values.length, 0)],
);

void main() {
  test('future rain aligns countdown and peak with visible minute buckets', () {
    final trend = _trend([20]);
    expect(trend.summaryAt(-2)!.stopInMinutes, 3);
    expect(trend.summaryAt(-60), isNull);
    final tail = _trend([...List<double>.filled(59, 0), 20]);
    expect(tail.summaryAt(-2)!.grade, RainHourTrendGrade.none);
  });

  test('out-of-range rain seconds cannot enter the display cache', () {
    for (final start in [1795737600000, 9000000000000]) {
      expect(
        () => RainHourTrend.decode({
          'series': [
            {'start': start, 'rain': _rain60([])},
          ],
        }),
        throwsFormatException,
      );
    }
  });

  test(
    'a warm minute drops past peaks and counts down from the visible bars',
    () {
      final trend = _trend([20, 8, 8]);
      expect(trend.summaryAt(0)!.grade, RainHourTrendGrade.heavy);
      expect(trend.summaryAt(1)!.grade, RainHourTrendGrade.light);
      expect(trend.summaryAt(1)!.stopInMinutes, 2);
      expect(trend.summaryAt(2)!.stopInMinutes, 1);
      expect(trend.summaryAt(3)!.grade, RainHourTrendGrade.none);
      expect(trend.summaryAt(59)!.grade, RainHourTrendGrade.none);
      expect(trend.summaryAt(60), isNull);
      expect(trend.summaryAt(61), isNull);
      expect(trend.summary.stopInMinutes, 3);
      expect(trend.startSecond, 0);
    },
  );

  test('decode reads the first non-empty rainforecast series', () {
    final trend = RainHourTrend.decode({
      'rainfallWarnings-rkai': [
        {
          'start': 1786362600,
          'rain': _rain60(const [6, 5, 4]),
        },
      ],
      'rainfallWarnings-other': [
        {'start': 1, 'rain': <dynamic>[]},
      ],
    });

    expect(trend.startSecond, 1786362600);
    expect(trend.mm, hasLength(60));
    expect(trend.mm.sublist(0, 3), [6.0, 5.0, 4.0]);
    expect(trend.mm.sublist(3), everyElement(0.0));
  });

  test('decode returns a dry trend for an empty response', () {
    final trend = RainHourTrend.decode(const {});

    expect(trend.isDry, isTrue);
    expect(trend.mm, hasLength(60));
    expect(trend.mm, everyElement(0.0));
  });

  test('decode returns a dry trend for an all-empty series (the API "[]")', () {
    final trend = RainHourTrend.decode({'rainfallWarnings-rkai': <dynamic>[]});

    expect(trend.isDry, isTrue);
  });

  test('dry factory is minute-aligned and reads as no rain', () {
    final trend = RainHourTrend.dry(
      startUtc: DateTime.utc(2026, 8, 11, 2, 34, 59),
    );

    expect(trend.startSecond % 60, 0);
    expect(trend.isDry, isTrue);
    expect(trend.summary.grade, RainHourTrendGrade.none);
  });

  test('decode skips empty series before the real one', () {
    final trend = RainHourTrend.decode({
      'empty': <dynamic>[],
      'real': [
        {
          'start': 10,
          'rain': _rain60(const [1]),
        },
      ],
    });

    expect(trend.startSecond, 10);
  });

  test('decode rejects a non-numeric start', () {
    expect(
      () => RainHourTrend.decode({
        's': [
          {
            'start': 'now',
            'rain': _rain60(const [1]),
          },
        ],
      }),
      throwsFormatException,
    );
  });

  test('decode rejects a wrong sample count', () {
    expect(
      () => RainHourTrend.decode(const {
        's': [
          {
            'start': 10,
            'rain': [1, 2],
          },
        ],
      }),
      throwsFormatException,
    );
  });

  test('decode rejects a malformed series entry', () {
    expect(
      () => RainHourTrend.decode(const {
        's': [42],
      }),
      throwsFormatException,
    );
  });

  group('summary', () {
    test('all-dry hour is none', () {
      final s = _trend(List.filled(60, 0)).summary;
      expect(s.grade, RainHourTrendGrade.none);
      expect(s.sustained, isFalse);
      expect(s.stopInMinutes, isNull);
    });

    test('peak below 5 mm is scattered', () {
      final s = _trend([0, 4.9, 0, 0, 0, 2.5]).summary;
      expect(s.grade, RainHourTrendGrade.scattered);
    });

    test('peak exactly 5 mm is light', () {
      final s = _trend([5]).summary;
      expect(s.grade, RainHourTrendGrade.light);
    });

    test('light rain that stops mid-hour reports the stop minute', () {
      // Rain through minute 20, dry after — stop is the minute after the last
      // wet sample.
      final s = _trend([for (var i = 0; i < 21; i++) 6.0]).summary;
      expect(s.grade, RainHourTrendGrade.light);
      expect(s.sustained, isFalse);
      expect(s.stopInMinutes, 21);
    });

    test('light rain still falling late in the hour is sustained', () {
      final values = List<double>.filled(51, 6.0); // wet through minute 50
      final s = _trend(values).summary;
      expect(s.grade, RainHourTrendGrade.light);
      expect(s.sustained, isTrue);
      expect(s.stopInMinutes, isNull);
    });

    test('peak at the light threshold (15 mm) is heavy', () {
      final s = _trend([15]).summary;
      expect(s.grade, RainHourTrendGrade.heavy);
    });

    test('heavy rain stopping mid-hour reports the stop minute', () {
      final s = _trend([for (var i = 0; i < 10; i++) 40.0]).summary;
      expect(s.grade, RainHourTrendGrade.heavy);
      expect(s.sustained, isFalse);
      expect(s.stopInMinutes, 10);
    });

    test('heavy rain continuing through the hour is sustained', () {
      final s = _trend(List.filled(60, 40.0)).summary;
      expect(s.grade, RainHourTrendGrade.heavy);
      expect(s.sustained, isTrue);
      expect(s.stopInMinutes, isNull);
    });
  });

  test('a dry hour and the placeholder are a full sixty minutes', () {
    final dry = RainHourTrend.dry(startUtc: DateTime.utc(2026, 1, 1, 0, 0, 30));
    expect(dry.startSecond % 60, 0);
    expect(dry.mm, everyElement(0));
    expect(dry.isDry, isTrue);

    final shaped = RainHourTrend.placeholder(startSecond: 120);
    expect(shaped.startSecond, 120);
    expect(shaped.mm, hasLength(60));
    expect(shaped.mm[28], greaterThan(shaped.mm[0]));

    expect(RainHourTrend.dry().mm, hasLength(60));
    expect(RainHourTrend.placeholder().mm, hasLength(60));
  });
}
