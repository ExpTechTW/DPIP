/// The RTS monitor's circular discrete-intensity badge artwork, drawn locally
/// instead of shipped as PNGs — the same rationale as
/// [package:dpip/shared/seismic/intensity_icon_renderer.dart], but circular:
/// during a large event the monitor labels each shaking station with its
/// discrete reading, and that badge stays a circle (real-time instrumental
/// data, never the report/rapid-report square) — see `RtsMapLayer`'s class
/// doc.
///
/// Each badge is a full-bleed circle (white on light maps, black on dark)
/// holding a smaller filled circle in the intensity colour, with
/// [Intensity.label]'s level label — coloured via [IntensityColors.onDiscrete]
/// for contrast, the same rule the badge widgets already use.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dpip/shared/map/base/map_icon_png.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/seismic/intensity_badge_artwork.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:flutter/painting.dart';

abstract final class IntensityCircleRenderer {
  /// The icon names: `circle-1`…`circle-9`, plus a `-dark` variant of each.
  /// No `-old` 舊制 forms — unlike a report's wire intensity, a live RTS
  /// reading is never historical, so it's always the current label set.
  static final List<String> names = [
    for (var i = 1; i <= 9; i++) 'circle-$i',
    for (var i = 1; i <= 9; i++) 'circle-$i-dark',
  ];

  static final BakedIconSet _icons = BakedIconSet(names, _paintAndEncode);

  /// Renders every icon in [names] to PNG bytes, cached after the first call.
  static Future<Map<String, Uint8List>> renderAll() => _icons.renderAll();

  static const int _size = 64;

  static Future<Uint8List> _paintAndEncode(String name) {
    final recorder = ui.PictureRecorder();
    _paint(Canvas(recorder), name);
    return encodeIconPng(recorder, _size);
  }

  static void _paint(Canvas canvas, String name) {
    final parts = name.split('-');
    final level = int.parse(parts[1]);
    final dark = parts.contains('dark');
    final size = _size.toDouble();
    final center = Offset(size / 2, size / 2);

    // Outer shell first, then the badge, so the shell shows as a rim — same
    // construction as the square badge, just circular.
    canvas.drawCircle(
      center,
      size / 2,
      Paint()..color = dark ? _black : _white,
    );
    canvas.drawCircle(
      center,
      size / 2 - size * 0.08,
      Paint()..color = IntensityColors.discrete(level),
    );

    paintBadgeLabel(
      canvas,
      Intensity.label(level),
      size: size,
      fraction: 0.5,
      color: IntensityColors.onDiscrete(level),
    );
  }

  static const Color _white = Color(0xFFFFFFFF);
  static const Color _black = Color(0xFF000000);
}
