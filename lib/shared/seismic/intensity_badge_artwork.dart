/// What the locally drawn intensity badges share — the report's square and the
/// monitor's circle: baking a named set of icons once, and the level label in
/// the middle of each.
library;

import 'dart:typed_data';

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:flutter/painting.dart';

/// A named set of icons, baked to PNG bytes on the first use.
class BakedIconSet {
  BakedIconSet(this.names, this._bake);

  final List<String> names;
  final Future<Uint8List> Function(String name) _bake;

  // Baked bitmaps carry the corrected colours painted into them, so they
  // must be re-baked when the setting moves — see [VisionCache].
  Map<String, Uint8List>? _cache;
  ColorVision? _cachedFor;

  /// Every icon in [names], cached after the first call.
  Future<Map<String, Uint8List>> renderAll() async {
    if (_cachedFor != AppColorVision.current) _cache = null;
    _cachedFor = AppColorVision.current;
    return _cache ??= await _renderAll();
  }

  Future<Map<String, Uint8List>> _renderAll() async {
    final icons = <String, Uint8List>{};
    for (final name in names) {
      icons[name] = await _bake(name);
    }
    return icons;
  }
}

/// Paints [text] in the middle of a [size]-pixel badge, at [fraction] of its
/// size and never wider than that.
///
/// Shrink-to-fit: this Canvas text has no BuildContext/widget-tree font
/// resolution to fall back on, and a font lacking the superscript ± glyph in
/// 5⁻/5⁺/6⁻/6⁺ can substitute a full-width fallback box for it — so measure at
/// the natural size and back off proportionally rather than assume any fixed
/// size safely fits every label/font combination.
void paintBadgeLabel(
  Canvas canvas,
  String text, {
  required double size,
  required double fraction,
  required Color color,
}) {
  TextPainter layOut(double fontSize) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: FontWeight.bold,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  final natural = size * fraction;
  var label = layOut(natural);
  if (label.width > natural) label = layOut(natural * (natural / label.width));
  label.paint(
    canvas,
    Offset(size / 2, size / 2) - Offset(label.width / 2, label.height / 2),
  );
}
