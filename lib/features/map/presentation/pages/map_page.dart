/// Full-screen map tab — assembles overlay layers for [MapScaffold].
library;

import 'package:dpip/core/geo/town/town_boundaries.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/meshtastic/domain/meshtastic_service.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/core/platform/background/background_location.dart';
import 'package:dpip/core/platform/device/render_tier.dart';
import 'package:dpip/core/realtime/realtime_notifier.dart';
import 'package:dpip/core/settings/default_map_layer.dart';
import 'package:dpip/core/settings/default_map_layer_controller.dart';
import 'package:dpip/core/settings/experimental_settings.dart';
import 'package:dpip/core/settings/map_layer_visibility_controller.dart';
import 'package:dpip/core/settings/map_reference_outline_controller.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/disaster_map/domain/disaster_map_repository.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_town_levels.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/earthquake/domain/rts/rts.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_box_grid.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_live_demand.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_station_encoder.dart';
import 'package:dpip/features/earthquake/domain/rts/trem_station_repository.dart';
import 'package:dpip/features/map/presentation/disaster_map/disaster_map_layer.dart';
import 'package:dpip/features/map/presentation/lightning/lightning_layer.dart';
import 'package:dpip/features/map/presentation/location_track/location_track_layer.dart';
import 'package:dpip/features/map/presentation/mesh/mesh_node_layer.dart';
import 'package:dpip/features/map/presentation/monitor/rts_layer.dart';
import 'package:dpip/features/map/presentation/radar/qpesums_layer.dart';
import 'package:dpip/features/map/presentation/radar/radar_layer.dart';
import 'package:dpip/features/map/presentation/rain/rain_layer.dart';
import 'package:dpip/features/map/presentation/satellite/satellite_layer.dart';
import 'package:dpip/features/map/presentation/stations/humidity_layer.dart';
import 'package:dpip/features/map/presentation/stations/pressure_layer.dart';
import 'package:dpip/features/map/presentation/stations/temperature_layer.dart';
import 'package:dpip/features/map/presentation/tsunami/tsunami_layer.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_layer.dart';
import 'package:dpip/features/map/presentation/waveform/waveform_layer.dart';
import 'package:dpip/features/map/presentation/wind/wind_forecast_layer.dart';
import 'package:dpip/features/map/presentation/wind/wind_layer.dart';
import 'package:dpip/features/tsunami/domain/tsunami_repository.dart';
import 'package:dpip/features/typhoon/domain/meteor_typhoon_repository.dart';
import 'package:dpip/features/waveform/domain/waveform_repository.dart';
import 'package:dpip/features/weather/domain/imagery/qpesums_repository.dart';
import 'package:dpip/features/weather/domain/imagery/radar_repository.dart';
import 'package:dpip/features/weather/domain/imagery/satellite_channel.dart';
import 'package:dpip/features/weather/domain/imagery/satellite_repository.dart';
import 'package:dpip/features/weather/domain/lightning/meteor_lightning_repository.dart';
import 'package:dpip/features/weather/domain/observation/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/rain/meteor_rain_repository.dart';
import 'package:dpip/features/weather/domain/wind/wind_forecast_model.dart';
import 'package:dpip/features/weather/domain/wind/wind_forecast_repository.dart';
import 'package:dpip/shared/map/layers/map_layer.dart';
import 'package:dpip/shared/map/scaffold/map_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Full-screen map tab.
///
/// Just business logic now: it names the layers this surface offers and hands
/// them to [MapScaffold], which owns the map, the layer switcher, and the
/// timeline. Adding radar/rain/lightning/… later is one more entry in [_layers].
///
/// The initial overlay comes from [DefaultMapLayerController]; a [ValueKey] on
/// the scaffold remounts when that preference changes so the new default wins.
/// The key is keyed on the *preference*, not on visibility — hiding the
/// currently-open layer must not remount the whole scaffold (that would close
/// any sheet open above it, such as the layer-order editor the hide was just
/// tapped from). A hidden layer drops out of the picker's list entirely — the
/// order editor's eye toggle is the only way to offer it again. A hide that
/// removes the on-screen layer mid-session is handled by [MapScaffold] itself,
/// which watches [MapLayerVisibilityController] directly and falls back in
/// place.
class MapPage extends StatefulWidget {
  const MapPage({super.key});

  /// Shell branch index of the map tab — [BaseMap] pauses its native render
  /// loop while this tab is hidden.
  static const int tabIndex = 2;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  // Built once so each layer keeps its own MapLibre state across rebuilds.
  late final List<MapLayer> _layers = [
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

  static T? _readOptional<T>(BuildContext context) {
    try {
      return context.read<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibility = context.watch<MapLayerVisibilityController>();
    // The monitor demo no longer opens straight onto the monitor: speech and
    // its warning sound are scoped to a monitor the user is actually viewing,
    // so demo data must not silently change the active layer.
    final preferred = context.watch<DefaultMapLayerController>().layer;
    // The mesh layer is offered only while its Experimental features switch is
    // on, which is off until somebody accepts the warning on that page. Off,
    // it is dropped from the layer list rather than marked hidden: "hidden"
    // is a user preference the order editor can undo, and this is a feature
    // the user has not agreed to see yet.
    final meshEnabled = context.select<ExperimentalSettings, bool>(
      (s) => s.meshtasticEnabled,
    );
    final layers = meshEnabled
        ? _layers
        : [
            for (final layer in _layers)
              if (layer is! MeshNodeMapLayer) layer,
          ];
    // Open on the preferred layer unless it (and only it) is hidden; hidden
    // layers are otherwise offered like any other.
    final initial = layers.firstWhere(
      (layer) => layer.id == preferred.id && !visibility.isHidden(layer.id),
      orElse: () => layers.firstWhere(
        (layer) => !visibility.isHidden(layer.id),
        orElse: () => layers.first,
      ),
    );
    return MapScaffold(
      // Keyed on the mesh switch as well: flipping it changes which layers
      // exist, and the scaffold resolves its active layer once, in State. A
      // remount is what makes an open mesh layer fall back instead of leaving
      // State driving a layer the surface no longer offers. (Hiding a layer
      // still must not remount — see the class doc.)
      key: ValueKey('${preferred.id}:$meshEnabled'),
      layers: layers,
      initialLayerId: initial.id,
      initialOsmEnabled: initial.id == DefaultMapLayer.dpm.id,
      tabIndex: MapPage.tabIndex,
    );
  }
}
