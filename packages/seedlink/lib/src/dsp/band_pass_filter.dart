import 'dart:math' as math;

/// A range of frequencies in hertz.
typedef FrequencyBand = ({double low, double high});

/// A Butterworth band-pass with four poles at either end of [band], run one
/// sample at a time.
///
/// Causal, so an onset never shows before it happened and what has been drawn
/// does not change when more arrives; the price is a delay of a fraction of a
/// second at the low end.
///
/// An upper end at or above half the sample rate is left out: there is nothing
/// up there, and the digitiser has filtered at that point already.
final class BandPassFilter {
  BandPassFilter(FrequencyBand band, double sampleRate)
    : _sections = [
        for (final q in _qs) _Section(band.low / sampleRate, q, above: true),
        if (band.high < sampleRate / 2)
          for (final q in _qs)
            _Section(band.high / sampleRate, q, above: false),
      ];

  /// The two pole pairs of a fourth-order Butterworth.
  static final List<double> _qs = [
    for (final k in const [1, 3]) 1 / (2 * math.cos(k * math.pi / 8)),
  ];

  final List<_Section> _sections;
  bool _settled = false;

  /// Forgets everything before the next sample.
  void reset() => _settled = false;

  /// The next output. The first one after [reset] is taken to have gone on
  /// forever, so that a digitiser's offset does not ring as if it had just been
  /// switched on.
  double process(double sample) {
    var value = sample;
    if (!_settled) {
      _settled = true;
      for (final section in _sections) {
        value = section.settle(value);
      }
      return value;
    }
    for (final section in _sections) {
      value = section.process(value);
    }
    return value;
  }
}

/// Two poles and two zeros, from the bilinear transform with the corner
/// prewarped, in transposed direct form II.
final class _Section {
  _Section._(this._b0, this._b1, this._a1, this._a2);

  /// Passes what is above [corner], or below it; in cycles per sample.
  factory _Section(double corner, double q, {required bool above}) {
    final cos = math.cos(2 * math.pi * corner);
    final alpha = math.sin(2 * math.pi * corner) / (2 * q);
    final gain = (above ? 1 + cos : 1 - cos) / (1 + alpha);
    return _Section._(
      gain / 2,
      above ? -gain : gain,
      -2 * cos / (1 + alpha),
      (1 - alpha) / (1 + alpha),
    );
  }

  /// The third zero coefficient equals the first.
  final double _b0, _b1, _a1, _a2;
  double _z1 = 0;
  double _z2 = 0;

  double process(double x) {
    final y = _b0 * x + _z1;
    _z1 = _b1 * x - _a1 * y + _z2;
    _z2 = _b0 * x - _a2 * y;
    return y;
  }

  /// Puts the section where an endless run of [x] would have it, and returns
  /// what comes out there.
  double settle(double x) {
    final y = x * (2 * _b0 + _b1) / (1 + _a1 + _a2);
    _z2 = _b0 * x - _a2 * y;
    _z1 = y - _b0 * x;
    return y;
  }
}
