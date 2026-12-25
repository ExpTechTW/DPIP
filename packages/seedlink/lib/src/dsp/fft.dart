import 'dart:math' as math;
import 'dart:typed_data';

/// The Fourier transform of [length] real samples, a power of two.
///
/// The samples are packed as one complex signal of half the length (even ones
/// real, odd ones imaginary), which halves the work of a complex transform.
final class RealFft {
  RealFft(this.length)
    : assert(length >= 4 && length & (length - 1) == 0),
      real = Float64List(length ~/ 2 + 1),
      imaginary = Float64List(length ~/ 2 + 1),
      _cos = Float64List(length ~/ 2),
      _sin = Float64List(length ~/ 2),
      _reversed = Int32List(length ~/ 2) {
    final half = length ~/ 2;
    for (var i = 0; i < half; i++) {
      _cos[i] = math.cos(2 * math.pi * i / length);
      _sin[i] = math.sin(2 * math.pi * i / length);
      _reversed[i] = _reversed[i >> 1] >> 1 | (i.isOdd ? half >> 1 : 0);
    }
  }

  final int length;

  /// The last [transform]'s bins, 0 to `length / 2`.
  final Float64List real;
  final Float64List imaginary;

  /// e^(-2πik/length) is `_cos[k] - i·_sin[k]`.
  final Float64List _cos;
  final Float64List _sin;
  final Int32List _reversed;

  void transform(Float64List samples) {
    assert(samples.length == length);
    final half = length ~/ 2;
    for (var i = 0; i < half; i++) {
      final to = _reversed[i];
      real[to] = samples[2 * i];
      imaginary[to] = samples[2 * i + 1];
    }
    for (var size = 2; size <= half; size *= 2) {
      _butterflies(size);
    }
    _unpack(half);
  }

  /// One radix-2 stage: joins neighbouring transforms into ones of [size].
  void _butterflies(int size) {
    final half = size ~/ 2;
    final stride = length ~/ size;
    for (var start = 0; start < length ~/ 2; start += size) {
      for (var j = 0; j < half; j++) {
        final a = start + j;
        final b = a + half;
        final c = _cos[j * stride];
        final s = _sin[j * stride];
        final re = c * real[b] + s * imaginary[b];
        final im = c * imaginary[b] - s * real[b];
        real[b] = real[a] - re;
        imaginary[b] = imaginary[a] - im;
        real[a] += re;
        imaginary[a] += im;
      }
    }
  }

  /// Separates the transforms of the even and the odd samples by symmetry and
  /// joins them, bins `k` and `half - k` together because each needs both.
  void _unpack(int half) {
    real[half] = real[0];
    imaginary[half] = imaginary[0];
    for (var k = 0; k <= half ~/ 2; k++) {
      final m = half - k;
      final evenRe = (real[k] + real[m]) / 2;
      final evenIm = (imaginary[k] - imaginary[m]) / 2;
      final oddRe = (imaginary[k] + imaginary[m]) / 2;
      final oddIm = (real[m] - real[k]) / 2;
      final re = _cos[k] * oddRe + _sin[k] * oddIm;
      final im = _cos[k] * oddIm - _sin[k] * oddRe;
      real[k] = evenRe + re;
      imaginary[k] = evenIm + im;
      real[m] = evenRe - re;
      imaginary[m] = im - evenIm;
    }
  }
}
