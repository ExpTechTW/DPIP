/// The home sheet follows the selected township. A nationwide selection that
/// still shows the previous town, a failed forecast that looks like "no rain",
/// or a response that arrives after the user has already switched, would put
/// the wrong weather on the card.
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/network/api_region.dart';
import 'package:dpip/core/network/region_selection.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/weather/domain/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend_repository.dart';
import 'package:dpip/features/weather/domain/weather_forecast.dart';
import 'package:dpip/features/weather/domain/weather_realtime.dart';
import 'package:dpip/features/weather/domain/weather_snapshot.dart';
import 'package:dpip/features/weather/domain/weather_station.dart';
import 'package:dpip/features/weather/domain/weather_trend.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'warm visits are synchronous and never republish observations',
    () async {
      final regions = _savedRegions(['660', '100'])..select(2);
      addTearDown(regions.dispose);
      final servers = RegionSelection(SettingsStore.inMemory());
      addTearDown(servers.dispose);
      var age = Duration.zero;
      final calls = <String>[];
      final publications = <String>[];
      final controller = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (lat, _) async {
            calls.add('observation');
            return Ok(_weather(id: lat == 24.18 ? 'A' : 'B'));
          },
          onForecast: (code) async {
            calls.add('forecast');
            return Ok(
              WeatherForecast(updateTime: int.parse(code), forecast: const []),
            );
          },
          onTrend: (station, range) async {
            calls.add('trend');
            return Ok(
              WeatherTrend(
                id: station,
                range: range,
                times: const [10],
                temperature: const [25],
                humidity: const [70],
                pressure: const [1010],
                windSpeed: const [1],
                windDirection: const [180],
              ),
            );
          },
        ),
        _FakeHourTrendRepository(
          onHourTrend: (code) async {
            calls.add('rain');
            return Ok(
              RainHourTrend(
                startSecond: int.parse(code),
                mm: List.filled(60, 1),
              ),
            );
          },
        ),
        regions,
        _directory,
        servers: servers,
        elapsed: () => age,
        reservePublication: (source, publish) async {
          publications.add(source);
          return publish;
        },
        onRealtimeLoaded: (code, value) async =>
            publications.add('$code:${value.id}'),
      );
      addTearDown(controller.dispose);
      await pumpEventQueue();
      final first = controller.weather;
      regions.select(3);
      expect(controller.weather, isNull);
      expect(controller.forecast, isNull);
      expect(controller.hourTrend, isNull);
      expect(controller.stationTrend, isNull);
      await pumpEventQueue();
      expect(calls.length, 8);
      expect(controller.cachedEntryCount, 8);
      calls.clear();
      age = const Duration(milliseconds: 59999);
      final loading = <bool>[];
      controller.addListener(() => loading.add(controller.loading));
      for (final selection in [2, 3, 0, 2]) {
        regions.select(selection);
      }
      expect(loading, [false, false, false, false]);
      expect(controller.weather, same(first));
      expect(controller.weatherCode, '660');
      expect(controller.forecast?.updateTime, 660);
      expect(controller.hourTrend?.startSecond, 660);
      expect(controller.stationTrend?.id, 'A');
      expect(controller.stationTrendCode, '660');
      expect(calls, isEmpty);
      expect(publications, ['region:660', '660:A', 'region:100', '100:B']);

      age = const Duration(minutes: 1);
      regions.select(3);
      expect(controller.loading, isTrue);
      expect(controller.weather, isNull);
      expect(controller.forecast?.updateTime, 100);
      await pumpEventQueue();
      expect(calls, unorderedEquals(['rain', 'observation']));
      expect(controller.stationTrend?.id, 'B');
      calls.clear();
      age = const Duration(minutes: 5);
      regions.select(2);
      await pumpEventQueue();
      expect(
        calls,
        unorderedEquals(['observation', 'forecast', 'rain', 'trend']),
      );
      calls.clear();
      servers.lb = LbRegion.khh1;
      expect(calls, isEmpty);
      servers.core = CoreRegion.tyo1;
      expect(controller.weather, isNull);
      await pumpEventQueue();
      expect(calls, unorderedEquals(['observation', 'forecast', 'trend']));
      calls.clear();
      await Future.wait(List.generate(8, (_) => controller.refresh()));
      await pumpEventQueue();
      expect(
        calls,
        unorderedEquals(['observation', 'forecast', 'rain', 'trend']),
      );
    },
  );

  test('returning before completion joins equivalent requests and retries only failures', () async {
    final regions = _savedRegions(['660', '100'])..select(2);
    addTearDown(regions.dispose);
    final a = Completer<Result<WeatherRealtime?>>();
    final b = Completer<Result<WeatherRealtime?>>();
    final calls = <String>[];
    var failed = true;
    final controller = HomeWeatherController(
      _FakeWeatherRepository(
        onRealtime: (lat, _) {
          calls.add('observation');
          return lat == 24.18 ? a.future : b.future;
        },
        onForecast: (code) async {
          calls.add('forecast:$code');
          if (failed && code == '660') return const Err(TimeoutFailure('slow'));
          return Ok(
            WeatherForecast(updateTime: int.parse(code), forecast: const []),
          );
        },
      ),
      const _FakeHourTrendRepository(),
      regions,
      _directory,
    );
    addTearDown(controller.dispose);
    regions.select(3);
    regions.select(2);
    expect(calls, [
      'forecast:660',
      'observation',
      'forecast:100',
      'observation',
    ]);
    a.complete(Ok(_weather(id: 'A')));
    await _waitUntilSettled(controller);
    b.complete(Ok(_weather(id: 'B')));
    await pumpEventQueue();
    expect(controller.weather?.id, 'A');
    expect(controller.forecastFailure, isA<TimeoutFailure>());
    failed = false;
    calls.clear();
    regions.select(3);
    expect(controller.weather?.id, 'B');
    regions.select(2);
    expect(controller.weather?.id, 'A');
    expect(controller.forecast, isNull);
    await _waitUntilSettled(controller);
    expect(controller.forecast?.updateTime, 660);
    expect(calls, ['forecast:660']);
  });

  test(
    'GPS round trips and re-added targets need fresh Widget publications',
    () async {
      final regions = _savedRegions(['660', '100'])..setCurrentCode('660');
      addTearDown(regions.dispose);
      final published = <String>[];
      var calls = 0;
      final controller = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => Ok(_weather(id: '${++calls}')),
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        reservePublication: (source, publish) async => (code, value) async {
          published.add('$source:$code:${value.id}');
        },
        onRealtimeLoaded: (_, _) async => fail('unreserved publication'),
      );
      addTearDown(controller.dispose);
      await pumpEventQueue();
      regions.setCurrentCode('100');
      await pumpEventQueue();
      regions.setCurrentCode('660');
      await pumpEventQueue();
      regions.select(3);
      await pumpEventQueue();
      regions.setCurrentCode(null);
      regions.setCurrentCode('660');
      regions.select(1);
      await pumpEventQueue();
      regions.removeSaved('100');
      regions.addSaved('100');
      regions.select(3);
      await pumpEventQueue();
      expect(published, [
        'current-location:660:1',
        'current-location:100:2',
        'current-location:660:3',
        'region:100:100:4',
        'current-location:660:5',
        'region:100:100:6',
      ]);
    },
  );

  testWidgets('sleep invalidates even a frozen clock and pending refresh', (
    tester,
  ) async {
    final regions = _savedRegions(['660', '100'])..select(2);
    addTearDown(regions.dispose);
    final pending = Completer<Result<WeatherRealtime?>>();
    var calls = 0;
    final controller = HomeWeatherController(
      _FakeWeatherRepository(
        onRealtime: (_, _) async {
          calls++;
          if (calls == 3) return pending.future;
          return Ok(_weather(id: '$calls'));
        },
      ),
      const _FakeHourTrendRepository(),
      regions,
      _directory,
      binding: tester.binding,
      elapsed: () => Duration.zero,
    );
    addTearDown(controller.dispose);
    await tester.pump();
    regions.select(3);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(controller.cachedEntryCount, 6);
    final old = controller.refresh();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(controller.cachedEntryCount, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(calls, 3);
    await controller.refresh();
    pending.complete(Ok(_weather(id: 'late')));
    await old;
    expect(controller.weather?.id, '4');
    regions.select(2);
    expect(controller.weather, isNull);
    await tester.pump();
    expect(controller.weather?.id, '5');
  });

  test(
    'a regressing failover batch cannot replace or renew fresh products',
    () async {
      final regions = _savedRegions(['660'])..select(2);
      addTearDown(regions.dispose);
      final published = <int>[];
      var age = Duration.zero;
      var stamp = 200;
      final controller = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => Ok(_weather().copyWith(time: stamp)),
          onForecast: (_) async =>
              Ok(WeatherForecast(updateTime: stamp, forecast: const [])),
          onTrend: (id, range) async => Ok(
            WeatherTrend(
              id: id,
              range: range,
              times: [stamp],
              temperature: const [22],
              humidity: const [90],
              pressure: const [1010],
              windSpeed: const [1],
              windDirection: const [90],
            ),
          ),
        ),
        _FakeHourTrendRepository(
          onHourTrend: (_) async =>
              Ok(RainHourTrend(startSecond: stamp, mm: List.filled(60, 0))),
        ),
        regions,
        _directory,
        elapsed: () => age,
        onRealtimeLoaded: (_, value) async => published.add(value.time),
      );
      addTearDown(controller.dispose);
      await pumpEventQueue();
      age = const Duration(seconds: 59);
      stamp = 100;
      await controller.refresh();
      await pumpEventQueue();
      regions.select(0);
      regions.select(2);
      expect(controller.weather?.time, 200);
      expect(controller.forecast?.updateTime, 200);
      expect(controller.hourTrend?.startSecond, 200);
      expect(controller.stationTrend?.times, [200]);
      expect(published, [200]);
      age = const Duration(minutes: 1);
      stamp = 300;
      regions.select(0);
      regions.select(2);
      expect(controller.weather, isNull);
      expect(controller.hourTrend, isNull);
      await pumpEventQueue();
      expect(published, [200, 300]);
    },
  );

  for (final switchBack in [false, true]) {
    test(
      'same township source changes fence in-flight widget publication (return=$switchBack)',
      () async {
        final regions = _savedRegions(['660'])
          ..setCurrentCode('660')
          ..select(2);
        addTearDown(regions.dispose);
        final requests = <Completer<Result<WeatherRealtime?>>>[];
        final events = <String>[];
        final controller = HomeWeatherController(
          _FakeWeatherRepository(
            onRealtime: (_, _) {
              final request = Completer<Result<WeatherRealtime?>>();
              requests.add(request);
              return request.future;
            },
          ),
          const _FakeHourTrendRepository(),
          regions,
          _directory,
          onRealtimeLoaded: (code, _) async {
            events.add(code);
          },
        );
        addTearDown(controller.dispose);
        regions.select(1);
        if (switchBack) regions.select(2);
        expect(requests, hasLength(switchBack ? 3 : 2));
        // A missing replacement must not let an older request publish,
        // even when the final selection matches the original source.
        requests.last.complete(const Ok(null));
        await _waitUntilSettled(controller);
        for (final stale in requests.reversed.skip(1)) {
          stale.complete(Ok(_weather()));
        }
        await pumpEventQueue();
        expect(controller.weatherCode, isNull);
        expect(controller.weather, isNull);
        expect(events, isEmpty);
      },
    );
  }

  test(
    'a synthetic dry-hour start cannot suppress a real rain series',
    () async {
      final regions = _savedRegions(['660'])..select(2);
      addTearDown(regions.dispose);
      var rain = RainHourTrend.decode({'forecast': <dynamic>[]});
      final stamp = rain.startSecond;
      final controller = HomeWeatherController(
        _FakeWeatherRepository(onRealtime: (_, _) async => Ok(_weather())),
        _FakeHourTrendRepository(onHourTrend: (_) async => Ok(rain)),
        regions,
        _directory,
      );
      addTearDown(controller.dispose);
      await pumpEventQueue();
      expect(controller.hourTrend?.isDry, isTrue);
      rain = RainHourTrend(startSecond: stamp - 300, mm: List.filled(60, 1));
      await controller.refresh();
      expect(controller.hourTrend?.isDry, isFalse);
      rain = RainHourTrend(startSecond: stamp - 360, mm: List.filled(60, 0));
      await controller.refresh();
      expect(controller.hourTrend?.isDry, isFalse);
      rain = RainHourTrend.dry();
      await controller.refresh();
      expect(controller.hourTrend?.isDry, isTrue);
    },
  );

  test(
    'changing only Widget source revalidates only the observation',
    () async {
      final regions = _savedRegions(['660'])
        ..setCurrentCode('660')
        ..select(1);
      addTearDown(regions.dispose);
      var observations = 0;
      var forecasts = 0;
      var rains = 0;
      final controller = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async {
            observations++;
            return Ok(_weather());
          },
          onForecast: (_) async =>
              Ok(WeatherForecast(updateTime: ++forecasts, forecast: const [])),
        ),
        _FakeHourTrendRepository(
          onHourTrend: (_) async {
            rains++;
            return Ok(RainHourTrend.dry());
          },
        ),
        regions,
        _directory,
        onRealtimeLoaded: (_, _) async {},
      );
      addTearDown(controller.dispose);
      await pumpEventQueue();
      for (final target in [2, 1]) {
        regions.select(target);
        await pumpEventQueue();
      }
      expect(observations, 3);
      expect(forecasts, 1);
      expect(rains, 1);
    },
  );

  test('each selected region publishes its own reading', () async {
    final weather = _weather();
    final regions = _savedRegions(['660', '100'])..select(2);
    addTearDown(regions.dispose);
    final events = <String>[];
    final controller = HomeWeatherController(
      _FakeWeatherRepository(onRealtime: (_, _) async => Ok(weather)),
      const _FakeHourTrendRepository(),
      regions,
      _directory,
      onRealtimeLoaded: (regionCode, _) async {
        events.add('loaded:$regionCode');
      },
    );
    addTearDown(controller.dispose);
    await _waitUntilSettled(controller);

    expect(events, ['loaded:660']);

    // A selection change only publishes the new town. Widgets cache one
    // snapshot per configured target, so nothing is cleared on the way.
    regions.select(3);
    await _waitUntilSettled(controller);

    expect(events, ['loaded:660', 'loaded:100']);
  });

  test('notification with unchanged selected region does not reload', () async {
    final regions = _savedRegions(['660'])..select(2);
    addTearDown(regions.dispose);
    var realtimeCalls = 0;
    final controller = HomeWeatherController(
      _FakeWeatherRepository(
        onRealtime: (_, _) async {
          realtimeCalls += 1;
          return const Ok(null);
        },
      ),
      const _FakeHourTrendRepository(),
      regions,
      _directory,
    );
    addTearDown(controller.dispose);
    await _waitUntilSettled(controller);
    realtimeCalls = 0;

    expect(regions.addSaved('100'), isTrue);
    await _waitUntilSettled(controller);

    expect(regions.selectedCode, '660');
    expect(realtimeCalls, 0);
  });

  test('successful realtime weather invokes the callback once', () async {
    final weather = _weather();
    final repository = _FakeWeatherRepository(
      onRealtime: (_, _) async => Ok(weather),
    );
    final regions = _savedRegions(['660'])..select(2);
    addTearDown(regions.dispose);

    final callbackRelease = Completer<void>();
    final callbackCalls = <(String, WeatherRealtime)>[];
    final controller = HomeWeatherController(
      repository,
      const _FakeHourTrendRepository(),
      regions,
      _directory,
      onRealtimeLoaded: (regionCode, result) {
        callbackCalls.add((regionCode, result));
        return callbackRelease.future;
      },
    );
    addTearDown(controller.dispose);

    await _waitUntilSettled(controller);

    expect(callbackCalls, hasLength(1));
    expect(callbackCalls.single.$1, '660');
    expect(callbackCalls.single.$2, same(weather));
    callbackRelease.complete();
  });

  test('Ok(null) realtime weather does not invoke the callback', () async {
    final repository = _FakeWeatherRepository(
      onRealtime: (_, _) async => const Ok(null),
    );
    final regions = _savedRegions(['660'])..select(2);
    addTearDown(regions.dispose);
    var callbackCount = 0;
    final controller = HomeWeatherController(
      repository,
      const _FakeHourTrendRepository(),
      regions,
      _directory,
      onRealtimeLoaded: (_, _) async {
        callbackCount += 1;
      },
    );
    addTearDown(controller.dispose);

    await _waitUntilSettled(controller);

    expect(callbackCount, 0);
  });

  test('realtime failure does not invoke the callback', () async {
    final repository = _FakeWeatherRepository(
      onRealtime: (_, _) async => const Err(NetworkFailure('offline')),
    );
    final regions = _savedRegions(['660'])..select(2);
    addTearDown(regions.dispose);
    var callbackCount = 0;
    final controller = HomeWeatherController(
      repository,
      const _FakeHourTrendRepository(),
      regions,
      _directory,
      onRealtimeLoaded: (_, _) async {
        callbackCount += 1;
      },
    );
    addTearDown(controller.dispose);

    await _waitUntilSettled(controller);

    expect(callbackCount, 0);
  });

  test('superseded realtime response does not invoke the callback', () async {
    final regionAResult = Completer<Result<WeatherRealtime?>>();
    final regionBResult = Completer<Result<WeatherRealtime?>>();
    final repository = _FakeWeatherRepository(
      onRealtime: (latitude, _) => switch (latitude) {
        24.18 => regionAResult.future,
        25.04 => regionBResult.future,
        _ => throw StateError('Unexpected latitude: $latitude'),
      },
    );
    final regions = _savedRegions(['660', '100'])..select(2);
    addTearDown(regions.dispose);
    final callbackRegions = <String>[];
    final controller = HomeWeatherController(
      repository,
      const _FakeHourTrendRepository(),
      regions,
      _directory,
      onRealtimeLoaded: (regionCode, _) async {
        callbackRegions.add(regionCode);
      },
    );
    addTearDown(controller.dispose);

    regions.select(3);
    final settled = _waitUntilSettled(controller);
    regionAResult.complete(Ok(_weather()));
    regionBResult.complete(const Ok(null));
    await settled;

    expect(regions.selectedCode, '100');
    expect(callbackRegions, isEmpty);
  });

  test('latest same-region request wins across all weather state', () async {
    final firstRealtime = Completer<Result<WeatherRealtime?>>();
    final secondRealtime = Completer<Result<WeatherRealtime?>>();
    var realtimeCall = 0;
    var forecastCall = 0;
    var hourTrendCall = 0;
    final oldWeather = _weather(id: 'old', temperature: 20);
    final newWeather = _weather(id: 'new', temperature: 30);
    final newForecast = WeatherForecast(updateTime: 2, forecast: const []);
    final newHourTrend = RainHourTrend(startSecond: 2, mm: List.filled(60, 2));
    final repository = _FakeWeatherRepository(
      onRealtime: (_, _) {
        final call = realtimeCall++;
        return call == 0 ? firstRealtime.future : secondRealtime.future;
      },
      onForecast: (_) async {
        final call = forecastCall++;
        return call == 0
            ? const Err(NetworkFailure('old forecast failure'))
            : Ok(newForecast);
      },
    );
    final hourTrendRepository = _FakeHourTrendRepository(
      onHourTrend: (_) async {
        final call = hourTrendCall++;
        return call == 0
            ? const Err(NetworkFailure('old trend failure'))
            : Ok(newHourTrend);
      },
    );
    final regions = _savedRegions(['660'])..select(2);
    addTearDown(regions.dispose);
    final callbackWeather = <WeatherRealtime>[];
    final controller = HomeWeatherController(
      repository,
      hourTrendRepository,
      regions,
      _directory,
      onRealtimeLoaded: (_, weather) async {
        callbackWeather.add(weather);
      },
    );
    addTearDown(controller.dispose);

    final refresh = controller.refresh();
    secondRealtime.complete(Ok(newWeather));
    await refresh;

    expect(controller.weather, same(newWeather));
    expect(controller.forecast, same(newForecast));
    expect(controller.hourTrend, same(newHourTrend));
    expect(controller.failure, isNull);
    expect(controller.forecastFailure, isNull);
    expect(controller.hourTrendFailure, isNull);
    expect(controller.loading, isFalse);
    expect(callbackWeather, hasLength(1));
    expect(callbackWeather.single, same(newWeather));

    firstRealtime.complete(Ok(oldWeather));
    await pumpEventQueue();

    expect(controller.weather, same(newWeather));
    expect(controller.forecast, same(newForecast));
    expect(controller.hourTrend, same(newHourTrend));
    expect(controller.failure, isNull);
    expect(controller.forecastFailure, isNull);
    expect(controller.hourTrendFailure, isNull);
    expect(controller.loading, isFalse);
    expect(callbackWeather, hasLength(1));
    expect(callbackWeather.single, same(newWeather));
  });

  test('A1 cannot overwrite or publish after B then A2', () async {
    final firstA = Completer<Result<WeatherRealtime?>>();
    final secondA = Completer<Result<WeatherRealtime?>>();
    var aCall = 0;
    final repository = _FakeWeatherRepository(
      onRealtime: (latitude, _) {
        if (latitude == 25.04) return Future.value(const Ok(null));
        if (latitude != 24.18) {
          throw StateError('Unexpected latitude: $latitude');
        }

        final call = aCall++;
        return call == 0 ? firstA.future : secondA.future;
      },
    );
    final regions = _savedRegions(['660', '100'])..select(2);
    addTearDown(regions.dispose);
    final callbackWeather = <WeatherRealtime>[];
    final controller = HomeWeatherController(
      repository,
      const _FakeHourTrendRepository(),
      regions,
      _directory,
      onRealtimeLoaded: (_, weather) async {
        callbackWeather.add(weather);
      },
    );
    addTearDown(controller.dispose);

    regions.select(3);
    regions.select(2);
    final newWeather = _weather(id: 'A2', temperature: 30);
    secondA.complete(Ok(newWeather));
    await _waitUntilSettled(controller);

    expect(controller.weather, same(newWeather));
    expect(callbackWeather, hasLength(1));
    expect(callbackWeather.single, same(newWeather));

    firstA.complete(Ok(_weather(id: 'A1', temperature: 20)));
    await pumpEventQueue();

    expect(controller.weather, same(newWeather));
    expect(controller.loading, isFalse);
    expect(callbackWeather, hasLength(1));
    expect(callbackWeather.single, same(newWeather));
  });

  test(
    'late valid-region response cannot mutate or publish after Nationwide',
    () async {
      final realtime = Completer<Result<WeatherRealtime?>>();
      final oldForecast = WeatherForecast(updateTime: 1, forecast: const []);
      final oldHourTrend = RainHourTrend(
        startSecond: 1,
        mm: List.filled(60, 1),
      );
      final repository = _FakeWeatherRepository(
        onRealtime: (_, _) => realtime.future,
        onForecast: (_) async => Ok(oldForecast),
      );
      final regions = _savedRegions(['660'])..select(2);
      addTearDown(regions.dispose);
      final callbackWeather = <WeatherRealtime>[];
      final controller = HomeWeatherController(
        repository,
        _FakeHourTrendRepository(onHourTrend: (_) async => Ok(oldHourTrend)),
        regions,
        _directory,
        onRealtimeLoaded: (_, weather) async {
          callbackWeather.add(weather);
        },
      );
      addTearDown(controller.dispose);

      expect(controller.loading, isTrue);
      regions.select(0);

      expect(controller.areaCode, isNull);
      expect(controller.weather, isNull);
      expect(controller.weatherCode, isNull);
      expect(controller.forecast, isNull);
      expect(controller.hourTrend, isNull);
      expect(controller.failure, isNull);
      expect(controller.forecastFailure, isNull);
      expect(controller.hourTrendFailure, isNull);
      expect(controller.loading, isFalse);

      var lateNotificationCount = 0;
      controller.addListener(() {
        lateNotificationCount += 1;
      });
      realtime.complete(Ok(_weather(id: 'late')));
      await pumpEventQueue();

      expect(controller.weather, isNull);
      expect(controller.weatherCode, isNull);
      expect(controller.forecast, isNull);
      expect(controller.hourTrend, isNull);
      expect(controller.failure, isNull);
      expect(controller.forecastFailure, isNull);
      expect(controller.hourTrendFailure, isNull);
      expect(controller.loading, isFalse);
      expect(callbackWeather, isEmpty);
      expect(lateNotificationCount, 0);
    },
  );

  for (final selections in [
    [2, 1],
    [1, 2],
    [2, 1, 2],
    [1, 2, 1],
  ]) {
    test(
      'only the last same-township reservation publishes $selections',
      () async {
        final regions = _savedRegions(['660'])
          ..setCurrentCode('660')
          ..select(selections.first);
        addTearDown(regions.dispose);
        final requests = <Completer<Result<WeatherRealtime?>>>[];
        final reservations = <String>[];
        final publications = <String>[];
        final controller = HomeWeatherController(
          _FakeWeatherRepository(
            onRealtime: (_, _) {
              final request = Completer<Result<WeatherRealtime?>>();
              requests.add(request);
              return request.future;
            },
          ),
          const _FakeHourTrendRepository(),
          regions,
          _directory,
          reservePublication: (source, publish) async {
            final ticket = reservations.length;
            reservations.add(source);
            return (String code, WeatherRealtime weather) async {
              publications.add('$ticket:$source:$code:${weather.id}');
              await publish(code, weather);
            };
          },
          onRealtimeLoaded: (_, _) async {},
        );
        addTearDown(controller.dispose);
        await pumpEventQueue();
        for (final selection in selections.skip(1)) {
          regions.select(selection);
          await pumpEventQueue();
        }
        regions.addSaved('100');
        await pumpEventQueue();
        expect(reservations, [
          for (final index in selections)
            index == 1 ? 'current-location' : 'region:660',
        ]);
        expect(requests, hasLength(selections.length));
        requests.last.complete(Ok(_weather(id: 'final')));
        await _waitUntilSettled(controller);
        for (final old in requests.take(requests.length - 1)) {
          old.complete(Ok(_weather(id: 'old')));
        }
        await pumpEventQueue();
        expect(controller.weatherCode, '660');
        expect(controller.weather?.id, 'final');
        expect(controller.forecast, isNotNull);
        expect(controller.hourTrend, isNotNull);
        expect(publications, [
          '${selections.length - 1}:${reservations.last}:660:final',
        ]);
      },
    );
  }

  test('a completed load does not satisfy the next widget source', () async {
    final regions = _savedRegions(['660'])
      ..setCurrentCode('660')
      ..select(1);
    addTearDown(regions.dispose);
    final published = <String>[];
    var calls = 0;
    final controller = HomeWeatherController(
      _FakeWeatherRepository(
        onRealtime: (_, _) async => Ok(_weather(id: '${++calls}')),
      ),
      const _FakeHourTrendRepository(),
      regions,
      _directory,
      reservePublication: (source, publish) async =>
          (code, value) async => published.add('$source:${value.id}'),
      onRealtimeLoaded: (_, _) async {},
    );
    addTearDown(controller.dispose);
    await _waitUntilSettled(controller);
    regions.select(2);
    await _waitUntilSettled(controller);
    expect(published, ['current-location:1', 'region:660:2']);
  });

  test(
    'same-township selection reuses the load without widget callbacks',
    () async {
      final regions = _savedRegions(['660'])
        ..setCurrentCode('660')
        ..select(2);
      addTearDown(regions.dispose);
      final gate = Completer<Result<WeatherRealtime?>>();
      var calls = 0;
      final controller = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) {
            calls += 1;
            return gate.future;
          },
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
      );
      addTearDown(controller.dispose);
      regions.select(1);
      final observation = _weather();
      gate.complete(Ok(observation));
      await _waitUntilSettled(controller);
      regions.select(2);
      await pumpEventQueue();
      expect(calls, 1);
      expect(controller.weather, same(observation));
      expect(controller.forecast, isNotNull);
      expect(controller.hourTrend, isNotNull);
    },
  );

  for (final code in [null, '999']) {
    test(
      'same-code source change cannot load an unavailable town ($code)',
      () async {
        final regions = _savedRegions([?code])
          ..setCurrentCode(code)
          ..select(code == null ? 0 : 2);
        addTearDown(regions.dispose);
        final controller = HomeWeatherController(
          _FakeWeatherRepository(
            onRealtime: (_, _) async => throw StateError('Unexpected load'),
          ),
          const _FakeHourTrendRepository(),
          regions,
          _directory,
          reservePublication: (_, _) async =>
              throw StateError('Unexpected reservation'),
          onRealtimeLoaded: (_, _) async =>
              throw StateError('Unexpected publication'),
        );
        addTearDown(controller.dispose);
        regions.select(1);
        await pumpEventQueue();
        expect(controller.areaCode, code);
        expect(controller.loading, isFalse);
        expect(controller.weather, isNull);
        expect(controller.forecast, isNull);
        expect(controller.hourTrend, isNull);
      },
    );
  }

  for (final dispose in [false, true]) {
    test(
      'late same-township reservation is fenced (dispose=$dispose)',
      () async {
        final regions = _savedRegions(['660'])
          ..setCurrentCode('660')
          ..select(2);
        addTearDown(regions.dispose);
        final pending = Completer<void>();
        final events = <String>[];
        final controller = HomeWeatherController(
          _FakeWeatherRepository(
            onRealtime: (_, _) async {
              events.add('load');
              return Ok(_weather(id: 'replacement'));
            },
          ),
          const _FakeHourTrendRepository(),
          regions,
          _directory,
          reservePublication: (source, publish) async {
            events.add(source);
            if (source == 'region:660' || dispose) await pending.future;
            return (code, value) async =>
                events.add('publish:$source:${value.id}');
          },
          onRealtimeLoaded: (_, _) async {},
        );
        regions.select(1);
        if (dispose) {
          controller.dispose();
        } else {
          addTearDown(controller.dispose);
          await pumpEventQueue();
        }
        pending.complete();
        await pumpEventQueue();
        expect(events, [
          'region:660',
          'current-location',
          if (!dispose) ...['load', 'publish:current-location:replacement'],
        ]);
      },
    );
  }

  test('late response cannot mutate or publish after dispose', () async {
    final realtime = Completer<Result<WeatherRealtime?>>();
    final repository = _FakeWeatherRepository(
      onRealtime: (_, _) => realtime.future,
      onForecast: (_) async =>
          Ok(WeatherForecast(updateTime: 1, forecast: const [])),
    );
    final regions = _savedRegions(['660'])..select(2);
    addTearDown(regions.dispose);
    final callbackWeather = <WeatherRealtime>[];
    final controller = HomeWeatherController(
      repository,
      _FakeHourTrendRepository(
        onHourTrend: (_) async =>
            Ok(RainHourTrend(startSecond: 1, mm: List.filled(60, 1))),
      ),
      regions,
      _directory,
      onRealtimeLoaded: (_, weather) async {
        callbackWeather.add(weather);
      },
    );

    expect(controller.loading, isTrue);
    controller.dispose();

    realtime.complete(Ok(_weather(id: 'late')));
    await pumpEventQueue();

    expect(controller.weather, isNull);
    expect(controller.weatherCode, isNull);
    expect(controller.forecast, isNull);
    expect(controller.hourTrend, isNull);
    expect(controller.failure, isNull);
    expect(controller.forecastFailure, isNull);
    expect(controller.hourTrendFailure, isNull);
    expect(controller.loading, isTrue);
    expect(callbackWeather, isEmpty);
  });

  test('nationwide and a missing GPS town clear every feed', () async {
    final regions = RegionStore(SettingsStore.inMemory())..select(0);
    final weather = _Weather(Ok(_realtime()), Ok(_forecast()));
    final controller = HomeWeatherController(
      weather,
      _Trend(Ok(_trend())),
      regions,
      _towns(),
    );
    await pumpEventQueue();
    expect(controller.areaCode, isNull);
    expect(controller.weather, isNull);
    expect(controller.forecast, isNull);
    expect(weather.realtimeCalls, 0);

    regions.setCurrentCode(null);
    await controller.refresh();
    expect(controller.loading, isFalse);
    controller.dispose();
  });

  test('a township load keeps the reading, and a failure clears it', () async {
    final regions = RegionStore(SettingsStore.inMemory())
      ..addSaved(_code)
      ..select(2);
    final weather = _Weather(Ok(_realtime()), Ok(_forecast()));
    final trends = _Trend(Ok(_trend()));
    final controller = HomeWeatherController(
      weather,
      trends,
      regions,
      _towns(),
      gpsFix: () async => (lat: 25.033, lng: 121.565),
    );
    await pumpEventQueue();
    expect(controller.loading, isFalse);
    expect(controller.weatherCode, _code);
    expect(controller.forecast?.forecast, isNotEmpty);
    expect(controller.hourTrend?.mm, hasLength(60));
    expect(controller.failure, isNull);

    weather.realtimeResult = const Err(NetworkFailure('down'));
    weather.forecastResult = const Err(DecodeFailure('bad'));
    trends.result = const Err(TimeoutFailure('slow'));
    await controller.refresh();
    expect(controller.failure, isA<NetworkFailure>());
    expect(controller.forecastFailure, isA<DecodeFailure>());
    expect(controller.hourTrendFailure, isA<TimeoutFailure>());
    expect(controller.weather, isNull);
    expect(controller.forecast, isNull);
    expect(controller.hourTrend, isNull);
    controller.dispose();
  });

  test('a response for the previous town is dropped', () async {
    final regions = RegionStore(SettingsStore.inMemory())
      ..addSaved(_code)
      ..select(2);
    final gate = Completer<void>();
    final weather = _Weather(Ok(_realtime()), Ok(_forecast()))..gate = gate;
    final trends = _Trend(Ok(_trend()))..gate = gate;
    final controller = HomeWeatherController(
      weather,
      trends,
      regions,
      _towns(),
    );
    expect(controller.loading, isTrue);
    regions.select(0);
    gate.complete();
    await pumpEventQueue();
    expect(controller.areaCode, isNull);
    expect(controller.weather, isNull);
    expect(controller.forecast, isNull);
    controller.dispose();
  });

  test(
    'an outstanding widget reservation only delays its own observation',
    () async {
      final regions = _savedRegions(['660', '100'])..select(2);
      addTearDown(regions.dispose);
      final pending = Completer<RealtimeWeatherLoadedCallback?>();
      final events = <String>[];
      final controller = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async {
            events.add('observation');
            return Ok(_weather());
          },
          onForecast: (code) async {
            events.add('forecast:$code');
            return Ok(WeatherForecast(updateTime: 0, forecast: const []));
          },
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        reservePublication: (source, publish) async {
          if (source == 'region:660') return pending.future;
          return publish;
        },
        onRealtimeLoaded: (code, _) async => events.add('publish:$code'),
      );
      addTearDown(controller.dispose);
      expect(events, ['forecast:660']);
      regions.select(3);
      await _waitUntilSettled(controller);
      pending.complete(null);
      await Future<void>.delayed(Duration.zero);
      expect(events, [
        'forecast:660',
        'forecast:100',
        'observation',
        'publish:100',
      ]);
    },
  );

  test('a null realtime reading does not pretend to be the town', () async {
    final regions = RegionStore(SettingsStore.inMemory())
      ..addSaved(_code)
      ..select(2);
    final controller = HomeWeatherController(
      _Weather(const Ok(null), Ok(_forecast())),
      _Trend(Ok(_trend())),
      regions,
      _towns(),
      gpsFix: () async => null,
    );
    await pumpEventQueue();
    expect(controller.weather, isNull);
    expect(controller.weatherCode, isNull);
    expect(controller.forecast, isNotNull);
    controller.dispose();
  });

  test(
    'loads 24h station trend and discards stale response after region switch',
    () async {
      final firstTrend = Completer<Result<WeatherTrend>>();
      final secondTrend = Completer<Result<WeatherTrend>>();
      final regions = _savedRegions(['660', '100'])..select(2);
      addTearDown(regions.dispose);

      final controller = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (lat, _) async =>
              Ok(_weather(id: lat > 24.5 ? 'C0AC70' : 'C0O990')),
          onTrend: (id, _) =>
              id == 'C0O990' ? firstTrend.future : secondTrend.future,
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
      );
      addTearDown(controller.dispose);

      await _waitUntilSettled(controller);
      expect(controller.weather?.id, 'C0O990');
      expect(controller.stationTrend, isNull);

      // Switch to 100 before 660's trend resolves.
      regions.select(3);
      await _waitUntilSettled(controller);
      expect(controller.weather?.id, 'C0AC70');

      // Stale 660 trend arrives late and must be ignored.
      firstTrend.complete(
        const Ok(
          WeatherTrend(
            id: 'C0O990',
            range: '24h',
            times: [100],
            temperature: [25],
            humidity: [70],
            pressure: [1012.3],
            windSpeed: [1.4],
            windDirection: [151],
          ),
        ),
      );
      await pumpEventQueue();
      expect(controller.stationTrend, isNull);

      // Current 100 trend lands cleanly.
      secondTrend.complete(
        const Ok(
          WeatherTrend(
            id: 'C0AC70',
            range: '24h',
            times: [100],
            temperature: [23.7],
            humidity: [85],
            pressure: [1006.7],
            windSpeed: [0.4],
            windDirection: [290],
          ),
        ),
      );
      await pumpEventQueue();
      expect(controller.stationTrend?.id, 'C0AC70');
      expect(controller.stationTrendCode, '100');
      expect(controller.stationTrend?.pressure, [1006.7]);
    },
  );

  test(
    'loads 24h station trend and discards stale response after region switch',
    () async {
      final firstTrend = Completer<Result<WeatherTrend>>();
      final secondTrend = Completer<Result<WeatherTrend>>();
      final regions = _savedRegions(['660', '100'])..select(2);
      addTearDown(regions.dispose);

      final controller = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (lat, _) async =>
              Ok(_weather(id: lat > 24.5 ? 'C0AC70' : 'C0O990')),
          onTrend: (id, _) =>
              id == 'C0O990' ? firstTrend.future : secondTrend.future,
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
      );
      addTearDown(controller.dispose);

      await _waitUntilSettled(controller);
      expect(controller.weather?.id, 'C0O990');
      expect(controller.stationTrend, isNull);

      // Switch to 100 before 660's trend resolves.
      regions.select(3);
      await _waitUntilSettled(controller);
      expect(controller.weather?.id, 'C0AC70');

      // Stale 660 trend arrives late and must be ignored.
      firstTrend.complete(
        const Ok(
          WeatherTrend(
            id: 'C0O990',
            range: '24h',
            times: [100],
            temperature: [25],
            humidity: [70],
            pressure: [1012.3],
            windSpeed: [1.4],
            windDirection: [151],
          ),
        ),
      );
      await pumpEventQueue();
      expect(controller.stationTrend, isNull);

      // Current 100 trend lands cleanly.
      secondTrend.complete(
        const Ok(
          WeatherTrend(
            id: 'C0AC70',
            range: '24h',
            times: [100],
            temperature: [23.7],
            humidity: [85],
            pressure: [1006.7],
            windSpeed: [0.4],
            windDirection: [290],
          ),
        ),
      );
      await pumpEventQueue();
      expect(controller.stationTrend?.id, 'C0AC70');
      expect(controller.stationTrendCode, '100');
      expect(controller.stationTrend?.pressure, [1006.7]);
    },
  );
}

final _directory = TownDirectory.fromJson({
  '660': {
    'city': '臺中',
    'town': '西屯',
    'lat': 24.18,
    'lng': 120.64,
    'cityLevel': '市',
    'townLevel': '區',
  },
  '100': {
    'city': '臺北',
    'town': '中正',
    'lat': 25.04,
    'lng': 121.52,
    'cityLevel': '市',
    'townLevel': '區',
  },
});

RegionStore _savedRegions(List<String> codes) =>
    RegionStore(SettingsStore.inMemory({'home.savedRegionCodes': codes}));

Future<void> _waitUntilSettled(HomeWeatherController controller) async {
  if (!controller.loading) return;

  final settled = Completer<void>();
  void listener() {
    if (!controller.loading && !settled.isCompleted) settled.complete();
  }

  controller.addListener(listener);
  await settled.future;
  controller.removeListener(listener);
}

WeatherRealtime _weather({String id = 'C0X160', double temperature = 28.4}) =>
    WeatherRealtime(
      id: id,
      station: const WeatherRealtimeStation(
        name: '西屯',
        latitude: 24.18,
        longitude: 120.64,
        altitude: 85,
        distance: 1.2,
      ),
      time: 1789398000,
      data: WeatherRealtimeData(
        weather: '多雲',
        weatherCode: 200,
        temperature: temperature,
        humidity: 76,
        rain: 0,
        wind: WeatherWind(direction: '北', speed: 1.5, beaufort: 1),
        gust: WeatherWind(speed: 3, beaufort: 2),
      ),
    );

final class _FakeWeatherRepository implements MeteorWeatherRepository {
  const _FakeWeatherRepository({
    required this.onRealtime,
    this.onForecast,
    this.onTrend,
  });

  final Future<Result<WeatherRealtime?>> Function(double, double) onRealtime;
  final Future<Result<WeatherForecast>> Function(String)? onForecast;
  final Future<Result<WeatherTrend>> Function(String, String)? onTrend;

  @override
  Future<Result<WeatherRealtime?>> realtime(
    double latitude,
    double longitude,
  ) => onRealtime(latitude, longitude);

  @override
  Future<Result<WeatherForecast>> forecast(String code) async {
    final callback = onForecast;
    return callback == null
        ? Ok(WeatherForecast(updateTime: 0, forecast: const []))
        : callback(code);
  }

  @override
  Future<Result<WeatherTrend>> trend(String id, {String range = '24h'}) async {
    final callback = onTrend;
    if (callback == null) throw UnimplementedError();
    return callback(id, range);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FakeHourTrendRepository implements RainHourTrendRepository {
  const _FakeHourTrendRepository({this.onHourTrend});

  final Future<Result<RainHourTrend>> Function(String)? onHourTrend;

  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async {
    final callback = onHourTrend;
    return callback == null
        ? Ok(RainHourTrend(startSecond: 0, mm: List.filled(60, 0)))
        : callback(code);
  }
}

const _code = '6300100';

TownDirectory _towns() => TownDirectory.fromJson({
  _code: {
    'city': '臺北',
    'town': '中正',
    'lat': 25.0,
    'lng': 121.5,
    'cityLevel': '市',
    'townLevel': '區',
  },
});

WeatherForecast _forecast() => WeatherForecast(
  updateTime: 1,
  forecast: [
    WeatherForecastPoint(
      time: '14:00',
      temperature: 28,
      apparentTemp: 30,
      humidity: 70,
      weather: '多雲',
      weatherCode: 200,
      pop: 20,
      wind: const ForecastWind(direction: 'NE', speed: 2, beaufort: 2),
    ),
  ],
);

WeatherRealtime _realtime() => WeatherRealtime(
  id: 'C0X160',
  station: const WeatherRealtimeStation(
    name: 'Taipei',
    latitude: 25,
    longitude: 121.5,
    altitude: 8,
    distance: 1.2,
  ),
  time: 1,
  data: const WeatherRealtimeData(
    weather: '多雲',
    weatherCode: 200,
    temperature: 28,
    rain: 0,
    wind: WeatherWind(speed: 1.5, beaufort: 1),
    gust: WeatherWind(),
  ),
);

RainHourTrend _trend() =>
    RainHourTrend(startSecond: 0, mm: List<double>.filled(60, 0));

class _Weather implements MeteorWeatherRepository {
  _Weather(this.realtimeResult, this.forecastResult);

  Result<WeatherRealtime?> realtimeResult;
  Result<WeatherForecast> forecastResult;
  Completer<void>? gate;
  int realtimeCalls = 0;

  Future<void> _wait() async {
    final gate = this.gate;
    if (gate != null) await gate.future;
  }

  @override
  Future<Result<WeatherRealtime?>> realtime(
    double latitude,
    double longitude,
  ) async {
    realtimeCalls++;
    await _wait();
    return realtimeResult;
  }

  @override
  Future<Result<WeatherForecast>> forecast(String code) async {
    await _wait();
    return forecastResult;
  }

  @override
  Future<Result<Map<String, WeatherStation>>> stations() async => const Ok({});

  @override
  Future<Result<WeatherSnapshot>> latest() async =>
      const Err(NetworkFailure('unused'));

  @override
  Future<Result<List<int>>> history() async => const Ok([]);

  @override
  Future<Result<WeatherSnapshot>> at(int second) async =>
      const Err(NetworkFailure('unused'));

  @override
  Future<Result<WeatherTrend>> trend(String id, {String range = '24h'}) async =>
      const Err(NetworkFailure('unused'));
}

class _Trend implements RainHourTrendRepository {
  _Trend(this.result);

  Result<RainHourTrend> result;
  Completer<void>? gate;

  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async {
    final gate = this.gate;
    if (gate != null) await gate.future;
    return result;
  }
}
