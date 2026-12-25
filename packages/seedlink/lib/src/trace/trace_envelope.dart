import 'dart:math' as math;
import 'dart:typed_data';

import 'package:seedlink/src/dsp/time_grid.dart';
import 'package:seedlink/src/trace/trace_window.dart';

/// A trace reduced to one lowest and one highest value per pixel column, which
/// is all a plot narrower than its samples can show.
///
/// Column edges lie on a fixed grid in absolute time, not relative to the
/// window, so a sample stays in the same column while the plot scrolls and the
/// trace moves without shimmering.
final class TraceEnvelope {
  TraceEnvelope(this.columns)
    : low = Float32List(columns),
      high = Float32List(columns);

  final int columns;

  /// Per column, oldest first; NaN where the column has no sample.
  final Float32List low;
  final Float32List high;

  double _mean = 0;
  double _peak = 0;

  /// Mean of the samples in view, which a plot centres on: a digitiser's zero
  /// is rarely the sensor's. 0 when there are none.
  double get mean => _mean;

  /// Largest distance of a sample in view from [mean].
  double get peak => _peak;

  /// Recomputes every column for the [span] of [trace] that ends at [end].
  ///
  /// The last column is the grid cell [end] falls in.
  void update(
    TraceWindow trace, {
    required DateTime end,
    required Duration span,
  }) {
    low.fillRange(0, columns, double.nan);
    high.fillRange(0, columns, double.nan);
    _mean = 0;
    _peak = 0;
    if (trace.isEmpty) return;

    final grid = TimeGrid(columns, span);
    final first = grid.cellOf(end) - columns + 1;
    var lowest = double.infinity;
    var highest = double.negativeInfinity;
    var sum = 0.0;
    var count = 0;
    var index = _indexAt(trace, grid.startOf(first));
    for (var column = 0; column < columns; column++) {
      final stop = _indexAt(trace, grid.startOf(first + column + 1));
      var least = double.infinity;
      var most = double.negativeInfinity;
      for (; index < stop; index++) {
        final value = trace[index];
        if (value.isNaN) continue;
        if (value < least) least = value;
        if (value > most) most = value;
        sum += value;
        count++;
      }
      if (least > most) continue;
      low[column] = least;
      high[column] = most;
      lowest = math.min(lowest, least);
      highest = math.max(highest, most);
    }
    if (count == 0) return;
    _mean = sum / count;
    _peak = math.max(highest - _mean, _mean - lowest);
  }

  /// The first index held that was taken at or after [micros], or
  /// [TraceWindow.endIndex].
  static int _indexAt(TraceWindow trace, int micros) {
    int timeOf(int index) => trace.timeAt(index).microsecondsSinceEpoch;
    var index = ((micros - timeOf(0)) * trace.sampleRate / 1e6).ceil().clamp(
      trace.startIndex,
      trace.endIndex,
    );
    // Sample times are rounded to a microsecond, so that can be one off.
    while (index > trace.startIndex && timeOf(index - 1) >= micros) {
      index--;
    }
    while (index < trace.endIndex && timeOf(index) < micros) {
      index++;
    }
    return index;
  }
}
