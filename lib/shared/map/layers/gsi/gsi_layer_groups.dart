/// The switchable groups of the detailed OSM overlay, and the sections its
/// sheet lists them in.
library;

/// User-facing groups from the reference implementation. Some groups own two
/// MapLibre layers (fill + outline, or road casing + road body), but expose one
/// switch because either half alone is not meaningful cartography.
enum GsiLayerGroup {
  surface,
  parks,
  landUse,
  airportAreas,
  water,
  rivers,
  boundaries,
  buildings,
  roads,
  roadNames,
  waterNames,
  peaks,
  airportNames,
  placeNames,
  poi,
  houseNumbers,
}

/// Optional details that start hidden. They remain available in the sheet and
/// [GsiOverlayController.restoreAll] deliberately turns them back on.
const Set<GsiLayerGroup> gsiDefaultDisabledGroups = {
  GsiLayerGroup.parks,
  GsiLayerGroup.boundaries,
};

/// Small, scannable groups for the detailed OSM layer sheet. Every native
/// layer belongs to exactly one user-facing group below, and every group here
/// belongs to exactly one section.
enum GsiLayerSection { naturalFeatures, roadsAndBuildings, labelsAndPlaces }

const Map<GsiLayerSection, List<GsiLayerGroup>> gsiLayerGroupsBySection = {
  GsiLayerSection.naturalFeatures: [
    GsiLayerGroup.surface,
    GsiLayerGroup.parks,
    GsiLayerGroup.landUse,
    GsiLayerGroup.water,
    GsiLayerGroup.rivers,
    GsiLayerGroup.peaks,
  ],
  GsiLayerSection.roadsAndBuildings: [
    GsiLayerGroup.roads,
    GsiLayerGroup.airportAreas,
    GsiLayerGroup.buildings,
    GsiLayerGroup.houseNumbers,
  ],
  GsiLayerSection.labelsAndPlaces: [
    GsiLayerGroup.boundaries,
    GsiLayerGroup.roadNames,
    GsiLayerGroup.waterNames,
    GsiLayerGroup.airportNames,
    GsiLayerGroup.placeNames,
    GsiLayerGroup.poi,
  ],
};
