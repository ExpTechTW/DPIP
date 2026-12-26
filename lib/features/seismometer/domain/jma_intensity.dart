/// JMA instrumental intensity over a rolling 60 s window at 50 Hz.
///
/// Each axis holds [JmaIntensityCalculator.maxSamples] samples. [calculate]
/// returns null until that window is full. Later samples overwrite the oldest
/// ones, and the next [calculate] uses the 60 s that are in the ring.
library;

import 'dart:math' as math;
import 'dart:typed_data';

/// One intensity evaluation: the floored intensity, its class, and `a` in gal.
final class JmaIntensityResult {
  const JmaIntensityResult({
    required this.intensity,
    required this.intensityClass,
    required this.a,
  });

  /// Instrumental intensity: `2·log10(a) + 0.94`, rounded half away from zero
  /// to three decimal places, then floored to one decimal place.
  final double intensity;

  /// Class of [intensity]: "0", "1", "2", "3", "4", "5-", "5+", "6-", "6+", "7".
  final String intensityClass;

  /// Square root of the 15th-largest triaxial sum of squares, in gal.
  final double a;
}

/// 50 Hz, 60 s JMA instrumental-intensity calculator.
///
/// [add] appends one triaxial sample in gal. Work buffers for the FFT are
/// allocated once and reused on every [calculate].
final class JmaIntensityCalculator {
  /// Samples per second.
  static const int samplingRate = 50;

  /// Length of the ring, in seconds.
  static const int windowSeconds = 60;

  /// Samples retained per axis.
  static const int maxSamples = samplingRate * windowSeconds;

  static const int _topN = 15;
  static const int _nPad = 4096;
  static const int _nPadHalf = _nPad ~/ 2;
  static const int _fftStages = 12;

  final Float64List _h1 = Float64List(maxSamples);
  final Float64List _h2 = Float64List(maxSamples);
  final Float64List _v = Float64List(maxSamples);
  // 0 Hz through the 25 Hz Nyquist bin, pre-scaled by 1/_nPad so the inverse
  // FFT needs no post-scaling pass.
  final Float64List _filters = Float64List(_nPadHalf + 1);
  final Float64List _fftReal = Float64List(_nPad);
  final Float64List _fftImag = Float64List(_nPad);
  final Float64List _vectorSum = Float64List(maxSamples);
  final Float64List _topHeap = Float64List(_topN);

  int _bufferSize = 0;
  int _writeIndex = 0;

  /// Precomputed (i, j) swap pairs (i < j) for the 4096-point bit reversal.
  static final Int32List _bitRevPairs = _buildBitRevPairs();

  /// Precomputed per-stage twiddle cosines and sines for the 4096-point FFT
  /// (length `_nPad - 1 = 4095`, laid out contiguously by stage).
  static final Float64List _twiddleCos = _buildTwiddles(cos: true);
  static final Float64List _twiddleSin = _buildTwiddles(cos: false);

  static Int32List _buildBitRevPairs() {
    final pairs = <int>[];
    var j = 0;
    for (var i = 0; i < _nPad - 1; i++) {
      if (i < j) {
        pairs.add(i);
        pairs.add(j);
      }
      var k = _nPad >> 1;
      while (k <= j) {
        j -= k;
        k >>= 1;
      }
      j += k;
    }
    return Int32List.fromList(pairs);
  }

  static Float64List _buildTwiddles({required bool cos}) {
    final table = Float64List(_nPad - 1);
    var base = 0;
    for (var s = 1; s <= _fftStages; s++) {
      final m = 1 << s;
      final half = m >> 1;
      final step = -2.0 * math.pi / m;
      for (var j = 0; j < half; j++) {
        final angle = step * j;
        table[base + j] = cos ? math.cos(angle) : math.sin(angle);
      }
      base += half;
    }
    return table;
  }

  JmaIntensityCalculator() {
    assert(
      (1 << _fftStages) == _nPad,
      'radix-2 stage count must match the padded length',
    );
    _buildFilters();
  }

  /// Samples currently stored. Stays at [maxSamples] once the ring is full.
  int get bufferedSamples => _bufferSize;

  /// Whether [calculate] has a full 60 s window to read.
  bool get hasEnoughData => _bufferSize >= maxSamples;

  /// Appends one sample. Axes are east-west, north-south, and vertical, in gal.
  void add(double h1, double h2, double v) {
    _h1[_writeIndex] = h1;
    _h2[_writeIndex] = h2;
    _v[_writeIndex] = v;
    _writeIndex++;
    if (_writeIndex >= maxSamples) _writeIndex = 0;
    if (_bufferSize < maxSamples) _bufferSize++;
  }

  /// Drops every stored sample. Filter coefficients stay in place.
  void reset() {
    _h1.fillRange(0, maxSamples, 0.0);
    _h2.fillRange(0, maxSamples, 0.0);
    _v.fillRange(0, maxSamples, 0.0);
    _bufferSize = 0;
    _writeIndex = 0;
  }

  /// Intensity of the current window, or null when fewer than [maxSamples]
  /// samples have been stored since the last [reset].
  JmaIntensityResult? calculate() {
    final currentN = _bufferSize;
    if (currentN < maxSamples) return null;

    // Pack the two real horizontal axes into one complex signal h1 + i·h2.
    // Because the JMA filter F[k] = F[N - k] is purely real and even-symmetric,
    // linearity gives IFFT(F · FFT(h1 + i·h2)) = filtered(h1) + i·filtered(h2),
    // cutting the 6 FFTs per evaluation down to 4 with identical arithmetic.
    final firstPart = maxSamples - _writeIndex;
    _fftReal.setRange(0, firstPart, _h1, _writeIndex);
    _fftReal.setRange(firstPart, maxSamples, _h1);
    _fftReal.fillRange(maxSamples, _nPad, 0.0);
    _fftImag.setRange(0, firstPart, _h2, _writeIndex);
    _fftImag.setRange(firstPart, maxSamples, _h2);
    _fftImag.fillRange(maxSamples, _nPad, 0.0);
    _filterInPlace();
    for (var i = 0; i < currentN; i++) {
      final re = _fftReal[i];
      final im = _fftImag[i];
      _vectorSum[i] = re * re + im * im;
    }

    // Vertical axis.
    _fftReal.setRange(0, firstPart, _v, _writeIndex);
    _fftReal.setRange(firstPart, maxSamples, _v);
    _fftReal.fillRange(maxSamples, _nPad, 0.0);
    _fftImag.fillRange(0, _nPad, 0.0);
    _filterInPlace();
    for (var i = 0; i < currentN; i++) {
      final re = _fftReal[i];
      _vectorSum[i] += re * re;
    }

    final a = math.sqrt(_kthLargest(_vectorSum, currentN, _topHeap));
    final raw = 2.0 * (math.log(a) / math.ln10) + 0.94;
    final intensity = jmaPublishedIntensity(raw);
    return JmaIntensityResult(
      intensity: intensity,
      intensityClass: _classFor(intensity),
      a: a,
    );
  }

  /// Applies the symmetric real JMA frequency filter (with 1/_nPad baked in)
  /// to `_fftReal + i·_fftImag` and runs the conjugate-FFT inverse.
  ///
  /// The imaginary output carries a negated sign (`-filtered_im`), which
  /// disappears when squared into `_vectorSum`.
  void _filterInPlace() {
    _fft();
    final re = _fftReal;
    final im = _fftImag;
    final filters = _filters;
    re[0] = 0.0;
    im[0] = 0.0;
    for (var i = 1; i < _nPadHalf; i++) {
      final gain = filters[i];
      re[i] *= gain;
      im[i] = -im[i] * gain;
      final mirror = _nPad - i;
      re[mirror] *= gain;
      im[mirror] = -im[mirror] * gain;
    }
    final nyquistGain = filters[_nPadHalf];
    re[_nPadHalf] *= nyquistGain;
    im[_nPadHalf] = -im[_nPadHalf] * nyquistGain;
    _fft();
  }

  void _buildFilters() {
    final dt = 1.0 / samplingRate;
    const invN = 1.0 / _nPad;
    for (var i = 1; i <= _nPadHalf; i++) {
      final freq = i / (_nPad * dt);
      _filters[i] = filterGain(freq) * invN;
    }
  }

  static double _lowCut(double f) {
    final ratio = f * 2.0;
    final cubed = ratio * ratio * ratio;
    return math.sqrt(1.0 - math.exp(-cubed));
  }

  static double _highCut(double f) {
    final y = f * 0.1;
    final y2 = y * y;
    final denom =
        1.0 +
        y2 *
            (0.694 +
                y2 *
                    (0.241 +
                        y2 *
                            (0.0557 +
                                y2 *
                                    (0.009664 +
                                        y2 * (0.00134 + y2 * 0.000155)))));
    return 1.0 / math.sqrt(denom);
  }

  static double _period(double f) => f == 0.0 ? 0.0 : 1.0 / math.sqrt(f);

  /// Gain of the JMA frequency-weighting filter at [f] Hz.
  static double filterGain(double f) =>
      f == 0.0 ? 0.0 : _lowCut(f) * _highCut(f) * _period(f);

  void _bitReverse() {
    final re = _fftReal;
    final im = _fftImag;
    final pairs = _bitRevPairs;
    for (var p = 0; p < pairs.length; p += 2) {
      final i = pairs[p];
      final j = pairs[p + 1];
      final real = re[i];
      re[i] = re[j];
      re[j] = real;
      final imag = im[i];
      im[i] = im[j];
      im[j] = imag;
    }
  }

  void _fft() {
    _bitReverse();
    final re = _fftReal;
    final im = _fftImag;
    final cosTable = _twiddleCos;
    final sinTable = _twiddleSin;
    var twiddleBase = 0;
    for (var s = 1; s <= _fftStages; s++) {
      final m = 1 << s;
      final half = m >> 1;
      for (var k = 0; k < _nPad; k += m) {
        for (var j = 0; j < half; j++) {
          final wR = cosTable[twiddleBase + j];
          final wI = sinTable[twiddleBase + j];
          final t = k + j;
          final u = t + half;
          final uR = re[u];
          final uI = im[u];
          final tR = wR * uR - wI * uI;
          final tI = wR * uI + wI * uR;
          re[u] = re[t] - tR;
          im[u] = im[t] - tI;
          re[t] += tR;
          im[t] += tI;
        }
      }
      twiddleBase += half;
    }
  }

  /// [heap.length]-th largest value in the first [n] entries of [values],
  /// found in O(n log k) using a min-heap of size k (= 15) instead of sorting
  /// all 3,000 samples.
  static double _kthLargest(Float64List values, int n, Float64List heap) {
    final k = heap.length;
    assert(n >= k && k >= 1);
    for (var i = 0; i < k; i++) {
      heap[i] = values[i];
    }
    for (var start = (k >> 1) - 1; start >= 0; start--) {
      _siftDownMin(heap, start, k);
    }
    for (var i = k; i < n; i++) {
      final v = values[i];
      if (v > heap[0]) {
        heap[0] = v;
        _siftDownMin(heap, 0, k);
      }
    }
    return heap[0];
  }

  static void _siftDownMin(Float64List heap, int root, int length) {
    final v = heap[root];
    while (true) {
      var child = (root << 1) + 1;
      if (child >= length) break;
      if (child + 1 < length && heap[child + 1] < heap[child]) child++;
      if (v <= heap[child]) break;
      heap[root] = heap[child];
      root = child;
    }
    heap[root] = v;
  }

  static String _classFor(double intensity) {
    if (intensity < 0.5) return '0';
    if (intensity < 1.5) return '1';
    if (intensity < 2.5) return '2';
    if (intensity < 3.5) return '3';
    if (intensity < 4.5) return '4';
    if (intensity < 5.0) return '5-';
    if (intensity < 5.5) return '5+';
    if (intensity < 6.0) return '6-';
    if (intensity < 6.5) return '6+';
    return '7';
  }
}

/// The instrumental intensity JMA publishes for a raw `2 log10(a) + 0.94`.
///
/// JMA's rule is 「小数第3位を四捨五入し、小数第2位を切り捨て」: round to two
/// decimals (half away from zero), then floor to one (3.496 → 3.50 → 3.5,
/// 3.46 → 3.4). Rounding to three decimals first, as the ES-Net firmware did
/// until 832dfd0, read 0.1 low for raw values in [x.x95, x.x995).
/// Non-finite [raw] is returned unchanged.
double jmaPublishedIntensity(double raw) {
  if (!raw.isFinite) return raw;
  final rounded = (raw * 100.0).roundToDouble() / 100.0;
  return (rounded * 10.0).floorToDouble() / 10.0;
}
