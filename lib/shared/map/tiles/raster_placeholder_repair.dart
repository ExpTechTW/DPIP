/// Replaces the radar endpoint's broken empty tile with one every decoder reads.
library;

import 'dart:convert';
import 'dart:typed_data';

/// The radar endpoint uses this exact 35-byte body as an empty tile while
/// declaring it `image/webp`. It resembles a 1x1 GIF but has no colour
/// table, so Apple's ImageIO rejects it. A wide L1 warm can otherwise feed
/// thousands of identical failures into MapLibre's decode workers when the
/// map surface returns, starving rendering without a Dart exception.
///
/// Match the whole body, not merely the GIF header: valid GIF tiles must
/// remain byte-for-byte untouched. The second exact match upgrades the
/// accidentally shipped opaque-black placeholder from the first repair.
/// Existing L2 rows are repaired when read, while new network/app writes
/// persist the transparent replacement.
({Uint8List bytes, String? contentType}) repairRasterPlaceholder(
  Uint8List bytes,
  String? contentType,
) {
  if (!_bytesEqual(bytes, _malformedEmptyGif) &&
      !_bytesEqual(bytes, _opaqueBlackPlaceholderPng)) {
    return (bytes: bytes, contentType: contentType);
  }
  return (bytes: _transparentPng, contentType: 'image/png');
}

bool _bytesEqual(Uint8List bytes, Uint8List expected) {
  if (bytes.length != expected.length) return false;
  for (var i = 0; i < bytes.length; i++) {
    if (bytes[i] != expected[i]) return false;
  }
  return true;
}

final Uint8List _malformedEmptyGif = base64Decode(
  'R0lGODlhAQABAAAAACH5BAEAAAAALAAAAAABAAEAAAIBADs=',
);

/// The previous placeholder was valid PNG but its grayscale-alpha pixel was
/// `(black, 255)`: fully opaque. MapLibre correctly stretched that one pixel
/// across a whole tile, producing the large black rectangles seen on-map.
final Uint8List _opaqueBlackPlaceholderPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+'
  'A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

/// Valid 1x1 RGBA PNG whose pixel is `(0, 0, 0, 0)`.
///
/// Keep the source string as the cache version. Dart hot reload preserves
/// static field values, so comparing it before returning the decoded bytes
/// also replaces the old placeholder without requiring a process restart.
const String _transparentPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVR4nGNgAAIAAAUA'
    'AXpeqz8AAAAASUVORK5CYII=';
String? _transparentPngVersion;
Uint8List? _transparentPngBytes;

Uint8List get _transparentPng {
  if (_transparentPngVersion != _transparentPngBase64) {
    _transparentPngBytes = base64Decode(_transparentPngBase64);
    _transparentPngVersion = _transparentPngBase64;
  }
  return _transparentPngBytes!;
}
