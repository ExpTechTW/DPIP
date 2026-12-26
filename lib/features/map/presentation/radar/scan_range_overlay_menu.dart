/// Frosted dropdown beside the layer switcher — a raster's reference-chrome
/// toggles (scan range, county borders, township borders) plus the shared
/// township-name setting.
library;

import 'package:dpip/features/map/presentation/common/reference_outline_row.dart';
import 'package:dpip/features/map/presentation/radar/scan_range_overlay_chrome.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/map_town_labels.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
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
        return MapOverlayMenu(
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
          showTownLabels: showTownLabels,
          onShowTownLabelsChanged: onShowTownLabelsChanged,
          showTerrain: showTerrain,
          onShowTerrainChanged: onShowTerrainChanged,
          children: [
            ...extraSections,
            const MapMenuDivider(),
            SectionHeader(l10n.mapOverlaySectionReference),
            referenceOutlineRow(
              l10n,
              ReferenceOutline.global,
              shown: showGlobal,
              onChanged: layer.setShowGlobalOutline,
            ),
            referenceOutlineRow(
              l10n,
              ReferenceOutline.scanRange,
              shown: showRange,
              onChanged: layer.setShowScanRange,
            ),
            referenceOutlineRow(
              l10n,
              ReferenceOutline.county,
              shown: showCounty,
              onChanged: layer.setShowCountyOutline,
            ),
            referenceOutlineRow(
              l10n,
              ReferenceOutline.town,
              shown: showTown,
              onChanged: layer.setShowTownOutline,
            ),
          ],
        );
      },
    );
  }
}
