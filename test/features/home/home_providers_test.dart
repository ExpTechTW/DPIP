/// `homeProviders` is a list of lazy create closures. Nothing in the list
/// runs until a widget reads the controller, so a test has to ask for each
/// one or the closures stay uncovered.
library;

import 'dart:async';
import 'dart:convert';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/location_mode.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/location_status.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/settings/locale_controller.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/storage/weather_day_store.dart';
import 'package:dpip/core/weather/weather_day_recorder.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/home/home_providers.dart';
import 'package:dpip/features/home/presentation/home_active_events_controller.dart';
import 'package:dpip/features/home/presentation/home_reset_signal.dart';
import 'package:dpip/features/home/presentation/home_sheet_extent.dart';
import 'package:dpip/core/platform/widget_snapshot_writer.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/weather/current_weather_widget_coordinator.dart';
import 'package:dpip/features/weather/data/current_weather_widget_publisher.dart';
import 'package:dpip/features/weather/domain/current_weather_widget_sync.dart';
import 'package:dpip/features/weather/domain/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend_repository.dart';
import 'package:dpip/features/weather/domain/weather_forecast.dart';
import 'package:dpip/features/weather/domain/weather_realtime.dart';
import 'package:dpip/shared/map/map_camera_handoff.dart';
import 'package:dpip/shared/map/map_station_handoff.dart';
import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../events/presentation/event_card_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('iOS callback forwards region and weather to Widget publish', () async {
    final weather = _weather();
    String? publishedRegionCode;
    WeatherRealtime? publishedWeather;
    final callback = createCurrentWeatherWidgetCallback(
      platform: TargetPlatform.iOS,
      publish: ({required regionCode, required weather}) async {
        publishedRegionCode = regionCode;
        publishedWeather = weather;
      },
    );

    expect(callback, isNotNull);

    await callback!('660', weather);

    expect(publishedRegionCode, '660');
    expect(publishedWeather, same(weather));
  });

  test('Widget callback is enabled for iOS and Android', () {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      final callback = createCurrentWeatherWidgetCallback(
        platform: platform,
        publish: _unusedPublish,
      );

      expect(callback, isNotNull, reason: '$platform has a home-screen Widget');
    }
  });

  test('Widget callback is disabled where there is no home-screen Widget', () {
    for (final platform in TargetPlatform.values.where(
      (platform) =>
          platform != TargetPlatform.iOS && platform != TargetPlatform.android,
    )) {
      final callback = createCurrentWeatherWidgetCallback(
        platform: platform,
        publish: _unusedPublish,
      );

      expect(
        callback,
        isNull,
        reason: '$platform has no home-screen Widget to publish to',
      );
    }
  });

  test(
    'a deferred Widget publish still files the day and is reported',
    () async {
      final recorder = _DayRecorder();
      final callback = composeRealtimeLoadedCallback(
        publish: (_, _) async => throw const WidgetPublicationDeferred(),
        recorder: recorder,
        isOwnLocation: (code) => code == '660',
      );

      await expectLater(
        callback('660', _weather()),
        throwsA(isA<WidgetPublicationDeferred>()),
      );
      await expectLater(
        callback('100', _weather()),
        throwsA(isA<WidgetPublicationDeferred>()),
      );

      expect(recorder.towns, ['660']);
    },
  );

  // The wiring the app actually runs: the Home callback → the real coordinator
  // → the real publisher → the writer. An adapter test on its own would pass
  // with the coordinator unplugged, which is the state this replaced.
  test(
    'an Android Home update reaches the writer as a source-tagged snapshot',
    () async {
      final regions = RegionStore(
        SettingsStore.inMemory({
          'home.savedRegionCodes': ['660'],
        }),
      );
      final writer = _RecordingWriter();
      final coordinator = CurrentWeatherWidgetCoordinator(
        regions,
        _directoryWithXitun(),
        CurrentWeatherWidgetPublisher(writer),
        time: () => (
          calibratedNow: DateTime.utc(2026, 9, 16, 4),
          calibratedTimeOffset: const Duration(minutes: -5),
        ),
        isTimeSynced: () => true,
        syncTime: () async {},
      );
      regions.select(2);

      final callback = createCurrentWeatherWidgetCallback(
        platform: TargetPlatform.android,
        publish: coordinator.publish,
      );

      await callback!('660', _weather());

      expect(writer.writes, hasLength(1));
      expect(writer.writes.single.kind, WidgetSnapshotKind.currentWeather);
      final decoded =
          jsonDecode(writer.writes.single.json) as Map<String, dynamic>;
      expect(decoded['sourceIdentifier'], 'region:660');
      expect(decoded['regionCode'], '660');
    },
  );

  test('an Android Home update is ignored when the selection has moved', () async {
    // A late callback for a region the user has already left must not publish:
    // the Widget would otherwise show the town the app was on a moment ago.
    final regions = RegionStore(
      SettingsStore.inMemory({
        'home.savedRegionCodes': ['660', '661'],
      }),
    );
    final writer = _RecordingWriter();
    final coordinator = CurrentWeatherWidgetCoordinator(
      regions,
      _directoryWithXitun(),
      CurrentWeatherWidgetPublisher(writer),
      time: () => (
        calibratedNow: DateTime.utc(2026, 9, 16, 4),
        calibratedTimeOffset: Duration.zero,
      ),
      isTimeSynced: () => true,
      syncTime: () async {},
    );
    regions.select(2);

    final callback = createCurrentWeatherWidgetCallback(
      platform: TargetPlatform.android,
      publish: coordinator.publish,
    );

    await callback!('999', _weather());

    expect(writer.writes, isEmpty);
  });

  for (final (selections, completeBeforeSwitch) in [
    ([2, 1], false),
    ([1, 2], false),
    ([2, 1, 2], false),
    ([1, 2, 1], false),
    ([2, 1], true),
    ([1, 2], true),
  ]) {
    testWidgets(
      'same-township sources $selections publish the latest observation '
      '(first completed before switch: $completeBeforeSwitch)',
      (tester) async {
        final regions =
            RegionStore(
                SettingsStore.inMemory({
                  'home.savedRegionCodes': ['660'],
                }),
              )
              ..setCurrentCode('660')
              ..select(selections.first);
        final directory = _directoryWithXitun();
        final writer = _RecordingWriter();
        final coordinator = CurrentWeatherWidgetCoordinator(
          regions,
          directory,
          CurrentWeatherWidgetPublisher(writer),
          time: () => (
            calibratedNow: DateTime.utc(2026, 9, 16, 4),
            calibratedTimeOffset: Duration.zero,
          ),
          isTimeSynced: () => true,
        );
        final location = LocationService(
          directory,
          isAvailable: () async => false,
          fix: () async => null,
          lastKnown: () async => null,
          status: () async => LocationStatus.denied,
        );
        final requests = <Completer<Result<WeatherRealtime?>>>[];
        late HomeWeatherController controller;
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<CurrentWeatherWidgetSync>.value(value: coordinator),
              Provider<MeteorWeatherRepository>.value(
                value: _Weather(() {
                  final request = Completer<Result<WeatherRealtime?>>();
                  requests.add(request);
                  return request.future;
                }),
              ),
              Provider<RainHourTrendRepository>.value(value: _Hours()),
              ChangeNotifierProvider<RegionStore>.value(value: regions),
              Provider<TownDirectory>.value(value: directory),
              Provider<LocationService>.value(value: location),
              Provider<WeatherDayRecorder>.value(
                value: WeatherDayRecorder(const WeatherDayStore(null)),
              ),
              ChangeNotifierProvider<LocationMode>.value(
                value: LocationMode(SettingsStore.inMemory(), directory),
              ),
              ...homeProviders(),
            ],
            child: Builder(
              builder: (context) {
                controller = context.read<HomeWeatherController>();
                return const SizedBox();
              },
            ),
          ),
        );
        String sourceFor(int selection) =>
            selection == 1 ? 'current-location' : 'region:660';
        final first = _weather(time: 1789398001);
        final obsolete = _weather(time: 1789398002);
        final latest = _weather(time: 1789398003);
        final published = <(String, int)>[];
        List<(Object?, Object?)> writtenObservations() => [
          for (final write in writer.writes)
            switch (jsonDecode(write.json) as Map<String, dynamic>) {
              {
                'sourceIdentifier': final source,
                'observationTime': final time,
              } =>
                (source, time),
              _ => throw StateError('Missing source or observation time'),
            },
        ];

        writer.currentWeatherSnapshots['region:100'] = 'cached other township';
        if (completeBeforeSwitch) {
          requests.single.complete(Ok(first));
          await tester.pump();
          published.add((sourceFor(selections.first), first.time));
          expect(writtenObservations(), published);
        }
        for (final selection in selections.skip(1)) {
          regions.select(selection);
          await tester.pump();
        }
        expect(regions.addSaved('100'), isTrue);
        expect(regions.addSaved('101'), isTrue);
        await tester.pump();

        // Exercise obsolete responses on both sides of the final observation.
        final firstFinishesLate =
            !completeBeforeSwitch &&
            selections.length == 2 &&
            selections.first == 1;
        if (!completeBeforeSwitch && !firstFinishesLate) {
          requests.first.complete(Ok(first));
          await tester.pump();
          expect(writtenObservations(), isEmpty);
        }
        expect(requests, hasLength(selections.length));
        requests.last.complete(Ok(latest));
        await tester.pump();
        if (firstFinishesLate) {
          requests.first.complete(Ok(first));
          await tester.pump();
        }
        if (selections.length == 3) {
          requests[1].complete(Ok(obsolete));
          await tester.pump();
        }
        published.add((sourceFor(selections.last), latest.time));
        expect(writtenObservations(), published);
        expect(controller.weather, same(latest));
        expect(controller.forecast, isNotNull);
        expect(controller.hourTrend, isNotNull);
        expect(writer.blanketClears, 0);
        expect(writer.clears, isEmpty);
        expect(
          writer.currentWeatherSnapshots['region:100'],
          'cached other township',
        );
        // The selected source stays eligible across a warm round trip.
        // Check the serialized snapshot, not just the controller callback.
        final handoff = controller.refresh();
        await tester.pump();
        regions.select(0);
        regions.select(selections.last);
        expect(controller.weather, same(latest));
        final fresh = _weather(time: 1789398004);
        requests.last.complete(Ok(fresh));
        await tester.pump();
        await handoff;
        expect(requests, hasLength(selections.length + 1));
        expect(controller.weather, same(fresh));
        published.add((sourceFor(selections.last), fresh.time));
        expect(writtenObservations(), published);
        expect(
          writer.currentWeatherSnapshots['region:100'],
          'cached other township',
        );

        // A same-station regression is only usable to confirm Current
        // Location. The coordinator must serialize the actual, older time.
        final confirmation = controller.refresh();
        await tester.pump();
        regions.select(0);
        regions.select(selections.last);
        requests.last.complete(Ok(first));
        await tester.pump();
        await confirmation;
        if (selections.last == 1) {
          published.add(('current-location', first.time));
        }
        expect(writtenObservations(), published);
        expect(controller.weather, same(fresh));
        expect(controller.failure, isA<UnexpectedFailure>());
        expect(controller.activeAcquisitionCount, 0);
        expect(controller.pendingDeliveryCount, 0);
        expect(
          writer.currentWeatherSnapshots['region:100'],
          'cached other township',
        );

        final pending = controller.refresh();
        await tester.pump();
        expect(requests, hasLength(selections.length + 3));
        await tester.pumpWidget(const SizedBox());
        requests.last.complete(Ok(_weather(time: 1789398005)));
        await pending;
        expect(writtenObservations(), published);
        regions.dispose();
      },
      variant: TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }

  testWidgets(
    'a selection change preserves saved and current-location widget snapshots',
    (tester) async {
      final regions = RegionStore(
        SettingsStore.inMemory({
          'home.savedRegionCodes': ['660', '661'],
        }),
      );
      final directory = _directoryWithXitun();
      final writer = _RecordingWriter();
      final coordinator = CurrentWeatherWidgetCoordinator(
        regions,
        directory,
        CurrentWeatherWidgetPublisher(writer),
        time: () => (
          calibratedNow: DateTime.utc(2026, 9, 16, 4),
          calibratedTimeOffset: Duration.zero,
        ),
        isTimeSynced: () => true,
        syncTime: () async {},
      );
      regions.select(2);
      final location = LocationService(
        directory,
        isAvailable: () async => false,
        fix: () async => null,
        lastKnown: () async => null,
        status: () async => LocationStatus.denied,
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<CurrentWeatherWidgetSync>.value(value: coordinator),
            Provider<MeteorWeatherRepository>.value(value: _Weather()),
            Provider<RainHourTrendRepository>.value(value: _Hours()),
            ChangeNotifierProvider<RegionStore>.value(value: regions),
            Provider<TownDirectory>.value(value: directory),
            Provider<LocationService>.value(value: location),
            Provider<WeatherDayRecorder>.value(
              value: WeatherDayRecorder(const WeatherDayStore(null)),
            ),
            ChangeNotifierProvider<LocationMode>.value(
              value: LocationMode(SettingsStore.inMemory(), directory),
            ),
            ...homeProviders(),
          ],
          child: Builder(
            builder: (context) {
              context.read<HomeWeatherController>();
              return const SizedBox();
            },
          ),
        ),
      );
      await coordinator.publish(regionCode: '660', weather: _weather());
      // Switch only the source, keeping the same valid township.
      regions.setCurrentCode('660');
      regions.select(1);
      await tester.pump();
      expect(writer.clears, isEmpty);
      expect(writer.blanketClears, 0);
      regions.select(2);
      await tester.pump();
      final cached = writer.currentWeatherSnapshots['region:660'];
      expect(cached, isNotNull);
      // Seed the separate native current-location target.
      const currentLocation = '{"sourceIdentifier":"current-location"}';
      writer.currentWeatherSnapshots['current-location'] = currentLocation;

      // Run the real provider wiring. No replacement observation arrives: an
      // offline selection change must not erase the snapshot a home-screen
      // widget still uses for the previous town, on either platform.
      regions.select(3);
      await tester.pump();
      expect(writer.currentWeatherSnapshots['region:660'], cached);
      expect(
        writer.currentWeatherSnapshots['current-location'],
        currentLocation,
      );
      expect(writer.clears, isEmpty);
      expect(writer.blanketClears, 0);

      regions.select(0);
      await tester.pump();
      expect(writer.currentWeatherSnapshots['region:660'], cached);
      expect(
        writer.currentWeatherSnapshots['current-location'],
        currentLocation,
      );
      expect(writer.clears, isEmpty);
      expect(writer.blanketClears, 0);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'Home invalidates in-flight notices on language changes and resume',
    (tester) async {
      final settings = SettingsStore.inMemory();
      final locale = LocaleController(settings);
      final regions = RegionStore(settings)..setCurrentCode('660');
      final repository = _Events();
      final pending = repository.requests;
      late HomeActiveEventsController controller;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<EventRepository>.value(value: repository),
            Provider<TownDirectory>.value(value: _directoryWithXitun()),
            ChangeNotifierProvider.value(value: regions),
            ChangeNotifierProvider.value(value: locale),
            ...homeProviders(),
          ],
          child: Builder(
            builder: (context) {
              controller = context.read<HomeActiveEventsController>();
              return RefreshOnAppear(
                tabIndex: 0,
                onAppear: controller.refresh,
                child: const SizedBox(),
              );
            },
          ),
        ),
      );
      expect(pending, hasLength(1));
      final original = eventCard(send: DateTime.utc(2026), expiresOpen: true);
      pending.single.complete(Ok([original]));
      await tester.pump();
      expect(controller.events, [original]);
      unawaited(controller.refresh());
      await locale.setLocale(const Locale('ja'));
      expect(pending, hasLength(3));
      expect(controller.events, [original]);
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      tester.platformDispatcher.localesTestValue = const [Locale('en')];
      expect(pending, hasLength(3), reason: 'The app has a language override');
      pending.last.complete(const Err(NetworkFailure('language refresh')));
      await tester.pump();
      expect(controller.failure, isA<NetworkFailure>());
      expect(controller.events, [original]);
      final japanese = eventCard(
        send: original.send,
        expiresOpen: true,
        lang: 'ja',
      );
      final retry = controller.refresh();
      expect(controller.events, [original]);
      pending.last.complete(Ok([japanese]));
      await retry;
      expect(controller.events, [japanese]);
      expect(controller.failure, isNull);
      await locale.setLocale(null);
      tester.platformDispatcher.localesTestValue = const [Locale('ko')];
      expect(pending, hasLength(6));
      pending[1].complete(const Ok([]));
      pending[4].complete(const Err(NetworkFailure('old language')));
      await tester.pump();
      expect(controller.loading, isTrue);
      expect(controller.failure, isNull);
      expect(controller.events, [japanese]);
      final localized = eventCard(
        send: original.send,
        expiresOpen: true,
        lang: 'ko',
      );
      pending.last.complete(Ok([localized]));
      await tester.pump();
      expect(controller.events, [localized]);

      unawaited(controller.refresh());
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect(pending, hasLength(7));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(pending, hasLength(8));
      expect(controller.events, [localized]);
      pending.last.complete(Ok([localized]));
      await tester.pump();
      pending[6].complete(const Err(NetworkFailure('pre-resume')));
      await tester.pump();
      expect(controller.failure, isNull);
      expect(controller.loading, isFalse);
      expect(controller.events, [localized]);

      await locale.setLocale(const Locale('ja'));
      expect(pending, hasLength(9));
      expect(controller.events, [localized]);
      regions.select(0);
      expect(controller.events, isEmpty);
      expect(pending, hasLength(10));
      pending[8].complete(Ok([japanese]));
      await tester.pump();
      expect(controller.loading, isTrue);
      expect(controller.events, isEmpty);
      pending.last.complete(const Ok([]));
      await tester.pump();
      expect(controller.loading, isFalse);
      regions.select(1);
      pending.last.complete(Ok([japanese]));
      await tester.pump();
      expect(controller.events, [japanese]);
      regions.setCurrentCode('invalid');
      expect(controller.events, isEmpty);
      await controller.refresh();
      expect(pending, hasLength(11), reason: 'Do not fall back to nationwide');
      expect(controller.failure, isA<DecodeFailure>());
      await tester.pumpWidget(const SizedBox());
      regions.setCurrentCode('660');
      await locale.setLocale(const Locale('en'));
      tester.platformDispatcher.localesTestValue = const [Locale('ja')];
      expect(pending, hasLength(11));
    },
  );

  testWidgets('each home provider builds its controller', (tester) async {
    final store = RegionStore(SettingsStore.inMemory());
    const directory = TownDirectory({});
    final location = LocationService(
      directory,
      isAvailable: () async => false,
      fix: () async => null,
      lastKnown: () async => null,
      status: () async => LocationStatus.denied,
    );

    late HomeSheetExtent extent;
    late HomeResetSignal reset;
    late MapCameraHandoff camera;
    late MapStationHandoff stations;
    late HomeWeatherController weather;
    late HomeActiveEventsController events;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<CurrentWeatherWidgetSync>.value(value: _WidgetSync()),
          Provider<MeteorWeatherRepository>.value(value: _Weather()),
          Provider<RainHourTrendRepository>.value(value: _Hours()),
          ChangeNotifierProvider<RegionStore>.value(value: store),
          Provider<TownDirectory>.value(value: directory),
          Provider<LocationService>.value(value: location),
          Provider<WeatherDayRecorder>.value(
            value: WeatherDayRecorder(const WeatherDayStore(null)),
          ),
          ChangeNotifierProvider<LocationMode>.value(
            value: LocationMode(SettingsStore.inMemory(), directory),
          ),
          Provider<EventRepository>.value(value: _Events()),
          ChangeNotifierProvider(
            create: (_) => LocaleController(SettingsStore.inMemory()),
          ),
          ...homeProviders(),
        ],
        child: Builder(
          builder: (context) {
            extent = context.read<HomeSheetExtent>();
            reset = context.read<HomeResetSignal>();
            camera = context.read<MapCameraHandoff>();
            stations = context.read<MapStationHandoff>();
            weather = context.read<HomeWeatherController>();
            events = context.read<HomeActiveEventsController>();
            return const SizedBox();
          },
        ),
      ),
    );

    expect(extent.value, HomeSheetExtent.rest);
    expect(weather.areaCode, isNull);
    expect(events.events, isEmpty);
    reset.fire();
    expect(camera.homeBounds, isNull);
    expect(stations, isNotNull);
  });
}

/// One township, enough for the coordinator to build a snapshot.
TownDirectory _directoryWithXitun() => TownDirectory.fromJson({
  '660': {
    'city': '臺中',
    'town': '西屯',
    'lat': 24.18,
    'lng': 120.64,
    'cityLevel': '市',
    'townLevel': '區',
  },
});

Future<void> _unusedPublish({
  required String regionCode,
  required WeatherRealtime weather,
}) async {}

WeatherRealtime _weather({int time = 1789398000}) => WeatherRealtime(
  id: 'C0X160',
  station: const WeatherRealtimeStation(
    name: '西屯',
    latitude: 24.18,
    longitude: 120.64,
    altitude: 85,
    distance: 1.2,
  ),
  time: time,
  data: const WeatherRealtimeData(
    weather: '多雲',
    weatherCode: 200,
    temperature: 28.4,
    humidity: 76,
    rain: 0,
    wind: WeatherWind(direction: '北', speed: 1.5, beaufort: 1),
    gust: WeatherWind(speed: 3, beaufort: 2),
  ),
);

/// Records which townships a reading was filed under.
class _DayRecorder extends WeatherDayRecorder {
  _DayRecorder() : super(const WeatherDayStore(null));

  final towns = <String>[];

  @override
  Future<void> record(
    String townCode, {
    required int time,
    double? temperature,
    double? rain1h,
  }) async => towns.add(townCode);
}

/// Records what the coordinator asked the platform to store.
class _RecordingWriter implements WidgetSnapshotWriter {
  final writes = <({WidgetSnapshotKind kind, String json})>[];
  final clears = <({WidgetSnapshotKind kind, String? source})>[];
  final currentWeatherSnapshots = <String, String>{};
  int blanketClears = 0;

  @override
  Future<Result<void>> write({
    required WidgetSnapshotKind kind,
    required String json,
    String? sourceIdentifier,
  }) async {
    writes.add((kind: kind, json: json));
    if (kind == WidgetSnapshotKind.currentWeather && sourceIdentifier != null) {
      currentWeatherSnapshots[sourceIdentifier] = json;
    }
    return const Ok(null);
  }

  @override
  Future<Result<void>> clear({
    required WidgetSnapshotKind kind,
    String? sourceIdentifier,
  }) async {
    if (sourceIdentifier == null) {
      blanketClears += 1;
      currentWeatherSnapshots.clear();
    } else {
      clears.add((kind: kind, source: sourceIdentifier));
      currentWeatherSnapshots.remove(sourceIdentifier);
    }
    return const Ok(null);
  }
}

class _WidgetSync implements CurrentWeatherWidgetSync {
  final published = <String>[];
  int blanketClears = 0;

  @override
  Future<bool> publish({
    required String regionCode,
    required WeatherRealtime weather,
    bool Function()? isCurrent,
  }) async {
    published.add(regionCode);
    return true;
  }

  @override
  Future<void> clear() async {
    blanketClears += 1;
  }
}

class _Weather implements MeteorWeatherRepository {
  _Weather([this.onRealtime]);

  final Future<Result<WeatherRealtime?>> Function()? onRealtime;

  @override
  Future<Result<WeatherRealtime?>> realtime(double lat, double lng) =>
      onRealtime?.call() ?? Future.value(const Ok(null));

  @override
  Future<Result<WeatherForecast>> forecast(String code) async =>
      Ok(const WeatherForecast(updateTime: 0, forecast: []));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _Hours implements RainHourTrendRepository {
  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async =>
      Ok(RainHourTrend.dry(startUtc: DateTime.utc(2026, 1, 15)));
}

class _Events implements EventRepository {
  @override
  Future<Result<List<EventCard>>> events({String? regionCode}) async =>
      const Ok([]);

  final requests = <Completer<Result<List<EventCard>>>>[];

  @override
  Future<Result<List<EventCard>>> activeEvents({String? regionCode}) {
    final request = Completer<Result<List<EventCard>>>();
    requests.add(request);
    return request.future;
  }

  @override
  Future<Result<EventCardDetail>> detail({
    required int id,
    String? regionCode,
  }) async => const Err(NetworkFailure('offline'));
}
