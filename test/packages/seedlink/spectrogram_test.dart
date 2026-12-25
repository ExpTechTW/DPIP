import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:seedlink/seedlink.dart';

const _rate = 50.0;
const _span = Duration(seconds: 60);
final _t0 = DateTime.utc(2026, 12, 25, 14);

DateTime _at(int index) =>
    _t0.add(Duration(microseconds: (index * 1e6 / _rate).round()));

Float64List _noise(int count, {int seed = 1}) {
  final random = math.Random(seed);
  return Float64List.fromList([
    for (var i = 0; i < count; i++) random.nextDouble() * 2 - 1,
  ]);
}

Float64List _sine(int count, double hertz, {double offset = 0}) =>
    Float64List.fromList([
      for (var i = 0; i < count; i++)
        offset + math.sin(2 * math.pi * hertz * i / _rate),
    ]);

Float32List _column(Spectrogram s, int column) {
  final out = Float32List(s.bins);
  s.copyColumn(column, out);
  return out;
}

/// The density of [column] added up over frequency.
double _integral(Spectrogram s, int column) {
  var sum = 0.0;
  for (final level in _column(s, column)) {
    sum += math.pow(10, level / 10) * s.frequencyOf(1);
  }
  return sum;
}

void main() {
  late TraceWindow trace;
  late Spectrogram spectrogram;
  setUp(() {
    trace = TraceWindow(span: _span);
    spectrogram = Spectrogram(trace);
  });

  test('bins run from 0 Hz to Nyquist', () {
    trace.add(_at(0), _rate, _noise(10));
    spectrogram.update();
    expect(spectrogram.bins, 129);
    expect(spectrogram.frequencyOf(0), 0);
    expect(spectrogram.frequencyOf(128), 25);
  });

  test('a spectrum takes in about five seconds at any rate', () {
    for (final (rate, length) in [
      (20.0, 128),
      (40.0, 256),
      (50.0, 256),
      (100.0, 512),
    ]) {
      trace.add(_at(0), rate, _noise(3000));
      spectrogram.update();
      expect(spectrogram.windowLength, length);
      expect(spectrogram.hop, length ~/ 4);
      expect(spectrogram.frequencyOf(spectrogram.bins - 1), rate / 2);
      // Held is the last minute, or all of it.
      final held = trace.endIndex - trace.startIndex;
      expect(
        spectrogram.endColumn - spectrogram.startColumn,
        closeTo((held - length) / (length / 4), 1),
      );
    }
  });

  test('a sine peaks in its bin, and the density adds up to its variance', () {
    // Bin 32 exactly; the offset must not show.
    trace.add(_at(0), _rate, _sine(256, 6.25, offset: 1000));
    spectrogram.update();
    final column = _column(spectrogram, 0);
    final peak = column.reduce(math.max);
    expect(column.indexOf(peak), 32);
    // A²/2 over Hann's equivalent noise bandwidth of 1.5 bins.
    final expected = 0.5 / (1.5 * _rate / 256);
    expect(peak, closeTo(10 * math.log(expected) / math.ln10, 1e-4));
    expect(column[0], lessThan(peak - 100));
    expect(_integral(spectrogram, 0), closeTo(0.5, 1e-6));
  });

  test('the density of noise adds up to its variance', () {
    trace.add(_at(0), _rate, _noise(3000));
    spectrogram.update();
    var sum = 0.0;
    for (var c = 0; c < spectrogram.endColumn; c++) {
      sum += _integral(spectrogram, c);
    }
    // 1/3 is the variance of a uniform distribution over -1 to 1.
    expect(sum / spectrogram.endColumn, closeTo(1 / 3, 0.02));
  });

  test('silence is finite', () {
    trace.add(_at(0), _rate, Float64List(256)..fillRange(0, 256, 5));
    spectrogram.update();
    expect(_column(spectrogram, 0), everyElement(Spectrogram.silence));
  });

  test('columns appear as they fill and go as the trace drops them', () {
    expect(spectrogram.update(), isFalse);
    trace.add(_at(0), _rate, _noise(255));
    expect(spectrogram.update(), isFalse);
    expect((spectrogram.startColumn, spectrogram.endColumn), (0, 0));
    trace.add(_at(255), _rate, _noise(1));
    expect(spectrogram.update(), isTrue);
    expect((spectrogram.startColumn, spectrogram.endColumn), (0, 1));
    expect(spectrogram.update(), isFalse);
    expect(spectrogram.timeOf(0), _at(128));

    trace.add(_at(256), _rate, _noise(4000));
    expect(spectrogram.update(), isTrue);
    // Samples 1256 to 4255 are held.
    expect((spectrogram.startColumn, spectrogram.endColumn), (20, 63));
    expect(() => _column(spectrogram, 19), throwsRangeError);
    expect(() => _column(spectrogram, 63), throwsRangeError);
    expect(spectrogram.timeOf(20), _at(20 * 64 + 128));
  });

  test('column by column gives what all at once gives, bit for bit', () {
    final samples = _noise(9000);
    var at = 0;
    for (final size in [1, 300, 17, 64, 1000, 5, 2500, 200, 113, 4800]) {
      // The five are lost, for a gap.
      if (size != 5) {
        trace.add(
          _at(at),
          _rate,
          Float64List.sublistView(samples, at, at + size),
        );
      }
      spectrogram.update();
      at += size;
    }
    expect(at, 9000);
    final whole = Spectrogram(trace)..update();
    expect(spectrogram.startColumn, whole.startColumn);
    expect(spectrogram.endColumn, whole.endColumn);
    for (var c = whole.startColumn; c < whole.endColumn; c++) {
      expect(
        _column(spectrogram, c).buffer.asUint32List(),
        _column(whole, c).buffer.asUint32List(),
        reason: 'column $c',
      );
    }
  });

  test('only a column with a gap in it is NaN', () {
    trace
      ..add(_at(0), _rate, _noise(600))
      ..add(_at(610), _rate, _noise(600));
    spectrogram.update();
    for (var c = 0; c < spectrogram.endColumn; c++) {
      final broken = c * 64 < 610 && c * 64 + 256 > 600;
      expect(
        _column(spectrogram, c),
        everyElement(broken ? isNaN : isNot(isNaN)),
        reason: 'column $c',
      );
    }
  });

  test('starts over with the trace', () {
    trace.add(_at(0), _rate, _noise(1000));
    spectrogram.update();
    trace.clear();
    expect(spectrogram.update(), isTrue);
    expect((spectrogram.startColumn, spectrogram.endColumn), (0, 0));

    // Another trace has other columns, and at another rate other bins.
    trace.add(_at(0), _rate, _noise(1000));
    spectrogram.update();
    final old = _column(spectrogram, 0);
    trace.add(_at(0), 100, _noise(1000, seed: 2));
    expect(spectrogram.update(), isTrue);
    expect(_column(spectrogram, 0), isNot(old));
    expect(spectrogram.frequencyOf(256), 50);
  });
}
