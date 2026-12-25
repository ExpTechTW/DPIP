import 'dart:math' as math;
import 'dart:typed_data';

import 'package:seedlink/src/dsp/fft.dart';
import 'package:seedlink/src/trace/trace_window.dart';

/// Power spectral density over time of a [TraceWindow], kept up to date one
/// column at a time.
///
/// Column `c` is the spectrum of the [windowLength] samples from absolute index
/// `c * hop` on, demeaned and Hann-weighted. Column numbers are absolute, like
/// the trace's indices.
final class Spectrogram {
  Spectrogram(this.trace, {this.window = const Duration(seconds: 5)});

  /// What a bin without any power reads, where the logarithm has no value.
  static const silence = -300.0;

  final TraceWindow trace;

  /// How much time a spectrum takes in, at least: what it has to grow by to
  /// come to a power of two, it does. In time and not in samples, so that a
  /// slow channel's picture is as sharp along the time axis as a fast one's.
  final Duration window;

  late RealFft _fft;
  Float64List _weights = Float64List(0);
  Float64List _samples = Float64List(0);
  double _weightPower = 0;

  /// A ring of [_capacity] columns; column `c` is at `c % _capacity`.
  Float32List _ring = Float32List(0);
  int _start = 0;
  int _end = 0;
  int _generation = 0;

  int get _capacity => _ring.length ~/ bins;

  /// Samples per spectrum; a power of two. 0 before [update] has seen a sample,
  /// and like all that follows from it, only good until the trace starts over.
  int get windowLength => _weights.length;

  /// Samples between one column and the next.
  int get hop => windowLength ~/ 4;

  /// Frequencies per column, 0 Hz to Nyquist: `windowLength / 2 + 1`.
  int get bins => windowLength ~/ 2 + 1;

  /// Bin [bin]'s frequency in hertz at the trace's current rate.
  double frequencyOf(int bin) => bin * trace.sampleRate / windowLength;

  /// The oldest column held.
  int get startColumn => _start;

  /// One past the newest column held.
  int get endColumn => _end;

  /// Copies column [column] into [out] ([bins] long): 10·log10 of the one-sided
  /// density in unit²/Hz, unit being the trace's. NaN throughout for a column
  /// with a gap in it.
  void copyColumn(int column, Float32List out) {
    RangeError.checkValueInInterval(column, _start, _end - 1, 'column');
    out.setRange(0, bins, _ring, column % _capacity * bins);
  }

  /// The middle of [column] in time.
  DateTime timeOf(int column) => trace.timeAt(column * hop + windowLength ~/ 2);

  /// Computes the columns [trace] has completed since the last call and drops
  /// those it no longer holds. Returns whether anything changed.
  bool update() {
    var changed = false;
    if (_generation != trace.generation) {
      _generation = trace.generation;
      changed = _end > _start;
      _start = _end = 0;
      if (trace.sampleRate > 0) _resize();
    }
    if (windowLength == 0) return false;
    final start = (trace.startIndex + hop - 1) ~/ hop;
    // One hop more before the division, which rounds towards zero.
    final end = math.max(start, (trace.endIndex - windowLength + hop) ~/ hop);
    changed = changed || start != _start || end != _end;
    for (var column = math.max(_end, start); column < end; column++) {
      _compute(column);
    }
    _start = start;
    _end = end;
    return changed;
  }

  /// Fits everything to the trace's rate.
  void _resize() {
    final rate = trace.sampleRate;
    var length = 8;
    while (length < window.inMicroseconds * rate / 1e6) {
      length *= 2;
    }
    if (length != windowLength) {
      _fft = RealFft(length);
      _samples = Float64List(length);
      _weights = Float64List(length);
      _weightPower = 0;
      for (var i = 0; i < length; i++) {
        _weights[i] = 0.5 - 0.5 * math.cos(2 * math.pi * i / length);
        _weightPower += _weights[i] * _weights[i];
      }
    }
    final samples = trace.span.inMicroseconds * rate / 1e6;
    final size = (samples.ceil() ~/ hop + 1) * bins;
    if (_ring.length != size) _ring = Float32List(size);
  }

  void _compute(int column) {
    final at = column % _capacity * bins;
    if (!trace.copyInto(_samples, column * hop)) {
      _ring.fillRange(at, at + bins, double.nan);
      return;
    }
    var mean = 0.0;
    for (var i = 0; i < windowLength; i++) {
      mean += _samples[i];
    }
    mean /= windowLength;
    for (var i = 0; i < windowLength; i++) {
      _samples[i] = (_samples[i] - mean) * _weights[i];
    }
    _fft.transform(_samples);
    final re = _fft.real;
    final im = _fft.imaginary;
    final density = 1 / (trace.sampleRate * _weightPower);
    for (var bin = 0; bin < bins; bin++) {
      // One-sided: every bin but the first and the last stands for its mirror
      // image at the negative frequency too.
      final sides = bin == 0 || bin == bins - 1 ? 1 : 2;
      final power = (re[bin] * re[bin] + im[bin] * im[bin]) * density * sides;
      _ring[at + bin] = math.max(silence, 10 / math.ln10 * math.log(power));
    }
  }
}
