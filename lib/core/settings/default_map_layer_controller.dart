/// Persisted defaults for how the Map tab opens (+ bottom-nav chrome).
library;

import 'package:dpip/core/settings/default_map_layer.dart';
import 'package:dpip/core/settings/persisted.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:flutter/foundation.dart';

/// Holds the user's chosen [DefaultMapLayer] and whether the Map tab re-frames
/// Taiwan on every entry, both persisted across launches.
///
/// Drives [MapScaffold]'s initial overlay, the Map tab's bottom-nav icon /
/// label, and what the nav bar hands the map on a tap. Fallback is
/// [DefaultMapLayer.radar] (historical default).
class DefaultMapLayerController extends ChangeNotifier {
  DefaultMapLayerController(this._settings)
    : _layer = PersistedEnum(
        _settings,
        key: SettingKeys.defaultMapLayer,
        values: DefaultMapLayer.values,
        fallback: DefaultMapLayer.radar,
      );

  final SettingsStore _settings;
  final PersistedEnum<DefaultMapLayer> _layer;

  /// The overlay the map tab should open on.
  DefaultMapLayer get layer => _layer.value;

  /// Persists [next] and notifies watchers (nav chrome + map).
  void setLayer(DefaultMapLayer next) {
    if (_layer.set(next)) notifyListeners();
  }

  /// Whether every nav-bar entry to the Map tab frames the whole island.
  ///
  /// Off by default: the map frames Taiwan when it first opens and a later
  /// return keeps wherever the user last panned and zoomed to, so leaving to
  /// check something and coming back does not lose the place being looked at.
  bool get recentersOnTaiwan =>
      _settings.getBool(SettingKeys.mapRecenterTaiwan) ?? false;

  /// Persists [next] (stored as absence when off) and notifies watchers.
  Future<void> setRecentersOnTaiwan(bool next) async {
    if (next == recentersOnTaiwan) return;
    if (next) {
      await _settings.setBool(SettingKeys.mapRecenterTaiwan, true);
    } else {
      await _settings.remove(SettingKeys.mapRecenterTaiwan);
    }
    notifyListeners();
  }
}
