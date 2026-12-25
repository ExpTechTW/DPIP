import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:seedlink/src/dsp/spectrogram.dart';

/// Turns columns of a [Spectrogram] into a picture: a pixel wide per column, a
/// pixel high per bin with the lowest at the bottom, transparent where there is
/// a gap.
final class SpectrogramRaster {
  /// The ramp in 256 steps, as premultiplied RGBA in memory order.
  final Uint32List _colors = Uint32List(256);
  List<ui.Color> _ramp = const [];

  Float32List _column = Float32List(0);
  Uint32List _pixels = Uint32List(0);

  /// The picture of the columns [first] to [end] and the bins [firstBin] to
  /// [endBin], at least one of each, with [ramp] from [low] to [high] decibels;
  /// the caller's to dispose. One at a time: the pixels are in a buffer that is
  /// used again.
  Future<ui.Image> render(
    Spectrogram source,
    int first,
    int end, {
    required int firstBin,
    required int endBin,
    required List<ui.Color> ramp,
    required double low,
    required double high,
  }) {
    if (!listEquals(ramp, _ramp)) _setRamp(ramp);
    if (_column.length != source.bins) _column = Float32List(source.bins);
    final width = end - first;
    final height = endBin - firstBin;
    if (_pixels.length < width * height) _pixels = Uint32List(width * height);
    final scale = (_colors.length - 1) / (high - low);
    for (var x = 0; x < width; x++) {
      source.copyColumn(first + x, _column);
      var at = (height - 1) * width + x;
      for (var bin = firstBin; bin < endBin; bin++, at -= width) {
        final level = (_column[bin] - low) * scale;
        _pixels[at] = level.isNaN
            ? 0
            : _colors[level.clamp(0, _colors.length - 1).toInt()];
      }
    }
    return _decode(
      Uint8List.sublistView(_pixels, 0, width * height),
      width,
      height,
    );
  }

  /// `ui.decodeImageFromPixels`, except that a failure reaches the caller; that
  /// one never calls back. (`ui.decodeImageFromPixelsSync` throws on Skia.)
  static Future<ui.Image> _decode(
    Uint8List pixels,
    int width,
    int height,
  ) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(pixels);
    final descriptor = ui.ImageDescriptor.raw(
      buffer,
      width: width,
      height: height,
      pixelFormat: ui.PixelFormat.rgba8888,
    );
    try {
      final codec = await descriptor.instantiateCodec();
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
      buffer.dispose();
    }
  }

  void _setRamp(List<ui.Color> ramp) {
    _ramp = ramp;
    int byte(double channel) => (channel * 255).round();
    for (var i = 0; i < _colors.length; i++) {
      final at = i / (_colors.length - 1) * (ramp.length - 1);
      final from = at.floor().clamp(0, ramp.length - 2);
      final color = ui.Color.lerp(ramp[from], ramp[from + 1], at - from)!;
      _colors[i] =
          byte(color.a) << 24 |
          byte(color.b * color.a) << 16 |
          byte(color.g * color.a) << 8 |
          byte(color.r * color.a);
    }
  }
}
