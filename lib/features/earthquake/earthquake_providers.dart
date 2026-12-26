import 'dart:io';

import 'package:dpip/core/build/demo_flags.dart';
import 'package:dpip/core/di/shared_deps.dart';
import 'package:dpip/core/network/sse/sse_mux.dart';
import 'package:dpip/core/notifications/live_update/live_update_notifier.dart';
import 'package:dpip/core/platform/device/device_info.dart';
import 'package:dpip/core/platform/live_activity/eew_live_activity_data.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/realtime_channel.dart';
import 'package:dpip/core/realtime/realtime_config.dart';
import 'package:dpip/core/realtime/realtime_notifier.dart';
import 'package:dpip/core/realtime/realtime_source.dart';
import 'package:dpip/core/realtime/ticker.dart';
import 'package:dpip/core/settings/eew_cwa_only_settings.dart';
import 'package:dpip/core/settings/eew_spoken_announcement_settings.dart';
import 'package:dpip/core/storage/ml_model_store.dart';
import 'package:dpip/core/storage/trem_station_store.dart';
import 'package:dpip/core/version/app_build.dart';
import 'package:dpip/features/earthquake/data/earthquake_api.dart';
import 'package:dpip/features/earthquake/data/eew/eew_live_activity_publisher.dart';
import 'package:dpip/features/earthquake/data/eew/eew_ml_max_source.dart';
import 'package:dpip/features/earthquake/data/eew/eew_realtime_source.dart';
import 'package:dpip/features/earthquake/data/eew/eew_repository_impl.dart';
import 'package:dpip/features/earthquake/data/eew/ml_intensity_service.dart';
import 'package:dpip/features/earthquake/data/eew/seismic_travel_time_source.dart';
import 'package:dpip/features/earthquake/data/live_update/live_activity_scenario_launcher.dart';
import 'package:dpip/features/earthquake/data/live_update/live_update_estimator.dart';
import 'package:dpip/features/earthquake/data/live_update/live_update_scenario_runner.dart';
import 'package:dpip/features/earthquake/data/monitor_demo.dart';
import 'package:dpip/features/earthquake/data/report/report_repository_impl.dart';
import 'package:dpip/features/earthquake/data/rts/rts_box_grid_source.dart';
import 'package:dpip/features/earthquake/data/rts/rts_realtime_source.dart';
import 'package:dpip/features/earthquake/data/rts/rts_worker_service.dart';
import 'package:dpip/features/earthquake/data/rts/trem_station_repository_impl.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_repository.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_town_levels.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/earthquake/domain/live_update/live_activity_scenario_player.dart';
import 'package:dpip/features/earthquake/domain/report/report_repository.dart';
import 'package:dpip/features/earthquake/domain/rts/rts.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_box_grid.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_live_demand.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_station_encoder.dart';
import 'package:dpip/features/earthquake/domain/rts/trem_station_repository.dart';
import 'package:dpip/features/earthquake/presentation/eew_realtime_controller.dart';
import 'package:dpip/features/earthquake/presentation/rts_realtime_controller.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

/// Earthquake providers: the EEW repository, report catalogue, and the live
/// EEW + RTS realtime feeds (one shared SSE connection behind the
/// `RealtimeSource` seam).
///
/// Each realtime channel is built and registered **eagerly** here (not in a lazy
/// provider `create`), because `RealtimeService.startAll()` runs after the first
/// frame and needs every channel already registered on the shared service.
List<SingleChildWidget> earthquakeProviders(SharedDeps deps) {
  final api = EarthquakeApi(deps.apiClient);
  final eewCwaOnly = EewCwaOnlySettings(deps.settings);
  final eewSpokenAnnouncement = EewSpokenAnnouncementSettings(deps.settings);
  final repository = EewRepositoryImpl(api, cwaOnly: () => eewCwaOnly.enabled);
  final reports = ReportRepositoryImpl(api);
  final tremStations = TremStationRepositoryImpl(
    deps.apiClient,
    TremStationStore(deps.database.durable),
    now: () => AppTime.utc,
  );
  // Held by the 強震監視器 while it is on screen: only then does the RTS feed
  // need every frame, rather than the alerting ones the stream's sleep sends.
  final rtsLiveDemand = RtsLiveDemand();
  // ML v1 township estimates. The EEW source starts loading it on the first
  // alert, then republishes it if the model's nationwide maximum is higher;
  // the monitor reuses the same service for its township wash.
  final mlIntensity = MlIntensityService(
    client: deps.apiClient,
    store: MlModelStore(deps.database.durable),
    now: () => AppTime.utc,
  );

  // Bundled CWA P/S travel-time table (asset load, not network) — loaded once
  // here and shared as a `Future` (mirrors `Future<TownBoundaries>` in
  // `core_providers.dart`) so a consumer just awaits it, no repeated I/O.
  final travelTimeTable = const SeismicTravelTimeSource().load();
  // The Live Update's local estimate reads the same table in this isolate
  // rather than loading its own (a push on a background engine does).
  EewLiveUpdateEstimator.shareTable(travelTimeTable);

  // The iOS EEW Live Activity works out local shaking and the S-wave arrival
  // itself, on renders the app may not be running for: hand its widget the
  // packed S-wave table and the observer through the App Group. iOS only; a
  // no-op elsewhere (including tests).
  EewLiveActivityPublisher(
    data: const EewLiveActivityData(),
    table: travelTimeTable,
    appBuild: AppBuild.code,
    lastFix: deps.locationService.lastKnownFix,
    fixes: deps.deviceLocationReporter.fixes,
    regions: deps.regionStore,
    towns: deps.townDirectory,
  ).start();

  // Bundled RTS box grid (asset load, not network) — same `Future` pattern.
  final boxGrid = const RtsBoxGridSource().load();

  // One SSE connection for both live feeds (`/api/v1/sse?topics=…`): each
  // source registers its topic and leases a share of it, so the app holds a
  // single socket per device however many feeds are live, and it closes when
  // every feed has let go (background). Only a feed that is really streaming
  // registers its topic — a demo source asks the server for nothing.
  final liveStream = SseMux.lb(deps.apiClient);

  // Live EEW, a snapshot topic of the shared stream — bursty, connection-open
  // liveness, with the one-shot GET polled as a flagged fallback while the
  // stream is down. Debug runs with `DPIP_DEMO_MONITOR=1` swap in a synthetic alert
  // instead (see monitor_demo.dart) — its parameters are read from the newest
  // real earthquake report, so the 強震監視器 shows a plausible wavefront
  // without waiting for a live event.
  final eewSource = kMonitorDemoEnabled
      ? DemoEewSource(reports) as RealtimeSource<List<Eew>>
      : kStartupEewDemoEnabled
      ? StartupEewDemoSource() as RealtimeSource<List<Eew>>
      : EewRealtimeSource(
          liveStream.topic(EarthquakeApi.eewTopic, snapshot: true).connect,
          cwaOnly: () => eewCwaOnly.enabled,
          poll: api.getEewRealtime,
        ) as RealtimeSource<List<Eew>>;
  final eewChannel = RealtimeChannel<List<Eew>>(
    source: EewMlMaxSource(eewSource, mlIntensity),
    clock: deps.serverClock,
    elapsed: SystemElapsed(),
    ticker: const SystemTicker(),
    config: RealtimeConfig.eew,
    label: 'eew',
  );
  deps.realtimeService.register(eewChannel);
  final eewController = EewRealtimeController(eewChannel);

  // Live RTS: the `trem.rts.v1` topic of the shared stream — every frame
  // while the monitor holds [rtsLiveDemand] (`mode=live` on the connection),
  // only the alerting ones otherwise. The demo flag swaps in a synthetic
  // frame generator the same way. Live frames are decoded on a worker
  // isolate, started on the first one.
  final rtsWorker = RtsWorkerService();
  final rtsSource = kMonitorDemoEnabled
      ? DemoRtsSource(stations: tremStations) as RealtimeSource<Rts>
      : RtsRealtimeSource(
          liveStream.topic(EarthquakeApi.rtsTopic).connect,
          demand: rtsLiveDemand,
          worker: rtsWorker,
        ) as RealtimeSource<Rts>;
  final rtsChannel = RealtimeChannel<Rts>(
    source: rtsSource,
    clock: deps.serverClock,
    elapsed: SystemElapsed(),
    ticker: const SystemTicker(),
    config: RealtimeConfig.rts,
    label: 'rts',
  );
  deps.realtimeService.register(rtsChannel);
  final rtsController = RtsRealtimeController(rtsChannel);

  return [
    Provider<EewRepository>.value(value: repository),
    ChangeNotifierProvider<EewCwaOnlySettings>.value(value: eewCwaOnly),
    ChangeNotifierProvider<EewSpokenAnnouncementSettings>.value(
      value: eewSpokenAnnouncement,
    ),
    Provider<ReportRepository>.value(value: reports),
    Provider<EarthquakeShareSource>.value(value: reports),
    ChangeNotifierProvider<EewRealtimeController>.value(value: eewController),
    ChangeNotifierProvider<RtsRealtimeController>.value(value: rtsController),
    // The EEW feed under its core supertype + the seismic station directory, so
    // the map's RTS layer can consume both without importing this feature.
    // ChangeNotifierProvider (not Provider) because RealtimeNotifier is a
    // Listenable — a plain Provider throws the invalid-value-type check.
    ChangeNotifierProvider<RealtimeNotifier<Rts>>.value(value: rtsController),
    // Same supertype trick for the home sheet's live EEW alert section — home
    // renders from the core notifier, never this feature's presentation.
    ChangeNotifierProvider<RealtimeNotifier<List<Eew>>>.value(
      value: eewController,
    ),
    Provider<Future<SeismicTravelTimeTable>>.value(value: travelTimeTable),
    // The notification test page's scenarios: a Live Activity on iOS, a
    // Live Update on Android 16 and later, behind the same interface.
    if (Platform.isAndroid)
      // Only on a device that can ever draw one. The API level is asked when
      // the test page first reads this, not at startup; until it answers the
      // page shows no group, and the group — last on the page — moves
      // nothing above it when it appears.
      FutureProvider<LiveActivityScenarioLauncher?>(
        create: (_) => liveUpdateScenarioLauncher(
          sdkInt: () async => (await DeviceInfoService.load()).sdkInt,
          create: () => _liveUpdateScenarios(travelTimeTable),
        ),
        initialData: null,
      )
    else
      Provider<LiveActivityScenarioLauncher?>.value(
        value: Platform.isIOS
            ? DeviceLiveActivityScenarioLauncher(
                runner: const IosLiveActivityRunner(),
                table: travelTimeTable,
                // The widget estimates for what is stored in the App Group,
                // not for what the app would resolve now: plan with the same.
                observer: const EewLiveActivityData().observer,
                // wall-clock: the widget counts a scenario down against the
                // device clock, so its origin has to be on that clock too.
                now: () => DateTime.now(),
              )
            : null,
      ),
    Provider<Future<RtsBoxGrid>>.value(value: boxGrid),
    Provider<TremStationRepository>.value(value: tremStations),
    Provider<RtsLiveDemand>.value(value: rtsLiveDemand),
    // The worker the live frames are decoded on also builds the monitor's
    // station layer from them.
    Provider<RtsStationEncoder>.value(value: rtsWorker),
    Provider<MlIntensityEstimator>.value(value: mlIntensity),
  ];
}

/// The Android scenarios: each step goes through the push entry point's own
/// handler, estimated at the position a real push is estimated at
/// (`LiveUpdateObserver.kt`) over the table the app already loaded, and
/// planned on the calibrated clock a push is drawn on.
LiveActivityScenarioLauncher _liveUpdateScenarios(
  Future<SeismicTravelTimeTable> table,
) {
  final notifier = LiveUpdateNotifier();
  return DeviceLiveActivityScenarioLauncher(
    runner: AndroidLiveUpdateRunner(
      estimator: EewLiveUpdateEstimator(
        table: () => table,
        observer: notifier.observer,
      ),
      notifier: notifier,
    ),
    table: table,
    observer: notifier.observer,
    now: () => AppTime.utc,
  );
}
