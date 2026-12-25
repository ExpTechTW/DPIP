import 'package:flutter/widgets.dart';

/// A plot's text, laid out once and kept for as long as every paint uses it:
/// layout is the dear part of a label, and few change from paint to paint.
final class PlotLabels {
  /// How far from the plot's left edge the labels of the vertical axes start.
  static const inset = 4.0;

  TextStyle? _style;
  TextScaler _scaler = TextScaler.noScaling;
  Map<String, TextPainter> _kept = {};
  Map<String, TextPainter> _used = {};

  /// Starts a paint.
  void begin(TextStyle style, TextScaler scaler) {
    if (style == _style && scaler == _scaler) return;
    dispose();
    _style = style;
    _scaler = scaler;
  }

  /// The label that reads [text], ready to paint.
  TextPainter operator [](String text) => _used[text] ??=
      _kept.remove(text) ??
      (TextPainter(
        text: TextSpan(text: text, style: _style),
        // Numbers and units; the plots do not mirror.
        textDirection: TextDirection.ltr,
        textScaler: _scaler,
        maxLines: 1,
      )..layout());

  /// Ends a paint: lets go of the labels it had no use for.
  void end() {
    for (final label in _kept.values) {
      label.dispose();
    }
    _kept = _used;
    _used = {};
  }

  void dispose() {
    end();
    end();
  }
}
