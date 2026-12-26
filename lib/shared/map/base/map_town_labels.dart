/// The base map's township-name toggle, shared by every layer's settings menu.
///
/// [MapTownLabelsRow] slots into an existing overlay menu so the map-level
/// toggle never needs its own chip; [MapTownLabelsMenu] is the standalone
/// dropdown for layers that have no other settings (the state still lives in
/// [MapScaffold], this just renders it).
library;

import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/map_style.dart';
import 'package:dpip/shared/map/base/map_terrain_toggle.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_overlay_controller.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_overlay_controls.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
import 'package:dpip/shared/widgets/map/map_menu_toggle_row.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// One checkbox row for the township-name setting — drops into any overlay
/// menu's children.
class MapTownLabelsRow extends StatelessWidget {
  const MapTownLabelsRow({
    super.key,
    required this.showTownLabels,
    required this.onShowTownLabelsChanged,
  });

  /// Whether township-name labels are on (see [townLabelLayerId]).
  final ValueListenable<bool> showTownLabels;

  final ValueChanged<bool> onShowTownLabelsChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: showTownLabels,
      builder: (context, _) => MapMenuToggleRow(
        selected: showTownLabels.value,
        icon: Icons.label_outlined,
        title: l10n.mapTownLabels,
        subtitle: l10n.mapTownLabelsHint,
        tooltip: l10n.mapTownLabelsHint,
        onTap: () => onShowTownLabelsChanged(!showTownLabels.value),
      ),
    );
  }
}

/// The always-first map section shared by every data-layer settings list.
/// Keeping its title, ordering, and rows together prevents individual menus
/// from burying commonly-used map controls or drifting when one is added.
class MapBasemapControlRows extends StatelessWidget {
  const MapBasemapControlRows({
    super.key,
    required this.showTownLabels,
    required this.onShowTownLabelsChanged,
    required this.showTerrain,
    required this.onShowTerrainChanged,
  });

  final ValueListenable<bool> showTownLabels;
  final ValueChanged<bool> onShowTownLabelsChanged;
  final ValueListenable<bool> showTerrain;
  final ValueChanged<bool> onShowTerrainChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SectionHeader(l10n.mapOverlaySectionMap),
        const MapGsiOverlayControls(),
        const MapMenuDivider(),
        MapTerrainRow(
          showTerrain: showTerrain,
          onShowTerrainChanged: onShowTerrainChanged,
        ),
        const MapMenuDivider(),
        MapTownLabelsRow(
          showTownLabels: showTownLabels,
          onShowTownLabelsChanged: onShowTownLabelsChanged,
        ),
      ],
    );
  }
}

/// The settings dropdown a map layer hangs beside the layer switcher: the chip
/// that opens it, the shared map section, then the layer's own rows.
///
/// The map section stays first in every settings list; OSM is the common
/// action and should never be buried below a layer-specific filter.
class MapOverlayMenu extends StatelessWidget {
  const MapOverlayMenu({
    super.key,
    this.icon = Icons.tune,
    required this.tooltip,
    required this.active,
    required this.showTownLabels,
    required this.onShowTownLabelsChanged,
    required this.showTerrain,
    required this.onShowTerrainChanged,
    this.children = const [],
  });

  /// The chip's glyph.
  final IconData icon;
  final String tooltip;

  /// Whether anything in the menu differs from the defaults (see
  /// [MapChipButton.active]).
  final bool active;

  final ValueListenable<bool> showTownLabels;
  final ValueChanged<bool> onShowTownLabelsChanged;
  final ValueListenable<bool> showTerrain;
  final ValueChanged<bool> onShowTerrainChanged;

  /// The layer's own sections, under the map section.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    alignmentOffset: const Offset(0, 4),
    animated: true,
    style: MapChipButton.menuStyle(context),
    builder: (context, controller, _) => MapChipButton(
      icon: icon,
      tooltip: tooltip,
      active: active,
      onTap: () => controller.isOpen ? controller.close() : controller.open(),
    ),
    menuChildren: [
      MapMenuScrollView(
        children: [
          MapBasemapControlRows(
            showTownLabels: showTownLabels,
            onShowTownLabelsChanged: onShowTownLabelsChanged,
            showTerrain: showTerrain,
            onShowTerrainChanged: onShowTerrainChanged,
          ),
          ...children,
        ],
      ),
    ],
  );
}

/// Standalone base-map dropdown for layers that ship no other chrome — same
/// chip affordance as the layer menus, so a map without a tune button still
/// exposes the map's optional settings (township names + terrain relief). The
/// state lives in [MapScaffold]; this just renders it.
class MapBasemapMenu extends StatelessWidget {
  const MapBasemapMenu({
    super.key,
    required this.showTownLabels,
    required this.onShowTownLabelsChanged,
    required this.showTerrain,
    required this.onShowTerrainChanged,
  });

  final ValueListenable<bool> showTownLabels;
  final ValueChanged<bool> onShowTownLabelsChanged;

  final ValueListenable<bool> showTerrain;
  final ValueChanged<bool> onShowTerrainChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final gsi = GsiOverlayScope.maybeOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([showTownLabels, showTerrain, ?gsi]),
      builder: (context, _) => MapOverlayMenu(
        tooltip: l10n.mapSettingsPanel,
        active:
            !showTownLabels.value ||
            !showTerrain.value ||
            (gsi?.enabled ?? false),
        showTownLabels: showTownLabels,
        onShowTownLabelsChanged: onShowTownLabelsChanged,
        showTerrain: showTerrain,
        onShowTerrainChanged: onShowTerrainChanged,
      ),
    );
  }
}
