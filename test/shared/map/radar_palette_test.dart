import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dpip/core/settings/radar_palette_controller.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/shared/map/radar_palette.dart';
import 'package:flutter_test/flutter_test.dart';

/// Source palette anchors (CWA) and their red-green weakness counterparts.
const _anchors = <int, int>{
  0x00FFFF00: 0x26365F00, // 0 dBZ cyan -> dark blue
  0x005BFF00: 0x2F5AA800, // 10 dBZ blue -> blue
  0x00FF0000: 0x4A78B500, // 20 dBZ green -> slate blue
  0xFFD30000: 0x89948400, // 35 dBZ yellow -> olive (interpolated)
  0xD3000000: 0xD6AE4700, // 50 dBZ dark red -> amber
  0xEA00CC00: 0xFFE77400, // 60 dBZ magenta -> pale yellow
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    RadarPaletteTransform.install(
      RadarPalette.redGreen,
      customAnchors: RadarPaletteTransform.defaultCustomAnchors,
    );
  });
  tearDown(() => RadarPaletteTransform.install(RadarPalette.standard));

  group('RadarPalette.fromToken', () {
    test('parses the persisted token', () {
      expect(RadarPalette.fromToken('redGreen'), RadarPalette.redGreen);
      // The draft token is still readable so early builds keep their choice.
      expect(RadarPalette.fromToken('colorblind'), RadarPalette.redGreen);
      expect(RadarPalette.fromToken('highContrast'), RadarPalette.highContrast);
      // The earlier dev token still selects the high-contrast ramp.
      expect(RadarPalette.fromToken('jma'), RadarPalette.highContrast);
      expect(RadarPalette.fromToken('custom'), RadarPalette.custom);
      expect(RadarPalette.fromToken('standard'), RadarPalette.standard);
      expect(RadarPalette.fromToken(null), RadarPalette.standard);
      expect(RadarPalette.fromToken('cwa'), RadarPalette.standard);
    });
  });

  group('RadarPaletteTransform.mapColor', () {
    test('maps source anchors into the red-green ramp', () {
      for (final entry in _anchors.entries) {
        expect(
          RadarPaletteTransform.mapColor(entry.key | 0xff),
          entry.value | 0xff,
          reason: 'a source echo colour must become its red-green counterpart',
        );
      }
    });

    test('leaves transparent pixels untouched', () {
      expect(RadarPaletteTransform.mapColor(0x00FF0000), 0x00FF0000);
    });

    test('never returns a source-palette colour for a real echo colour', () {
      // 45 dBZ orange-red: between anchors, but the answer must sit on the
      // red-green ramp (amber/orange), never CWA's red.
      final mapped = RadarPaletteTransform.mapColor(0xFF1800FF);
      expect(mapped & 0xffffff00, isNot(0xFF180000));
      expect(mapped & 0xff, 0xff);
    });

    test('high-contrast keeps 0–35 blue, yellow at 35 and red at 45', () {
      RadarPaletteTransform.install(RadarPalette.highContrast);
      final legend = RadarPaletteTransform.activeLegendAnchors;
      expect(
        legend.length,
        11,
        reason: 'ten band starts plus the 65 dBZ end of the ramp',
      );
      expect(legend.map((stop) => stop.$1).toList(), [
        0,
        10,
        20,
        30,
        35,
        40,
        45,
        50,
        55,
        60,
        65,
      ]);
      expect(legend.map((stop) => stop.$2).toList(), [
        '#E1F5FE',
        '#81D4FA',
        '#29B6F6',
        '#1565C0',
        '#FFEB3B',
        '#FF9800',
        '#E53935',
        '#AD1457',
        '#8E0B5E',
        '#6A004A',
        '#6A004A',
      ]);
      expect(
        RadarPaletteTransform.highContrastAnchors.last.$1,
        65,
        reason: 'the high-contrast ramp must reach 65 dBZ',
      );
      // 0–30 dBZ stay in the blue family; 35 dBZ opens yellow, 40 dBZ opens
      // orange, 45 dBZ opens red, and 50/55 dBZ open the purple-red steps.
      expect(RadarPaletteTransform.mapColor(0x00FFFFFF), 0xE1F5FEFF);
      expect(RadarPaletteTransform.mapColor(0x005BFFFF), 0x81D4FAFF);
      expect(RadarPaletteTransform.mapColor(0x00D300FF), 0x29B6F6FF);
      expect(RadarPaletteTransform.mapColor(0xCCEA00FF), 0x1565C0FF);
      expect(RadarPaletteTransform.mapColor(0xFFD300FF), 0xFFEB3BFF);
      expect(RadarPaletteTransform.mapColor(0xFF8800FF), 0xFF9800FF);
      expect(RadarPaletteTransform.mapColor(0xFF1800FF), 0xE53935FF);
      expect(RadarPaletteTransform.mapColor(0xD30000FF), 0xAD1457FF);
      expect(RadarPaletteTransform.mapColor(0xA00000FF), 0x8E0B5EFF);
      expect(RadarPaletteTransform.mapColor(0xEA00CCFF), 0x6A004AFF);
      expect(RadarPaletteTransform.mapColor(0x9600FFFF), 0x6A004AFF);
    });

    test('custom ramp uses its own anchors and invalidates the memo', () {
      expect(RadarPaletteTransform.mapColor(0x00FF00FF), 0x4A78B5FF);
      final custom = [
        for (final color in RadarPaletteTransform.defaultCustomColors) color,
      ];
      custom[2] = '#123456'; // 20 dBZ anchor
      RadarPaletteTransform.install(
        RadarPalette.custom,
        customAnchors: RadarPaletteTransform.customAnchorsFromColors(custom),
      );
      expect(RadarPaletteTransform.mapColor(0x00FF00FF), 0x123456FF);
      expect(RadarPaletteTransform.activeAnchors[2].$2, '#123456');
    });
  });

  group('RadarPaletteTransform custom colours', () {
    test('normalises valid colours and rejects damaged lists', () {
      final valid = RadarPaletteTransform.normalizeCustomColors(
        RadarPaletteTransform.defaultCustomColors,
      );
      expect(valid, isNotNull);
      expect(valid!.first, '#00FFFF');
      expect(RadarPaletteTransform.normalizeCustomColors(['#ffffff']), isNull);
      expect(
        RadarPaletteTransform.normalizeCustomColors([
          for (final _ in RadarPaletteTransform.defaultCustomColors) 'nope',
        ]),
        isNull,
      );
      expect(RadarPaletteTransform.isHexColor('#a1B2c3'), isTrue);
      expect(RadarPaletteTransform.isHexColor('#a1B2c'), isFalse);
    });
  });

  test('controller persists a custom ramp and restores it', () async {
    final store = SettingsStore.inMemory();
    final controller = RadarPaletteController(store);
    final colors = [
      for (final color in RadarPaletteTransform.defaultCustomColors) color,
    ];
    colors[2] = '#123456';
    await controller.saveCustomColors(colors);

    expect(controller.palette, RadarPalette.custom);
    expect(store.getString(SettingKeys.mapRadarPalette), 'custom');
    expect(
      store.getStringList(SettingKeys.mapRadarPaletteCustom)![2],
      '#123456',
    );
    expect(RadarPaletteTransform.current, RadarPalette.custom);
    expect(RadarPaletteTransform.customAnchors[2].$2, '#123456');

    final restored = RadarPaletteController(store);
    expect(restored.palette, RadarPalette.custom);
    expect(restored.customColors[2], '#123456');

    // A damaged stored list falls back to the default rather than painting
    // half a broken ramp.
    store.setStringList(SettingKeys.mapRadarPaletteCustom, ['#000000']);
    expect(restored.customColors, RadarPaletteTransform.defaultCustomColors);
  });

  test('recolor recolours a tile and preserves transparency', () async {
    // A 256x256 tile with a green echo block and a transparent block.
    final pixels = Uint8List(256 * 256 * 4);
    for (var y = 0; y < 256; y++) {
      for (var x = 0; x < 256; x++) {
        final i = (y * 256 + x) * 4;
        if (x < 128) {
          pixels[i] = 0x00; // green (20 dBZ echo)
          pixels[i + 1] = 0xff;
          pixels[i + 2] = 0x00;
          pixels[i + 3] = 0xff;
        } else {
          pixels[i + 3] = 0x00; // transparent
        }
      }
    }
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      256,
      256,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final source = await completer.future;
    final png = await source.toByteData(format: ui.ImageByteFormat.png);
    source.dispose();
    expect(png, isNotNull);

    final forged = await RadarPaletteTransform.recolor(
      png!.buffer.asUint8List(),
    );
    expect(forged, isNotNull);
    // Indexed-colour PNG (colour type 3) with a palette, not an RGBA PNG;
    // this is what keeps a recoloured tile small in the byte-capped L1.
    expect(forged![25], 3, reason: 'PNG IHDR colour type');
    expect(
      forged.length,
      lessThan(png.lengthInBytes),
      reason: 'indexed PNG must be smaller than the RGBA PNG it replaces',
    );

    final codec = await ui.instantiateImageCodec(forged);
    final frame = await codec.getNextFrame();
    final decoded = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    frame.image.dispose();
    codec.dispose();
    final out = decoded!.buffer.asUint8List();
    // Echo block: green becomes the red-green slate-blue anchor.
    expect(out[1], 0x78, reason: 'green channel of the recoloured echo');
    expect(out[2], 0xb5, reason: 'blue channel of the recoloured echo');
    expect(out[3], 0xff);
    // Transparent block stays transparent.
    expect(out[128 * 4 + 3], 0x00);
  });

  test('recolor refuses non-tile dimensions', () async {
    final pixels = Uint8List(16 * 16 * 4);
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      16,
      16,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final source = await completer.future;
    final png = await source.toByteData(format: ui.ImageByteFormat.png);
    source.dispose();
    expect(png, isNotNull);
    expect(
      await RadarPaletteTransform.recolor(png!.buffer.asUint8List()),
      isNull,
    );
  });
}
