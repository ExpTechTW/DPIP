/// The radar echo colour palette, persisted across launches.
///
/// Installs the saved palette (and the saved custom ramp, if valid) into
/// [RadarPaletteTransform] before the first frame, so the home backdrop and
/// the map serve the same echo the user chose. The setting lives on the
/// display settings page; this controller is the single write path — the radar
/// layer reads the installed palette and never persists it itself.
///
/// [RadarPalette.standard] is stored as absence, so the default is a missing
/// key rather than a magic string.
library;

import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/shared/map/radar_palette.dart';
import 'package:flutter/foundation.dart';

class RadarPaletteController extends ChangeNotifier {
  RadarPaletteController(this._settings) {
    // Install before the first frame so the home backdrop's first echo is
    // already the palette the user chose.
    RadarPaletteTransform.install(palette, customAnchors: customAnchors);
  }

  final SettingsStore _settings;

  /// The saved radar palette.
  RadarPalette get palette =>
      RadarPalette.fromToken(_settings.getString(SettingKeys.mapRadarPalette));

  /// The custom ramp colours, aligned with
  /// [RadarPaletteTransform.customDbz]. A missing or damaged value falls back
  /// to the default custom ramp.
  List<String> get customColors =>
      RadarPaletteTransform.normalizeCustomColors(
        _settings.getStringList(SettingKeys.mapRadarPaletteCustom),
      ) ??
      RadarPaletteTransform.defaultCustomColors;

  /// The custom ramp anchors currently in effect.
  List<(double, String)> get customAnchors =>
      RadarPaletteTransform.customAnchorsFromColors(customColors);

  Future<void> set(RadarPalette next) async {
    if (next == palette) return;
    RadarPaletteTransform.install(next, customAnchors: customAnchors);
    if (next == RadarPalette.standard) {
      await _settings.remove(SettingKeys.mapRadarPalette);
    } else {
      await _settings.setString(SettingKeys.mapRadarPalette, next.token);
    }
    notifyListeners();
  }

  /// Saves an edited custom ramp and selects [RadarPalette.custom].
  ///
  /// Invalid colours are ignored in favour of the last valid ramp: the editor
  /// validates before calling, and a hand-edited store must not paint a
  /// half-broken gradient. The default ramp is stored as absence so "reset"
  /// really returns to the built-in default.
  Future<void> saveCustomColors(List<String> colors) async {
    final normalized =
        RadarPaletteTransform.normalizeCustomColors(colors) ??
        RadarPaletteTransform.defaultCustomColors;
    final isDefault = listEquals(
      normalized,
      RadarPaletteTransform.defaultCustomColors,
    );
    if (isDefault) {
      await _settings.remove(SettingKeys.mapRadarPaletteCustom);
    } else {
      await _settings.setStringList(
        SettingKeys.mapRadarPaletteCustom,
        normalized,
      );
    }
    await _settings.setString(
      SettingKeys.mapRadarPalette,
      RadarPalette.custom.token,
    );
    RadarPaletteTransform.install(
      RadarPalette.custom,
      customAnchors: RadarPaletteTransform.customAnchorsFromColors(normalized),
    );
    notifyListeners();
  }
}
