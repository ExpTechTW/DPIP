/// The overlay layers the map tab offers, and how it picks among them.
library;

import 'package:dpip/core/geo/town_boundaries.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/platform/background_location.dart';
import 'package:dpip/core/realtime/realtime_notifier.dart';
import 'package:dpip/core/settings/map_layer_visibility_controller.dart';
import 'package:dpip/core/settings/map_reference_outline_controller.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/disaster_map/domain/disaster_map_repository.dart';
import 'package:dpip/features/earthquake/domain/eew.dart';
import 'package:dpip/features/earthquake/domain/rts.dart';
import 'package:dpip/features/earthquake/domain/rts_box_grid.dart';
import 'package:dpip/features/earthquake/domain/eew_town_levels.dart';
import 'package:dpip/features/earthquake/domain/rts_live_demand.dart';
import 'package:dpip/features/earthquake/domain/rts_station_encoder.dart';
import 'package:dpip/features/earthquake/domain/seismic_travel_time.dart';
import 'package:dpip/features/earthquake/domain/trem_station_repository.dart';
import 'package:dpip/features/map/presentation/layers/disaster_map_layer.dart';
import 'package:dpip/features/map/presentation/layers/humidity_layer.dart';
import 'package:dpip/core/meshtastic/domain/meshtastic_service.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/core/platform/render_tier.dart';
import 'package:dpip/features/map/presentation/layers/lightning_layer.dart';
import 'package:dpip/features/map/presentation/layers/location_track_layer.dart';
import 'package:dpip/features/map/presentation/layers/mesh_node_layer.dart';
import 'package:dpip/features/map/presentation/layers/pressure_layer.dart';
import 'package:dpip/features/map/presentation/layers/qpesums_layer.dart';
import 'package:dpip/features/map/presentation/layers/radar_layer.dart';
import 'package:dpip/features/map/presentation/layers/rain_layer.dart';
import 'package:dpip/features/map/presentation/layers/rts_layer.dart';
import 'package:dpip/features/map/presentation/layers/satellite_layer.dart';
import 'package:dpip/features/map/presentation/layers/temperature_layer.dart';
import 'package:dpip/features/map/presentation/layers/typhoon_layer.dart';
import 'package:dpip/features/map/presentation/layers/tsunami_layer.dart';
import 'package:dpip/features/map/presentation/layers/waveform_layer.dart';
import 'package:dpip/features/map/presentation/layers/wind_forecast_layer.dart';
import 'package:dpip/features/map/presentation/layers/wind_layer.dart';
import 'package:dpip/features/tsunami/domain/tsunami_repository.dart';
import 'package:dpip/features/typhoon/domain/meteor_typhoon_repository.dart';
import 'package:dpip/features/waveform/domain/waveform_repository.dart';
import 'package:dpip/features/weather/domain/meteor_lightning_repository.dart';
import 'package:dpip/features/weather/domain/meteor_rain_repository.dart';
import 'package:dpip/features/weather/domain/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/qpesums_repository.dart';
import 'package:dpip/features/weather/domain/radar_repository.dart';
import 'package:dpip/features/weather/domain/satellite_channel.dart';
import 'package:dpip/features/weather/domain/satellite_repository.dart';
import 'package:dpip/features/weather/domain/wind_forecast_model.dart';
import 'package:dpip/features/weather/domain/wind_forecast_repository.dart';
import 'package:dpip/shared/map/map_layer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Every overlay layer, freshly built. Each call makes new instances with their
/// own MapLibre state, so call it once per surface (in `State`), never per
/// build.
List<MapLayer> buildMapLayers(BuildContext context) => [
  RadarMapLayer(
    context.read<RadarRepository>(),
    context.read<MapReferenceOutlineController>(),
    // The echo's optional lightning overlay reads the same strike repository
    // the standalone 閃電 layer does — one cache, one source of marks.
    lightning: context.read<MeteorLightningRepository>(),
    // …and its wind overlay reads the same observation repository the
    // standalone 風向 layer does, for the same reason.
    weather: context.read<MeteorWeatherRepository>(),
    settings: context.read<SettingsStore>(),
  ),
  // The wind-forecast block sits right after radar: the picker groups by
  // category in declared order, and the numerical-forecast group (QPESUMS
  // then ECMWF then GFS) is what radar hands off to.
  QpesumsMapLayer(
    context.read<QpesumsRepository>(),
    context.read<MapReferenceOutlineController>(),
  ),
  for (final model in WindForecastModel.values)
    WindForecastMapLayer(
      context.read<Map<WindForecastModel, WindForecastRepository>>()[model]!,
      model: model,
      referenceOutline: context.read<MapReferenceOutlineController>(),
    ),
  // One layer per satellite channel — each fetches its own frame list and
  // serves its own channel-scoped tile path.
  for (final channel in SatelliteChannel.values)
    SatelliteMapLayer(
      context.read<Map<SatelliteChannel, SatelliteRepository>>()[channel]!,
      channel: channel,
      referenceOutline: context.read<MapReferenceOutlineController>(),
    ),
  LightningMapLayer(context.read<MeteorLightningRepository>()),
  TyphoonMapLayer(
    context.read<MeteorTyphoonRepository>(),
    radar: context.read<RadarRepository>(),
    satellite: context.read<SatelliteRepository>(),
  ),
  RtsMapLayer(
    context.read<RealtimeNotifier<Rts>>(),
    context.read<TremStationRepository>(),
    eew: context.read<RealtimeNotifier<List<Eew>>>(),
    travelTimeTable: context.read<Future<SeismicTravelTimeTable>>(),
    boxGrid: context.read<Future<RtsBoxGrid>>(),
    townDirectory: context.read<TownDirectory>(),
    liveDemand: context.read<RtsLiveDemand>(),
    mlIntensity: context.read<MlIntensityEstimator>(),
    stationEncoder: context.read<RtsStationEncoder>(),
    renderTier: deviceRenderTier(),
  ),
  WaveformMapLayer(
    context.read<WaveformRepository>(),
    context.read<SettingsStore>(),
  ),
  TemperatureMapLayer(context.read<MeteorWeatherRepository>()),
  HumidityMapLayer(context.read<MeteorWeatherRepository>()),
  PressureMapLayer(context.read<MeteorWeatherRepository>()),
  WindMapLayer(context.read<MeteorWeatherRepository>()),
  RainMapLayer(context.read<MeteorRainRepository>()),
  TsunamiMapLayer(context.read<TsunamiRepository>()),
  DisasterMapLayer(context.read<DisasterMapRepository>()),
  MeshNodeMapLayer(
    context.read<MeshNodeStore>(),
    service: context.read<MeshtasticService>(),
  ),
  LocationTrackMapLayer(
    context.read<BackgroundLocationService>(),
    townDirectory: context.read<TownDirectory>(),
    townBoundaries: _readOptional<Future<TownBoundaries>>(context),
  ),
];

T? _readOptional<T>(BuildContext context) {
  try {
    return context.read<T>();
  } on ProviderNotFoundException {
    return null;
  }
}

/// [layers] as offered right now. The mesh layer is offered only while its
/// Experimental features switch is on, which is off until somebody accepts the
/// warning on that page. Off, it is dropped from the layer list rather than
/// marked hidden: "hidden" is a user preference the order editor can undo, and
/// this is a feature the user has not agreed to see yet.
List<MapLayer> offeredMapLayers(
  List<MapLayer> layers, {
  required bool meshEnabled,
}) => meshEnabled
    ? layers
    : [
        for (final layer in layers)
          if (layer is! MeshNodeMapLayer) layer,
      ];

/// The layer to open on: [preferredId] unless it (and only it) is hidden;
/// hidden layers are otherwise offered like any other.
MapLayer initialMapLayer(
  List<MapLayer> layers,
  String preferredId,
  MapLayerVisibilityController visibility,
) => layers.firstWhere(
  (layer) => layer.id == preferredId && !visibility.isHidden(layer.id),
  orElse: () => layers.firstWhere(
    (layer) => !visibility.isHidden(layer.id),
    orElse: () => layers.first,
  ),
);
