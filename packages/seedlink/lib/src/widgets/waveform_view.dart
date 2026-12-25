import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show VertexMode, Vertices;

import 'package:flutter/widgets.dart';
import 'package:seedlink/src/trace/trace_envelope.dart';
import 'package:seedlink/src/trace/trace_window.dart';
import 'package:seedlink/src/widgets/nice_number.dart';
import 'package:seedlink/src/widgets/plot_labels.dart';
import 'package:seedlink/src/widgets/seismic_plot_style.dart';
import 'package:seedlink/src/widgets/time_axis.dart';

/// The last [span] of [trace] as a waveform, newest on the right.
///
/// It fills its constraints and repaints when [repaint] fires, and only then:
/// [trace] itself is not listened to. The vertical scale is symmetric and fits
/// what is in view.
///
/// It has no semantics: what a waveform says in words is the caller's to put
/// around it.
class WaveformView extends StatefulWidget {
  const WaveformView({
    super.key,
    required this.trace,
    required this.span,
    required this.now,
    required this.repaint,
    required this.style,
    required this.formatTime,
    required this.formatAmplitude,
  });

  final TraceWindow trace;
  final Duration span;

  /// The time at the right edge, asked at each paint.
  final DateTime Function() now;

  final Listenable repaint;
  final SeismicPlotStyle style;

  /// Labels a whole minute on the time axis.
  final String Function(DateTime time) formatTime;

  /// Labels the vertical scale's full deflection.
  final String Function(double amplitude) formatAmplitude;

  @override
  State<WaveformView> createState() => _WaveformViewState();
}

/// Holds what one paint can reuse of the last.
class _WaveformViewState extends State<WaveformView> {
  final _labels = PlotLabels();
  final _strokes = _Strokes();
  TraceEnvelope _envelope = TraceEnvelope(0);

  TraceEnvelope _envelopeOf(int columns) => _envelope.columns == columns
      ? _envelope
      : _envelope = TraceEnvelope(columns);

  @override
  void dispose() {
    _labels.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _WaveformPainter(
        this,
        widget,
        MediaQuery.devicePixelRatioOf(context),
        MediaQuery.textScalerOf(context),
      ),
    ),
  );
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter(
    this.state,
    this.view,
    this.devicePixelRatio,
    this.textScaler,
  ) : super(repaint: view.repaint);

  final _WaveformViewState state;
  final WaveformView view;
  final double devicePixelRatio;
  final TextScaler textScaler;

  /// How thick a still trace is, in logical pixels.
  static const _weight = 1.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final style = view.style;
    final labels = state._labels..begin(style.label, textScaler);
    final now = view.now();
    final axis = TimeAxis(
      size,
      now: now,
      span: view.span,
      devicePixelRatio: devicePixelRatio,
      labels: labels,
      formatTime: view.formatTime,
    );
    // The scale's label has a line of its own above the plot, where no wave can
    // run through it, and names the plot's upper edge.
    final plot = Rect.fromLTRB(
      0,
      axis.labelHeight,
      axis.plot.right,
      axis.plot.bottom,
    );
    if (plot.height > 0) {
      final envelope = state._envelopeOf(axis.grid.columns)
        ..update(view.trace, end: now, span: view.span);
      final full = envelope.peak > 0 ? niceCeil(envelope.peak) : 0.0;
      _paintGrid(canvas, plot, axis);
      _paintTrace(canvas, plot, axis, envelope, full);
      if (full > 0) {
        final label = labels[view.formatAmplitude(full)];
        label.paint(canvas, Offset(PlotLabels.inset, plot.top - label.height));
      }
    }
    axis.paint(canvas, style.grid);
    labels.end();
  }

  void _paintGrid(Canvas canvas, Rect plot, TimeAxis axis) {
    final line = Paint()
      ..color = view.style.grid
      ..strokeWidth = axis.pixel;
    for (final (x, _) in axis.ticks) {
      canvas.drawLine(Offset(x, plot.top), Offset(x, plot.bottom), line);
    }
    final zero = axis.snap(plot.center.dy);
    canvas.drawLine(Offset(0, zero), Offset(plot.right, zero), line);
  }

  void _paintTrace(
    Canvas canvas,
    Rect plot,
    TimeAxis axis,
    TraceEnvelope envelope,
    double full,
  ) {
    final scale = full > 0 ? plot.height / 2 / full : 0.0;
    double y(double value) => plot.center.dy - (value - envelope.mean) * scale;

    // How many columns lie between two samples in a row. A longer way to the
    // next column with a sample is a gap.
    final columns = envelope.columns;
    final perSample =
        columns / (view.span.inMicroseconds / 1e6 * view.trace.sampleRate);
    final strokes = state._strokes..begin(columns, width: axis.pixel);
    var last = -1;
    var lastMiddle = 0.0;
    for (var column = 0; column < columns; column++) {
      if (envelope.low[column].isNaN) continue;
      final top = y(envelope.high[column]);
      final bottom = y(envelope.low[column]);
      final middle = (top + bottom) / 2;
      final distance = column - last;
      final joined = last >= 0 && distance <= math.max(1, perSample.ceil());
      if (joined) {
        for (var i = 1; i < distance; i++) {
          final between = lastMiddle + (middle - lastMiddle) * i / distance;
          strokes.add(axis.xOfColumn(last + i), between, between, joined: true);
        }
      }
      strokes.add(axis.xOfColumn(column), top, bottom, joined: joined);
      last = column;
      lastMiddle = middle;
    }
    // One draw for them all. `drawRawPoints` would be shorter, but Impeller makes
    // a draw of its own of every line in it, and a page that scrolls draws the
    // plot again each frame.
    final vertices = Vertices.raw(VertexMode.triangles, strokes.triangles);
    canvas.drawVertices(
      vertices,
      BlendMode.src,
      Paint()..color = view.style.trace,
    );
    vertices.dispose();
  }

  @override
  bool shouldRepaint(_WaveformPainter old) =>
      old.view.trace != view.trace ||
      old.view.span != view.span ||
      old.view.now != view.now ||
      old.view.style != view.style ||
      old.view.formatTime != view.formatTime ||
      old.view.formatAmplitude != view.formatAmplitude ||
      old.devicePixelRatio != devicePixelRatio ||
      old.textScaler != textScaler;
}

/// One upright stroke per pixel column, each long enough to touch the one
/// before it, so that a steep flank has no holes.
final class _Strokes {
  /// Two triangles of x and y.
  static const _floats = 12;

  Float32List _buffer = Float32List(0);
  int _length = 0;
  double _halfWidth = 0;
  double _top = 0;
  double _bottom = 0;

  /// The strokes as [Vertices.raw] takes them; valid until [begin].
  Float32List get triangles => Float32List.sublistView(_buffer, 0, _length);

  void begin(int columns, {required double width}) {
    if (_buffer.length != columns * _floats) {
      _buffer = Float32List(columns * _floats);
    }
    _length = 0;
    _halfWidth = width / 2;
  }

  void add(double x, double top, double bottom, {required bool joined}) {
    const half = _WaveformPainter._weight / 2;
    final upper = (joined ? math.min(top, _bottom) : top) - half;
    final lower = (joined ? math.max(bottom, _top) : bottom) + half;
    final left = x - _halfWidth;
    final right = x + _halfWidth;
    _corner(left, upper);
    _corner(right, upper);
    _corner(left, lower);
    _corner(right, upper);
    _corner(left, lower);
    _corner(right, lower);
    _top = top;
    _bottom = bottom;
  }

  void _corner(double x, double y) {
    _buffer[_length++] = x;
    _buffer[_length++] = y;
  }
}
