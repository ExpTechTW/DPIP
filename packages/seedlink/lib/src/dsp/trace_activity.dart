import 'dart:collection';
import 'dart:math' as math;

import 'package:seedlink/src/trace/trace_window.dart';

/// How far the newest part of a [TraceWindow] stands out from how that trace
/// usually is.
///
/// At rest one station moves a hundred times as much as another, so a level by
/// itself says where the station stands. How far it is above the station's own
/// quiet says whether something is going on there.
final class TraceActivity {
  TraceActivity(this.trace, {this.recent = const Duration(minutes: 1)});

  /// A level is that of this much time: short, for a shake to show soon.
  static const _block = Duration(seconds: 2);

  /// The most [_quiet] goes up per block, 3 dB a minute. What a strong
  /// earthquake leaves behind outlasts the trace, and must not pass for what is
  /// usual.
  static const _rise = 0.1;

  final TraceWindow trace;

  /// How much of the end of the trace counts as now.
  final Duration recent;

  /// The levels of the whole blocks held, oldest first: 10·log10 of the
  /// variance, or NaN for one that measured nothing.
  final _levels = ListQueue<double>();

  /// One past the newest block in [_levels]. Block `b` starts at the trace's
  /// index `b * samples per block`.
  int _end = 0;
  int _generation = 0;
  double _quiet = double.nan;
  double? _excess;

  /// How many decibels the strongest moment of the last [recent] is above the
  /// trace's quiet, or null without data in it. As of the last [update].
  double? get excess => _excess;

  /// Takes in what [trace] got since the last call.
  void update() {
    if (_generation != trace.generation) {
      _generation = trace.generation;
      _levels.clear();
      _end = 0;
      _quiet = double.nan;
      _excess = null;
    }
    if (trace.isEmpty) return;
    final length = math.max(
      1,
      (_block.inMicroseconds * trace.sampleRate / 1e6).round(),
    );
    final start = (trace.startIndex + length - 1) ~/ length;
    final end = trace.endIndex ~/ length;
    final first = math.max(_end, start);
    if (first >= end) return;
    for (var block = first; block < end; block++) {
      _levels.add(_levelOf(block * length, length));
    }
    _end = end;
    while (_levels.length > end - start) {
      _levels.removeFirst();
    }
    _compare(end - first);
  }

  void _compare(int added) {
    final sorted = [
      for (final level in _levels)
        if (!level.isNaN) level,
    ]..sort();
    // The lower quarter, so that a shake may fill most of the trace.
    if (sorted.isNotEmpty) {
      final quiet = sorted[sorted.length ~/ 4];
      _quiet = _quiet.isNaN ? quiet : math.min(quiet, _quiet + _rise * added);
    }
    final count = recent.inMicroseconds ~/ _block.inMicroseconds;
    double? strongest;
    for (final level in _levels.skip(math.max(0, _levels.length - count))) {
      if (level > (strongest ?? double.negativeInfinity)) strongest = level;
    }
    _excess = strongest == null ? null : strongest - _quiet;
  }

  /// NaN for a gap, and for a line without any motion: that is a digitiser
  /// without a sensor, next to which everything would be a shake.
  double _levelOf(int index, int length) {
    var mean = 0.0;
    var squares = 0.0;
    for (var i = 0; i < length; i++) {
      final value = trace[index + i];
      final off = value - mean;
      mean += off / (i + 1);
      squares += off * (value - mean);
    }
    return squares > 0
        ? 10 / math.ln10 * math.log(squares / length)
        : double.nan;
  }
}
