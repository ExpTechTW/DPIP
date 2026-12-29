/// Radar echo colour palettes and the client-side recolour of echo tiles.
///
/// The echo tiles are server-rendered WebP whose colours are a continuous
/// interpolation of CWA's reflectivity anchors. The server renders one
/// palette only, so a second palette has to be applied here, at the tile
/// boundary: the pixels are decoded, each colour is mapped back to the dBZ
/// it encodes, and re-encoded in the chosen palette.
///
/// **The store keeps the originals.** Recolouring happens on the serve path
/// only — a demand, a warm, or a fetch that would otherwise hand the tile to
/// the map — so switching palettes never needs to rewrite the cache, and a
/// palette switch is undone by dropping the in-memory mirror and re-serving.
///
/// **Presets.** Three built-in ramps plus a custom one:
/// - standard: CWA's published colours (server rendering, untouched);
/// - highContrast: ten hard bands — blues for 0–35 dBZ, then yellow at 35,
///   orange at 40, red at 45, and purple-red steps at 50, 55 and 60 through
///   65 dBZ;
/// - redGreen: a single monotonic brightness ramp (cold dark blue to
///   near-white), so the ordering survives red-green deficiency, where CWA's
///   green→yellow→orange→red run collapses;
/// - custom: user-edited colours on nine fixed dBZ anchors, interpolated
///   continuously like the built-ins.
library;

import 'dart:async';
import 'dart:io' show ZLibEncoder;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dpip/core/logging/log.dart';
import 'package:flutter/foundation.dart';

/// A radar echo colour palette.
enum RadarPalette {
  /// CWA's published echo palette — the server's rendering, untouched.
  standard,

  /// Ten hard bands with no blended hues: very pale blue → light blue →
  /// bright blue → deep blue for 0–35 dBZ, yellow at 35, orange at 40, red at
  /// 45, then purple-red steps at 50, 55 and 60 through 65 dBZ.
  highContrast,

  /// The red-green weakness brightness ramp (formerly "colourblind").
  redGreen,

  /// A user-edited ramp on [RadarPaletteTransform.customDbz] anchors.
  custom;

  /// The persisted token. [standard] is stored as absence, so the default is
  /// a missing key rather than a magic string.
  String get token => name;

  static RadarPalette fromToken(String? token) => switch (token) {
    'highContrast' || 'jma' => RadarPalette.highContrast,
    // `colorblind` was the draft token before the ramp was named for what it
    // helps; keep reading it so a dev build keeps its choice.
    'redGreen' || 'colorblind' => RadarPalette.redGreen,
    'custom' => RadarPalette.custom,
    _ => RadarPalette.standard,
  };
}

/// The radar palette the app is currently serving, readable without a
/// [BuildContext] — the tile cache has no context, and the layers that set
/// the palette are the ones that must not be able to disagree with it.
///
/// Same shape as [AppColorVision]: the controller installs the value at
/// startup and the palette switch installs it again; everything else reads
/// it. Widgets rebuild through their own notifiers.
abstract final class RadarPaletteTransform {
  /// The installed palette, as a notifier so a mounted surface can drop the
  /// frame it holds and re-ask the cache for the other palette's tiles.
  static final ValueNotifier<RadarPalette> notifier =
      ValueNotifier<RadarPalette>(RadarPalette.standard);

  /// The installed custom anchors, separate from [notifier] because editing a
  /// custom colour keeps the palette at [RadarPalette.custom] while changing
  /// what its tiles look like.
  static final ValueNotifier<List<(double, String)>> _customNotifier =
      ValueNotifier<List<(double, String)>>(defaultCustomAnchors);

  /// Fires on any palette or custom-ramp change — the signal mounted maps
  /// listen to so old-colour tiles are dropped and re-served.
  static Listenable get changes =>
      Listenable.merge([notifier, _customNotifier]);

  /// The palette currently being served.
  static RadarPalette get current => notifier.value;

  /// Whether serving should recolour the server's tiles. Only the standard
  /// palette can be served untouched, because it is the server's own ramp.
  static bool get active => notifier.value != RadarPalette.standard;

  /// The anchors currently installed for [RadarPalette.custom].
  static List<(double, String)> get customAnchors => _customNotifier.value;

  /// Publishes [palette], optionally with new custom anchors. Clears the
  /// per-colour memo so a different ramp never reuses the previous mapping.
  static void install(
    RadarPalette palette, {
    List<(double, String)>? customAnchors,
  }) {
    if (customAnchors != null) {
      _customNotifier.value = List.unmodifiable(customAnchors);
    }
    notifier.value = palette;
    _colorCache.clear();
  }

  /// dBZ anchors of CWA's published echo palette, in ascending order. The
  /// server interpolates between these continuously; the dense source LUT
  /// below mirrors that so a tile colour can be read back as a dBZ.
  static const List<(double, String)> standardAnchors = [
    (0, '#00FFFF'),
    (5, '#00A3FF'),
    (10, '#005BFF'),
    (15, '#0000FF'),
    (20, '#00D300'),
    (25, '#00A000'),
    (30, '#CCEA00'),
    (35, '#FFD300'),
    (40, '#FF8800'),
    (45, '#FF1800'),
    (50, '#D30000'),
    (55, '#A00000'),
    (60, '#EA00CC'),
    (65, '#9600FF'),
  ];

  /// dBZ anchors of the high-contrast palette. Each colour appears twice, at
  /// the start and end of its band, so the boundary is a hard step — no
  /// blended hues between bands. Ten bands spanning 0–65 dBZ:
  /// 0–10 very pale blue, 10–20 light blue, 20–30 bright blue, 30–35 deep
  /// blue, 35–40 yellow, 40–45 orange, 45–50 red, 50–55 purple-red, 55–60
  /// deep purple-red and 60–65 dark purple-red. The whole 0–35 dBZ range stays
  /// in the blues (drizzle through steady moderate rain); yellow never appears
  /// before 35 dBZ and red never before 45 dBZ.
  static const List<(double, String)> highContrastAnchors = [
    (0, '#E1F5FE'),
    (10, '#E1F5FE'),
    (10, '#81D4FA'),
    (20, '#81D4FA'),
    (20, '#29B6F6'),
    (30, '#29B6F6'),
    (30, '#1565C0'),
    (35, '#1565C0'),
    (35, '#FFEB3B'),
    (40, '#FFEB3B'),
    (40, '#FF9800'),
    (45, '#FF9800'),
    (45, '#E53935'),
    (50, '#E53935'),
    (50, '#AD1457'),
    (55, '#AD1457'),
    (55, '#8E0B5E'),
    (60, '#8E0B5E'),
    (60, '#6A004A'),
    (65, '#6A004A'),
  ];

  /// dBZ anchors of the red-green weakness ramp, in ascending order. A single
  /// monotonic brightness ladder: cold dark blue at the weak end to near-white
  /// at the strong end, with hue only as support.
  static const List<(double, String)> redGreenAnchors = [
    (0, '#26365F'),
    (10, '#2F5AA8'),
    (20, '#4A78B5'),
    (30, '#6E8E9E'),
    (40, '#A39A6A'),
    (50, '#D6AE47'),
    (55, '#F5CE3A'),
    (60, '#FFE774'),
    (65, '#FFF8D6'),
  ];

  /// Fixed dBZ anchors of the custom ramp — the same nine positions as the
  /// red-green ramp, so the editor is a row of colour stops, not a numeric
  /// form. Interpolation between them is continuous.
  static const List<double> customDbz = [0, 10, 20, 30, 40, 50, 55, 60, 65];

  /// The custom ramp before the user edits it: CWA's colours sampled at
  /// [customDbz], so the first look is familiar.
  static const List<String> defaultCustomColors = [
    '#00FFFF',
    '#005BFF',
    '#00D300',
    '#CCEA00',
    '#FF8800',
    '#D30000',
    '#A00000',
    '#EA00CC',
    '#9600FF',
  ];

  static List<(double, String)> get defaultCustomAnchors => [
    for (var i = 0; i < customDbz.length; i++)
      (customDbz[i], defaultCustomColors[i]),
  ];

  static final RegExp _hexColor = RegExp(r'^#[0-9a-fA-F]{6}$');

  /// Whether [hex] is an opaque `#RRGGBB` colour string.
  static bool isHexColor(String? hex) => hex != null && _hexColor.hasMatch(hex);

  /// Normalises a stored custom colour list, upper-cased, or null when it is
  /// missing, the wrong length or holds a malformed colour. A damaged setting
  /// falls back to the default ramp instead of painting nonsense.
  static List<String>? normalizeCustomColors(List<String>? colors) {
    if (colors == null || colors.length != customDbz.length) return null;
    final out = <String>[];
    for (final color in colors) {
      if (!isHexColor(color)) return null;
      out.add(color.toUpperCase());
    }
    return out;
  }

  /// Pairs [colors] (aligned with [customDbz]) into interpolation anchors.
  static List<(double, String)> customAnchorsFromColors(List<String> colors) =>
      [for (var i = 0; i < customDbz.length; i++) (customDbz[i], colors[i])];

  /// The colour anchors of [palette], in ascending dBZ order — the same
  /// stops the legend uses, so a preview swatch built from them cannot
  /// advertise a ramp the tiles do not paint.
  static List<(double, String)> anchorsFor(RadarPalette palette) =>
      switch (palette) {
        RadarPalette.standard => standardAnchors,
        RadarPalette.highContrast => highContrastAnchors,
        RadarPalette.redGreen => redGreenAnchors,
        RadarPalette.custom => customAnchors,
      };

  /// The anchors the tile recolour is painting right now.
  static List<(double, String)> get activeAnchors => anchorsFor(current);

  /// Normalised positions of [anchorsFor]'s anchors for a gradient preview.
  /// Duplicate dBZ values (the high-contrast hard steps) therefore land on the
  /// same stop and paint a crisp edge rather than a blended band.
  static List<double> gradientStopsFor(RadarPalette palette) {
    final anchors = anchorsFor(palette);
    final first = anchors.first.$1;
    final span = anchors.last.$1 - first;
    if (span <= 0) return [for (final _ in anchors) 1.0];
    return [
      for (final (dbz, _) in anchors)
        ((dbz - first) / span).clamp(0.0, 1.0).toDouble(),
    ];
  }

  /// [activeAnchors] with hard-step duplicates collapsed to the colour after
  /// the step, for legends and gradients that print one label per row. The
  /// tile interpolation still uses the full list so the step stays sharp.
  static List<(double, String)> get activeLegendAnchors {
    final anchors = activeAnchors;
    final out = <(double, String)>[];
    for (var i = 0; i < anchors.length; i++) {
      if (i + 1 < anchors.length && anchors[i + 1].$1 == anchors[i].$1) {
        continue;
      }
      out.add(anchors[i]);
    }
    return out;
  }

  /// Dense source palette: one RGB triple per 0.25 dBZ, interpolated between
  /// the CWA anchors the way the server renders it. A tile colour is read
  /// back by nearest entry.
  static final List<(int, int, int)> _sourceDense = _buildSourceDense();

  static List<(int, int, int)> _buildSourceDense() {
    final out = <(int, int, int)>[];
    for (var i = 0; i <= 260; i++) {
      out.add(_interpolateAnchor(standardAnchors, i * 0.25));
    }
    return out;
  }

  static (int, int, int) _interpolateAnchor(
    List<(double, String)> anchors,
    double dbz,
  ) {
    if (dbz <= anchors.first.$1) return _hexRgb(anchors.first.$2);
    for (var i = 0; i < anchors.length - 1; i++) {
      final (loDbz, loHex) = anchors[i];
      final (hiDbz, hiHex) = anchors[i + 1];
      // A zero-length segment is a hard step: the pair (dbz, before) then
      // (dbz, after) must not interpolate across its boundary.
      if (hiDbz == loDbz) continue;
      if (dbz < hiDbz || i == anchors.length - 2) {
        final t = ((dbz - loDbz) / (hiDbz - loDbz)).clamp(0.0, 1.0).toDouble();
        return _mix(_hexRgb(loHex), _hexRgb(hiHex), t);
      }
    }
    return _hexRgb(anchors.last.$2);
  }

  static (int, int, int) _mix((int, int, int) a, (int, int, int) b, double t) =>
      (
        _clamp255(a.$1 + (b.$1 - a.$1) * t),
        _clamp255(a.$2 + (b.$2 - a.$2) * t),
        _clamp255(a.$3 + (b.$3 - a.$3) * t),
      );

  static (int, int, int) _hexRgb(String hex) {
    final v = int.parse(hex.substring(1), radix: 16);
    return ((v >> 16) & 0xff, (v >> 8) & 0xff, v & 0xff);
  }

  static int _clamp255(double v) => v.round().clamp(0, 255);

  /// Recolour cache, keyed by the source RGBA word. A tile carries at most
  /// ~80 distinct colours, so this is a handful of entries per tile and the
  /// whole session's echo collapses into a few hundred.
  static final Map<int, int> _colorCache = {};

  /// The colour a source RGBA word becomes under the installed palette, or
  /// the word itself for transparent pixels.
  ///
  /// Pure and synchronous: the decode/encode around it is the expensive
  /// part, the mapping is a table lookup.
  static int mapColor(int rgba) {
    if ((rgba & 0xff) == 0) return rgba;
    final cached = _colorCache[rgba];
    if (cached != null) return cached;
    final (r, g, b) = (
      (rgba >> 24) & 0xff,
      (rgba >> 16) & 0xff,
      (rgba >> 8) & 0xff,
    );
    var best = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < _sourceDense.length; i++) {
      final (sr, sg, sb) = _sourceDense[i];
      final d =
          ((r - sr) * (r - sr) + (g - sg) * (g - sg) + (b - sb) * (b - sb))
              .toDouble();
      if (d < bestDist) {
        bestDist = d;
        best = i;
      }
    }
    final (tr, tg, tb) = _interpolateAnchor(activeAnchors, best * 0.25);
    final result = (tr << 24) | (tg << 16) | (tb << 8) | (rgba & 0xff);
    _colorCache[rgba] = result;
    return result;
  }

  /// Decode a radar tile, recolour it, and re-encode it as an indexed PNG.
  ///
  /// Returns null when the bytes do not decode or are not a 256×256 tile —
  /// the caller then serves the original, which is the only safe fallback.
  ///
  /// The engine's PNG encoder only emits RGBA PNG, which is several times
  /// larger than a radar tile needs: the echo collapses to a handful of
  /// palette colours, so the output is written here as an indexed (PNG-8)
  /// image with one byte per pixel. That keeps the native L1 mirror — capped
  /// in bytes — holding more tiles than an RGBA PNG would allow. A tile with
  /// more than 256 mapped colours falls back to the engine's RGBA encoder.
  static Future<Uint8List?> recolor(Uint8List bytes) async {
    if (bytes.isEmpty) return null;
    await _gate.acquire();
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        final image = frame.image;
        if (image.width != 256 || image.height != 256) {
          image.dispose();
          return null;
        }
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        if (data == null) return null;
        final pixels = data.buffer.asUint8List();
        final mapped = Uint8List(pixels.length);
        final paletteIndex = <int, int>{};
        final palette = <int>[];
        var overflow = false;
        for (var i = 0; i < pixels.length; i += 4) {
          final rgba =
              (pixels[i] << 24) |
              (pixels[i + 1] << 16) |
              (pixels[i + 2] << 8) |
              pixels[i + 3];
          final target = mapColor(rgba);
          mapped[i] = (target >> 24) & 0xff;
          mapped[i + 1] = (target >> 16) & 0xff;
          mapped[i + 2] = (target >> 8) & 0xff;
          mapped[i + 3] = target & 0xff;
          if (!overflow && !paletteIndex.containsKey(target)) {
            if (palette.length == 256) {
              overflow = true;
            } else {
              paletteIndex[target] = palette.length;
              palette.add(target);
            }
          }
        }
        if (overflow) return await _encodeRgbaPng(mapped);
        return _encodeIndexedPng(mapped, paletteIndex, palette);
      } finally {
        codec.dispose();
      }
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'RadarPaletteTransform.recolor');
      return null;
    } finally {
      _gate.release();
    }
  }

  /// The engine fallback for the rare tile with more than 256 mapped colours.
  static Future<Uint8List?> _encodeRgbaPng(Uint8List rgba) async {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      256,
      256,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final forged = await completer.future;
    final out = await forged.toByteData(format: ui.ImageByteFormat.png);
    forged.dispose();
    if (out == null) return null;
    return out.buffer.asUint8List();
  }

  /// Writes a 256×256 indexed PNG-8 from the mapped RGBA pixels.
  static Uint8List _encodeIndexedPng(
    Uint8List rgba,
    Map<int, int> paletteIndex,
    List<int> palette,
  ) {
    const size = 256;
    final indices = Uint8List(size * size);
    for (var p = 0, i = 0; p < indices.length; p++, i += 4) {
      final rgbaWord =
          (rgba[i] << 24) |
          (rgba[i + 1] << 16) |
          (rgba[i + 2] << 8) |
          rgba[i + 3];
      indices[p] = paletteIndex[rgbaWord]!;
    }
    // Filter type 0 for every row: the palette indices repeat across flat
    // colour bands, which zlib compresses very well without filtering.
    final rowLength = size + 1;
    final raw = Uint8List(size * rowLength);
    for (var y = 0; y < size; y++) {
      final row = y * rowLength;
      raw[row] = 0;
      raw.setRange(row + 1, row + 1 + size, indices, y * size);
    }
    final compressed = ZLibEncoder(level: 6).convert(raw);
    final out = BytesBuilder(copy: false);
    out.add(const [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
    final ihdr = ByteData(13)
      ..setUint32(0, size)
      ..setUint32(4, size)
      ..setUint8(8, 8) // bit depth
      ..setUint8(9, 3) // indexed colour
      ..setUint8(10, 0)
      ..setUint8(11, 0)
      ..setUint8(12, 0);
    _addPngChunk(out, 'IHDR', ihdr.buffer.asUint8List());
    final plte = Uint8List(palette.length * 3);
    for (var i = 0; i < palette.length; i++) {
      final color = palette[i];
      plte[i * 3] = (color >> 24) & 0xff;
      plte[i * 3 + 1] = (color >> 16) & 0xff;
      plte[i * 3 + 2] = (color >> 8) & 0xff;
    }
    _addPngChunk(out, 'PLTE', plte);
    var transparent = false;
    for (final color in palette) {
      if ((color & 0xff) != 0xff) {
        transparent = true;
        break;
      }
    }
    if (transparent) {
      final trns = Uint8List(palette.length);
      for (var i = 0; i < palette.length; i++) {
        trns[i] = palette[i] & 0xff;
      }
      _addPngChunk(out, 'tRNS', trns);
    }
    _addPngChunk(out, 'IDAT', compressed);
    _addPngChunk(out, 'IEND', const []);
    return out.takeBytes();
  }

  static final Uint32List _crcTable = _makeCrcTable();

  static Uint32List _makeCrcTable() {
    final table = Uint32List(256);
    for (var n = 0; n < 256; n++) {
      var c = n;
      for (var k = 0; k < 8; k++) {
        c = (c & 1) != 0 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
      }
      table[n] = c;
    }
    return table;
  }

  static int _crc32(Uint8List bytes) {
    var c = 0xffffffff;
    for (final b in bytes) {
      c = _crcTable[(c ^ b) & 0xff] ^ (c >>> 8);
    }
    return (c ^ 0xffffffff) & 0xffffffff;
  }

  static void _addPngChunk(BytesBuilder out, String type, List<int> data) {
    final length = ByteData(4)..setUint32(0, data.length);
    out.add(length.buffer.asUint8List());
    final typeBytes = Uint8List.fromList(type.codeUnits);
    out.add(typeBytes);
    out.add(data);
    final crcInput = Uint8List(typeBytes.length + data.length)
      ..setRange(0, typeBytes.length, typeBytes)
      ..setRange(typeBytes.length, typeBytes.length + data.length, data);
    final crc = ByteData(4)..setUint32(0, _crc32(crcInput));
    out.add(crc.buffer.asUint8List());
  }

  /// Serialises the decode/re-encode work so a viewport of tiles does not
  /// spawn dozens of Skia round-trips at once. Four at a time still turns a
  /// full viewport around in well under a second.
  static final _gate = _TransformGate(4);
}

/// Bounded concurrency for recolour work.
final class _TransformGate {
  _TransformGate(this.limit);

  final int limit;
  int _active = 0;
  final List<Completer<void>> _waiters = [];

  Future<void> acquire() {
    if (_active < limit) {
      _active++;
      return Future<void>.value();
    }
    final completer = Completer<void>();
    _waiters.add(completer);
    return completer.future;
  }

  void release() {
    if (_waiters.isNotEmpty) {
      _waiters.removeAt(0).complete();
    } else {
      _active--;
    }
  }
}
