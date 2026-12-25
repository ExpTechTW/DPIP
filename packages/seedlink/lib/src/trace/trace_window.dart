import 'dart:math' as math;
import 'dart:typed_data';

import 'package:seedlink/src/dsp/band_pass_filter.dart';

/// The newest [span] of one evenly sampled channel.
///
/// Samples are addressed by an absolute index that never changes while the
/// sample is held: index 0 is the first sample ever added, and a position on
/// the time axis is `index / sampleRate` after it. A missing sample reads as
/// NaN.
final class TraceWindow {
  TraceWindow({required this.span, this.band});

  final Duration span;

  /// What is kept of the signal; all of it when null. The samples held are the
  /// filtered ones.
  final FrequencyBand? band;

  /// The longest gap that is a clock correction rather than missing data.
  static const _bridgeable = 2;

  Float64List _ring = Float64List(0);
  double _sampleRate = 0;
  int _originMicros = 0;
  int _start = 0;
  int _end = 0;
  int _generation = 0;
  BandPassFilter? _filter;

  /// The newest sample as it came, before the filter.
  double _last = double.nan;

  /// Samples per second, or 0 before the first [add].
  double get sampleRate => _sampleRate;

  /// Goes up whenever the indices start over: [clear], or an [add] whose rate
  /// or time cannot continue the window. Anything derived from samples by index
  /// is void when this changes.
  int get generation => _generation;

  /// The oldest index held.
  int get startIndex => _start;

  /// One past the newest index held. Equal to [startIndex] when empty.
  int get endIndex => _end;

  bool get isEmpty => _start == _end;

  /// The sample at absolute [index], which must be held. NaN in a gap.
  double operator [](int index) {
    RangeError.checkValueInInterval(index, _start, _end - 1, 'index');
    return _ring[index % _ring.length];
  }

  /// When the sample at absolute [index] was taken.
  DateTime timeAt(int index) => DateTime.fromMicrosecondsSinceEpoch(
    _originMicros + _microsOf(index),
    isUtc: true,
  );

  /// When the newest sample was taken, or null when empty.
  DateTime? get newest => isEmpty ? null : timeAt(_end - 1);

  /// Copies [out].length samples from absolute [index] on; what is not held is
  /// NaN. Returns whether every one of them is a real sample.
  bool copyInto(Float64List out, int index) {
    var whole = true;
    for (var i = 0; i < out.length; i++) {
      final at = index + i;
      final value = at < _start || at >= _end
          ? double.nan
          : _ring[at % _ring.length];
      if (value.isNaN) whole = false;
      out[i] = value;
    }
    return whole;
  }

  /// Adds [samples], the first of them taken at [start].
  ///
  /// - Samples up to the newest one held are dropped: a server repeats some of
  ///   them after a reconnect, and the filter is past them.
  /// - A gap is NaN — except one or two samples, which a digitiser's clock
  ///   correction produces on a healthy stream and which are filled in on a
  ///   straight line.
  /// - Another [sampleRate], or a [start] more than [span] away from the data
  ///   held, starts the window over.
  void add(DateTime start, double sampleRate, Float64List samples) {
    if (samples.isEmpty || !(sampleRate > 0)) return;
    final startMicros = start.microsecondsSinceEpoch;
    if (sampleRate != _sampleRate || isEmpty || _isFarFrom(startMicros)) {
      _restart(startMicros, sampleRate);
    }
    final first = ((startMicros - _originMicros) * _sampleRate / 1e6).round();
    final missing = first - _end;
    if (missing > 0) _fillGap(missing, samples.first);
    for (var i = math.max(0, -missing); i < samples.length; i++) {
      _append(samples[i]);
    }
    _start = math.max(_start, _end - _ring.length);
  }

  /// Drops everything.
  void clear() {
    _generation++;
    _sampleRate = 0;
    _start = 0;
    _end = 0;
  }

  int _microsOf(int index) => (index * 1e6 / _sampleRate).round();

  bool _isFarFrom(int startMicros) {
    final offset = startMicros - _originMicros;
    return offset < _microsOf(_start) - span.inMicroseconds ||
        offset > _microsOf(_end) + span.inMicroseconds;
  }

  void _restart(int originMicros, double sampleRate) {
    clear();
    _sampleRate = sampleRate;
    _originMicros = originMicros;
    _filter = switch (band) {
      final band? => BandPassFilter(band, sampleRate),
      null => null,
    };
    final capacity = math.max(
      1,
      (span.inMicroseconds * sampleRate / 1e6).ceil(),
    );
    if (_ring.length != capacity) _ring = Float64List(capacity);
  }

  /// A gap is only ever after a sample, so there is one to bridge from.
  void _fillGap(int missing, double next) {
    final last = _last;
    final step = missing <= _bridgeable
        ? (next - last) / (missing + 1)
        : double.nan;
    for (var i = 1; i <= missing; i++) {
      _append(last + step * i);
    }
  }

  /// Stores [sample] behind the newest one. One that is not a number is a gap,
  /// which the filter must not take in: it would never get rid of it.
  void _append(double sample) {
    var value = double.nan;
    if (sample.isFinite) {
      value = _filter?.process(sample) ?? sample;
    } else {
      _filter?.reset();
    }
    _ring[_end++ % _ring.length] = value;
    _last = sample;
  }
}
