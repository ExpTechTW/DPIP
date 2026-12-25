/// The pixel columns of a scrolling plot: [columns] equal cells per [span],
/// fixed in absolute time instead of to the plot's edge, so that a moment stays
/// in its cell while the plot scrolls.
///
/// Cells are numbered from the Unix epoch on.
final class TimeGrid {
  const TimeGrid(this.columns, this.span);

  final int columns;
  final Duration span;

  /// The cell [time] falls in.
  int cellOf(DateTime time) {
    final micros = time.microsecondsSinceEpoch;
    final length = span.inMicroseconds;
    // Whole spans apart from the rest: micros * columns can pass 64 bits.
    return micros ~/ length * columns + micros % length * columns ~/ length;
  }

  /// The first microsecond of [cell].
  int startOf(int cell) {
    final length = span.inMicroseconds;
    return cell ~/ columns * length +
        (cell % columns * length + columns - 1) ~/ columns;
  }
}
