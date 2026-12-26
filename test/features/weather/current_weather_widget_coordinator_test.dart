import 'dart:async';
import 'dart:convert';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/platform/home_widget/widget_snapshot_writer.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/clock.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/server_clock.dart';
import 'package:dpip/core/realtime/server_time_source.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/weather/current_weather_widget_coordinator.dart';
import 'package:dpip/features/weather/data/current_weather_widget_publisher.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only publish valid observation seconds after calibration', () async {
    final now = DateTime.utc(2026, 9, 16, 4);
    final seconds = now.millisecondsSinceEpoch ~/ 1000;
    for (final synced in [true, false]) {
      final regions = RegionStore(
        SettingsStore.inMemory({
          'home.savedRegionCodes': ['660'],
        }),
      )..select(2);
      final writer = _FakeWidgetSnapshotWriter();
      var ready = synced;
      final coordinator = CurrentWeatherWidgetCoordinator(
        regions,
        _directoryWithXitun(),
        CurrentWeatherWidgetPublisher(writer),
        isTimeSynced: () => ready,
        syncTime: () async {
          ready = true;
        },
        time: () => (calibratedNow: now, calibratedTimeOffset: Duration.zero),
      );
      for (final time in [0, seconds + 121, seconds * 1000, seconds + 120]) {
        ready = synced;
        await coordinator.publish(
          regionCode: '660',
          weather: _weather(time: time),
        );
        expect(writer.writeCallCount, time == seconds + 120 ? 1 : 0);
      }
    }
  });

  test(
    'default clock adapters sync before publishing calibrated time',
    () async {
      final deviceNow = DateTime.utc(2026, 9, 16, 4);
      final source = _ControlledTimeSource();
      AppTime.install(
        ServerClock(_FakeClock(deviceNow), _FakeElapsed(), source),
      );
      final regions = RegionStore(
        SettingsStore.inMemory({
          'home.savedRegionCodes': ['660'],
        }),
      );
      final writer = _FakeWidgetSnapshotWriter();
      final coordinator = CurrentWeatherWidgetCoordinator(
        regions,
        _directoryWithXitun(),
        CurrentWeatherWidgetPublisher(writer),
      );
      regions.select(2);

      final publish = coordinator.publish(
        regionCode: '660',
        weather: _weather(),
      );

      expect(source.requests, hasLength(1));
      expect(writer.writeCallCount, 0);

      source.requests.single.complete(
        Ok(deviceNow.add(const Duration(minutes: 3)).millisecondsSinceEpoch),
      );
      await publish;

      expect(writer.writeCallCount, 1);
      final decoded = jsonDecode(writer.writtenJson!) as Map<String, dynamic>;
      expect(decoded['calibratedTimeOffsetMilliseconds'], 180_000);
    },
  );

  test('already synced publishes immediately with calibrated offset', () async {
    final regions = RegionStore(
      SettingsStore.inMemory({
        'home.savedRegionCodes': ['660'],
      }),
    );
    final directory = _directoryWithXitun();
    final writer = _FakeWidgetSnapshotWriter();
    var syncCallCount = 0;
    final coordinator = CurrentWeatherWidgetCoordinator(
      regions,
      directory,
      CurrentWeatherWidgetPublisher(writer),
      time: () => (
        calibratedNow: DateTime.utc(2026, 9, 16, 4),
        calibratedTimeOffset: const Duration(minutes: -5),
      ),
      isTimeSynced: () => true,
      syncTime: () async {
        syncCallCount += 1;
      },
    );

    regions.select(2);

    await coordinator.publish(regionCode: '660', weather: _weather());

    expect(syncCallCount, 0);
    expect(writer.writeCallCount, 1);
    writer.fail = true;
    expect(
      await coordinator.publish(regionCode: '660', weather: _weather()),
      isFalse,
    );
    expect(writer.writtenKind, WidgetSnapshotKind.currentWeather);
    expect(writer.writtenSourceIdentifier, 'region:660');

    final decoded = jsonDecode(writer.writtenJson!) as Map<String, dynamic>;

    expect(decoded['schemaVersion'], 7);
    expect(decoded['sourceIdentifier'], 'region:660');
    expect(decoded['regionCode'], '660');
    expect(decoded['regionName'], '西屯區');
    expect(decoded['stationName'], '西屯');
    expect(decoded['weather'], '多雲');
    expect(decoded['isNight'], isA<bool>());
    expect(decoded['nextDayNightTransitionTime'], isA<int>());
    expect(decoded['calibratedTimeOffsetMilliseconds'], -300_000);
    expect(decoded['temperature'], 28.4);
    expect(decoded['windDirection'], '北');
    expect(decoded['windSpeed'], 1.5);
    expect(decoded['apparentTemperature'], closeTo(31.722497337967848, 1e-9));
  });

  test(
    'publishes snapshot with null apparent temperature when wind is missing',
    () async {
      final regions = RegionStore(
        SettingsStore.inMemory({
          'home.savedRegionCodes': ['660'],
        }),
      );
      final writer = _FakeWidgetSnapshotWriter();
      final coordinator = CurrentWeatherWidgetCoordinator(
        regions,
        _directoryWithXitun(),
        CurrentWeatherWidgetPublisher(writer),
        time: () => (
          calibratedNow: DateTime.utc(2026, 9, 16, 4),
          calibratedTimeOffset: Duration.zero,
        ),
        isTimeSynced: () => true,
      );
      regions.select(2);

      await coordinator.publish(
        regionCode: '660',
        weather: _weather(windSpeed: null),
      );

      expect(writer.writeCallCount, 1);
      final decoded = jsonDecode(writer.writtenJson!) as Map<String, dynamic>;
      expect(decoded['windSpeed'], isNull);
      expect(decoded['apparentTemperature'], isNull);
    },
  );

  test('waits for initial sync then publishes exactly once', () async {
    final regions = RegionStore(
      SettingsStore.inMemory({
        'home.savedRegionCodes': ['660'],
      }),
    );
    final writer = _FakeWidgetSnapshotWriter();
    final sync = Completer<void>();
    var isSynced = false;
    var timeCallCount = 0;
    var syncCallCount = 0;
    final coordinator = CurrentWeatherWidgetCoordinator(
      regions,
      _directoryWithXitun(),
      CurrentWeatherWidgetPublisher(writer),
      time: () {
        timeCallCount += 1;
        return (
          calibratedNow: DateTime.utc(2026, 9, 16, 4),
          calibratedTimeOffset: const Duration(minutes: 3),
        );
      },
      isTimeSynced: () => isSynced,
      syncTime: () {
        syncCallCount += 1;
        return sync.future;
      },
    );
    regions.select(2);

    final publish = coordinator.publish(regionCode: '660', weather: _weather());

    expect(syncCallCount, 1);
    expect(timeCallCount, 0);
    expect(writer.writeCallCount, 0);

    isSynced = true;
    sync.complete();
    await publish;

    expect(timeCallCount, 1);
    expect(writer.writeCallCount, 1);
    final decoded = jsonDecode(writer.writtenJson!) as Map<String, dynamic>;
    expect(decoded['calibratedTimeOffsetMilliseconds'], 180_000);
  });

  test('does not publish when initial sync fails', () async {
    final regions = RegionStore(
      SettingsStore.inMemory({
        'home.savedRegionCodes': ['660'],
      }),
    );
    final writer = _FakeWidgetSnapshotWriter();
    var timeCallCount = 0;
    final coordinator = CurrentWeatherWidgetCoordinator(
      regions,
      _directoryWithXitun(),
      CurrentWeatherWidgetPublisher(writer),
      time: () {
        timeCallCount += 1;
        return (
          calibratedNow: DateTime.utc(2026, 9, 16, 4),
          calibratedTimeOffset: Duration.zero,
        );
      },
      isTimeSynced: () => false,
      syncTime: () async {},
    );
    regions.select(2);

    await coordinator.publish(regionCode: '660', weather: _weather());

    expect(timeCallCount, 0);
    expect(writer.writeCallCount, 0);
  });

  test('does not publish when region changes while sync is pending', () async {
    final regions = RegionStore(
      SettingsStore.inMemory({
        'home.savedRegionCodes': ['660', '100'],
      }),
    );
    final writer = _FakeWidgetSnapshotWriter();
    final sync = Completer<void>();
    var isSynced = false;
    var timeCallCount = 0;
    final coordinator = CurrentWeatherWidgetCoordinator(
      regions,
      _directoryWithXitun(),
      CurrentWeatherWidgetPublisher(writer),
      time: () {
        timeCallCount += 1;
        return (
          calibratedNow: DateTime.utc(2026, 9, 16, 4),
          calibratedTimeOffset: Duration.zero,
        );
      },
      isTimeSynced: () => isSynced,
      syncTime: () => sync.future,
    );
    regions.select(2);

    final publish = coordinator.publish(regionCode: '660', weather: _weather());
    regions.select(3);
    isSynced = true;
    sync.complete();
    await publish;

    expect(regions.selectedCode, '100');
    expect(timeCallCount, 0);
    expect(writer.writeCallCount, 0);
  });

  for (final event in [
    'controller revoked',
    'selection returns',
    'same town changes target',
    'cleared',
  ]) {
    test('pending clock cannot republish when $event', () async {
      final regions =
          RegionStore(
              SettingsStore.inMemory({
                'home.savedRegionCodes': ['660', '100'],
              }),
            )
            ..setCurrentCode('660')
            ..select(2);
      addTearDown(regions.dispose);
      final writer = _FakeWidgetSnapshotWriter();
      final sync = Completer<void>();
      var synced = false;
      final coordinator = CurrentWeatherWidgetCoordinator(
        regions,
        _directoryWithXitun(),
        CurrentWeatherWidgetPublisher(writer),
        time: () => (
          calibratedNow: DateTime.utc(2026, 9, 16, 4),
          calibratedTimeOffset: Duration.zero,
        ),
        isTimeSynced: () => synced,
        syncTime: () => sync.future,
      );

      var current = true;
      final publish = coordinator.publish(
        regionCode: '660',
        weather: _weather(),
        isCurrent: () => current,
      );
      switch (event) {
        case 'controller revoked':
          current = false;
        case 'selection returns':
          regions.select(3);
          regions.select(2);
        case 'same town changes target':
          regions.select(1);
        case 'cleared':
          await coordinator.clear();
      }
      synced = true;
      sync.complete();
      expect(await publish, isFalse);
      expect(writer.writeCallCount, 0);
      expect(
        await coordinator.publish(regionCode: '660', weather: _weather()),
        isTrue,
      );
      expect(writer.writeCallCount, 1);
    });
  }

  test('does not publish when the selected region does not match', () async {
    final regions = RegionStore(
      SettingsStore.inMemory({
        'home.savedRegionCodes': ['660', '100'],
      }),
    );
    final writer = _FakeWidgetSnapshotWriter();
    final coordinator = CurrentWeatherWidgetCoordinator(
      regions,
      _directoryWithXitun(),
      CurrentWeatherWidgetPublisher(writer),
    );

    regions.select(3);

    await coordinator.publish(regionCode: '660', weather: _weather());

    expect(regions.selectedCode, '100');
    expect(writer.called, isFalse);
  });

  test('does not publish when the selected town is unknown', () async {
    final regions = RegionStore(
      SettingsStore.inMemory({
        'home.savedRegionCodes': ['660'],
      }),
    );
    final writer = _FakeWidgetSnapshotWriter();
    final coordinator = CurrentWeatherWidgetCoordinator(
      regions,
      TownDirectory.fromJson(const {}),
      CurrentWeatherWidgetPublisher(writer),
    );

    regions.select(2);

    await coordinator.publish(regionCode: '660', weather: _weather());

    expect(writer.called, isFalse);
  });

  test('clear delegates to the current weather writer path', () async {
    final regions = RegionStore(SettingsStore.inMemory());
    final writer = _FakeWidgetSnapshotWriter();
    final coordinator = CurrentWeatherWidgetCoordinator(
      regions,
      _directoryWithXitun(),
      CurrentWeatherWidgetPublisher(writer),
    );

    await coordinator.clear();

    expect(writer.clearCallCount, 1);
    expect(writer.clearedKind, WidgetSnapshotKind.currentWeather);
  });
}

TownDirectory _directoryWithXitun() {
  return TownDirectory.fromJson({
    '660': {
      'city': '臺中',
      'town': '西屯',
      'lat': 24.18,
      'lng': 120.64,
      'cityLevel': '市',
      'townLevel': '區',
    },
  });
}

WeatherRealtime _weather({double? windSpeed = 1.5, int time = 1789398000}) {
  return WeatherRealtime(
    id: 'C0X160',
    station: const WeatherRealtimeStation(
      name: '西屯',
      latitude: 24.18,
      longitude: 120.64,
      altitude: 85,
      distance: 1.2,
    ),
    time: time,
    data: WeatherRealtimeData(
      weather: '多雲',
      weatherCode: 200,
      temperature: 28.4,
      humidity: 76,
      rain: 0.0,
      wind: WeatherWind(direction: '北', speed: windSpeed, beaufort: 1),
      gust: const WeatherWind(speed: 3.0, beaufort: 2),
    ),
  );
}

final class _FakeWidgetSnapshotWriter implements WidgetSnapshotWriter {
  bool fail = false;
  bool called = false;
  int writeCallCount = 0;
  WidgetSnapshotKind? writtenKind;
  String? writtenJson;
  String? writtenSourceIdentifier;
  int clearCallCount = 0;
  WidgetSnapshotKind? clearedKind;

  @override
  Future<Result<void>> clear({
    required WidgetSnapshotKind kind,
    String? sourceIdentifier,
  }) async {
    clearCallCount += 1;
    clearedKind = kind;
    return const Ok(null);
  }

  @override
  Future<Result<void>> write({
    required WidgetSnapshotKind kind,
    required String json,
    String? sourceIdentifier,
  }) async {
    called = true;
    writeCallCount += 1;
    writtenKind = kind;
    writtenJson = json;
    writtenSourceIdentifier = sourceIdentifier;
    if (fail) return const Err(UnexpectedFailure('unavailable'));

    return const Ok(null);
  }
}

final class _FakeClock implements Clock {
  _FakeClock(this.current);

  final DateTime current;

  @override
  DateTime now() => current;
}

final class _FakeElapsed implements Elapsed {
  @override
  Duration get elapsed => Duration.zero;
}

final class _ControlledTimeSource implements ServerTimeSource {
  final requests = <Completer<Result<int>>>[];

  @override
  Future<Result<int>> serverTimeMs() {
    final request = Completer<Result<int>>();
    requests.add(request);
    return request.future;
  }
}
