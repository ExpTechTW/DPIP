import 'package:flutter/widgets.dart';
import 'package:seedlink/src/dsp/time_grid.dart';
import 'package:seedlink/src/widgets/plot_labels.dart';

/// The horizontal geometry of one paint, and the strip under the plot that says
/// when. Both views use it, so both have a moment at the same x.
///
/// The right edge is the end of the pixel column `now` falls in, so everything
/// scrolls by whole device pixels.
final class TimeAxis {
  TimeAxis(
    Size size, {
    required DateTime now,
    required this.span,
    required double devicePixelRatio,
    required PlotLabels labels,
    required String Function(DateTime time) formatTime,
  }) : pixel = 1 / devicePixelRatio,
       grid = TimeGrid((size.width * devicePixelRatio).round(), span) {
    final lastCell = grid.cellOf(now);
    _end = grid.startOf(lastCell + 1);

    TextPainter labelOf(int minute) =>
        labels[formatTime(
          DateTime.fromMicrosecondsSinceEpoch(minute * _minute, isUtc: true),
        )];
    final newest = (_end - 1) ~/ _minute;
    final sample = labelOf(newest);
    labelHeight = sample.height;
    final width = grid.columns * pixel;
    plot = Rect.fromLTRB(0, 0, width, size.height - _tick - labelHeight);

    // A label and a gap of its height, in minutes.
    final room =
        (sample.width + labelHeight) * span.inMicroseconds / _minute / width;
    final step = _steps.firstWhere(
      (step) => step >= room,
      orElse: () => _steps.last,
    );
    // Multiples of the step since the epoch, so that a minute that has a label
    // keeps it while it scrolls.
    var free = width;
    for (
      var minute = newest - newest % step;
      minute * _minute >= _end - span.inMicroseconds;
      minute -= step
    ) {
      final cell = grid.cellOf(
        DateTime.fromMicrosecondsSinceEpoch(minute * _minute),
      );
      final x = xOfColumn(cell - lastCell + grid.columns - 1);
      final label = labelOf(minute);
      final left = x - label.width / 2;
      final fits = left >= 0 && left + label.width <= free;
      if (fits) free = left - labelHeight / 2;
      ticks.add((x, fits ? label : null));
    }
  }

  static const _minute = Duration.microsecondsPerMinute;
  static const _steps = [1, 2, 3, 5, 10, 15, 30, 60, 120, 360, 720, 1440];
  static const _tick = 4.0;

  final Duration span;

  /// One device pixel.
  final double pixel;

  /// The plot's pixel columns.
  final TimeGrid grid;

  /// What the strip leaves of the canvas.
  late final Rect plot;

  /// How high a line of label text is.
  late final double labelHeight;

  /// Where a minute is marked, newest first, and its label if there is room.
  final List<(double x, TextPainter? label)> ticks = [];

  /// The time at the right edge, in microseconds since the epoch.
  late final int _end;

  /// Where [micros] since the epoch is.
  double xOf(double micros) =>
      plot.right + (micros - _end) / span.inMicroseconds * plot.width;

  /// The middle of pixel column [column], where a stroke one pixel wide is
  /// sharp.
  double xOfColumn(int column) => (column + 0.5) * pixel;

  /// The middle of the pixel [y] is in, for the same reason.
  double snap(double y) => ((y / pixel).floor() + 0.5) * pixel;

  /// Draws the strip.
  void paint(Canvas canvas, Color color) {
    final line = Paint()
      ..color = color
      ..strokeWidth = pixel;
    for (final (x, label) in ticks) {
      canvas.drawLine(
        Offset(x, plot.bottom),
        Offset(x, plot.bottom + _tick),
        line,
      );
      label?.paint(canvas, Offset(x - label.width / 2, plot.bottom + _tick));
    }
  }
}
