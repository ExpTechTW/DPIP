/// The sheet that turns the groups of the detailed OSM overlay on and off.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_layer_groups.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_overlay_controller.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';

/// One switch per [GsiLayerGroup], listed by [GsiLayerSection], over a button
/// that turns every group back on.
class GsiDetailsSheet extends StatelessWidget {
  const GsiDetailsSheet({super.key, required this.controller});

  final GsiOverlayController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xs,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.mapOsmDetails,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: controller.restoreAll,
                    child: Text(l10n.mapOsmRestoreAll),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) => ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.lg,
                  ),
                  children: [
                    for (final section in GsiLayerSection.values) ...[
                      SectionHeader(_sectionLabel(l10n, section)),
                      for (final group in gsiLayerGroupsBySection[section]!)
                        _GsiGroupTile(controller: controller, group: group),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GsiGroupTile extends StatelessWidget {
  const _GsiGroupTile({required this.controller, required this.group});

  final GsiOverlayController controller;
  final GsiLayerGroup group;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Material(
        color: colors.surfaceContainer,
        borderRadius: AppRadius.medium,
        child: SwitchListTile(
          secondary: Icon(_groupIcon(group)),
          title: Text(_groupLabel(l10n, group)),
          value: controller.groupEnabled(group),
          onChanged: (value) => controller.setGroupEnabled(group, value),
        ),
      ),
    );
  }
}

String _sectionLabel(AppLocalizations l10n, GsiLayerSection section) =>
    switch (section) {
      GsiLayerSection.naturalFeatures => l10n.mapOsmSectionNatural,
      GsiLayerSection.roadsAndBuildings => l10n.mapOsmSectionRoadsAndBuildings,
      GsiLayerSection.labelsAndPlaces => l10n.mapOsmSectionLabelsAndPlaces,
    };

String _groupLabel(AppLocalizations l10n, GsiLayerGroup group) =>
    switch (group) {
      GsiLayerGroup.surface => l10n.mapOsmSurface,
      GsiLayerGroup.parks => l10n.mapOsmParks,
      GsiLayerGroup.landUse => l10n.mapOsmLandUse,
      GsiLayerGroup.airportAreas => l10n.mapOsmAirportAreas,
      GsiLayerGroup.water => l10n.mapOsmWater,
      GsiLayerGroup.rivers => l10n.mapOsmRivers,
      GsiLayerGroup.boundaries => l10n.mapOsmBoundaries,
      GsiLayerGroup.buildings => l10n.mapOsmBuildings,
      GsiLayerGroup.roads => l10n.mapOsmRoads,
      GsiLayerGroup.roadNames => l10n.mapOsmRoadNames,
      GsiLayerGroup.waterNames => l10n.mapOsmWaterNames,
      GsiLayerGroup.peaks => l10n.mapOsmPeaks,
      GsiLayerGroup.airportNames => l10n.mapOsmAirportNames,
      GsiLayerGroup.placeNames => l10n.mapOsmPlaceNames,
      GsiLayerGroup.poi => l10n.mapOsmPoi,
      GsiLayerGroup.houseNumbers => l10n.mapOsmHouseNumbers,
    };

IconData _groupIcon(GsiLayerGroup group) => switch (group) {
  GsiLayerGroup.surface => Icons.landscape_outlined,
  GsiLayerGroup.parks => Icons.park_outlined,
  GsiLayerGroup.landUse => Icons.grid_view_outlined,
  GsiLayerGroup.airportAreas => Icons.flight_takeoff_outlined,
  GsiLayerGroup.water => Icons.water_outlined,
  GsiLayerGroup.rivers => Icons.water_drop_outlined,
  GsiLayerGroup.boundaries => Icons.border_style_outlined,
  GsiLayerGroup.buildings => Icons.apartment_outlined,
  GsiLayerGroup.roads => Icons.add_road_outlined,
  GsiLayerGroup.roadNames => Icons.signpost_outlined,
  GsiLayerGroup.waterNames => Icons.label_outline,
  GsiLayerGroup.peaks => Icons.terrain_outlined,
  GsiLayerGroup.airportNames => Icons.local_airport_outlined,
  GsiLayerGroup.placeNames => Icons.location_city_outlined,
  GsiLayerGroup.poi => Icons.place_outlined,
  GsiLayerGroup.houseNumbers => Icons.pin_outlined,
};
