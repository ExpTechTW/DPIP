import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:seedlink/seedlink.dart';

final _t0 = DateTime.utc(2026, 12, 25, 14);

DateTime _at(double seconds) =>
    _t0.add(Duration(microseconds: (seconds * 1e6).round()));

Float64List _samples(int count, double Function(int i) value) =>
    Float64List.fromList([for (var i = 0; i < count; i++) value(i)]);

void main() {
  const span = Duration(seconds: 10);

  test('each column has the extremes of its own samples', () {
    // Ten samples and one second to a column.
    final trace = TraceWindow(span: span)
      ..add(_at(0), 10, _samples(100, (i) => i.isEven ? i * 1.0 : -i * 1.0));
    final envelope = TraceEnvelope(10)
      ..update(trace, end: _at(9.9), span: span);
    for (var c = 0; c < 10; c++) {
      expect(envelope.high[c], c * 10 + 8, reason: 'high $c');
      expect(envelope.low[c], -(c * 10 + 9), reason: 'low $c');
    }
  });

  test('the last column is the one the end falls in', () {
    final trace = TraceWindow(span: span)
      ..add(_at(0), 10, _samples(100, (i) => i * 1.0));
    final envelope = TraceEnvelope(10);
    // Still the cell of second 9, at its very start.
    envelope.update(trace, end: _at(9), span: span);
    expect((envelope.low[9], envelope.high[9]), (90, 99));
    envelope.update(trace, end: _at(10), span: span);
    expect((envelope.low[8], envelope.high[8]), (90, 99));
    expect(envelope.low[9], isNaN);
    expect(envelope.high[9], isNaN);
  });

  test('columns move but do not change while the plot scrolls', () {
    // A rate and a width that share no factor, at a time off every grid.
    const rate = 18.7;
    const columns = 37;
    final random = math.Random(1);
    final trace = TraceWindow(span: const Duration(seconds: 60))
      ..add(_at(0.123457), rate, _samples(900, (_) => random.nextDouble()));
    final cell = span.inMicroseconds / columns;
    // Inside a cell, so that rounding does not decide which one.
    final end = _at(20.1);
    final before = TraceEnvelope(columns)..update(trace, end: end, span: span);
    for (var moved = 1; moved < columns; moved++) {
      final after = TraceEnvelope(columns)
        ..update(
          trace,
          end: end.add(Duration(microseconds: (moved * cell).round())),
          span: span,
        );
      expect(after.low.sublist(0, columns - moved), before.low.sublist(moved));
      expect(
        after.high.sublist(0, columns - moved),
        before.high.sublist(moved),
      );
    }
  });

  test('a gap is empty columns and does not count', () {
    final trace = TraceWindow(span: span)
      ..add(_at(0), 10, _samples(30, (_) => 1))
      ..add(_at(7), 10, _samples(30, (_) => 3));
    final envelope = TraceEnvelope(10)
      ..update(trace, end: _at(9.9), span: span);
    expect(
      [for (var c = 0; c < 10; c++) envelope.low[c].isNaN],
      [for (var c = 0; c < 10; c++) c >= 3 && c < 7],
    );
    expect(envelope.mean, 2);
    expect(envelope.peak, 1);
  });

  test('mean and peak are of what is in view', () {
    final trace = TraceWindow(span: const Duration(seconds: 30))
      ..add(_at(0), 10, _samples(100, (_) => 1e6))
      ..add(_at(10), 10, _samples(100, (i) => i == 50 ? 110 : 10));
    final envelope = TraceEnvelope(20)
      ..update(trace, end: _at(19.9), span: span);
    expect(envelope.mean, closeTo(11, 1e-9));
    expect(envelope.peak, closeTo(99, 1e-9));
  });

  test('without samples everything is empty, also after a full one', () {
    final trace = TraceWindow(span: span)
      ..add(_at(0), 10, _samples(100, (i) => i * 1.0));
    final envelope = TraceEnvelope(10)
      ..update(trace, end: _at(9.9), span: span);
    expect(envelope.peak, greaterThan(0));
    void expectEmpty() {
      expect(envelope.low, everyElement(isNaN));
      expect(envelope.high, everyElement(isNaN));
      expect((envelope.mean, envelope.peak), (0, 0));
    }

    envelope.update(trace, end: _at(60), span: span);
    expectEmpty();
    trace.clear();
    envelope.update(trace, end: _at(9.9), span: span);
    expectEmpty();
  });
}
