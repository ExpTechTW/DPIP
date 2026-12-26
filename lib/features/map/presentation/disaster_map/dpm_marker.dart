/// The badge of the disaster-prevention map: a colour-filled circle with a white
/// glyph, baked to a PNG for the map and drawn as a widget for the legend.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/features/map/presentation/disaster_map/dpm_sub_layer.dart';
import 'package:dpip/shared/color_hex.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

/// The sub-layers' badges as map images.
class DpmMarkerImages {
  /// Rendered marker PNGs, keyed by image id, cached — a badge never changes.
  // Baked bitmaps carry the corrected colours painted into them, so they
  // must be re-baked when the setting moves — see [VisionCache].
  final Map<String, Uint8List> _images = {};
  ColorVision? _vision;

  /// The image id of the badge of [subId] — of one [type] of it, when given.
  static String idOf(String subId, {int? type}) =>
      type == null ? 'dpm-marker-$subId' : 'dpm-marker-$subId-$type';

  /// Adds the badge of [sub] to the map's style, and one more for every entry of
  /// [typeColors] (type code → colour).
  Future<void> register(
    MapLibreMapController controller,
    DpmSubLayerBase sub, {
    required Map<int, String> typeColors,
  }) async {
    final markerId = idOf(sub.id);
    if (_vision != AppColorVision.current) {
      _images.clear();
      _vision = AppColorVision.current;
    }
    final bytes = _images[markerId] ??= await _renderMarker(
      sub.icon,
      sub.color,
    );
    await controller.addImage(markerId, bytes);
    for (final entry in typeColors.entries) {
      final typeId = idOf(sub.id, type: entry.key);
      final typeBytes = _images[typeId] ??= await _renderMarker(
        sub.icon,
        entry.value,
      );
      await controller.addImage(typeId, typeBytes);
    }
  }
}

/// Bakes a colour-filled circle badge with a white icon glyph into a PNG —
/// MapLibre symbol icons need a raster image, not a widget, and colouring
/// only the glyph (leaving the badge fill per sub-layer) needs two-tone
/// paint that a single `sdf` recolour can't do, so the whole marker (badge +
/// glyph) is drawn once per sub-layer and cached in [DpmMarkerImages].
Future<Uint8List> _renderMarker(IconData icon, String colorHex) async {
  const size = 96.0;
  const center = Offset(size / 2, size / 2);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);

  final fill = Paint()
    ..color = colorFromHexRgb(colorHex) ?? Colors.grey
    ..style = PaintingStyle.fill;
  canvas.drawCircle(center, size * 0.42, fill);

  final stroke = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeWidth = size * 0.05;
  canvas.drawCircle(center, size * 0.42, stroke);

  final textPainter = TextPainter(textDirection: TextDirection.ltr)
    ..text = TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        fontSize: size * 0.46,
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        color: Colors.white,
      ),
    )
    ..layout();
  try {
    textPainter.paint(
      canvas,
      center - Offset(textPainter.width / 2, textPainter.height / 2),
    );
  } finally {
    textPainter.dispose();
  }

  final picture = recorder.endRecording();
  final ui.Image image;
  try {
    image = await picture.toImage(size.toInt(), size.toInt());
  } finally {
    picture.dispose();
  }
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

/// Mirrors the map marker's look — colour badge + white icon glyph — so the
/// legend reads as the same mark.
class DpmBadgeSwatch extends StatelessWidget {
  const DpmBadgeSwatch({
    super.key,
    required this.color,
    required this.icon,
    required this.size,
  });

  final Color color;
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: Icon(icon, size: size * 0.65, color: Colors.white),
    );
  }
}
