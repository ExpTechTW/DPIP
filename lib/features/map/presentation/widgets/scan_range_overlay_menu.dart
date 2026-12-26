/// Frosted dropdown beside the layer switcher — a raster's reference-chrome
/// toggles (scan range, county borders, township borders) plus the shared
/// township-name setting.
library;

import 'package:dpip/features/map/presentation/radar/scan_range_overlay_chrome.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/map_town_labels.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
import 'package:dpip/shared/widgets/map/map_menu_toggle_row.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Compact icon chip that opens [layer]'s overlay options — the same chrome and
/// position as the radar/typhoon menus, so "layer options" is one affordance
/// across the map rather than one per layer. The township-name toggle rides
/// along because it is a base-map property, not a layer one: [MapScaffold]
/// owns its state and injects it here so every settings menu offers the same
/// switch without a second chip.
class ScanRangeOverlayMenu extends StatelessWidget {
  const ScanRangeOverlayMenu({
    super.key,
    required this.layer,
    required this.tooltip,
    required this.showTownLabels,
    required this.onShowTownLabelsChanged,
    required this.showTerrain,
    required this.onShowTerrainChanged,
    this.extraSections = const [],
    this.extraActive = false,
  });

  final ScanRangeOverlayChrome layer;

  /// Tooltip for the options chip (layer-specific, so each raster says what it
  /// is configuring).
  final String tooltip;

  /// Rows a specific raster adds above the shared reference section — the radar
  /// echo's lightning overlay, for one. They come first because they are about
  /// the *data* being shown; the reference chrome underneath is the same four
  /// toggles on every raster, and a reader looking for the layer-specific
  /// switch should not have to scroll past them.
  final List<Widget> extraSections;

  /// Whether [extraSections] currently holds a non-default choice, so the
  /// chip's "not the defaults" dot accounts for them too.
  final bool extraActive;

  final ValueListenable<bool> showTownLabels;
  final ValueChanged<bool> onShowTownLabelsChanged;

  final ValueListenable<bool> showTerrain;
  final ValueChanged<bool> onShowTerrainChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        layer.chromeListenable,
        showTownLabels,
        showTerrain,
      ]),
      builder: (context, _) {
        final showRange = layer.showScanRange;
        final showGlobal = layer.showGlobalOutline;
        final showCounty = layer.showCountyOutline;
        final showTown = layer.showTownOutline;
        final showLabels = showTownLabels.value;
        final showRelief = showTerrain.value;
        return MenuAnchor(
          alignmentOffset: const Offset(0, 4),
          animated: true,
          style: MapChipButton.menuStyle(context),
          builder: (context, controller, _) => MapChipButton(
            icon: Icons.tune,
            tooltip: tooltip,
            // The dot marks "not the defaults". The reference toggles (scan
            // range, county, town, 國界) ship on and labels/relief follow the
            // scaffold, so it lights up when one has moved from its default.
            active:
                !showRange ||
                !showGlobal ||
                !showCounty ||
                !showTown ||
                !showLabels ||
                !showRelief ||
                extraActive,
            onTap: () =>
                controller.isOpen ? controller.close() : controller.open(),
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
                ...extraSections,
                const MapMenuDivider(),
                SectionHeader(l10n.mapOverlaySectionReference),
                MapMenuToggleRow(
                  selected: showGlobal,
                  icon: Icons.public_outlined,
                  title: l10n.radarGlobalOutline,
                  subtitle: l10n.radarGlobalOutlineHint,
                  tooltip: l10n.radarGlobalOutlineHint,
                  onTap: () => layer.setShowGlobalOutline(!showGlobal),
                ),
                MapMenuToggleRow(
                  selected: showRange,
                  icon: Icons.crop_free_outlined,
                  title: l10n.radarScanRange,
                  subtitle: l10n.radarScanRangeHint,
                  tooltip: l10n.radarScanRangeSubtitle,
                  onTap: () => layer.setShowScanRange(!showRange),
                ),
                MapMenuToggleRow(
                  selected: showCounty,
                  icon: Icons.map_outlined,
                  title: l10n.radarCountyOutline,
                  subtitle: l10n.radarCountyOutlineHint,
                  tooltip: l10n.radarCountyOutlineSubtitle,
                  onTap: () => layer.setShowCountyOutline(!showCounty),
                ),
                MapMenuToggleRow(
                  selected: showTown,
                  icon: Icons.grid_on_outlined,
                  title: l10n.radarTownOutline,
                  subtitle: l10n.radarTownOutlineHint,
                  tooltip: l10n.radarTownOutlineSubtitle,
                  onTap: () => layer.setShowTownOutline(!showTown),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
