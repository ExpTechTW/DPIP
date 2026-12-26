/// The map tab has to open on the layer the user asked for, and fall back
/// when that one is hidden — opening on a layer they just turned off would
/// put them back in the menu they were trying to leave.
library;

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/meshtastic/domain/meshtastic_service.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/core/network/region/region_selection.dart';
import 'package:dpip/core/platform/background/background_location.dart';
import 'package:dpip/core/realtime/clock.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/realtime_channel.dart';
import 'package:dpip/core/realtime/realtime_config.dart';
import 'package:dpip/core/realtime/realtime_notifier.dart';
import 'package:dpip/core/realtime/realtime_source.dart';
import 'package:dpip/core/realtime/ticker.dart';
import 'package:dpip/core/settings/default_map_layer.dart';
import 'package:dpip/core/settings/default_map_layer_controller.dart';
import 'package:dpip/core/settings/experimental_settings.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/map_layer_order_controller.dart';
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
import 'package:dpip/features/earthquake/domain/rts/seismic_station.dart';
import 'package:dpip/features/earthquake/domain/rts/trem_station_repository.dart';
import 'package:dpip/features/map/presentation/pages/map_page.dart';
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
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/camera/map_camera_handoff.dart';
import 'package:dpip/shared/map/camera/map_station_handoff.dart';
import 'package:dpip/shared/map/scaffold/map_immersive.dart';
import 'package:dpip/shared/map/tiles/map_tile_cache.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../raster_timeline_harness.dart';
import '../waveform/fake_waveforms.dart';

class _Platform extends MapLibrePlatform {
  @override
  Future<void> initPlatform(int id) async {}

  @override
  Widget buildView(
    Map<String, dynamic> creationParams,
    OnPlatformViewCreatedCallback onPlatformViewCreated,
    Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers,
  ) => _PlatformView(onCreated: onPlatformViewCreated);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.isAccessor) return null;
    return Future<Object?>.value();
  }
}

class _Frames extends FakeRasterFrameSource
    implements
        RadarRepository,
        QpesumsRepository,
        SatelliteRepository,
        WindForecastRepository {
  _Frames() : super(const []);

  @override
  String tileUrl(String frame) => 'https://example.invalid/{z}/{x}/{y}';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Silent {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.isAccessor) return null;
    return Future<Object?>.value();
  }
}

class _TyphoonRepo extends _Silent implements MeteorTyphoonRepository {}

class _DisasterRepo extends _Silent implements DisasterMapRepository {
  @override
  String tileUrl(String layer) => 'https://example.invalid/$layer/{z}/{x}/{y}';

  @override
  void cancelTilePrefetch() {}
}

class _TsunamiRepo extends _Silent implements TsunamiRepository {}

class _TremRepo extends _Silent implements TremStationRepository {}

class _RainRepo extends _Silent implements MeteorRainRepository {}

class _PlatformView extends StatefulWidget {
  const _PlatformView({required this.onCreated});

  final OnPlatformViewCreatedCallback onCreated;

  @override
  State<_PlatformView> createState() => _PlatformViewState();
}

class _PlatformViewState extends State<_PlatformView> {
  @override
  void initState() {
    super.initState();
    widget.onCreated(1);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _Dead<T> extends RealtimeSource<T> {
  @override
  Future<Result<T>> fetch() async => Err(const UnexpectedFailure('unused'));

  @override
  DateTime? timestampOf(T value) => null;
}

class _Ml implements MlIntensityEstimator {
  @override
  bool get ready => false;

  @override
  Future<bool> prepare() async => false;

  @override
  Future<Map<String, int>?> townLevels(EewInfo info) async => null;
}

/// Holds no frame, so the monitor builds its station layer itself.
class _NoEncoder implements RtsStationEncoder {
  @override
  void placeStations(Map<String, SeismicStation> stations) {}

  @override
  Future<String?> encode(
    Rts frame, {
    required bool eventLit,
    required bool eewActive,
    required List<String> badgeIcons,
  }) async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    final previous = MapLibrePlatform.createInstance;
    addTearDown(() => MapLibrePlatform.createInstance = previous);
    MapLibrePlatform.createInstance = _Platform.new;
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    DefaultMapLayer preferred = DefaultMapLayer.radar,
    Set<String> hidden = const {},
    bool meshtastic = false,
  }) async {
    final settings = SettingsStore.inMemory();
    final experimental = ExperimentalSettings(settings);
    if (meshtastic) await experimental.setMeshtasticEnabled(true);
    final defaults = DefaultMapLayerController(settings)..setLayer(preferred);
    final visibility = MapLayerVisibilityController(settings);
    if (hidden.isNotEmpty) {
      await visibility.setManyHidden(hidden, hidden: true);
    }
    final frames = _Frames();
    final rts = RealtimeNotifier<Rts>(
      RealtimeChannel(
        source: _Dead<Rts>(),
        clock: SystemClock(),
        elapsed: SystemElapsed(),
        ticker: SystemTicker(),
        config: RealtimeConfig.rts,
      ),
    );
    final eew = RealtimeNotifier<List<Eew>>(
      RealtimeChannel(
        source: _Dead<List<Eew>>(),
        clock: SystemClock(),
        elapsed: SystemElapsed(),
        ticker: SystemTicker(),
        config: RealtimeConfig.eew,
      ),
    );
    addTearDown(rts.dispose);
    addTearDown(eew.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SettingsStore>.value(value: settings),
          ChangeNotifierProvider<DefaultMapLayerController>.value(
            value: defaults,
          ),
          ChangeNotifierProvider<MapLayerVisibilityController>.value(
            value: visibility,
          ),
          ChangeNotifierProvider<ExperimentalSettings>.value(
            value: experimental,
          ),
          ChangeNotifierProvider<MapImmersiveController>(
            create: (_) => MapImmersiveController(),
          ),
          ChangeNotifierProvider<MapLayerOrderController>.value(
            value: MapLayerOrderController(settings),
          ),
          ChangeNotifierProvider<MapReferenceOutlineController>.value(
            value: MapReferenceOutlineController(settings),
          ),
          Provider<RadarRepository>.value(value: frames),
          Provider<QpesumsRepository>.value(value: frames),
          Provider<SatelliteRepository>.value(value: frames),
          Provider<Map<WindForecastModel, WindForecastRepository>>.value(
            value: {
              for (final model in WindForecastModel.values) model: frames,
            },
          ),
          Provider<Map<SatelliteChannel, SatelliteRepository>>.value(
            value: {
              for (final channel in SatelliteChannel.values) channel: frames,
            },
          ),
          Provider<MeteorLightningRepository>.value(
            value: EmptyLightningRepository(),
          ),
          Provider<MeteorWeatherRepository>.value(
            value: EmptyWeatherRepository(),
          ),
          Provider<MeteorRainRepository>.value(value: _RainRepo()),
          Provider<MeteorTyphoonRepository>.value(value: _TyphoonRepo()),
          Provider<DisasterMapRepository>.value(value: _DisasterRepo()),
          Provider<TsunamiRepository>.value(value: _TsunamiRepo()),
          Provider<TremStationRepository>.value(value: _TremRepo()),
          ChangeNotifierProvider<RealtimeNotifier<Rts>>.value(value: rts),
          ChangeNotifierProvider<RealtimeNotifier<List<Eew>>>.value(value: eew),
          Provider<Future<SeismicTravelTimeTable>>.value(
            value: Future.value(
              const SeismicTravelTimeTable({
                10: [(p: 5, r: 20, s: 10), (p: 20, r: 80, s: 40)],
              }),
            ),
          ),
          Provider<Future<RtsBoxGrid>>.value(
            value: Future.value(const RtsBoxGrid(<int, List<List<double>>>{})),
          ),
          Provider<TownDirectory>.value(
            value: TownDirectory.fromJson(const {}),
          ),
          // The basemap host is pinned to the selected LB region.
          ChangeNotifierProvider<RegionSelection>.value(
            value: RegionSelection(settings),
          ),
          Provider<RtsLiveDemand>.value(value: RtsLiveDemand()),
          Provider<RtsStationEncoder>.value(value: _NoEncoder()),
          Provider<MlIntensityEstimator>.value(value: _Ml()),
          ChangeNotifierProvider<MeshNodeStore>.value(
            value: MeshNodeStore(FakeMeshPageService(), settings),
          ),
          Provider<MeshtasticService>.value(value: FakeMeshPageService()),
          Provider<WaveformRepository>.value(value: FakeWaveforms()),
          // No channel behind it: the track layer is never selected here, and
          // a missing plugin is what the service already treats as a no-op.
          Provider<BackgroundLocationService>.value(
            value: BackgroundLocationService(platform: 0, version: 'test'),
          ),
          ChangeNotifierProvider<MapCameraHandoff>.value(
            value: MapCameraHandoff(),
          ),
          ChangeNotifierProvider<MapStationHandoff>.value(
            value: MapStationHandoff(),
          ),
          Provider<MapTileCache?>.value(value: null),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const MapPage(),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('the preferred layer is what the switcher names', (tester) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await pumpPage(tester);
    expect(find.text(l10n.mapLayerRadar), findsWidgets);
  });

  testWidgets('a hidden preference opens the next visible layer', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await pumpPage(tester, hidden: {'radar'});
    expect(find.text(l10n.mapLayerQpesums), findsWidgets);
    expect(find.text(l10n.mapLayerRadar), findsNothing);
  });

  testWidgets('hiding every layer still opens the first one', (tester) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await pumpPage(
      tester,
      hidden: {
        'radar',
        'qpesums',
        for (final model in WindForecastModel.values) 'wind-${model.key}',
        for (final channel in SatelliteChannel.values)
          channel == SatelliteChannel.irClean
              ? 'satellite'
              : 'satellite-${channel.key}',
        'lightning',
        'typhoon',
        'monitor',
        'waveform',
        'temperature',
        'humidity',
        'pressure',
        'wind',
        'rain',
        'dpm',
        'meshtastic',
        'location-track',
        'tsunami',
      },
    );
    expect(find.text(l10n.mapLayerRadar), findsWidgets);
  });

  testWidgets('the picker lists the track under daily life', (tester) async {
    // Tall enough that every group of the picker is on screen at once — the
    // sheet opens at 55 % of the height and lists thirty-odd rows.
    tester.view.physicalSize = const Size(800, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await pumpPage(tester, meshtastic: true);
    await tester.tap(find.text(l10n.mapLayerRadar).first);
    await tester.pumpAndSettle();

    double top(String text) => tester.getTopLeft(find.text(text).last).dy;
    expect(find.text(l10n.mapLayerLocationTrack), findsOneWidget);
    expect(
      find.text(l10n.mapLayerLocationTrackSubtitle),
      findsOneWidget,
      reason: 'the picker row itself says the data stays on the device',
    );
    // Daily life is the last group, and the track is its last row.
    expect(
      top(l10n.mapLayerLocationTrack),
      greaterThan(top(l10n.mapLayerCategoryLife)),
    );
    expect(
      top(l10n.mapLayerLocationTrack),
      greaterThan(top(l10n.mapLayerMeshtastic)),
    );
    for (final other in [
      l10n.mapLayerCategoryRadar,
      l10n.mapLayerCategoryWeather,
      l10n.mapLayerCategoryEarthquake,
    ]) {
      expect(top(other), lessThan(top(l10n.mapLayerCategoryLife)));
    }
  });

  testWidgets('the mesh layer is hidden until its switch is on', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    // The switched-on side is the picker test above; this is the default.
    await pumpPage(tester);
    await tester.tap(find.text(l10n.mapLayerRadar).first);
    await tester.pumpAndSettle();
    expect(find.text(l10n.mapLayerMeshtastic), findsNothing);
  });

  testWidgets('the picker lists the spectrogram beside the monitor', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await pumpPage(tester);
    await tester.tap(find.text(l10n.mapLayerRadar).first);
    await tester.pumpAndSettle();

    double top(String text) => tester.getTopLeft(find.text(text).last).dy;
    expect(find.text(l10n.waveformLayerSubtitle), findsOneWidget);
    expect(
      top(l10n.waveformSpectrogram),
      greaterThan(top(l10n.mapLayerMonitor)),
    );
    expect(top(l10n.waveformSpectrogram), lessThan(top(l10n.mapLayerTsunami)));
  });

  testWidgets('the disaster map is the layer that starts on streets', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await pumpPage(tester, preferred: DefaultMapLayer.dpm);
    expect(find.text(l10n.mapLayerDisasterMap), findsWidgets);
  });
}

/// Mesh store only needs a service instance at construction; the page does
/// not start the radio.
class FakeMeshPageService implements MeshtasticService {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.isAccessor) return null;
    return Future<Object?>.value();
  }
}
