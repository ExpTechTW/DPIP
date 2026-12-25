import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:seedlink/seedlink.dart';

final _t0 = DateTime.utc(2026, 12, 25, 14);

DateTime _at(double seconds) =>
    _t0.add(Duration(microseconds: (seconds * 1e6).round()));

Float64List _run(int from, int count) =>
    Float64List.fromList([for (var i = 0; i < count; i++) (from + i) * 1.0]);

List<double> _held(TraceWindow w) => [
  for (var i = w.startIndex; i < w.endIndex; i++) w[i],
];

void main() {
  late TraceWindow w;
  setUp(() => w = TraceWindow(span: const Duration(seconds: 10)));

  test('starts empty', () {
    expect(w.isEmpty, isTrue);
    expect(w.newest, isNull);
    expect(w.sampleRate, 0);
  });

  test('contiguous chunks join, and time follows the index', () {
    w
      ..add(_at(0), 10, _run(0, 20))
      ..add(_at(2), 10, _run(20, 20));
    expect(_held(w), _run(0, 40));
    expect(w.timeAt(25), _at(2.5));
    expect(w.newest, _at(3.9));
    expect(w.generation, 1);
  });

  test('holds only the span, and indices do not move', () {
    for (var i = 0; i < 15; i++) {
      w.add(_at(i * 1.0), 10, _run(i * 10, 10));
    }
    expect((w.startIndex, w.endIndex), (50, 150));
    expect(w[50], 50);
    expect(w[149], 149);
    expect(() => w[49], throwsRangeError);
    expect(() => w[150], throwsRangeError);
  });

  test('a chunk longer than the span keeps its end', () {
    w.add(_at(0), 10, _run(0, 250));
    expect(_held(w), _run(150, 100));
  });

  test('a gap is NaN', () {
    w
      ..add(_at(0), 10, _run(0, 10))
      ..add(_at(2), 10, _run(20, 10));
    expect([for (var i = 10; i < 20; i++) w[i].isNaN], everyElement(isTrue));
    expect(w[9], 9);
    expect(w[20], 20);
  });

  test('one or two missing samples are bridged on a line', () {
    w
      ..add(_at(0), 10, _run(0, 10))
      ..add(_at(1.2), 10, _run(12, 10));
    expect(_held(w), _run(0, 22));
  });

  test('a clock wobble of less than half a sample changes nothing', () {
    w
      ..add(_at(0), 10, _run(0, 10))
      ..add(_at(1.04), 10, _run(10, 10))
      ..add(_at(1.96), 10, _run(20, 10));
    expect(_held(w), _run(0, 30));
  });

  test('a repeat changes nothing, nor does what is older than the window', () {
    w
      ..add(_at(0), 10, _run(0, 100))
      ..add(_at(10), 10, _run(100, 50))
      ..add(_at(4), 10, _run(900, 20))
      ..add(_at(14), 10, _run(140, 15));
    expect(_held(w), _run(55, 100));
    w.add(_at(0), 10, _run(0, 10));
    expect(_held(w), _run(55, 100));
    expect(w.generation, 1);
  });

  test('a gap longer than half the window leaves only its own NaN', () {
    w
      ..add(_at(0), 10, _run(0, 100))
      ..add(_at(17), 10, _run(170, 10));
    expect((w.startIndex, w.endIndex), (80, 180));
    expect(w[99], 99);
    expect(w[100].isNaN, isTrue);
    expect(w[169].isNaN, isTrue);
    expect(w[170], 170);
  });

  test('another rate, a far jump and clear start over', () {
    w.add(_at(0), 10, _run(0, 10));
    w.add(_at(1), 20, _run(0, 10));
    expect((w.generation, w.sampleRate, w.endIndex), (2, 20, 10));
    w.add(_at(100), 20, _run(0, 5));
    expect((w.generation, w.endIndex, w.newest), (3, 5, _at(100.2)));
    w.add(_at(0), 20, _run(0, 5));
    expect((w.generation, w.newest), (4, _at(0.2)));
    w.clear();
    expect((w.generation, w.isEmpty, w.sampleRate), (5, true, 0));
  });

  test('empty chunks and impossible rates are ignored', () {
    w
      ..add(_at(0), 10, Float64List(0))
      ..add(_at(0), 0, _run(0, 5))
      ..add(_at(0), double.nan, _run(0, 5));
    expect(w.isEmpty, isTrue);
  });

  test('what is not a number is a gap', () {
    w.add(_at(0), 10, Float64List.fromList([1, double.nan, 3]));
    w.add(_at(.3), 10, Float64List.fromList([double.infinity, 5]));
    expect(_held(w).map((v) => v.isNaN), [false, true, false, true, false]);
  });

  group('with a band', () {
    const band = (low: 1.0, high: 10.0);
    const rate = 50.0;

    /// A 5 Hz tone on an offset, [count] samples from [from] on.
    Float64List tone(int from, int count) => Float64List.fromList([
      for (var i = from; i < from + count; i++)
        1000 + math.sin(2 * math.pi * 5 * i / rate),
    ]);
    setUp(() => w = TraceWindow(span: const Duration(seconds: 10), band: band));

    test('holds the filtered samples, however they are cut up', () {
      final whole = TraceWindow(span: w.span, band: band)
        ..add(_at(0), rate, tone(0, 400));
      // The third repeats a second and the last bridges two samples: neither
      // may show in what comes after.
      for (final (from, count) in [(0, 7), (7, 193), (150, 100), (250, 150)]) {
        w.add(_at(from / rate), rate, tone(from, count));
      }
      expect(_held(w), _held(whole));
      // Thirty whole cycles, once the filter has settled.
      var power = 0.0;
      for (var i = 100; i < 400; i++) {
        power += w[i] * w[i];
      }
      expect(
        math.sqrt(2 * power / 300),
        closeTo(1, 0.01),
        reason: 'the tone stays, the offset goes',
      );
    });

    test('starts afresh behind a gap', () {
      w
        ..add(_at(0), rate, tone(0, 100))
        ..add(_at(4), rate, Float64List(100)..fillRange(0, 100, -5e5));
      expect(w[199], isNaN);
      for (var i = 200; i < 300; i++) {
        expect(w[i], closeTo(0, 1e-6));
      }
    });

    test('recovers from what is not a number', () {
      w
        ..add(_at(0), rate, Float64List.fromList([1, double.nan]))
        ..add(_at(.04), rate, tone(2, 200));
      expect(w[1], isNaN);
      expect(_held(w).skip(2), everyElement(isNot(isNaN)));
    });

    test('is made for the new rate when that changes', () {
      w
        ..add(_at(0), rate, tone(0, 100))
        ..add(_at(2), 20, Float64List(100)..fillRange(0, 100, 7));
      expect(_held(w), everyElement(closeTo(0, 1e-9)));
    });
  });

  test('copyInto pads what is not held and says so', () {
    w.add(_at(0), 10, _run(0, 10));
    final out = Float64List(4);
    expect(w.copyInto(out, 3), isTrue);
    expect(out, _run(3, 4));
    expect(w.copyInto(out, 8), isFalse);
    expect(out.sublist(0, 2), [8, 9]);
    expect(out[2].isNaN && out[3].isNaN, isTrue);
  });
}
