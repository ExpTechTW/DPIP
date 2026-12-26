/// Whether the detailed OSM overlay is on, and which of its groups are drawn.
library;

import 'dart:async';

import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_layer_groups.dart';
import 'package:material_ui/material_ui.dart';

/// State shared by the base-map menu and the native style owner.
///
/// Both the on/off switch and the per-group selection are persisted, so a
/// choice made in the menu is still in effect the next time this surface is
/// opened. [forceEnabled] is a per-entry override on top of that — the
/// disaster-prevention layer forces OSM on for the street/building context it
/// needs — not the saved preference itself; it never overwrites what's stored.
class GsiOverlayController extends ChangeNotifier {
  GsiOverlayController(
    this._settings, {
    this.mutuallyExclusiveTerrain,
    bool forceEnabled = false,
  }) : _enabled =
           forceEnabled ||
           (_settings.getBool(SettingKeys.mapGsiEnabled) ?? false),
       _groups = _loadGroups(_settings) {
    if (_enabled) mutuallyExclusiveTerrain?.value = false;
  }

  final SettingsStore _settings;
  final ValueNotifier<bool>? mutuallyExclusiveTerrain;
  bool _enabled;
  final Set<GsiLayerGroup> _groups;
  int _revision = 0;

  bool get enabled => _enabled;
  int get revision => _revision;
  int get enabledGroupCount => _groups.length;

  bool groupEnabled(GsiLayerGroup group) => _groups.contains(group);

  /// The saved group set, or every group but [gsiDefaultDisabledGroups] on a
  /// first run. A stale saved name (a group renamed or removed since) is
  /// dropped rather than crashing, matching the tolerance every other
  /// id-list setting in the app already gives a saved value that outgrew it.
  static Set<GsiLayerGroup> _loadGroups(SettingsStore settings) {
    final saved = settings.getStringList(SettingKeys.mapGsiEnabledGroups);
    if (saved == null) {
      return {...GsiLayerGroup.values}..removeAll(gsiDefaultDisabledGroups);
    }
    final byName = {
      for (final group in GsiLayerGroup.values) group.name: group,
    };
    return {for (final name in saved) ?byName[name]};
  }

  void setEnabled(bool value) {
    // The vector overlay already supplies its own land / road surface. Drawing
    // hillshade below it both wastes a DEM viewport and muddies that surface,
    // so selecting OSM turns terrain off in the same synchronous UI update.
    // The scaffold performs the inverse edge (terrain on -> OSM off).
    if (value) mutuallyExclusiveTerrain?.value = false;
    if (_enabled == value) return;
    _enabled = value;
    _revision++;
    unawaited(_settings.setBool(SettingKeys.mapGsiEnabled, value));
    notifyListeners();
  }

  void setGroupEnabled(GsiLayerGroup group, bool value) {
    final changed = value ? _groups.add(group) : _groups.remove(group);
    if (!changed) return;
    _revision++;
    _persistGroups();
    notifyListeners();
  }

  void restoreAll() {
    if (_groups.length == GsiLayerGroup.values.length) return;
    _groups.addAll(GsiLayerGroup.values);
    _revision++;
    _persistGroups();
    notifyListeners();
  }

  void _persistGroups() {
    unawaited(
      _settings.setStringList(SettingKeys.mapGsiEnabledGroups, [
        for (final group in _groups) group.name,
      ]),
    );
  }
}

/// Makes the one scaffold-owned controller available to every layer menu
/// without widening [MapLayer.buildTopTrailingChrome] for another base option.
class GsiOverlayScope extends InheritedNotifier<GsiOverlayController> {
  const GsiOverlayScope({
    super.key,
    required GsiOverlayController controller,
    required super.child,
  }) : super(notifier: controller);

  static GsiOverlayController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GsiOverlayScope>()?.notifier;
}
