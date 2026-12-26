/// Frosted dropdown beside the layer switcher — a raw band's colour style,
/// plus the shared township-label toggle.
library;

import 'package:dpip/features/map/presentation/common/reference_outline_row.dart';
import 'package:dpip/features/map/presentation/satellite/satellite_layer.dart';
import 'package:dpip/features/weather/domain/imagery/satellite_channel.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/map_town_labels.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
import 'package:dpip/shared/widgets/map/map_menu_toggle_row.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Compact icon chip that opens the satellite band's colour-style menu.
///
/// Shown only for [SatelliteChannel.isBand] layers (named products carry their
/// own palette). Picking a style re-mounts the layer through [onReloadActive]
/// so the already-fetched tiles re-render in the new colours.
class SatelliteStyleMenu extends StatelessWidget {
  const SatelliteStyleMenu({
    super.key,
    required this.layer,
    required this.onReloadActive,
    required this.showTownLabels,
    required this.onShowTownLabelsChanged,
    required this.showTerrain,
    required this.onShowTerrainChanged,
  });

  final SatelliteMapLayer layer;
  final Future<void> Function() onReloadActive;
  final ValueListenable<bool> showTownLabels;
  final ValueChanged<bool> onShowTownLabelsChanged;

  final ValueListenable<bool> showTerrain;
  final ValueChanged<bool> onShowTerrainChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        layer.style,
        layer.referenceOutline,
        showTownLabels,
        showTerrain,
      ]),
      builder: (context, _) {
        final style = layer.style.value;
        final showGlobal = layer.showGlobalOutline;
        final showLabels = showTownLabels.value;
        final showRelief = showTerrain.value;
        final active =
            style != SatelliteStyle.gray ||
            !showGlobal ||
            !showLabels ||
            !showRelief;
        return MapOverlayMenu(
          icon: Icons.palette_outlined,
          tooltip: l10n.mapLayerStyleTooltip,
          active: active,
          showTownLabels: showTownLabels,
          onShowTownLabelsChanged: onShowTownLabelsChanged,
          showTerrain: showTerrain,
          onShowTerrainChanged: onShowTerrainChanged,
          children: [
            const MapMenuDivider(),
            SectionHeader(l10n.mapLayerStyleSection),
            MapMenuToggleRow(
              radio: true,
              selected: style == SatelliteStyle.gray,
              icon: Icons.filter_b_and_w_outlined,
              title: l10n.mapLayerStyleGray,
              tooltip: l10n.mapLayerStyleGrayTooltip,
              onTap: () => layer.setStyle(
                SatelliteStyle.gray,
                onReloadActive: onReloadActive,
              ),
            ),
            MapMenuToggleRow(
              radio: true,
              selected: style == SatelliteStyle.jma,
              icon: Icons.palette_outlined,
              title: l10n.mapLayerStyleJma,
              tooltip: l10n.mapLayerStyleJmaTooltip,
              onTap: () => layer.setStyle(
                SatelliteStyle.jma,
                onReloadActive: onReloadActive,
              ),
            ),
            MapMenuToggleRow(
              radio: true,
              selected: style == SatelliteStyle.bd,
              icon: Icons.insert_chart_outlined,
              title: l10n.mapLayerStyleBd,
              tooltip: l10n.mapLayerStyleBdTooltip,
              onTap: () => layer.setStyle(
                SatelliteStyle.bd,
                onReloadActive: onReloadActive,
              ),
            ),
            const MapMenuDivider(),
            SectionHeader(l10n.mapOverlaySectionReference),
            referenceOutlineRow(
              l10n,
              ReferenceOutline.global,
              shown: showGlobal,
              onChanged: layer.setShowGlobalOutline,
            ),
          ],
        );
      },
    );
  }
}

/// The satellite layer's settings dropdown for channels with no colour style
/// (named products and the reflectance bands, whose only rendering is
/// grayscale): the 國界 toggle plus the shared township-name setting — the
/// same "overlay options" affordance as every other layer, so B01 needs no
/// special-casing in the scaffold.
class SatelliteReferenceMenu extends StatelessWidget {
  const SatelliteReferenceMenu({
    super.key,
    required this.layer,
    required this.showTownLabels,
    required this.onShowTownLabelsChanged,
    required this.showTerrain,
    required this.onShowTerrainChanged,
  });

  final SatelliteMapLayer layer;
  final ValueListenable<bool> showTownLabels;
  final ValueChanged<bool> onShowTownLabelsChanged;

  final ValueListenable<bool> showTerrain;
  final ValueChanged<bool> onShowTerrainChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        layer.referenceOutline,
        showTownLabels,
        showTerrain,
      ]),
      builder: (context, _) {
        final showGlobal = layer.showGlobalOutline;
        final showLabels = showTownLabels.value;
        final showRelief = showTerrain.value;
        return MapOverlayMenu(
          tooltip: l10n.mapOverlaySectionReference,
          // The dot marks "not the defaults". 國界 and labels ship on, so it
          // lights up when either has moved.
          active: !showGlobal || !showLabels || !showRelief,
          showTownLabels: showTownLabels,
          onShowTownLabelsChanged: onShowTownLabelsChanged,
          showTerrain: showTerrain,
          onShowTerrainChanged: onShowTerrainChanged,
          children: [
            const MapMenuDivider(),
            SectionHeader(l10n.mapOverlaySectionReference),
            referenceOutlineRow(
              l10n,
              ReferenceOutline.global,
              shown: showGlobal,
              onChanged: layer.setShowGlobalOutline,
            ),
          ],
        );
      },
    );
  }
}
