/// How much a trace stands out from its own quiet.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:seedlink/seedlink.dart';

const _rate = 20.0;
final _start = DateTime.utc(2026, 12, 25, 12);

/// A trace and its activity, fed in seconds from [_start] on.
final class _Fed {
  final trace = TraceWindow(span: const Duration(minutes: 5));
  late final activity = TraceActivity(trace);
  double _at = 0;

  /// [seconds] of a 2 Hz wave this high, or of nothing when null.
  void add(double seconds, double? amplitude) {
    for (var end = _at + seconds; _at < end; _at++) {
      if (amplitude == null) continue;
      trace.add(
        _start.add(Duration(seconds: _at.round())),
        _rate,
        Float64List.fromList([
          for (var i = 0; i < _rate; i++)
            7 + amplitude * math.sin(2 * math.pi * 2 * (_at + i / _rate)),
        ]),
      );
      activity.update();
    }
  }

  double? get excess => activity.excess;
}

void main() {
  test('is unknown without data', () {
    final fed = _Fed();
    expect(fed.excess, isNull);
    fed.activity.update();
    expect(fed.excess, isNull);
    fed.add(1, 1);
    expect(fed.excess, isNull, reason: 'not a whole block yet');
    fed.add(1, 1);
    expect(fed.excess, closeTo(0, 1e-9));
  });

  test('is how far a shake is above the quiet, whatever the quiet is', () {
    for (final quiet in [0.01, 1.0, 100.0]) {
      final fed = _Fed()..add(120, quiet);
      expect(fed.excess, closeTo(0, 1e-6));
      fed.add(2, quiet * 100);
      expect(fed.excess, closeTo(40, 1e-6), reason: 'at once');
    }
  });

  test('stays for a minute after the shake', () {
    final fed = _Fed()
      ..add(120, 1)
      ..add(2, 10)
      ..add(58, 1);
    expect(fed.excess, closeTo(20, 1e-6));
    fed.add(2, 1);
    expect(fed.excess, closeTo(0, 1e-6));
  });

  test('a shake longer than the trace does not become the quiet', () {
    final fed = _Fed()
      ..add(120, 1)
      ..add(600, 1000);
    expect(fed.excess, greaterThan(25));
    // Nor does a quiet that comes back look like anything.
    fed.add(120, 1);
    expect(fed.excess, closeTo(0, 1e-6));
  });

  test('a gap is no motion and no quiet', () {
    final fed = _Fed()
      ..add(120, 1)
      ..add(30, null)
      ..add(10, 1);
    expect(fed.excess, closeTo(0, 1e-6));
    fed.add(4, 10);
    expect(fed.excess, closeTo(20, 1e-6));
  });

  test('a flat line measures nothing', () {
    final fed = _Fed()..add(120, 0);
    expect(fed.excess, isNull);
    fed.add(60, 1);
    expect(fed.excess, closeTo(0, 1e-6));
  });

  test('starts over with the trace', () {
    final fed = _Fed()
      ..add(120, 1)
      ..add(10, 100);
    expect(fed.excess, closeTo(40, 1e-6));
    fed.trace.clear();
    fed.activity.update();
    expect(fed.excess, isNull);
    fed.add(10, 100);
    expect(fed.excess, closeTo(0, 1e-6));
  });

  test('is the same however the samples arrive', () {
    final whole = TraceWindow(span: const Duration(minutes: 5));
    final random = math.Random(1);
    final samples = Float64List.fromList([
      for (var i = 0; i < 400 * _rate; i++)
        random.nextDouble() * (i > 380 * _rate ? 50 : 1),
    ]);
    whole.add(_start, _rate, samples);
    final once = TraceActivity(whole)..update();

    final pieces = TraceWindow(span: const Duration(minutes: 5));
    final often = TraceActivity(pieces);
    for (var i = 0; i < samples.length; i += 7) {
      pieces.add(
        _start.add(Duration(microseconds: (i * 1e6 / _rate).round())),
        _rate,
        Float64List.sublistView(samples, i, math.min(i + 7, samples.length)),
      );
      often.update();
    }
    expect(often.excess, closeTo(once.excess!, 1));
    expect(once.excess, inInclusiveRange(30, 40));
  });
}
