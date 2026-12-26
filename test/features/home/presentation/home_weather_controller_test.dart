/// The home sheet follows the selected township. A nationwide selection that
/// still shows the previous town, a failed forecast that looks like "no rain",
/// or a response that arrives after the user has already switched, would put
/// the wrong weather on the card.
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/network/region/api_region.dart';
import 'package:dpip/core/network/region/region_selection.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/home_widget_publication.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/observation/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/features/weather/domain/observation/weather_snapshot.dart';
import 'package:dpip/features/weather/domain/observation/weather_station.dart';
import 'package:dpip/features/weather/domain/observation/weather_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend_repository.dart';
import 'package:dpip/shared/navigation/widget_location_link.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';

WeatherTrend _series(String id, int time) => WeatherTrend(
  id: id,
  range: '24h',
  times: [time],
  temperature: const [20],
  humidity: const [85],
  pressure: const [1010],
  windSpeed: const [1],
  windDirection: const [90],
);

void main() {
  test('a fresh Current response after display expiry can still confirm its location', () async {
    final regions = _savedRegions(['660'])..setCurrentCode('660');
    addTearDown(regions.dispose);
    final response = Completer<Result<WeatherRealtime?>>();
    var calls = 0;
    var age = Duration.zero;
    final writes = <int>[];
    final c = HomeWeatherController(
      _FakeWeatherRepository(
        onRealtime: (_, _) async =>
            ++calls == 1 ? Ok(_weather().copyWith(time: 200)) : response.future,
      ),
      const _FakeHourTrendRepository(),
      regions,
      _directory,
      elapsed: () => age,
      onRealtimeLoaded: (_, v) async => writes.add(v.time),
    );
    addTearDown(c.dispose);
    await pumpEventQueue();
    age = const Duration(seconds: 59);
    final refresh = c.refresh();
    regions.select(0);
    regions.select(1);
    age = const Duration(minutes: 1);
    response.complete(Ok(_weather().copyWith(time: 100)));
    await refresh;
    await pumpEventQueue();
    expect(c.weather, isNull);
    expect(c.failure, isA<UnexpectedFailure>());
    expect(writes, [200, 100]);
    expect(calls, 2);
    expect(c.pendingDeliveryCount, 0);
  });

  test(
    'peer expiry during HTTP cannot authorize an older saved observation',
    () async {
      final regions = _savedRegions(['660'])..setCurrentCode('660');
      addTearDown(regions.dispose);
      final response = Completer<Result<WeatherRealtime?>>();
      var calls = 0;
      var age = Duration.zero;
      final writes = <int>[];
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => ++calls == 1
              ? Ok(_weather().copyWith(time: 200))
              : response.future,
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        elapsed: () => age,
        onRealtimeLoaded: (_, v) async => writes.add(v.time),
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      age = const Duration(seconds: 59);
      regions.select(2);
      age = const Duration(minutes: 1);
      response.complete(Ok(_weather().copyWith(time: 100)));
      await pumpEventQueue();
      expect(c.weather, isNull);
      expect(c.failure, isA<UnexpectedFailure>());
      expect(writes, [200]);
      expect(calls, 2);
      expect(c.pendingDeliveryCount, 0);
    },
  );

  test('a retired saved peer cannot veto the first Current response', () async {
    final regions = _savedRegions(['660'])
      ..setCurrentCode('660')
      ..select(2);
    addTearDown(regions.dispose);
    final pending = Completer<Result<WeatherRealtime?>>();
    final writes = <int>[];
    var calls = 0;
    final c = HomeWeatherController(
      _FakeWeatherRepository(
        onRealtime: (_, _) async =>
            ++calls == 1 ? Ok(_weather().copyWith(time: 200)) : pending.future,
      ),
      const _FakeHourTrendRepository(),
      regions,
      _directory,
      onRealtimeLoaded: (_, v) async => writes.add(v.time),
    );
    addTearDown(c.dispose);
    await pumpEventQueue();
    regions.select(1);
    regions.removeSaved('660');
    pending.complete(Ok(_weather().copyWith(time: 100)));
    await pumpEventQueue();
    expect(c.weather?.time, 100);
    expect(c.failure, isNull);
    expect(writes, [200, 100]);
  });

  testWidgets(
    'synchronous station dispatch cannot reschedule another town expiry',
    (tester) async {
      final regions = _savedRegions(['100'])
        ..setCurrentCode('660')
        ..select(2);
      addTearDown(regions.dispose);
      var age = Duration.zero;
      var calls = 0;
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (lat, _) async {
            if (++calls == 2) return const Err(NetworkFailure('offline'));
            return Ok(_weather(id: lat == 24.18 ? 'A' : 'B'));
          },
          onTrend: (id, _) async {
            if (id == 'A') regions.select(2);
            return Ok(_series(id, 10));
          },
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        elapsed: () => age,
      );
      addTearDown(c.dispose);
      await tester.pump();
      await c.refresh();
      age = const Duration(seconds: 59);
      regions.select(1);
      await tester.pump();
      expect(c.areaCode, '100');
      expect(c.weather?.id, 'B');
      expect(c.failure, isA<NetworkFailure>());
      age = const Duration(seconds: 60);
      await tester.pump(const Duration(seconds: 1));
      expect(c.weather, isNull);
    },
  );

  testWidgets(
    'repeated reattachment and invalidation release every acquisition',
    (tester) async {
      final regions = _savedRegions(['100'])..setCurrentCode('660');
      addTearDown(regions.dispose);
      final responses = <Completer<Result<WeatherRealtime?>>>[];
      var releases = 0;
      var reservations = 0;
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async {
            final next = Completer<Result<WeatherRealtime?>>();
            responses.add(next);
            return next.future;
          },
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        elapsed: () => Duration.zero,
        reservationForRequest: (released) {
          unawaited(
            released.then((_) {
              releases++;
            }),
          );
          return (_, publish) async {
            reservations++;
            return publish;
          };
        },
        onRealtimeLoaded: (_, _) async {},
      );
      addTearDown(c.dispose);
      for (var i = 0; i < 32; i++) {
        await tester.pump();
        responses.last.complete(Ok(_weather().copyWith(time: 200)));
        await tester.pump();
        final refresh = c.refresh();
        await tester.pump();
        for (var j = 0; j < 4; j++) {
          regions.select(0);
          regions.select(1);
          expect(c.activeAcquisitionCount, 1);
        }
        if (i.isOdd) regions.setCurrentCode(null);
        responses.last.complete(Ok(_weather().copyWith(time: 100)));
        await tester.pump();
        await refresh;
        expect(c.pendingRequestCount, 0);
        expect(c.activeAcquisitionCount, 0);
        expect(c.pendingDeliveryCount, 0);
        expect(c.cachedEntryCount, lessThanOrEqualTo(4));
        expect(releases, responses.length);
        regions.setCurrentCode(null);
        if (i < 31) regions.setCurrentCode('660');
      }
      expect(responses, hasLength(64));
      expect(reservations, 80);
      expect(releases, 64);
    },
  );

  for (final time in [100, 300]) {
    test('clock wait cannot outlive the observation lease ($time)', () async {
      final regions = _savedRegions(['660'])..setCurrentCode('660');
      addTearDown(regions.dispose);
      var age = Duration.zero;
      final clock = Completer<void>();
      final writes = <int>[];
      var requests = 0;
      late HomeWeatherController c;
      c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async =>
              Ok(_weather().copyWith(time: ++requests == 1 ? 200 : time)),
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        elapsed: () => age,
        onRealtimeLoaded: (_, value) async {
          final guard = c.publicationGuard();
          if (value.time != 200) await clock.future;
          if (!guard()) throw const WidgetPublicationDeferred();
          writes.add(value.time);
        },
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      age = const Duration(seconds: 59);
      await c.refresh();
      age = Duration(seconds: time == 100 ? 60 : 119);
      clock.complete();
      await pumpEventQueue();
      expect(writes, [200]);
    });
  }

  test('detaching Current for the same saved town requires a new acquisition on revisit', () async {
    final regions = _savedRegions(['660'])..setCurrentCode('660');
    addTearDown(regions.dispose);
    final pending = Completer<Result<WeatherRealtime?>>();
    final writes = <(bool, int)>[];
    var calls = 0;
    final c = HomeWeatherController(
      _FakeWeatherRepository(
        onRealtime: (_, _) async {
          if (++calls == 2) return pending.future;
          return Ok(_weather().copyWith(time: calls == 4 ? 300 : 200));
        },
      ),
      const _FakeHourTrendRepository(),
      regions,
      _directory,
      onRealtimeLoaded: (_, v) async =>
          writes.add((regions.selectedIndex == 1, v.time)),
    );
    addTearDown(c.dispose);
    await pumpEventQueue();
    final refresh = c.refresh();
    regions.select(2);
    await pumpEventQueue();
    pending.complete(Ok(_weather().copyWith(time: 100)));
    await refresh;
    regions.select(0);
    regions.select(1);
    await pumpEventQueue();
    expect(writes, [(true, 200), (false, 200), (true, 300)]);
    expect(calls, 4);
  });

  test(
    'expiry while away does not cancel a dispatched warm replacement',
    () async {
      final regions = _savedRegions(['660'])..setCurrentCode('660');
      addTearDown(regions.dispose);
      final response = Completer<Result<WeatherRealtime?>>();
      var age = Duration.zero;
      var calls = 0;
      final writes = <int>[];
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => ++calls == 1
              ? Ok(_weather().copyWith(time: 200))
              : response.future,
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        elapsed: () => age,
        onRealtimeLoaded: (_, v) async => writes.add(v.time),
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      age = const Duration(seconds: 59);
      final refresh = c.refresh();
      regions.select(0);
      age = const Duration(minutes: 1);
      regions.select(1);
      expect(c.weather, isNull);
      response.complete(Ok(_weather().copyWith(time: 300)));
      await refresh;
      await pumpEventQueue();
      expect(writes, [200, 300]);
      expect(calls, 2);
    },
  );

  test(
    'invalid product epochs cannot fence valid forecast and trend replacements',
    () async {
      final regions = _savedRegions(['660'])..select(2);
      addTearDown(regions.dispose);
      var stamp = 1;
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => Ok(_weather()),
          onForecast: (_) async =>
              Ok(WeatherForecast(updateTime: stamp * 1000, forecast: const [])),
          onTrend: (id, _) async => Ok(_series(id, stamp)),
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      stamp = 9000000000000;
      await c.refresh();
      await pumpEventQueue();
      expect(c.forecast?.updateTime, 1000);
      expect(c.forecastFailure, isA<DecodeFailure>());
      expect(c.stationTrend?.times, [1]);
      stamp = 2;
      await c.refresh();
      await pumpEventQueue();
      expect(c.forecast?.updateTime, 2000);
      expect(c.stationTrend?.times, [2]);
    },
  );

  test(
    'Widget destination resolving to the same station joins its 24h request',
    () async {
      final regions = _savedRegions(['660', '100'])..select(2);
      addTearDown(regions.dispose);
      final gate = Completer<Result<WeatherTrend>>();
      var calls = 0;
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => Ok(_weather(id: 'shared')),
          onTrend: (id, _) async =>
              ++calls == 1 ? Ok(_series(id, 10)) : gate.future,
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        onRealtimeLoaded: (_, _) async {},
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      await c.refresh();
      final link = WidgetLocationLink.parse(
        Uri.parse('/home?widgetLocation=region:100'),
      )!;
      expect(c.selectFromWidget(link), isTrue);
      await pumpEventQueue();
      expect(c.stationTrend?.times, [10]);
      gate.complete(Ok(_series('shared', 20)));
      await pumpEventQueue();
      expect(c.stationTrendCode, '100');
      expect(c.stationTrend?.times, [20]);
      expect(calls, 2);
    },
  );

  testWidgets(
    'unchanged station completion still notifies a concurrent rain expiry',
    (tester) async {
      final regions = _savedRegions(['660'])..select(2);
      addTearDown(regions.dispose);
      var age = Duration.zero;
      final series = Completer<Result<WeatherTrend>>();
      var calls = 0;
      final rain = _Trend(Ok(_trend()));
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => Ok(_weather(id: 'A')),
          onTrend: (id, _) async =>
              ++calls == 1 ? Ok(_series(id, 10)) : series.future,
        ),
        rain,
        regions,
        _directory,
        elapsed: () => age,
      );
      addTearDown(c.dispose);
      await tester.pump();
      age = const Duration(seconds: 59);
      rain.result = const Err(NetworkFailure('offline'));
      await c.refresh();
      var last = c.hourTrend;
      expect(last, isNotNull);
      c.addListener(() => last = c.hourTrend);
      age = const Duration(minutes: 1);
      series.complete(Ok(_series('A', 10)));
      await tester.pump();
      expect(last, isNull);
    },
  );

  test('equal-time correction invalidates the other source display', () async {
    final regions = _savedRegions(['660'])
      ..setCurrentCode('660')
      ..select(1);
    addTearDown(regions.dispose);
    var temperature = 20.0;
    final c = HomeWeatherController(
      _FakeWeatherRepository(
        onRealtime: (_, _) async => Ok(_weather(temperature: temperature)),
      ),
      const _FakeHourTrendRepository(),
      regions,
      _directory,
      onRealtimeLoaded: (_, _) async {},
    );
    addTearDown(c.dispose);
    await pumpEventQueue();
    temperature = 30;
    regions.select(2);
    await pumpEventQueue();
    regions.select(0);
    regions.select(1);
    expect(c.weather?.data.temperature, isNot(20));
    await pumpEventQueue();
    expect(c.weather?.data.temperature, 30);
  });

  for (final outcome in ['older', 'empty', 'wrong station', 'wrong range']) {
    test('rejects $outcome on an actual second 24h station request', () async {
      final regions = _savedRegions(['660'])..select(2);
      addTearDown(regions.dispose);
      var calls = 0;
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => Ok(_weather()),
          onTrend: (id, _) async {
            if (++calls == 1) return Ok(_series(id, 200));
            return Ok(switch (outcome) {
              'older' => _series(id, 100),
              'empty' => WeatherTrend.decode({'id': id, 'range': '24h'}),
              'wrong station' => _series('other', 300),
              _ => _series(id, 300).copyWith(range: '7d'),
            });
          },
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      await c.refresh();
      await pumpEventQueue();
      expect(calls, 2);
      expect(c.stationTrend?.times, [200]);
      expect(c.stationTrend?.id, c.weather?.id);
    });
  }

  test(
    'a joined trend settles while the next observation is blocked',
    () async {
      final regions = _savedRegions(['660'])..select(2);
      addTearDown(regions.dispose);
      var stationCalls = 0;
      var calls = 0;
      final obs = Completer<Result<WeatherRealtime?>>();
      final series = Completer<Result<WeatherTrend>>();
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async =>
              ++calls == 3 ? obs.future : Ok(_weather(id: 'A')),
          onTrend: (id, _) async =>
              ++stationCalls == 1 ? Ok(_series(id, 10)) : series.future,
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      await c.refresh();
      final last = c.refresh();
      series.complete(Ok(_series('A', 20)));
      await pumpEventQueue();
      expect(c.stationTrend?.times, [20]);
      expect(c.loading, isTrue);
      obs.complete(Ok(_weather(id: 'A')));
      await last;
      await pumpEventQueue();
      expect(stationCalls, 2);
      expect(c.stationTrend?.times, [20]);
    },
  );

  test(
    'a rejected Current acquisition without a ticket gets a new one on return',
    () async {
      final regions = _savedRegions(['660'])
        ..setCurrentCode('660')
        ..select(1);
      addTearDown(regions.dispose);
      var count = 0;
      final writes = <int>[];
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async =>
              Ok(_weather().copyWith(time: count == 2 ? 100 : 200)),
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        reservePublication: (_, publish) async => ++count == 2 ? null : publish,
        onRealtimeLoaded: (_, value) async => writes.add(value.time),
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      await c.refresh();
      regions.select(0);
      regions.select(1);
      await pumpEventQueue();
      expect(count, 3);
      expect(writes, [200, 200]);
    },
  );

  testWidgets('only the revalidating product expires during a staggered load', (
    tester,
  ) async {
    final regions = _savedRegions(['660'])..select(2);
    addTearDown(regions.dispose);
    var age = Duration.zero;
    final first = Completer<Result<WeatherRealtime?>>();
    final rain = Completer<Result<RainHourTrend>>();
    var rains = 0;
    var observations = 0;
    final c = HomeWeatherController(
      _FakeWeatherRepository(
        onRealtime: (_, _) {
          observations++;
          return first.future;
        },
        onTrend: (id, _) async => Ok(_series(id, 10)),
      ),
      _FakeHourTrendRepository(
        onHourTrend: (_) async => ++rains == 1 ? Ok(_trend()) : rain.future,
      ),
      regions,
      _directory,
      elapsed: () => age,
    );
    addTearDown(c.dispose);
    await tester.pump();
    age = const Duration(seconds: 2);
    first.complete(Ok(_weather()));
    await tester.pump();
    regions.select(0);
    age = const Duration(seconds: 61);
    regions.select(2);
    expect(c.hourTrend, isNull);
    expect(c.weather, isNotNull);
    age = const Duration(seconds: 64);
    await tester.pump(const Duration(seconds: 3));
    expect(c.weather, isNotNull);
    rain.complete(Ok(_trend()));
    await tester.pump();
    expect(c.weather, isNotNull);
    expect(c.hourTrend, isNotNull);
    expect(observations, 1);
    expect(rains, 2);
  });

  for (final failBeforeDeadline in [false, true]) {
    testWidgets(
      'retention ends at the original deadline (early failure=$failBeforeDeadline)',
      (tester) async {
        final regions = _savedRegions(['660'])..select(2);
        addTearDown(regions.dispose);
        var age = Duration.zero;
        final second = Completer<Result<WeatherRealtime?>>();
        var calls = 0;
        final c = HomeWeatherController(
          _FakeWeatherRepository(
            onRealtime: (_, _) async =>
                ++calls == 1 ? Ok(_weather()) : second.future,
            onTrend: (id, _) async => Ok(_series(id, 10)),
          ),
          const _FakeHourTrendRepository(),
          regions,
          _directory,
          elapsed: () => age,
        );
        addTearDown(c.dispose);
        await tester.pump();
        age = const Duration(seconds: 59);
        final refresh = c.refresh();
        const failed = Err<WeatherRealtime?>(TimeoutFailure('offline'));
        if (failBeforeDeadline) second.complete(failed);
        await tester.pump();
        expect(c.weather, isNotNull);
        age = const Duration(seconds: 60);
        await tester.pump(const Duration(seconds: 1));
        expect(c.weather, isNull);
        expect(c.stationTrend, isNull);
        expect(c.hourTrend, isNotNull);
        if (!failBeforeDeadline) second.complete(failed);
        await tester.pump();
        await refresh;
        expect(c.weather, isNull);
        expect(c.failure, isA<TimeoutFailure>());
      },
    );
  }

  test(
    'reservation crossing expiry retains ordering without resurrecting data',
    () async {
      final regions = _savedRegions(['660'])..select(2);
      addTearDown(regions.dispose);
      var age = Duration.zero;
      final gate = Completer<void>();
      var tickets = 0;
      final writes = <int>[];
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async =>
              Ok(_weather().copyWith(time: tickets == 1 ? 200 : 100)),
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        elapsed: () => age,
        reservePublication: (_, publish) async {
          if (++tickets == 2) await gate.future;
          return publish;
        },
        onRealtimeLoaded: (_, value) async => writes.add(value.time),
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      age = const Duration(seconds: 59);
      final refresh = c.refresh();
      await pumpEventQueue();
      expect(c.pendingRequestCount, 1);
      age = const Duration(seconds: 60);
      gate.complete();
      await refresh;
      expect(c.weather, isNull);
      expect(c.failure, isA<UnexpectedFailure>());
      expect(writes, [200]);
    },
  );

  test('rejection after timeout stays retryable on a warm return', () async {
    final regions = _savedRegions([_code])..select(2);
    addTearDown(regions.dispose);
    final repo = _Weather(Ok(_realtime().copyWith(time: 200)), Ok(_forecast()));
    final c = HomeWeatherController(
      repo,
      _Trend(Ok(_trend())),
      regions,
      _towns(),
    );
    addTearDown(c.dispose);
    await pumpEventQueue();
    repo.realtimeResult = const Err(TimeoutFailure('offline'));
    await c.refresh();
    repo.realtimeResult = Ok(_realtime().copyWith(time: 100));
    await c.refresh();
    final failure = c.failure;
    expect(failure, isA<UnexpectedFailure>());
    regions.select(0);
    regions.select(2);
    expect(c.failure, same(failure));
    expect(c.weather?.time, 200);
    expect(repo.realtimeCalls, 3);
  });

  test(
    'clock lag does not veto a new reading or lock in a future outlier',
    () async {
      final regions = _savedRegions([_code])..select(2);
      addTearDown(regions.dispose);
      final repo = _Weather(
        Ok(_realtime().copyWith(time: 900)),
        Ok(_forecast()),
      );
      DateTime? anchor;
      final c = HomeWeatherController(
        repo,
        _Trend(Ok(_trend())),
        regions,
        _towns(),
        calibratedNow: () => anchor,
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      anchor = DateTime.fromMillisecondsSinceEpoch(100000);
      repo.realtimeResult = Ok(_realtime().copyWith(time: 100));
      await c.refresh();
      expect(c.weather?.time, 100);
      repo.realtimeResult = Ok(_realtime().copyWith(time: 800));
      await c.refresh();
      expect(c.weather?.time, 800);
      expect(c.failure, isNull);
      // The already synchronized anchor can itself lag behind after sleep.
      // Never use that same anchor to downgrade the 800 batch on failover.
      repo.realtimeResult = Ok(_realtime().copyWith(time: 200));
      await c.refresh();
      expect(c.weather?.time, 800);
      expect(c.failure, isA<UnexpectedFailure>());
    },
  );

  for (final absent in [false, true]) {
    test(
      'same-town peer cannot restore a replaced station (absent=$absent)',
      () async {
        final regions = _savedRegions(['660'])
          ..setCurrentCode('660')
          ..select(2);
        addTearDown(regions.dispose);
        var calls = 0;
        final c = HomeWeatherController(
          _FakeWeatherRepository(
            onRealtime: (_, _) async {
              if (++calls == 1) return Ok(_weather(id: 'old'));
              return absent ? const Ok(null) : Ok(_weather(id: 'new'));
            },
            onTrend: (id, _) async => Ok(_series(id, 1)),
          ),
          const _FakeHourTrendRepository(),
          regions,
          _directory,
          onRealtimeLoaded: (_, _) async {},
        );
        addTearDown(c.dispose);
        await pumpEventQueue();
        regions.select(1);
        await pumpEventQueue();
        regions.select(0);
        regions.select(2);
        expect(c.weather, isNull);
        expect(c.stationTrend, isNull);
        await pumpEventQueue();
        expect(calls, 3);
        expect(c.stationTrend?.id, absent ? null : 'new');
      },
    );
  }

  for (final outcome in [
    'joined',
    'detached',
    'denied',
    'expired',
    'write failed',
    'no order',
    'stale',
    'invalid',
  ]) {
    testWidgets('Current confirmation after warm reattachment: $outcome', (
      tester,
    ) async {
      final regions = _savedRegions(['660'])..setCurrentCode('660');
      addTearDown(regions.dispose);
      final response = Completer<Result<WeatherRealtime?>>();
      final admission = Completer<void>();
      final first = _weather().copyWith(time: 200);
      final actual = _weather(temperature: 17).copyWith(time: 100);
      final retry = _weather().copyWith(time: 300);
      var calls = 0;
      var orders = 0;
      var releases = 0;
      final tickets = <(String, int)>[];
      final writes = <(String, int, WeatherRealtime)>[];
      var age = Duration.zero;
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async {
            if (++calls == 2) return response.future;
            return Ok(calls == 1 ? first : retry);
          },
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        elapsed: () => age,
        reservationForRequest: (released) {
          final order = ++orders;
          unawaited(
            released.then((_) {
              releases++;
            }),
          );
          return (source, publish) async {
            tickets.add((source, order));
            if (order == 2 && outcome == 'no order') return null;
            if (order == 2 && tickets.length == 3) {
              await admission.future;
              if (outcome == 'denied') return null;
            }
            return (code, value) async {
              if (order == 2 && outcome == 'write failed') {
                throw const WidgetPublicationDeferred();
              }
              writes.add((code, order, value));
            };
          };
        },
        onRealtimeLoaded: (_, _) async => fail('unreserved write'),
      );
      addTearDown(c.dispose);
      await tester.pump();
      expect(c.weather, same(first));
      age = const Duration(seconds: 59);
      final refresh = c.refresh();
      await tester.pump();
      final original = c.publicationGuard();
      for (var i = 0; i < 3; i++) {
        regions.select(0);
        regions.select(1);
        expect(c.weather, same(first));
      }
      expect(original(), isFalse);
      final selected = c.publicationGuard();
      if (outcome == 'detached') regions.select(0);
      response.complete(switch (outcome) {
        'stale' => Ok(
          actual,
          stale: const Staleness(failure: NetworkFailure('offline')),
        ),
        'invalid' => Ok(actual.copyWith(time: 0)),
        _ => Ok(actual),
      });
      await tester.pump();
      await refresh;
      expect(calls, 2);
      expect(writes, [('660', 1, first)]);
      if (outcome == 'detached') {
        expect(c.weather, isNull);
        regions.select(1);
        expect(c.weather, same(first));
      } else {
        expect(selected(), isTrue);
        expect(c.weather, same(first));
        expect(c.weatherCode, '660');
        expect(c.failure, switch (outcome) {
          'invalid' => isA<DecodeFailure>(),
          'stale' => isA<NetworkFailure>(),
          _ => isA<UnexpectedFailure>(),
        });
      }
      const source = 'current-location';
      if (!['detached', 'no order', 'invalid', 'stale'].contains(outcome)) {
        expect(tickets, [(source, 1), (source, 2), (source, 2)]);
      }
      if (outcome == 'expired') age = const Duration(minutes: 1);
      admission.complete();
      await tester.pump();
      if (outcome == 'joined') {
        expect(writes, [('660', 1, first), ('660', 2, actual)]);
        expect(writes.last.$3, same(actual));
        expect(c.weather, same(first));
        age = const Duration(minutes: 1);
        await tester.pump(const Duration(seconds: 1));
        expect(c.weather, isNull);
        expect(calls, 2);
      } else if (outcome == 'invalid' ||
          outcome == 'stale' ||
          outcome == 'expired') {
        expect(writes, [('660', 1, first)]);
        expect(calls, 2);
      } else {
        if (outcome != 'detached') {
          expect(calls, 2);
          regions.select(0);
          regions.select(1);
          await tester.pump();
        }
        expect(calls, 3);
        expect(writes, [('660', 1, first), ('660', 3, retry)]);
        expect(c.weather, same(retry));
      }
      expect(c.pendingRequestCount, 0);
      expect(c.activeAcquisitionCount, 0);
      expect(c.pendingDeliveryCount, outcome == 'expired' ? 1 : 0);
      expect(releases, orders);
    });
  }

  for (final sample in [0, -1, 253402300800]) {
    test(
      'invalid observation time $sample cannot replace a different station',
      () async {
        final regions = _savedRegions(['660'])..select(2);
        addTearDown(regions.dispose);
        final delivered = <int>[];
        var call = 0;
        final c = HomeWeatherController(
          _FakeWeatherRepository(
            onRealtime: (_, _) async => Ok(
              ++call == 1
                  ? _weather().copyWith(time: 200)
                  : _weather(id: 'other').copyWith(time: sample),
            ),
          ),
          const _FakeHourTrendRepository(),
          regions,
          _directory,
          onRealtimeLoaded: (_, value) async => delivered.add(value.time),
        );
        addTearDown(c.dispose);
        await pumpEventQueue();
        await c.refresh();
        expect(c.failure, isA<DecodeFailure>());
        expect(c.weather?.time, 200);
        expect(delivered, [200]);
      },
    );
  }

  test(
    'repeated provisional time remains repairable after calibration',
    () async {
      final regions = _savedRegions(['660'])..setCurrentCode('660');
      addTearDown(regions.dispose);
      var time = 900;
      DateTime? anchor;
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => Ok(_weather().copyWith(time: time)),
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        calibratedNow: () => anchor,
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      anchor = DateTime.fromMillisecondsSinceEpoch(100000);
      await c.refresh();
      time = 100;
      await c.refresh();
      expect(c.weather?.time, 100);
      expect(c.failure, isNull);
    },
  );

  test(
    'synchronous initial reservation cannot cancel another town expiry',
    () async {
      final regions = _savedRegions(['100'])
        ..setCurrentCode('660')
        ..select(2);
      addTearDown(regions.dispose);
      var calls = 0;
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => ++calls == 1
              ? Ok(_weather())
              : const Err(NetworkFailure('offline')),
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        reservePublication: (source, publish) async {
          if (source == 'current-location') regions.select(2);
          return publish;
        },
        onRealtimeLoaded: (_, _) async {},
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      await c.refresh();
      regions.select(1);
      await pumpEventQueue();
      expect(c.areaCode, '100');
      expect(c.failure, isA<NetworkFailure>());
      expect(c.weatherCode, '100');
      expect(calls, 2);
    },
  );

  test(
    'multiple rejoins remember a completed shared station refresh',
    () async {
      final regions = _savedRegions(['660', '100'])..select(2);
      addTearDown(regions.dispose);
      final response = Completer<Result<WeatherRealtime?>>();
      final series = Completer<Result<WeatherTrend>>();
      var requests = 0;
      var trends = 0;
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async =>
              ++requests == 3 ? response.future : Ok(_weather(id: 'S')),
          onTrend: (id, _) async =>
              ++trends == 1 ? Ok(_series(id, 10)) : series.future,
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      regions.select(3);
      await pumpEventQueue();
      regions.select(2);
      final a = c.refresh();
      regions.select(3);
      await c.refresh();
      regions.select(2);
      regions.select(3);
      series.complete(Ok(_series('S', 20)));
      await pumpEventQueue();
      regions.select(2);
      response.complete(Ok(_weather(id: 'S')));
      await a;
      await pumpEventQueue();
      expect(c.stationTrend?.times, [20]);
      expect(trends, 2);
      expect(requests, 4);
      expect(c.pendingRequestCount, 0);
    },
  );

  test(
    'only the live Current acquisition reaches native location ordering',
    () async {
      final regions = _savedRegions(['660'])
        ..setCurrentCode('660')
        ..select(1);
      addTearDown(regions.dispose);
      var time = 200;
      final offered = <int>[];
      var count = 0;
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => Ok(_weather().copyWith(time: time)),
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        reservePublication: (source, publish) async {
          expect(source, 'current-location');
          count++;
          return publish;
        },
        onRealtimeLoaded: (_, value) async => offered.add(value.time),
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      time = 100;
      await c.refresh();
      expect(c.weather?.time, 200);
      expect(c.failure, isA<UnexpectedFailure>());
      // Delivery is off the refresh critical path. Let the acknowledgement
      // arrive before asserting the next visit needs no new ticket.
      await pumpEventQueue();
      regions.select(0);
      regions.select(1);
      await pumpEventQueue();
      expect(count, 2);
      expect(offered, [200, 100]);
    },
  );

  test(
    'deferred delivery retries with a new reading and ticket only',
    () async {
      final regions = _savedRegions(['660'])..select(2);
      addTearDown(regions.dispose);
      var count = 0;
      var time = 10;
      final writes = <int>[];
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => Ok(_weather().copyWith(time: time)),
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        reservePublication: (_, publish) async {
          count++;
          return publish;
        },
        onRealtimeLoaded: (_, value) async {
          if (count == 1) throw const WidgetPublicationDeferred();
          writes.add(value.time);
        },
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      time = 20;
      regions.select(0);
      regions.select(2);
      expect(c.weather?.time, 10);
      await pumpEventQueue();
      expect(count, 2);
      expect(writes, [20]);
      expect(c.weather?.time, 20);
    },
  );

  for (final widget in [false, true]) {
    test(
      'warm A reattaches to compatible work and renders the result (widget=$widget)',
      () async {
        final regions = _savedRegions(['660', '100'])..select(2);
        addTearDown(regions.dispose);
        final gate = Completer<void>();
        final writes = <int>[];
        final calls = <String>[];
        var stamp = 10;
        final controller = HomeWeatherController(
          _FakeWeatherRepository(
            onRealtime: (lat, _) async {
              calls.add('O');
              final time = stamp;
              if (time == 20) await gate.future;
              return Ok(
                _weather(id: lat == 24.18 ? 'A' : 'B').copyWith(time: time),
              );
            },
            onForecast: (code) async {
              calls.add('F');
              if (stamp == 20) await gate.future;
              return Ok(WeatherForecast(updateTime: stamp, forecast: const []));
            },
            onTrend: (id, _) async {
              calls.add('T');
              return Ok(_series(id, stamp));
            },
          ),
          _FakeHourTrendRepository(
            onHourTrend: (_) async {
              calls.add('R');
              if (stamp == 20) await gate.future;
              return Ok(
                RainHourTrend(startSecond: stamp, mm: List.filled(60, 1)),
              );
            },
          ),
          regions,
          _directory,
          onRealtimeLoaded: widget
              ? (code, value) async => writes.add(value.time)
              : null,
        );
        addTearDown(controller.dispose);
        await pumpEventQueue();
        regions.select(3);
        await pumpEventQueue();
        regions.select(2);
        calls.clear();
        stamp = 20;
        final refresh = controller.refresh();
        regions.select(3);
        expect(controller.weather?.id, 'B');
        regions.select(2);
        expect(controller.weather?.time, 10);
        expect(controller.stationTrend?.times, [10]);
        expect(controller.forecast?.updateTime, 10);
        expect(controller.hourTrend?.startSecond, 10);
        expect(calls, unorderedEquals(['F', 'R', 'O']));
        gate.complete();
        await refresh;
        await pumpEventQueue();
        expect(controller.forecast?.updateTime, 20);
        expect(controller.hourTrend?.startSecond, 20);
        expect(controller.weather?.time, 20);
        expect(controller.stationTrend?.times, [20]);
        expect(calls.where((call) => call == 'T'), hasLength(1));
        expect(controller.loading, isFalse);
        expect(writes, widget ? [10, 10, 20] : isEmpty);
      },
    );
  }

  test('staying on warm A publishes once with a new ticket and no replacement request', () async {
    final regions = _savedRegions(['660', '100'])..select(2);
    addTearDown(regions.dispose);
    final response = Completer<Result<WeatherRealtime?>>();
    final reservation = Completer<void>();
    final tickets = <String>[];
    final writes = <(int, String, int)>[];
    var requests = 0;
    final c = HomeWeatherController(
      _FakeWeatherRepository(
        onRealtime: (lat, _) async {
          requests++;
          if (requests == 3) return response.future;
          return Ok(_weather(id: lat == 24.18 ? 'A' : 'B').copyWith(time: 10));
        },
      ),
      const _FakeHourTrendRepository(),
      regions,
      _directory,
      elapsed: () => Duration.zero,
      reservePublication: (source, publish) async {
        tickets.add(source);
        final ticket = tickets.length;
        if (ticket == 4) await reservation.future;
        return (code, value) async => writes.add((ticket, code, value.time));
      },
      onRealtimeLoaded: (_, _) async => writes.add((-1, '', -1)),
    );
    addTearDown(c.dispose);
    await pumpEventQueue();
    regions.select(3);
    await pumpEventQueue();
    regions.select(2);
    final refresh = c.refresh();
    await pumpEventQueue();
    expect(requests, 3);
    for (var i = 0; i < 3; i++) {
      regions.select(3);
      regions.select(2);
      expect(c.weather?.time, 10);
    }
    response.complete(Ok(_weather(id: 'A').copyWith(time: 20)));
    await refresh;
    await pumpEventQueue();
    expect(c.weather?.time, 20);
    expect(c.loading, isFalse);
    expect(writes, [(1, '660', 10), (2, '100', 10)]);
    reservation.complete();
    await pumpEventQueue();
    expect(c.areaCode, '660');
    expect(writes, [(1, '660', 10), (2, '100', 10), (4, '660', 20)]);
    expect(tickets, ['region:660', 'region:100', 'region:660', 'region:660']);
    expect(requests, 3);
    expect(c.pendingRequestCount, 0);
  });

  for (final (scenario, result) in <(String, Result<WeatherRealtime?>)>[
    ('failure', const Err(NetworkFailure('offline'))),
    ('absence', const Ok(null)),
    ('older', Ok(_weather().copyWith(time: 5))),
    (
      'stale',
      Ok(
        _weather().copyWith(time: 20),
        stale: const Staleness(failure: NetworkFailure('offline')),
      ),
    ),
    ('superseded', Ok(_weather().copyWith(time: 40))),
    ('left again', Ok(_weather().copyWith(time: 20))),
  ]) {
    test(
      'shared observation cannot acquire a ticket after $scenario',
      () async {
        final regions = _savedRegions(['660', '100'])..select(2);
        addTearDown(regions.dispose);
        final response = Completer<Result<WeatherRealtime?>>();
        final writes = <int>[];
        var tickets = 0;
        var calls = 0;
        final c = HomeWeatherController(
          _FakeWeatherRepository(
            onRealtime: (_, _) async {
              if (++calls == 3) return response.future;
              return Ok(_weather().copyWith(time: calls == 4 ? 30 : 10));
            },
          ),
          const _FakeHourTrendRepository(),
          regions,
          _directory,
          elapsed: () => Duration.zero,
          reservePublication: (_, publish) async {
            tickets++;
            return publish;
          },
          onRealtimeLoaded: (_, value) async => writes.add(value.time),
        );
        addTearDown(c.dispose);
        await pumpEventQueue();
        regions.select(3);
        await pumpEventQueue();
        regions.select(2);
        final refresh = c.refresh();
        await pumpEventQueue();
        regions.select(3);
        regions.select(2);
        final superseded = scenario == 'superseded';
        if (superseded) await c.refresh();
        if (scenario == 'left again') regions.select(3);
        response.complete(result);
        await refresh;
        await pumpEventQueue();
        expect(c.weather?.time, switch (scenario) {
          'absence' => null,
          'superseded' => 30,
          _ => 10,
        });
        expect(writes, [10, 10, if (superseded) 30]);
        expect(tickets, superseded ? 4 : 3);
        expect(calls, tickets);
        expect(c.pendingRequestCount, 0);
      },
    );
  }

  for (final change in [
    'leave',
    'source',
    'move',
    'loss',
    'remove',
    'server',
    'sleep',
    'dispose',
    'refresh',
    'expire',
    'denied',
    'deferred',
    'success',
  ]) {
    test('handoff rechecks ownership after reservation: $change', () async {
      final current = change == 'move' || change == 'loss';
      final regions = _savedRegions(['660', '100'])
        ..setCurrentCode('660')
        ..select(current ? 1 : 2);
      addTearDown(regions.dispose);
      final servers = RegionSelection(SettingsStore.inMemory());
      addTearDown(servers.dispose);
      var age = Duration.zero;
      final response = Completer<Result<WeatherRealtime?>>();
      final reservation = Completer<void>();
      final tickets = <String>[];
      final writes = <(String, String, int)>[];
      var calls = 0;
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async {
            if (++calls == 2) return response.future;
            return Ok(_weather().copyWith(time: calls == 1 ? 10 : 30));
          },
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        servers: servers,
        elapsed: () => age,
        reservePublication: (source, publish) async {
          tickets.add(source);
          if (tickets.length == 3) {
            await reservation.future;
            if (change == 'denied') return null;
          }
          return (code, value) async {
            if (change == 'deferred' && value.time == 20) {
              throw const WidgetPublicationDeferred();
            }
            writes.add((source, code, value.time));
          };
        },
        onRealtimeLoaded: (_, _) async => writes.add(('', '', -1)),
      );
      if (change != 'dispose') addTearDown(c.dispose);
      await pumpEventQueue();
      final refresh = c.refresh();
      await pumpEventQueue();
      regions.select(0);
      regions.select(current ? 1 : 2);
      response.complete(Ok(_weather().copyWith(time: 20)));
      await refresh;
      await pumpEventQueue();
      final source = current ? 'current-location' : 'region:660';
      expect(tickets, [source, source, source]);
      expect(c.weather?.time, 20);
      expect(writes, [(source, '660', 10)]);
      switch (change) {
        case 'leave':
          regions.select(3);
        case 'source':
          regions.select(1);
        case 'move':
          regions.setCurrentCode('100');
        case 'loss':
          regions.setCurrentCode(null);
        case 'remove':
          regions.removeSaved('660');
          regions.addSaved('660');
          regions.select(3);
        case 'server':
          servers.core = servers.coreOrder.last;
        case 'sleep':
          c.didChangeAppLifecycleState(AppLifecycleState.paused);
          c.didChangeAppLifecycleState(AppLifecycleState.resumed);
          c.refreshIfInvalidated();
        case 'dispose':
          c.dispose();
        case 'refresh':
          await c.refresh();
        case 'expire':
          age = const Duration(minutes: 1);
      }
      await pumpEventQueue();
      reservation.complete();
      await pumpEventQueue();
      if (['denied', 'deferred', 'success'].contains(change)) {
        regions.select(0);
        regions.select(2);
        await pumpEventQueue();
        expect(calls, change == 'success' ? 2 : 3);
      }
      expect(c.pendingRequestCount, 0);
      expect(writes.first, (source, '660', 10));
      expect(writes.skip(1), switch (change) {
        'loss' || 'dispose' || 'expire' => isEmpty,
        'move' => [('current-location', '100', 30)],
        'source' => [('current-location', '660', 30)],
        'leave' => [('region:100', '100', 30)],
        'success' => [(source, '660', 20)],
        _ => [(source, '660', 30)],
      });
    });
  }

  test(
    'a location confirmation cannot clear an undelivered newer observation',
    () async {
      final regions = _savedRegions(['660'])..setCurrentCode('660');
      addTearDown(regions.dispose);
      final response = Completer<Result<WeatherRealtime?>>();
      final reservation = Completer<void>();
      var requests = 0;
      var tickets = 0;
      final writes = <int>[];
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async {
            if (++requests == 2) return response.future;
            return Ok(
              _weather().copyWith(time: [10, 20, 15, 30][requests - 1]),
            );
          },
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        elapsed: () => Duration.zero,
        reservePublication: (_, publish) async {
          if (++tickets == 3) await reservation.future;
          return publish;
        },
        onRealtimeLoaded: (_, value) async => writes.add(value.time),
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      final refresh = c.refresh();
      await pumpEventQueue();
      regions.select(0);
      regions.select(1);
      response.complete(Ok(_weather().copyWith(time: 20)));
      await refresh;
      await pumpEventQueue();
      expect(c.weather?.time, 20);
      expect(tickets, 3);
      await c.refresh();
      reservation.complete();
      await pumpEventQueue();
      expect(writes, [10, 15]);
      expect(c.weather?.time, 20);
      regions.select(0);
      regions.select(1);
      await pumpEventQueue();
      expect(writes, [10, 15, 30]);
      expect(c.weather?.time, 30);
      expect(c.pendingRequestCount, 0);
    },
  );

  test(
    'synchronous selection during handoff cannot restore the old display',
    () async {
      final regions = _savedRegions(['660'])..select(2);
      addTearDown(regions.dispose);
      final response = Completer<Result<WeatherRealtime?>>();
      var calls = 0;
      var tickets = 0;
      final writes = <int>[];
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => ++calls == 1
              ? Ok(_weather().copyWith(time: 10))
              : response.future,
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        elapsed: () => Duration.zero,
        reservePublication: (_, publish) async {
          if (++tickets == 3) regions.select(0);
          return publish;
        },
        onRealtimeLoaded: (_, value) async => writes.add(value.time),
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      final refresh = c.refresh();
      await pumpEventQueue();
      regions.select(0);
      regions.select(2);
      response.complete(Ok(_weather().copyWith(time: 20)));
      await refresh;
      await pumpEventQueue();
      expect(writes, [10]);
      expect(c.areaCode, isNull);
      expect(c.weather, isNull);
      expect(c.weatherCode, isNull);
    },
  );

  for (final next in [15, 30, null]) {
    test(
      'late acknowledgement cannot clear a later failed delivery ($next)',
      () async {
        final regions = _savedRegions(['660'])..setCurrentCode('660');
        addTearDown(regions.dispose);
        final acknowledgement = Completer<void>();
        var calls = 0;
        final writes = <int>[];
        final c = HomeWeatherController(
          _FakeWeatherRepository(
            onRealtime: (_, _) async {
              final time = [20, next ?? 40, 40][calls++];
              return Ok(_weather().copyWith(time: time));
            },
          ),
          const _FakeHourTrendRepository(),
          regions,
          _directory,
          elapsed: () => Duration.zero,
          onRealtimeLoaded: (_, value) async {
            if (value.time == 20) await acknowledgement.future;
            if (value.time == next) throw const WidgetPublicationDeferred();
            writes.add(value.time);
          },
        );
        addTearDown(c.dispose);
        await pumpEventQueue();
        if (next != null) await c.refresh();
        regions.select(0);
        acknowledgement.complete();
        await pumpEventQueue();
        regions.select(1);
        await pumpEventQueue();
        expect(calls, next == null ? 1 : 3);
        expect(writes, [20, if (next != null) 40]);
        expect(c.pendingRequestCount, 0);
      },
    );
  }

  for (final leave in [false, true]) {
    test(
      'a replacement waits for catalog publication (leave=$leave)',
      () async {
        final regions = _savedRegions(['660'])..select(2);
        addTearDown(regions.dispose);
        final catalog = Completer<void>();
        var pending = Future<void>.value();
        final tickets = <String>[];
        final writes = <String>[];
        final c = HomeWeatherController(
          _FakeWeatherRepository(onRealtime: (_, _) async => Ok(_weather())),
          const _FakeHourTrendRepository(),
          regions,
          _directory,
          waitForCatalog: () => pending,
          reservePublication: (source, publish) async {
            tickets.add(source);
            return publish;
          },
          onRealtimeLoaded: (code, _) async => writes.add(code),
        );
        addTearDown(c.dispose);
        await pumpEventQueue();
        regions.addListener(() => pending = catalog.future);
        regions.replaceSaved('660', '100');
        await pumpEventQueue();
        expect(tickets, ['region:660']);
        if (leave) regions.select(0);
        catalog.complete();
        await pumpEventQueue();
        expect(tickets, ['region:660', if (!leave) 'region:100']);
        expect(writes, ['660', if (!leave) '100']);
        expect(c.pendingRequestCount, 0);
      },
    );
  }

  test(
    'catalog failure before HTTP cannot mint a late acquisition order',
    () async {
      final regions = _savedRegions(['660'])..select(2);
      addTearDown(regions.dispose);
      final response = Completer<Result<WeatherRealtime?>>();
      var waits = 0;
      var tickets = 0;
      var calls = 0;
      final writes = <int>[];
      final c = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async {
            if (++calls == 2) return response.future;
            return Ok(_weather().copyWith(time: calls * 10));
          },
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        elapsed: () => Duration.zero,
        waitForCatalog: () async {
          if (++waits == 2) throw TimeoutException('catalog');
        },
        reservePublication: (_, publish) async {
          tickets++;
          return publish;
        },
        onRealtimeLoaded: (_, value) async => writes.add(value.time),
      );
      addTearDown(c.dispose);
      await pumpEventQueue();
      final refresh = c.refresh();
      await pumpEventQueue();
      regions.select(0);
      regions.select(2);
      response.complete(Ok(_weather().copyWith(time: 20)));
      await refresh;
      await pumpEventQueue();
      expect(c.weather?.time, 20);
      expect(writes, [10]);
      expect(tickets, 1);
      regions.select(0);
      regions.select(2);
      await pumpEventQueue();
      expect(writes, [10, 30]);
      expect(tickets, 2);
      expect(c.pendingRequestCount, 0);
    },
  );

  test('a warm station trend joins its own pending refresh', () async {
    final regions = _savedRegions(['660', '100'])..select(2);
    addTearDown(regions.dispose);
    final gate = Completer<Result<WeatherTrend>>();
    var calls = 0;
    final controller = HomeWeatherController(
      _FakeWeatherRepository(
        onRealtime: (lat, _) async =>
            Ok(_weather(id: lat == 24.18 ? 'A' : 'B')),
        onTrend: (id, _) async =>
            id == 'A' && ++calls == 2 ? gate.future : Ok(_series(id, 10)),
      ),
      const _FakeHourTrendRepository(),
      regions,
      _directory,
    );
    addTearDown(controller.dispose);
    await pumpEventQueue();
    await controller.refresh();
    regions.select(3);
    await pumpEventQueue();
    regions.select(2);
    expect(controller.stationTrend?.times, [10]);
    gate.complete(Ok(_series('A', 20)));
    await pumpEventQueue();
    expect(controller.stationTrend?.times, [20]);
    expect(calls, 2);
  });

  for (final expires in [false, true]) {
    test(
      'failed refresh preserves the deadline on return (expired=$expires)',
      () async {
        final regions = _savedRegions([_code])..select(2);
        addTearDown(regions.dispose);
        final gate = Completer<void>();
        final weather = _Weather(Ok(_realtime()), Ok(_forecast()));
        final rain = _Trend(Ok(_trend()));
        var age = Duration.zero;
        final writes = <int>[];
        final controller = HomeWeatherController(
          weather,
          rain,
          regions,
          _towns(),
          elapsed: () => age,
          onRealtimeLoaded: (_, v) async => writes.add(v.time),
        );
        addTearDown(controller.dispose);
        await pumpEventQueue();
        weather.gate = gate;
        weather.realtimeResult = const Err(NetworkFailure('offline'));
        weather.forecastResult = const Err(TimeoutFailure('slow'));
        rain.gate = gate;
        rain.result = const Err(DecodeFailure('malformed'));
        age = const Duration(seconds: 59);
        final pending = controller.refresh();
        if (expires) age = const Duration(minutes: 5);
        gate.complete();
        await pending;
        expect(controller.failure, isA<NetworkFailure>());
        expect(controller.forecastFailure, isA<TimeoutFailure>());
        expect(controller.hourTrendFailure, isA<DecodeFailure>());
        regions.select(0);
        regions.select(2);
        expect(controller.weather?.time, expires ? null : 1);
        expect(controller.forecast?.updateTime, expires ? null : 1);
        expect(controller.hourTrend?.startSecond, expires ? null : 0);
        if (!expires) expect(controller.forecastFailure, isA<TimeoutFailure>());
        await pumpEventQueue();
        expect(weather.realtimeCalls, expires ? 3 : 2);
        expect(writes, [1]);
      },
    );
  }

  test(
    'a stale body is not current and cannot publish or replace a reading',
    () async {
      final regions = _savedRegions([_code])..select(2);
      addTearDown(regions.dispose);
      final weather = _Weather(Ok(_realtime()), Ok(_forecast()));
      final rain = _Trend(Ok(_trend()));
      final writes = <int>[];
      final controller = HomeWeatherController(
        weather,
        rain,
        regions,
        _towns(),
        onRealtimeLoaded: (_, v) async => writes.add(v.time),
      );
      addTearDown(controller.dispose);
      await pumpEventQueue();
      const stale = Staleness(failure: NetworkFailure('offline'));
      weather.realtimeResult = Ok(_realtime().copyWith(time: 10), stale: stale);
      weather.forecastResult = Ok(
        _forecast().copyWith(updateTime: 10),
        stale: stale,
      );
      rain.result = Ok(
        RainHourTrend(startSecond: 10, mm: List.filled(60, 1)),
        stale: stale,
      );
      await controller.refresh();
      expect(controller.weather?.time, 1);
      expect(controller.hourTrend?.startSecond, 0);
      expect(controller.forecast?.updateTime, 1);
      expect(controller.failure, same(stale.failure));
      expect(controller.hourTrendFailure, same(stale.failure));
      expect(controller.forecastFailure, same(stale.failure));
      expect(writes, [1]);
    },
  );

  test('a confirmed empty realtime response retires the station and is retried on return', () async {
    final regions = _savedRegions(['660'])..select(2);
    addTearDown(regions.dispose);
    var calls = 0;
    final controller = HomeWeatherController(
      _FakeWeatherRepository(
        onRealtime: (_, _) async =>
            ++calls == 2 ? const Ok(null) : Ok(_weather()),
        onTrend: (id, _) async => Ok(_series(id, 10)),
      ),
      const _FakeHourTrendRepository(),
      regions,
      _directory,
    );
    addTearDown(controller.dispose);
    await pumpEventQueue();
    expect(controller.stationTrend, isNotNull);
    await controller.refresh();
    expect(controller.weather, isNull);
    expect(controller.failure, isNull);
    expect(controller.stationTrend, isNull);
    regions.select(0);
    regions.select(2);
    expect(controller.weather, isNull);
    await pumpEventQueue();
    expect(calls, 3);
    expect(controller.weather, isNotNull);
  });

  test(
    'Widget destination and concurrent appear refresh share one reservation',
    () async {
      final regions = _savedRegions(['660'])..select(0);
      addTearDown(regions.dispose);
      final calls = <String>[];
      final controller = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => Ok(_weather()),
          onForecast: (_) async {
            calls.add('forecast');
            return Ok(_forecast());
          },
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        reservePublication: (source, publish) async {
          calls.add(source);
          return publish;
        },
        onRealtimeLoaded: (_, _) async => calls.add('publish'),
      );
      addTearDown(controller.dispose);
      final link = WidgetLocationLink.parse(
        Uri.parse('/home?widgetLocation=region:660'),
      )!;
      expect(controller.selectFromWidget(link), isTrue);
      await controller.refresh();
      expect(calls, ['forecast', 'region:660', 'publish']);
      calls.clear();
      final again = controller.refresh();
      controller.selectFromWidget(link);
      await again;
      await pumpEventQueue();
      expect(calls, ['forecast', 'region:660', 'publish']);
    },
  );

  test(
    'malformed millisecond time cannot suppress a good observation',
    () async {
      final regions = _savedRegions([_code])..select(2);
      addTearDown(regions.dispose);
      final weather = _Weather(
        Ok(_realtime().copyWith(time: 1789398000000)),
        Ok(_forecast()),
      );
      final writes = <int>[];
      final controller = HomeWeatherController(
        weather,
        _Trend(Ok(_trend())),
        regions,
        _towns(),
        onRealtimeLoaded: (_, v) async => writes.add(v.time),
      );
      addTearDown(controller.dispose);
      await pumpEventQueue();
      expect(controller.failure, isA<DecodeFailure>());
      weather.realtimeResult = Ok(_realtime().copyWith(time: 1789398000));
      await controller.refresh();
      expect(controller.weather?.time, 1789398000);
      expect(writes, [1789398000]);
    },
  );

  test(
    'same station cannot regress through a different Widget source',
    () async {
      final regions = _savedRegions(['660'])..setCurrentCode('660');
      addTearDown(regions.dispose);
      var time = 200;
      final writes = <int>[];
      final controller = HomeWeatherController(
        _FakeWeatherRepository(
          onRealtime: (_, _) async => Ok(_weather().copyWith(time: time)),
        ),
        const _FakeHourTrendRepository(),
        regions,
        _directory,
        onRealtimeLoaded: (_, v) async => writes.add(v.time),
      );
      addTearDown(controller.dispose);
      await pumpEventQueue();
      time = 100;
      regions.select(2);
      await pumpEventQueue();
      expect(writes, [200]);
      time = 300;
      await controller.refresh();
      regions.select(0);
      regions.select(1);
      expect(controller.weather?.time, isNot(200));
      await pumpEventQueue();
      expect(controller.weather?.time, 300);
    },
  );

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
        onRealtimeLoaded: (_, _) async => published.add('unreserved'),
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
        final calls = <String>[];
        final controller = HomeWeatherController(
          _FakeWeatherRepository(
            onRealtime: (_, _) async {
              calls.add('load');
              return Ok(_weather());
            },
          ),
          const _FakeHourTrendRepository(),
          regions,
          _directory,
          reservePublication: (_, publish) async {
            calls.add('reserve');
            return publish;
          },
          onRealtimeLoaded: (_, _) async => calls.add('publish'),
        );
        addTearDown(controller.dispose);
        regions.select(1);
        await pumpEventQueue();
        expect(calls, isEmpty);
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

  test(
    'a failed revalidation retains valid products alongside their errors',
    () async {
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

      final observation = controller.weather;
      final forecast = controller.forecast;
      final rain = controller.hourTrend;
      weather.realtimeResult = const Err(NetworkFailure('down'));
      weather.forecastResult = const Err(DecodeFailure('bad'));
      trends.result = const Err(TimeoutFailure('slow'));
      await controller.refresh();
      expect(controller.failure, isA<NetworkFailure>());
      expect(controller.forecastFailure, isA<DecodeFailure>());
      expect(controller.hourTrendFailure, isA<TimeoutFailure>());
      expect(controller.weather, same(observation));
      expect(controller.forecast, same(forecast));
      expect(controller.hourTrend, same(rain));
      controller.dispose();
    },
  );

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
