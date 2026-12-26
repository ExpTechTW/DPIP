/// Frosted dropdown beside the layer switcher — disaster-prevention sub-layer
/// toggles (AED / restroom / shelter).
library;

import 'package:dpip/features/map/presentation/disaster_map/disaster_map_layer.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/color_hex.dart';
import 'package:dpip/shared/map/base/map_town_labels.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
import 'package:dpip/shared/widgets/map/map_menu_toggle_row.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Compact icon chip that opens the DPM overlay menu (same chrome as typhoon).
class DisasterMapOverlayMenu extends StatelessWidget {
  const DisasterMapOverlayMenu({
    super.key,
    required this.layer,
    required this.showTownLabels,
    required this.onShowTownLabelsChanged,
    required this.showTerrain,
    required this.onShowTerrainChanged,
  });

  final DisasterMapLayer layer;
  final ValueListenable<bool> showTownLabels;
  final ValueChanged<bool> onShowTownLabelsChanged;

  final ValueListenable<bool> showTerrain;
  final ValueChanged<bool> onShowTerrainChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        for (final s in layer.subLayers) s.visible,
        showTownLabels,
        showTerrain,
      ]),
      builder: (context, _) {
        // Highlight the chip when the default set is altered (a layer off).
        final active =
            layer.subLayers.any((s) => !s.visible.value) ||
            !showTownLabels.value ||
            !showTerrain.value;
        return MapOverlayMenu(
          tooltip: l10n.disasterMapOverlayMenuTooltip,
          active: active,
          showTownLabels: showTownLabels,
          onShowTownLabelsChanged: onShowTownLabelsChanged,
          showTerrain: showTerrain,
          onShowTerrainChanged: onShowTerrainChanged,
          children: [
            const MapMenuDivider(),
            SectionHeader(l10n.disasterMapOverlaySectionLayers),
            for (final sub in layer.subLayers)
              MapMenuToggleRow(
                selected: sub.visible.value,
                icon: sub.icon,
                selectedIconColor: colorFromHexRgb(sub.color),
                title: DisasterMapLayer.layerLabel(l10n, sub.id),
                tooltip: DisasterMapLayer.layerTooltip(l10n, sub.id),
                onTap: () => layer.setSubLayerVisible(sub, !sub.visible.value),
              ),
          ],
        );
      },
    );
  }
}
