/// Frosted dropdown beside the layer switcher — a numerical-forecast wind
/// layer's reference-chrome toggles (county borders, township borders) plus the
/// shared township-name setting.
library;

import 'package:dpip/features/map/presentation/common/admin_outline_chrome.dart';
import 'package:dpip/features/map/presentation/common/reference_outline_row.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/map_town_labels.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Compact icon chip that opens [layer]'s overlay options — the same chrome and
/// position as the radar/QPESUMS menus, so "layer options" is one affordance
/// across the map rather than one per layer. The township-name toggle rides
/// along because it is a base-map property, not a layer one: [MapScaffold]
/// owns its state and injects it here so every settings menu offers the same
/// switch without a second chip.
///
/// Unlike the radar menu there is no scan-range row: a forecast model is not an
/// instrument with a coverage footprint, so the two admin-border toggles and
/// the map toggle are the whole menu.
class ForecastOverlayMenu extends StatelessWidget {
  const ForecastOverlayMenu({
    super.key,
    required this.layer,
    required this.showTownLabels,
    required this.onShowTownLabelsChanged,
    required this.showTerrain,
    required this.onShowTerrainChanged,
  });

  final AdminOutlineChrome layer;

  final ValueListenable<bool> showTownLabels;
  final ValueChanged<bool> onShowTownLabelsChanged;

  final ValueListenable<bool> showTerrain;
  final ValueChanged<bool> onShowTerrainChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        layer.adminChromeListenable,
        showTownLabels,
        showTerrain,
      ]),
      builder: (context, _) {
        final showGlobal = layer.showGlobalOutline;
        final showCounty = layer.showCountyOutline;
        final showTown = layer.showTownOutline;
        final showLabels = showTownLabels.value;
        final showRelief = showTerrain.value;
        return MapOverlayMenu(
          tooltip: l10n.windForecastOverlayMenuTooltip,
          // The dot marks "not the defaults". County, town, and 國界 ship on,
          // labels off, so it lights up when one has moved.
          active:
              !showGlobal ||
              !showCounty ||
              !showTown ||
              !showLabels ||
              !showRelief,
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
              hint: l10n.windForecastGlobalOutlineHint,
            ),
            referenceOutlineRow(
              l10n,
              ReferenceOutline.county,
              shown: showCounty,
              onChanged: layer.setShowCountyOutline,
              hint: l10n.windForecastCountyOutlineHint,
            ),
            referenceOutlineRow(
              l10n,
              ReferenceOutline.town,
              shown: showTown,
              onChanged: layer.setShowTownOutline,
              hint: l10n.windForecastTownOutlineHint,
            ),
          ],
        );
      },
    );
  }
}
