/// Broad groupings for the map overlay list — shared by the settings picker
/// and the in-map layer switcher so both list layers under the same headers.
library;

import 'package:dpip/l10n/gen/app_localizations.dart';

/// The seven groups the overlays fall into, in display order.
enum MapLayerCategory {
  /// Seismic-monitor events and the CWA tsunami bulletins — both come from the
  /// seismology side of CWA, and a tsunami bulletin is triggered by an
  /// earthquake, so the two share a group rather than giving one row its own
  /// header. The station spectrogram joins them as another look at the same
  /// shaking.
  earthquake,

  /// Ground-radar imagery.
  radar,

  /// Numerical weather prediction: the short-term precipitation forecast
  /// (QPESUMS) and the ECMWF / GFS wind fields.
  forecast,

  /// Typhoon tracks.
  typhoon,

  /// Continuous meteorological fields + convective phenomena (temperature,
  /// humidity, pressure, wind, rain stations, lightning).
  weather,

  /// Geostationary-satellite imagery (Himawari infrared).
  satellite,

  /// Everyday life: the disaster-prevention facilities, the mesh nodes, and
  /// the device's own movement track.
  life,
}

/// The group [layerId] belongs to.
///
/// A switch (not a lookup table) so an id added after this function — a future
/// layer — still resolves deterministically to [MapLayerCategory.weather]
/// instead of throwing. The satellite split namespaced the single IR layer
/// into `satellite-<channel>` ids, so those match by prefix off the historical
/// `satellite` id.
MapLayerCategory categoryOf(String layerId) {
  if (layerId == 'satellite' || layerId.startsWith('satellite-')) {
    return MapLayerCategory.satellite;
  }
  // The wind forecast split namespaced the forecast layers into
  // `wind-<model>` ids, so those match by prefix off the historical `wind`
  // station layer.
  if (layerId.startsWith('wind-')) {
    return MapLayerCategory.forecast;
  }
  return switch (layerId) {
    'monitor' || 'waveform' || 'tsunami' => MapLayerCategory.earthquake,
    'typhoon' => MapLayerCategory.typhoon,
    'temperature' ||
    'humidity' ||
    'pressure' ||
    'wind' ||
    'rain' ||
    'lightning' => MapLayerCategory.weather,
    'radar' => MapLayerCategory.radar,
    // The QPESUMS next-1-hour forecast is a numerical model output like the
    // wind fields, so it shares their group rather than radar's — which is
    // purely an instrument.
    'qpesums' => MapLayerCategory.forecast,
    'dpm' => MapLayerCategory.life,
    // Grouped with the everyday-facility layer rather than given a category of
    // its own: a mesh node is a thing you go and find, like an AED or a
    // shelter, and a one-item group would be a header with one row under it.
    'meshtastic' => MapLayerCategory.life,
    // The device's own movement history: something from everyday life, kept
    // beside the mesh nodes as the other layer drawn from on-device data.
    'location-track' => MapLayerCategory.life,
    _ => MapLayerCategory.weather,
  };
}

/// Localised header for a group.
String categoryLabel(MapLayerCategory category, AppLocalizations l10n) =>
    switch (category) {
      MapLayerCategory.earthquake => l10n.mapLayerCategoryEarthquake,
      MapLayerCategory.typhoon => l10n.mapLayerCategoryTyphoon,
      MapLayerCategory.weather => l10n.mapLayerCategoryWeather,
      MapLayerCategory.satellite => l10n.mapLayerCategorySatellite,
      MapLayerCategory.forecast => l10n.mapLayerCategoryForecast,
      MapLayerCategory.radar => l10n.mapLayerCategoryRadar,
      MapLayerCategory.life => l10n.mapLayerCategoryLife,
    };
