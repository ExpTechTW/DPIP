/// The overlay menu beside the layer switcher while the mesh nodes are shown:
/// the MQTT filter under the shared base-map rows.
library;

import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/map_town_labels.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
import 'package:dpip/shared/widgets/map/map_menu_toggle_row.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The mesh layer's overlay menu.
class MeshNodeMenu extends StatelessWidget {
  const MeshNodeMenu({
    super.key,
    required this.store,
    required this.onExcludeMqttChanged,
    required this.showTownLabels,
    required this.onShowTownLabelsChanged,
    required this.showTerrain,
    required this.onShowTerrainChanged,
  });

  final MeshNodeStore store;
  final ValueChanged<bool> onExcludeMqttChanged;
  final ValueListenable<bool> showTownLabels;
  final ValueChanged<bool> onShowTownLabelsChanged;
  final ValueListenable<bool> showTerrain;
  final ValueChanged<bool> onShowTerrainChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([store, showTownLabels, showTerrain]),
      builder: (context, _) {
        final excludeMqtt = store.excludeMqtt;
        final hidden = store.hiddenMqttCount;
        // The chip marks a *deviation from the defaults*, and hiding MQTT is
        // the default here — so only the opposite lights it up.
        final active =
            !excludeMqtt || !showTownLabels.value || !showTerrain.value;
        return MapOverlayMenu(
          tooltip: l10n.meshtasticLayerOptions,
          active: active,
          showTownLabels: showTownLabels,
          onShowTownLabelsChanged: onShowTownLabelsChanged,
          showTerrain: showTerrain,
          onShowTerrainChanged: onShowTerrainChanged,
          children: [
            const MapMenuDivider(),
            SectionHeader(l10n.meshtasticNodes),
            MapMenuToggleRow(
              selected: excludeMqtt,
              icon: Icons.cloud_off_outlined,
              title: l10n.meshtasticExcludeMqtt,
              subtitle: excludeMqtt && hidden > 0
                  ? l10n.meshtasticExcludeMqttHidden(hidden)
                  : l10n.meshtasticExcludeMqttSubtitle,
              tooltip: l10n.meshtasticExcludeMqttSubtitle,
              onTap: () => onExcludeMqttChanged(!excludeMqtt),
            ),
          ],
        );
      },
    );
  }
}
