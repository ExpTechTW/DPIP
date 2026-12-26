/// The basemap state the two report maps — detail and replay — both keep.
library;

import 'dart:async';

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/network/region/region_selection.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/shared/map/base/base_map.dart';
import 'package:dpip/shared/map/base/basemap_overlay_sync.dart';
import 'package:dpip/shared/map/base/map_compass.dart';
import 'package:dpip/shared/map/base/map_style.dart' show townLabelLayerId;
import 'package:dpip/shared/map/camera/camera_fit.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_overlay_controller.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Holds the map controller, the saved basemap toggles and the compass bearing
/// of a [State] that shows a [BaseMap], and keeps the native map in step.
///
/// The host sets [styleLoaded] when its style is in, adds its own layers, then
/// calls [reassertBasemap].
mixin ReportBasemap<T extends StatefulWidget> on State<T> {
  MapLibreMapController? mapController;
  bool styleLoaded = false;

  /// Feeds the Flutter [MapCompass] needle — camera heading, ° clockwise from
  /// north. Kept in sync from [BaseMap.onCameraMove] so the needle tracks
  /// rotation live, matching the map tab's compass.
  final ValueNotifier<double> bearing = ValueNotifier(0);

  /// The three base-map toggles — OSM detailed map, terrain relief, township
  /// names — persisted through the same [SettingKeys] the map tab writes, so a
  /// choice made here is in force on every surface (and survives an app
  /// restart, the settings table being sqlite-backed).
  final ValueNotifier<bool> showTerrain = ValueNotifier(true);
  final ValueNotifier<bool> showTownLabels = ValueNotifier(true);
  late final GsiOverlayController gsi;
  late final SettingsStore _settings;
  final BasemapOverlaySync _basemapSync = BasemapOverlaySync();

  /// Whether the initial style bakes terrain — mirrors the persisted OSM
  /// state at mount (OSM-first styles omit the DEM, see [BaseMap]).
  late final bool initialOsmEnabled;

  /// Serialises basemap-overlay syncs so two rapid toggles cannot interleave
  /// native add/remove calls on the same controller.
  Future<void> _syncChain = Future<void>.value();

  @override
  void initState() {
    super.initState();
    _settings = context.read<SettingsStore>();
    showTerrain.value = _settings.getBool(SettingKeys.mapShowTerrain) ?? true;
    showTownLabels.value =
        _settings.getBool(SettingKeys.mapShowTownLabels) ?? true;
    initialOsmEnabled = _settings.getBool(SettingKeys.mapGsiEnabled) ?? false;
    gsi = GsiOverlayController(
      _settings,
      mutuallyExclusiveTerrain: showTerrain,
    );
    gsi.addListener(_onGsiChanged);
  }

  @override
  void dispose() {
    gsi.removeListener(_onGsiChanged);
    gsi.dispose();
    showTerrain.dispose();
    showTownLabels.dispose();
    bearing.dispose();
    super.dispose();
  }

  void onMapCreated(MapLibreMapController controller) {
    mapController = controller;
  }

  void _onGsiChanged() {
    // The controller cleared [showTerrain] itself when OSM turned on (the
    // vector overlay brings its own land surface); mirror the result.
    _syncBasemapOverlays();
  }

  void setShowTerrain(bool value) {
    // Inverse edge of [GsiOverlayController.setEnabled]: terrain on → OSM off.
    if (value && gsi.enabled) gsi.setEnabled(false);
    if (showTerrain.value == value) return;
    showTerrain.value = value;
    unawaited(_settings.setBool(SettingKeys.mapShowTerrain, value));
    _syncBasemapOverlays();
  }

  void setShowTownLabels(bool value) {
    if (showTownLabels.value == value) return;
    showTownLabels.value = value;
    unawaited(_settings.setBool(SettingKeys.mapShowTownLabels, value));
    _applyTownLabelVisibility();
  }

  /// Puts the saved choices back on a freshly loaded style: a style (re)load
  /// wipes every runtime overlay and resets the base style's township-label
  /// layer to visible.
  void reassertBasemap() {
    _applyTownLabelVisibility();
    _basemapSync.onStyleLoaded(bakedTerrain: !initialOsmEnabled);
    _syncBasemapOverlays();
  }

  /// Pushes the township-label choice onto a live map. The base style's
  /// `town-label` layer survives style reloads, which reset it to visible, so
  /// this also runs after every style load to re-assert the choice.
  void _applyTownLabelVisibility() {
    final controller = mapController;
    if (controller == null) return;
    unawaited(
      controller
          .setLayerVisibility(townLabelLayerId, showTownLabels.value)
          .catchError((Object e, StackTrace st) {
            Log.handle(e, st, 'Failed to sync the township labels');
          }),
    );
  }

  void _syncBasemapOverlays() {
    final controller = mapController;
    if (!mounted || controller == null || !styleLoaded) return;
    final brightness = Theme.of(context).brightness;
    // Pinned to the LB region the user picked, so the OSM/DEM copies come from
    // the same host as the basemap style (see [staticLbOrigin]).
    final region = context.read<RegionSelection>().lb;
    _syncChain = _syncChain.then(
      (_) => _basemapSync.sync(
        controller,
        showTerrain: () => showTerrain.value,
        gsi: gsi,
        brightness: brightness,
        region: region,
        stillCurrent: () =>
            mounted && identical(controller, mapController) && styleLoaded,
      ),
    );
  }

  /// Re-points the camera north, keeping centre / zoom. Mirrors
  /// [MapScaffold._resetNorth]: the needle is settled directly because a
  /// programmatic move may not emit a final north-up camera event.
  void resetNorth() {
    final controller = mapController;
    if (controller == null) return;
    final position = controller.cameraPosition;
    if (position == null) return;
    bearing.value = 0;
    unawaited(
      controller.moveCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: position.target,
            zoom: position.zoom,
            bearing: 0,
            tilt: 0,
          ),
        ),
      ),
    );
  }

  /// Fits the camera to [target], clear of the status bar and of the
  /// [bottomInset] the host's chrome covers on a viewport of that size.
  void frameBounds(
    LatLngBounds target, {
    required double Function(Size viewport) bottomInset,
  }) {
    final controller = mapController;
    if (controller == null || !mounted) return;
    final bounds = safeFitBounds(target);
    if (bounds == null) return;
    final size = MediaQuery.sizeOf(context);
    final fit = boundsFitCamera(
      bounds,
      viewport: size,
      topInset: MediaQuery.paddingOf(context).top,
      bottomInset: bottomInset(size),
    );
    if (fit == null) return;
    controller.moveCamera(CameraUpdate.newLatLngZoom(fit.target, fit.zoom));
  }
}
