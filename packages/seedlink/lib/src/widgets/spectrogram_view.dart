import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:seedlink/src/dsp/band_pass_filter.dart';
import 'package:seedlink/src/dsp/spectrogram.dart';
import 'package:seedlink/src/widgets/nice_number.dart';
import 'package:seedlink/src/widgets/plot_labels.dart';
import 'package:seedlink/src/widgets/seismic_plot_style.dart';
import 'package:seedlink/src/widgets/spectrogram_raster.dart';
import 'package:seedlink/src/widgets/time_axis.dart';

/// The last [span] of [spectrogram], newest on the right, low frequencies at the
/// bottom.
///
/// Laid out like a `WaveformView` of the same width: both put a moment at the
/// same x. It calls [Spectrogram.update] itself whenever [repaint] fires. Where
/// there is no data nothing is drawn.
///
/// It has no semantics: what a spectrogram says in words is the caller's to put
/// around it.
class SpectrogramView extends StatefulWidget {
  const SpectrogramView({
    super.key,
    required this.spectrogram,
    required this.span,
    required this.now,
    required this.repaint,
    required this.style,
    required this.low,
    required this.high,
    this.band,
    required this.formatTime,
    required this.formatFrequency,
  });

  final Spectrogram spectrogram;
  final Duration span;

  /// The time at the right edge, asked at each paint.
  final DateTime Function() now;

  final Listenable repaint;
  final SeismicPlotStyle style;

  /// The levels, in the spectrogram's decibels, at the two ends of the ramp.
  ///
  /// They are the caller's to choose and not fitted to what is in view: fitted,
  /// the strongest colour would be there in the calmest five minutes too, and
  /// the same shaking would look different from one minute to the next.
  final double low;
  final double high;

  /// The frequencies from the bottom to the top; everything the sample rate
  /// allows when null.
  final FrequencyBand? band;

  /// Labels a whole minute on the time axis.
  final String Function(DateTime time) formatTime;

  /// Labels a frequency in hertz on the vertical axis.
  final String Function(double hertz) formatFrequency;

  @override
  State<SpectrogramView> createState() => _SpectrogramViewState();

  FrequencyBand get _band =>
      band ?? (low: 0, high: spectrogram.trace.sampleRate / 2);
}

/// A finished picture and what it shows.
class _Frame {
  _Frame(
    this.image,
    this.key, {
    required this.left,
    required this.right,
    required this.bottom,
    required this.top,
  });

  final ui.Image image;
  final _FrameKey key;

  /// The times at the picture's edges, in microseconds since the epoch.
  final double left;
  final double right;

  /// The frequencies at the picture's edges, in hertz.
  final double bottom;
  final double top;
}

/// Two frames with the same key are the same picture.
typedef _FrameKey = ({
  Spectrogram source,
  int generation,
  int first,
  int end,
  SeismicPlotStyle style,
  double low,
  double high,
  FrequencyBand band,
});

/// Makes the pictures. Decoding one takes a moment, so it starts as soon as
/// `repaint` fires; the paint that follows then has a chance to find it done.
class _SpectrogramViewState extends State<SpectrogramView> {
  final _labels = PlotLabels();
  final _raster = SpectrogramRaster();
  final _frame = ValueNotifier<_Frame?>(null);
  bool _stale = false;
  bool _decoding = false;

  @override
  void initState() {
    super.initState();
    widget.repaint.addListener(_refresh);
    _refresh();
  }

  @override
  void didUpdateWidget(SpectrogramView old) {
    super.didUpdateWidget(old);
    if (old.repaint != widget.repaint) {
      old.repaint.removeListener(_refresh);
      widget.repaint.addListener(_refresh);
    }
    _refresh();
  }

  @override
  void dispose() {
    widget.repaint.removeListener(_refresh);
    _labels.dispose();
    _frame.value?.image.dispose();
    _frame.dispose();
    super.dispose();
  }

  /// Brings [_frame] up to date. One picture at a time: a call during a decode
  /// only has the loop go round once more, however many there are.
  Future<void> _refresh() async {
    _stale = true;
    if (_decoding) return;
    _decoding = true;
    try {
      while (_stale && mounted) {
        _stale = false;
        await _renderFrame();
      }
    } finally {
      _decoding = false;
    }
  }

  Future<void> _renderFrame() async {
    final source = widget.spectrogram..update();
    final rate = source.trace.sampleRate;
    if (rate == 0) return _show(null);

    final width = source.hop * 1e6 / rate;
    double leftOf(int column) =>
        source.timeOf(column).microsecondsSinceEpoch - width / 2;
    final start = source.startColumn;
    final held = source.endColumn - start;
    final now = widget.now().microsecondsSinceEpoch;
    final newest = (now - leftOf(start)) / width;
    final oldest = newest - widget.span.inMicroseconds / width;
    final first = start + oldest.floor().clamp(0, held);
    final end = start + newest.ceil().clamp(0, held);
    if (first == end) return _show(null);

    final key = (
      source: source,
      generation: source.trace.generation,
      first: first,
      end: end,
      style: widget.style,
      low: widget.low,
      high: widget.high,
      band: widget._band,
    );
    if (key == _frame.value?.key) return;
    final left = leftOf(first);
    final right = leftOf(end);
    final hertz = source.frequencyOf(1);
    final firstBin = (key.band.low / hertz).floor().clamp(0, source.bins - 1);
    final endBin =
        (key.band.high / hertz).ceil().clamp(firstBin, source.bins - 1) + 1;
    final image = await _raster.render(
      source,
      first,
      end,
      firstBin: firstBin,
      endBin: endBin,
      ramp: key.style.ramp,
      low: key.low,
      high: key.high,
    );
    if (!mounted) return image.dispose();
    _show(
      _Frame(
        image,
        key,
        left: left,
        right: right,
        // A bin is centred on its frequency.
        bottom: (firstBin - 0.5) * hertz,
        top: (endBin - 0.5) * hertz,
      ),
    );
  }

  void _show(_Frame? frame) {
    final old = _frame.value;
    _frame.value = frame;
    old?.image.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _SpectrogramPainter(
        this,
        widget,
        MediaQuery.devicePixelRatioOf(context),
        MediaQuery.textScalerOf(context),
      ),
    ),
  );
}

class _SpectrogramPainter extends CustomPainter {
  _SpectrogramPainter(
    this.state,
    this.view,
    this.devicePixelRatio,
    this.textScaler,
  ) : super(repaint: Listenable.merge([view.repaint, state._frame]));

  final _SpectrogramViewState state;
  final SpectrogramView view;
  final double devicePixelRatio;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final style = view.style;
    final labels = state._labels..begin(style.label, textScaler);
    final axis = TimeAxis(
      size,
      now: view.now(),
      span: view.span,
      devicePixelRatio: devicePixelRatio,
      labels: labels,
      formatTime: view.formatTime,
    );
    if (axis.plot.height > 0) {
      if (state._frame.value case final frame? when _isCurrent(frame)) {
        _paintFrame(canvas, axis, frame);
      }
      if (view.spectrogram.trace.sampleRate > 0) {
        _paintFrequencies(canvas, axis, labels);
      }
    }
    axis.paint(canvas, style.grid);
    labels.end();
  }

  /// Whether [frame] is of the data the axis is for: a picture from before the
  /// trace started over, or of another one, has other times.
  bool _isCurrent(_Frame frame) =>
      frame.key.source == view.spectrogram &&
      frame.key.generation == view.spectrogram.trace.generation;

  void _paintFrame(Canvas canvas, TimeAxis axis, _Frame frame) {
    final image = frame.image;
    canvas
      ..save()
      ..clipRect(axis.plot)
      ..drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width * 1.0, image.height * 1.0),
        Rect.fromLTRB(
          axis.xOf(frame.left),
          _yOf(frame.top, axis.plot),
          axis.xOf(frame.right),
          _yOf(frame.bottom, axis.plot),
        ),
        Paint()..filterQuality = FilterQuality.low,
      )
      ..restore();
  }

  double _yOf(double hertz, Rect plot) {
    final (:low, :high) = view._band;
    return plot.bottom - (hertz - low) / (high - low) * plot.height;
  }

  void _paintFrequencies(Canvas canvas, TimeAxis axis, PlotLabels labels) {
    final plot = axis.plot;
    final (:low, :high) = view._band;
    final step = niceCeil(2.5 * axis.labelHeight / plot.height * (high - low));
    final backing = Paint()..color = view.style.surface.withValues(alpha: 0.85);
    for (var i = low ~/ step + 1; i * step <= high; i++) {
      final label = labels[view.formatFrequency(i * step)];
      final y = _yOf(i * step, plot);
      final top = (y - label.height / 2).clamp(
        plot.top,
        plot.bottom - label.height,
      );
      canvas.drawRRect(
        RRect.fromLTRBR(
          plot.left,
          top,
          plot.left + label.width + 2 * PlotLabels.inset,
          top + label.height,
          const Radius.circular(4),
        ),
        backing,
      );
      label.paint(canvas, Offset(plot.left + PlotLabels.inset, top));
    }
  }

  @override
  bool shouldRepaint(_SpectrogramPainter old) =>
      old.view.spectrogram != view.spectrogram ||
      old.view.span != view.span ||
      old.view.now != view.now ||
      old.view.style != view.style ||
      old.view.band != view.band ||
      old.view.formatTime != view.formatTime ||
      old.view.formatFrequency != view.formatFrequency ||
      old.devicePixelRatio != devicePixelRatio ||
      old.textScaler != textScaler;
}
