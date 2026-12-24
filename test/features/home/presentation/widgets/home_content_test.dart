import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/location_status.dart';
import 'package:dpip/core/geo/town.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/clock.dart';
import 'package:dpip/core/realtime/server_clock.dart';
import 'package:dpip/core/realtime/server_time_source.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/realtime_channel.dart';
import 'package:dpip/core/realtime/realtime_config.dart';
import 'package:dpip/core/realtime/realtime_notifier.dart';
import 'package:dpip/core/realtime/realtime_source.dart';
import 'package:dpip/core/realtime/ticker.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/features/earthquake/domain/eew.dart';
import 'package:dpip/features/earthquake/domain/seismic_travel_time.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/home/presentation/home_active_events_controller.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/widgets/home_active_events_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_content.dart';
import 'package:dpip/features/home/presentation/widgets/home_eew_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_forecast_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_rain_trend_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_sheet_header.dart';
import 'package:dpip/features/home/presentation/widgets/home_weather_detail_grid.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/rain_on_card.dart';
import 'package:dpip/features/weather/domain/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend_repository.dart';
import 'package:dpip/features/weather/domain/weather_forecast.dart';
import 'package:dpip/features/weather/domain/weather_realtime.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:dpip/core/weather/weather_icons.dart';
import 'package:flutter/rendering.dart' show debugOnProfilePaint;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../events/presentation/event_card_fixtures.dart';

/// Stub weather: home content resolves no towns from an empty directory, so
/// neither endpoint is invoked in the switch tests.
class _FakeWeatherRepository implements MeteorWeatherRepository {
  const _FakeWeatherRepository({this.forecastValue, this.onForecast});
  final VoidCallback? onForecast;

  final WeatherForecast? forecastValue;

  @override
  Future<Result<WeatherRealtime?>> realtime(double lat, double lng) async =>
      const Ok(null);

  @override
  Future<Result<WeatherForecast>> forecast(String code) async {
    onForecast?.call();
    return Ok(
      forecastValue ?? WeatherForecast(updateTime: 0, forecast: const []),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// Stub next-hour rain trend — dry (no rain) or a steady light rain.
class _FakeHourTrendRepository implements RainHourTrendRepository {
  _FakeHourTrendRepository({this.dry = false, this.dryCode});
  final String? dryCode;

  final bool dry;

  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async => Ok(
    dry || code == dryCode
        ? RainHourTrend.dry(startUtc: DateTime.utc(2026, 8, 11))
        : RainHourTrend(
            startSecond: AppTime.utc.millisecondsSinceEpoch ~/ 1000,
            mm: List.filled(60, 0.5),
          ),
  );
}

class _PassingShower implements RainHourTrendRepository {
  int calls = 0;

  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async {
    calls++;
    return Ok(
      RainHourTrend(
        startSecond:
            DateTime.utc(2026, 8, 12, 6, 59).millisecondsSinceEpoch ~/ 1000,
        mm: [20, ...List<double>.filled(59, 0)],
      ),
    );
  }
}

class _FakeEventRepository implements EventRepository {
  _FakeEventRepository({this.withWarning = false});

  final bool withWarning;

  @override
  Future<Result<List<EventCard>>> events({String? regionCode}) async =>
      const Ok([]);

  @override
  Future<Result<List<EventCard>>> activeEvents({String? regionCode}) async =>
      Ok([
        if (withWarning)
          eventCard(
            title: 'Warning $regionCode',
            send: DateTime.utc(2025),
            expiresOpen: true,
          ),
      ]);

  @override
  Future<Result<EventCardDetail>> detail({
    required int id,
    String? regionCode,
  }) async => const Err(NetworkFailure('offline'));
}

/// A never-started EEW channel: connecting status, no data — the calm state.
/// `HomeContent` renders nothing for it, so every existing switch/weather test
/// keeps passing unchanged.
class _FakeClock implements Clock, ServerTimeSource {
  DateTime instant = DateTime.utc(2026, 8, 12);

  @override
  DateTime now() => instant;

  @override
  Future<Result<int>> serverTimeMs() async =>
      Ok(instant.millisecondsSinceEpoch);
}

class _FakeElapsed implements Elapsed {
  @override
  Duration get elapsed => Duration.zero;
}

class _FakeTicker implements Ticker {
  @override
  TickerHandle start(Duration interval, void Function() onTick) =>
      _NoopHandle();
}

class _NoopHandle implements TickerHandle {
  @override
  void cancel() {}
}

class _StaticEewSource extends RealtimeSource<List<Eew>> {
  _StaticEewSource(this.data);
  final List<Eew> data;

  @override
  Future<Result<List<Eew>>> fetch() async => Ok(data);

  @override
  DateTime? timestampOf(List<Eew> value) => null;

  @override
  bool sameData(List<Eew>? a, List<Eew>? b) => listEquals(a, b);
}

/// A refreshed EEW channel carrying one live alert, ready to hand to [_wrap].
Future<RealtimeNotifier<List<Eew>>> _liveEew() async {
  final channel = RealtimeChannel<List<Eew>>(
    source: _StaticEewSource([
      Eew(
        agency: 'CWA',
        id: 'test',
        serial: 34,
        status: 0,
        isFinal: false,
        info: const EewInfo(
          time: 1786362600000,
          longitude: 121.5,
          latitude: 23.5,
          depth: 10,
          magnitude: 7.5,
          location: '臺東縣',
          max: 6,
        ),
      ),
    ]),
    clock: _FakeClock(),
    elapsed: _FakeElapsed(),
    ticker: _FakeTicker(),
    config: RealtimeConfig.eew,
    label: 'test-eew',
  );
  await channel.refreshNow();
  return RealtimeNotifier<List<Eew>>(channel);
}

/// Pumps [HomeContent] with everything it reads: a [RegionStore] to switch on
/// and localizations for the body.
Widget _wrap(
  RegionStore store, {
  bool expanded = false,
  double reveal = 0,
  ValueNotifier<({bool expanded, double reveal})>? posture,
  RealtimeNotifier<List<Eew>>? eew,
  double topInset = 0,
  double textScale = 1,
  ScrollController? controller,
  RainHourTrendRepository? hourTrend,
  WeatherForecast? forecast,
  VoidCallback? onForecast,
  TownDirectory directory = const TownDirectory(<String, Town>{}),
  bool withWarning = false,
}) {
  final events = _FakeEventRepository(withWarning: withWarning);
  final resolvedController = controller ?? ScrollController();
  return MaterialApp(
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: MultiProvider(
      providers: [
        ChangeNotifierProvider<RegionStore>.value(value: store),
        Provider<TownDirectory>.value(value: directory),
        Provider<EventRepository>.value(value: events),
        if (withWarning)
          Provider<HomeEventListBuilder>.value(
            value:
                (
                  _,
                  cards, {
                  required regionCode,
                  required foreground,
                  required secondary,
                  required divider,
                }) => Column(
                  children: [
                    for (final card in cards)
                      Text('${card.title} / $regionCode'),
                  ],
                ),
          ),
        ChangeNotifierProvider<HomeWeatherController>(
          create: (_) => HomeWeatherController(
            _FakeWeatherRepository(
              forecastValue: forecast,
              onForecast: onForecast,
            ),
            hourTrend ?? _FakeHourTrendRepository(),
            store,
            directory,
          ),
        ),
        ChangeNotifierProvider<HomeActiveEventsController>(
          create: (_) => HomeActiveEventsController(events, store),
        ),
        // Read by the EEW alert card for its 所在地預估 countdown.
        Provider<Future<SeismicTravelTimeTable>>.value(
          value: Future<SeismicTravelTimeTable>.value(
            const SeismicTravelTimeTable({}),
          ),
        ),
        Provider<LocationService>.value(
          value: LocationService(
            directory,
            isAvailable: () async => false,
            fix: () async => null,
            lastKnown: () async => null,
            status: () async => LocationStatus.denied,
          ),
        ),
        if (eew != null)
          ChangeNotifierProvider<RealtimeNotifier<List<Eew>>>.value(value: eew)
        else
          ChangeNotifierProvider<RealtimeNotifier<List<Eew>>>(
            create: (_) => RealtimeNotifier<List<Eew>>(
              RealtimeChannel<List<Eew>>(
                source: _StaticEewSource(const []),
                clock: _FakeClock(),
                elapsed: _FakeElapsed(),
                ticker: _FakeTicker(),
                config: RealtimeConfig.eew,
                label: 'test-eew',
              ),
            ),
          ),
      ],
      child: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: posture == null
                ? HomeContent(
                    scrollController: resolvedController,
                    expanded: expanded,
                    reveal: reveal,
                    topInset: topInset,
                  )
                : ValueListenableBuilder<({bool expanded, double reveal})>(
                    valueListenable: posture,
                    builder: (context, p, _) => HomeContent(
                      scrollController: resolvedController,
                      expanded: p.expanded,
                      reveal: p.reveal,
                      topInset: topInset,
                    ),
                  ),
          ),
        ),
      ),
    ),
  );
}

/// A store with two saved regions → four areas (全國, 所在地, +2), so the
/// switch tests have room to move (select(2) / next twice).
Future<RegionStore> _store() async {
  return RegionStore(
    SettingsStore.inMemory({
      'home.savedRegionCodes': ['100', '200'],
    }),
  );
}

/// A located township on a dry hour: the hero block carries the one forecast
/// card, and everything below it is the (empty) events card — the shape whose
/// scroll range is shorter than the reveal ramp used to assume.
Future<Widget> _dryHeroApp({
  required double textScale,
  required ScrollController controller,
}) async {
  final store = await _store();
  store
    ..select(1)
    ..setCurrentCode('100');
  const point = WeatherForecastPoint(
    time: '14:00',
    temperature: 30,
    apparentTemp: 33,
    humidity: 70,
    weather: 'Clear',
    weatherCode: 100,
    pop: 0,
    wind: ForecastWind(direction: 'NE', speed: 2, beaufort: 2),
  );
  return _wrap(
    store,
    expanded: true,
    topInset: 88,
    textScale: textScale,
    controller: controller,
    hourTrend: _FakeHourTrendRepository(dry: true),
    forecast: const WeatherForecast(
      updateTime: 0,
      forecast: [point, point, point],
    ),
    directory: const TownDirectory({
      '100': Town(
        code: '100',
        city: 'Test',
        town: 'North',
        lat: 25.0,
        lng: 121.5,
        cityLevel: 'City',
        townLevel: 'District',
      ),
    }),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final revisit in [true, false]) {
    testWidgets(
      'time labels advance together without another fetch (revisit=$revisit)',
      (tester) async {
        final clock = _FakeClock()
          ..instant = DateTime.utc(2026, 8, 12, 6, 59, 55);
        AppTime.install(ServerClock(clock, _FakeElapsed(), clock));
        addTearDown(
          () => AppTime.install(
            ServerClock(const SystemClock(), SystemElapsed(), clock),
          ),
        );
        tester.view.physicalSize = const Size(440, 2600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final store = await _store()
          ..select(2);
        const point = WeatherForecastPoint(
          time: '14:00',
          temperature: 27,
          apparentTemp: 28,
          humidity: 70,
          weather: 'Clear',
          weatherCode: 100,
          pop: 0,
          wind: ForecastWind(direction: 'NE', speed: 2, beaufort: 2),
        );
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final rain = _PassingShower();
        var calls = 0;
        final l10n = await AppLocalizations.delegate.load(const Locale('en'));
        await tester.pumpWidget(
          _wrap(
            store,
            expanded: true,
            controller: scroll,
            onForecast: () => calls++,
            forecast: WeatherForecast(
              updateTime: clock.instant.millisecondsSinceEpoch,
              forecast: [
                point,
                point.copyWith(time: '15:00', apparentTemp: 33),
              ],
            ),
            hourTrend: rain,
            directory: const TownDirectory({
              '100': Town(
                code: '100',
                city: 'Test',
                town: 'North',
                lat: 25,
                lng: 121,
                cityLevel: 'City',
                townLevel: 'District',
              ),
            }),
          ),
        );
        await tester.pumpAndSettle();
        Finder apparent(String value) => find.descendant(
          of: find.byType(HomeWeatherDetailGrid),
          matching: find.text(l10n.homeForecastFeelsLike(value)),
        );
        expect(apparent('28'), findsOneWidget);
        expect(find.text(l10n.homeRainTrendHeavyStopping(1)), findsOneWidget);
        if (revisit) {
          store.select(0);
          await tester.pumpAndSettle();
        }
        clock.instant = clock.instant.add(const Duration(seconds: 15));
        if (revisit) {
          store.select(2);
        } else {
          scroll.jumpTo(10);
          await tester.pump();
          scroll.jumpTo(0);
        }
        await tester.pumpAndSettle();
        expect([calls, rain.calls], [1, 1]);
        expect(apparent('33'), findsOneWidget);
        expect(apparent('28'), findsNothing);
        expect(find.text(l10n.homeRainTrendHeavyStopping(1)), findsNothing);
        expect(find.byType(HomeRainTrendSection), findsNothing);
        expect(find.byType(HomeForecastSection), findsOneWidget);
      },
    );
  }

  testWidgets('a scroll tick rebuilds only the cards that follow it', (
    tester,
  ) async {
    final clock = _FakeClock()..instant = DateTime.utc(2026, 8, 12, 6, 59, 50);
    AppTime.install(ServerClock(clock, _FakeElapsed(), clock));
    addTearDown(
      () => AppTime.install(
        ServerClock(const SystemClock(), SystemElapsed(), clock),
      ),
    );
    tester.view.physicalSize = const Size(440, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await _store()
      ..select(2);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _wrap(
        store,
        expanded: true,
        controller: scroll,
        hourTrend: _FakeHourTrendRepository(),
        directory: const TownDirectory({
          '100': Town(
            code: '100',
            city: 'Test',
            town: 'North',
            lat: 25,
            lng: 121,
            cityLevel: 'City',
            townLevel: 'District',
          ),
        }),
      ),
    );
    await tester.pumpAndSettle();
    Future<List<Widget>> cardsAt(double offset) async {
      scroll.jumpTo(offset);
      await tester.pump();
      return [
        tester.widget(find.byType(HomeForecastSection)),
        tester.widget(find.byType(HomeWeatherDetailGrid)),
        // Reads whether a warning is over each time it is built, so it has to
        // stay one of the cards every tick builds.
        tester.widget(find.byType(HomeActiveEventsSection)),
      ];
    }

    final before = await cardsAt(20);
    final painted = <RenderObject>{};
    debugOnProfilePaint = painted.add;
    final sameMinute = await cardsAt(60);
    debugOnProfilePaint = null;
    // The whole panel is repainted for a tick, except what sits still in it.
    bool drawn(Type card) =>
        painted.contains(tester.renderObject(find.byType(card)));
    expect(drawn(HomeActiveEventsSection), isTrue);
    expect(drawn(HomeForecastSection), isFalse);
    expect(drawn(HomeWeatherDetailGrid), isFalse);
    expect(sameMinute[0], same(before[0]));
    expect(sameMinute[1], same(before[1]));
    expect(sameMinute[2], isNot(same(before[2])));

    // The sun, the moon and the current hour are read as the cards build.
    clock.instant = clock.instant.add(const Duration(seconds: 10));
    final nextMinute = await cardsAt(100);
    expect(nextMinute[0], isNot(same(before[0])));
    expect(nextMinute[1], isNot(same(before[1])));
  });

  testWidgets('outgoing rain cannot label the warm dry destination as wet', (
    tester,
  ) async {
    final store = await _store()
      ..select(2);
    final directory = TownDirectory.fromJson({
      for (final code in ['100', '200'])
        code: {
          'city': 'Test',
          'town': code,
          'cityLevel': 'City',
          'townLevel': 'District',
          'lat': 25.0,
          'lng': 121.5,
        },
    });
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      _wrap(
        store,
        expanded: true,
        directory: directory,
        hourTrend: _FakeHourTrendRepository(dryCode: '100'),
      ),
    );
    await tester.pump();
    store.select(3);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(l10n.homeRainTrendScattered), findsOneWidget);
    store.select(2);
    await tester.pump();
    expect(find.text(l10n.homeRainTrendScattered), findsNothing);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(l10n.homeRainTrendScattered), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    expect(store.selectedCode, '100');
    expect(find.byType(HomeForecastSection), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders the active area panel', (tester) async {
    await tester.pumpWidget(_wrap(await _store()));
    expect(find.byType(HomeSheetHeader), findsOneWidget);
  });

  testWidgets('switching area forward slides without a layout error', (
    tester,
  ) async {
    final store = await _store()
      ..select(0);
    await tester.pumpWidget(_wrap(store));

    store.next(); // 0 → 1
    await tester.pump(); // kick off the transition
    // Both the outgoing and incoming panels are mounted while it slides.
    expect(find.byType(HomeSheetHeader), findsNWidgets(2));
    await tester.pump(
      const Duration(milliseconds: 100),
    ); // still mid-slide (220ms)
    expect(find.byType(HomeSheetHeader), findsNWidgets(2));
    await tester.pumpAndSettle();

    // Settled: the outgoing panel is dropped, one panel remains.
    expect(find.byType(HomeSheetHeader), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching area backward settles cleanly', (tester) async {
    final store = await _store()
      ..select(2);
    await tester.pumpWidget(_wrap(store));

    store.previous(); // 2 → 1
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(HomeSheetHeader), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'only the incoming panel renders the active feed during a slide',
    (tester) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final store = await _store()
        ..select(0)
        ..setCurrentCode('100');
      await tester.pumpWidget(_wrap(store));
      await tester.pumpAndSettle();
      store.next();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(HomeSheetHeader), findsNWidgets(2));
      expect(find.text(l10n.homeActiveEventsTitle), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('active-0')),
          matching: find.text(l10n.homeActiveEventsTitle),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('active-1')),
          matching: find.text(l10n.homeActiveEventsTitle),
        ),
        findsOneWidget,
      );
      await tester.pumpAndSettle();
    },
  );

  testWidgets('rapid switches settle to one panel', (tester) async {
    final store = await _store()
      ..select(0);
    await tester.pumpWidget(_wrap(store));

    store.next(); // 0 → 1
    await tester.pump(const Duration(milliseconds: 40));
    store.next(); // 1 → 2, interrupting the first slide
    await tester.pumpAndSettle();

    expect(find.byType(HomeSheetHeader), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'interrupted slides show only the selected warning under the live EEW',
    (tester) async {
      final store = await _store()
        ..select(0)
        ..setCurrentCode('100');
      final eew = await _liveEew();
      addTearDown(eew.dispose);
      await tester.pumpWidget(
        _wrap(store, withWarning: true, eew: eew, expanded: true),
      );
      await tester.pump();
      expect(find.text('Warning null / null'), findsOneWidget);
      for (final index in [1, 3, 2, 1, 0]) {
        store.select(index);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        final code = store.selectedCode;
        final panel = find.byKey(ValueKey('active-$index'));
        final row = find.text('Warning $code / $code');
        expect(find.textContaining('Warning '), findsOneWidget);
        expect(find.descendant(of: panel, matching: row), findsOneWidget);
        expect(find.byType(HomeSheetHeader), findsNWidgets(2));
      }
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(HomeEewSection), findsOneWidget);
      expect(find.text('臺東縣'), findsOneWidget);
      expect(
        tester.getBottomLeft(find.byType(HomeEewSection)).dy,
        lessThanOrEqualTo(
          tester.getTopLeft(find.byType(HomeActiveEventsSection)).dy,
        ),
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('no GPS fix → the header says the location is unavailable', (
    tester,
  ) async {
    final store = await _store();
    // 所在地 is index 1; leaving currentCode null is exactly the no-fix state.
    store.select(1);
    await tester.pumpWidget(_wrap(store));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.regionCurrentUnavailable), findsOneWidget);
    expect(find.byIcon(Icons.location_off_outlined), findsOneWidget);
  });

  testWidgets('no GPS fix → no weather readout stands in for the location', (
    tester,
  ) async {
    final store = await _store();
    store.select(1);
    await tester.pumpWidget(_wrap(store));
    await tester.pumpAndSettle();

    // Without a location there is no location's weather. A dashed-out reading
    // row would read as "we are here, the weather is unknown"; worse, the
    // precipitation slot used to fabricate "0.0 mm" for missing data, which is
    // indistinguishable from a real "no rain" reading.
    expect(find.textContaining('mm'), findsNothing);
    expect(find.byIcon(Icons.cloud_outlined), findsNothing);
  });

  testWidgets('a located area shows the reading row, not the notice', (
    tester,
  ) async {
    final store = await _store();
    store
      ..select(1)
      ..setCurrentCode('100');
    await tester.pumpWidget(_wrap(store));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.regionCurrentUnavailable), findsNothing);
    expect(find.byIcon(cloudy), findsOneWidget);
  });

  testWidgets('no GPS fix → the sheet carries no cards at all', (tester) async {
    final store = await _store();
    store.select(1);
    // Full-screen is where every card is in play — rain trend, forecast and
    // active events. None of them has a place to report on without a fix.
    await tester.pumpWidget(_wrap(store, expanded: true));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.byType(HomeRainTrendSection), findsNothing);
    expect(find.byType(HomeForecastSection), findsNothing);
    expect(find.byType(HomeActiveEventsSection), findsNothing);
    // The header's notice is the whole of the sheet's answer.
    expect(find.text(l10n.regionCurrentUnavailable), findsOneWidget);
  });

  testWidgets('a located area full-screen shows the cards', (tester) async {
    final store = await _store();
    store
      ..select(1)
      ..setCurrentCode('100');
    await tester.pumpWidget(_wrap(store, expanded: true));
    await tester.pumpAndSettle();

    expect(find.byType(HomeRainTrendSection), findsOneWidget);
    expect(find.byType(HomeForecastSection), findsOneWidget);
    expect(find.byType(HomeActiveEventsSection), findsOneWidget);
  });

  testWidgets('the EEW card is full-screen only, never at rest', (
    tester,
  ) async {
    final store = await _store();
    store
      ..select(1)
      ..setCurrentCode('100');

    // At rest `HomeMonitorBanner` is still on screen with the same alert, so
    // the in-sheet card would be a second copy of one warning.
    await tester.pumpWidget(_wrap(store, eew: await _liveEew()));
    await tester.pumpAndSettle();
    expect(find.byType(HomeEewSection), findsNothing);
    expect(find.text('臺東縣'), findsNothing);

    // Full-screen the banner has slid away, so the card carries the alert.
    await tester.pumpWidget(
      _wrap(store, expanded: true, eew: await _liveEew()),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomeEewSection), findsOneWidget);
    expect(find.text('臺東縣'), findsOneWidget);

    // Tear down so the card's countdown timer is cancelled.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a dry hour hides the rain trend and raises a compact forecast', (
    tester,
  ) async {
    final store = await _store();
    store
      ..select(1)
      ..setCurrentCode('100');
    // A resolvable township, so the trend fetch actually runs and resolves dry.
    const directory = TownDirectory({
      '100': Town(
        code: '100',
        city: 'Test',
        town: 'North',
        lat: 25.0,
        lng: 121.5,
        cityLevel: '市',
        townLevel: '區',
      ),
    });
    await tester.pumpWidget(
      _wrap(
        store,
        expanded: true,
        hourTrend: _FakeHourTrendRepository(dry: true),
        directory: directory,
      ),
    );
    await tester.pumpAndSettle();

    // No rain forecast → the trend card is gone entirely.
    expect(find.byType(HomeRainTrendSection), findsNothing);
    // One forecast card only — the hero's summary, not a second full card
    // below the fold. It starts collapsed and grows with scroll.
    final sections = tester
        .widgetList<HomeForecastSection>(find.byType(HomeForecastSection))
        .toList();
    expect(sections, hasLength(1));
    expect(sections.single.expansion, 0);
    // The hero card gets the same rain-on-glass treatment as the trend card.
    expect(
      find.ancestor(
        of: find.byType(HomeForecastSection),
        matching: find.byType(RainOnCard),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'pulling the sheet up grows the hero forecast into the full card',
    (tester) async {
      final store = await _store();
      store
        ..select(1)
        ..setCurrentCode('100');
      const directory = TownDirectory({
        '100': Town(
          code: '100',
          city: 'Test',
          town: 'North',
          lat: 25.0,
          lng: 121.5,
          cityLevel: '市',
          townLevel: '區',
        ),
      });
      await tester.pumpWidget(
        _wrap(
          store,
          expanded: true,
          hourTrend: _FakeHourTrendRepository(dry: true),
          directory: directory,
        ),
      );
      await tester.pumpAndSettle();

      final section = tester.widget<HomeForecastSection>(
        find.byType(HomeForecastSection),
      );
      expect(section.expansion, 0);

      // Scroll the sheet's list upward — the one forecast card stretches toward
      // its full form instead of a second full card appearing.
      await tester.drag(find.byType(ListView).first, const Offset(0, -120));
      await tester.pump();
      final grown = tester.widget<HomeForecastSection>(
        find.byType(HomeForecastSection),
      );
      expect(grown.expansion, greaterThan(0));
      // Still exactly one forecast card — no duplicate full card joined in.
      expect(find.byType(HomeForecastSection), findsOneWidget);
    },
  );

  testWidgets('a short phone can scroll to the full forecast detail band', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = await _store();
    store
      ..select(1)
      ..setCurrentCode('100');
    const directory = TownDirectory({
      '100': Town(
        code: '100',
        city: 'Test',
        town: 'North',
        lat: 25.0,
        lng: 121.5,
        cityLevel: 'City',
        townLevel: 'District',
      ),
    });
    const point = WeatherForecastPoint(
      time: '14:00',
      temperature: 30,
      apparentTemp: 33,
      humidity: 70,
      weather: 'Clear',
      weatherCode: 100,
      pop: 0,
      wind: ForecastWind(direction: 'NE', speed: 2, beaufort: 2),
    );
    await tester.pumpWidget(
      _wrap(
        store,
        expanded: true,
        topInset: 88,
        hourTrend: _FakeHourTrendRepository(dry: true),
        forecast: const WeatherForecast(
          updateTime: 0,
          forecast: [point, point, point],
        ),
        directory: directory,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'initial short layout');

    final details = find.descendant(
      of: find.byType(HomeForecastSection),
      matching: find.text('Feels like 33°'),
    );
    await tester.scrollUntilVisible(
      details,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(details);
    await tester.pumpAndSettle();

    expect(details, findsOneWidget);
    expect(details.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Pulling up past the hero on a tall phone opens the forecast card all the
  // way to its full detail band, and continuing down reaches the Page 2
  // telemetry Bento dashboard without overflow.
  testWidgets('a tall phone can open the forecast card all the way', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1284, 2778); // 428 × 926 at 3×
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      await _dryHeroApp(textScale: 1, controller: controller),
    );
    await tester.pumpAndSettle();

    final reach = controller.position.maxScrollExtent;
    expect(reach, greaterThanOrEqualTo(200));

    controller.jumpTo(200);
    await tester.pumpAndSettle();

    final forecast = find.byType(HomeForecastSection);
    expect(tester.widget<HomeForecastSection>(forecast).expansion, 1);
    expect(
      find
          .descendant(of: forecast, matching: find.text('Feels like 33°'))
          .hitTestable(),
      findsOneWidget,
    );

    controller.jumpTo(reach);
    await tester.pumpAndSettle();
    expect(find.byType(HomeWeatherDetailGrid), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // The detail grid is the last card. Past it there is only the sky behind
  // the sheet, and iOS's default bounce let the list be pulled most of a
  // screen into that empty space — the friction fades to nothing as the
  // overscroll nears the viewport height, so it felt endless.
  testWidgets(
    'the list stops at its last card instead of bouncing past it',
    (tester) async {
      tester.view.physicalSize = const Size(1284, 2778); // 428 × 926 at 3×
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        await _dryHeroApp(textScale: 1, controller: controller),
      );
      await tester.pumpAndSettle();

      final reach = controller.position.maxScrollExtent;
      controller.jumpTo(reach);
      await tester.pumpAndSettle();

      // A long pull up, held: measured before the finger lifts, while a
      // bounce would still be stretched open.
      final gesture = await tester.startGesture(const Offset(214, 700));
      for (var step = 0; step < 12; step++) {
        await gesture.moveBy(const Offset(0, -50));
        await tester.pump();
      }
      expect(controller.position.pixels, lessThanOrEqualTo(reach));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
    // The bounce is iOS's default; everywhere else already clamps.
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  // The scroll rests wherever the finger leaves it, so every offset in between
  // is a state someone sits and reads. The detail band is text: a fraction of
  // a line of text is a line cut in half, which is why it snaps open rather
  // than tracking the scroll like the curve above it does.
  testWidgets('no resting scroll position leaves the detail band sliced', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1284, 2778);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      await _dryHeroApp(textScale: 1, controller: controller),
    );
    await tester.pumpAndSettle();

    final reach = controller.position.maxScrollExtent;
    for (final fraction in const [0.0, 0.2, 0.4, 0.55, 0.7, 0.9, 1.0]) {
      controller.jumpTo(reach * fraction);
      await tester.pumpAndSettle();

      final forecast = find.byType(HomeForecastSection);
      if (forecast.evaluate().isEmpty) continue;
      final wind = find.descendant(
        of: forecast,
        matching: find.text('NE · Force 2'),
      ); // the band's last line
      if (wind.evaluate().isEmpty) continue; // not open yet at this offset
      expect(
        tester.getRect(wind).bottom,
        lessThanOrEqualTo(tester.getRect(forecast).bottom),
        reason: 'band drawn past the card edge at $fraction of the scroll',
      );
    }
    expect(tester.takeException(), isNull);
  });

  // Every line in an hour chip grows with the text-size setting while its icon
  // does not, so the strip's old fixed 108 px height ran 16 px short at 特大 and
  // cut the rain chance off the bottom of every chip.
  for (final scale in const [1.2, 1.45]) {
    testWidgets('the hour chips fit at text scale $scale', (tester) async {
      tester.view.physicalSize = const Size(1284, 2778);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        await _dryHeroApp(textScale: scale, controller: controller),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'summary card');

      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'fully opened card');
      expect(
        find.text('0%'),
        findsWidgets,
      ); // the chip line that used to be cut
    });
  }

  // The narrow phone at the largest in-app text step: the card's title row laid
  // its high/low out unbounded, so the row overflowed 35 px to the right and
  // the reading was cut off at the card's edge. 320 pt is the smallest screen
  // the app ships to, and 1.45 is 特大 with the system size left alone.
  testWidgets('the forecast card fits a narrow phone at text scale 1.45', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      await _dryHeroApp(textScale: 1.45, controller: controller),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'summary card');

    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'fully opened card');
    expect(find.text('High 30°C · Low 30°C'), findsOneWidget);
    // Opened, the range also sits beside the curve as its axis.
    expect(find.text('30°C'), findsNWidgets(2));
  });

  testWidgets('全國 keeps its events card (it is not a missing location)', (
    tester,
  ) async {
    final store = await _store()
      ..select(0);
    await tester.pumpWidget(_wrap(store, expanded: true));
    await tester.pumpAndSettle();

    // 全國 has no point weather, but its events feed is real.
    expect(find.byType(HomeRainTrendSection), findsNothing);
    expect(find.byType(HomeForecastSection), findsNothing);
    expect(find.byType(HomeActiveEventsSection), findsOneWidget);
  });

  // Regression: dragging up crosses `reveal > 0` before `expanded` flips true.
  // While collapsed the list has `maxScrollExtent == 0`; caching that stale 0
  // reach left `_forecastExpansion(0, 0) == 1` once the hero mounted, popping
  // the 24h forecast card open to its full height at rest — especially on
  // repeated open/close drags.
  testWidgets(
    'repeatedly expanding through reveal keeps the hero forecast card compact at rest',
    (tester) async {
      tester.view.physicalSize = const Size(1179, 2556); // 393 × 852 at 3×
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = await _store();
      store
        ..select(1)
        ..setCurrentCode('100');
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final posture = ValueNotifier<({bool expanded, double reveal})>((
        expanded: false,
        reveal: 0,
      ));
      addTearDown(posture.dispose);
      const point = WeatherForecastPoint(
        time: '14:00',
        temperature: 30,
        apparentTemp: 33,
        humidity: 70,
        weather: 'Clear',
        weatherCode: 100,
        pop: 0,
        wind: ForecastWind(direction: 'NE', speed: 2, beaufort: 2),
      );
      await tester.pumpWidget(
        _wrap(
          store,
          posture: posture,
          topInset: 88,
          controller: controller,
          hourTrend: _FakeHourTrendRepository(dry: true),
          forecast: const WeatherForecast(
            updateTime: 0,
            forecast: [point, point, point],
          ),
          directory: const TownDirectory({
            '100': Town(
              code: '100',
              city: 'Test',
              town: 'North',
              lat: 25.0,
              lng: 121.5,
              cityLevel: 'City',
              townLevel: 'District',
            ),
          }),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.position.maxScrollExtent, 0);

      for (var round = 0; round < 3; round++) {
        // Cross into the reveal range while still collapsed (0.85..0.97).
        posture.value = (expanded: false, reveal: 0.5);
        await tester.pump();
        expect(controller.position.maxScrollExtent, 0);

        // Complete the expand — card must start compact on the very first frame
        // (no flash) and remain compact once settled.
        posture.value = (expanded: true, reveal: 1);
        await tester.pump();
        expect(
          tester
              .widget<HomeForecastSection>(find.byType(HomeForecastSection))
              .expansion,
          0,
          reason: 'expand frame on round $round',
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<HomeForecastSection>(find.byType(HomeForecastSection))
              .expansion,
          0,
          reason: 'settled expand on round $round',
        );
        expect(
          find.descendant(
            of: find.byType(HomeForecastSection),
            matching: find.text('Feels like 33°'),
          ),
          findsNothing,
        );
        expect(controller.position.maxScrollExtent, greaterThan(200));

        // Partial collapse (still in reveal > 0) and immediate re-expand.
        posture.value = (expanded: false, reveal: 0.6);
        await tester.pumpAndSettle();
        expect(controller.position.maxScrollExtent, 0);
        posture.value = (expanded: true, reveal: 1);
        await tester.pump();
        expect(
          tester
              .widget<HomeForecastSection>(find.byType(HomeForecastSection))
              .expansion,
          0,
          reason: 'partial re-expand frame on round $round',
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<HomeForecastSection>(find.byType(HomeForecastSection))
              .expansion,
          0,
          reason: 'settled partial re-expand on round $round',
        );

        // Full collapse before the next round.
        posture.value = (expanded: false, reveal: 0);
        await tester.pumpAndSettle();
      }

      // Final expand + actual scroll still opens the card smoothly.
      posture.value = (expanded: true, reveal: 1);
      await tester.pumpAndSettle();
      controller.jumpTo(200);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<HomeForecastSection>(find.byType(HomeForecastSection))
            .expansion,
        1,
      );
      expect(
        find.descendant(
          of: find.byType(HomeForecastSection),
          matching: find.text('Feels like 33°'),
        ),
        findsOneWidget,
      );

      controller.jumpTo(0);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<HomeForecastSection>(find.byType(HomeForecastSection))
            .expansion,
        0,
      );
    },
  );

  testWidgets(
    'switching from 全國 (zero scroll extent) to a dry township while expanded keeps forecast compact',
    (tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = await _store();
      store
        ..setCurrentCode('100')
        ..select(0); // 全國: no hero, maxScrollExtent == 0.
      final controller = ScrollController();
      addTearDown(controller.dispose);
      const point = WeatherForecastPoint(
        time: '14:00',
        temperature: 30,
        apparentTemp: 33,
        humidity: 70,
        weather: 'Clear',
        weatherCode: 100,
        pop: 0,
        wind: ForecastWind(direction: 'NE', speed: 2, beaufort: 2),
      );
      await tester.pumpWidget(
        _wrap(
          store,
          expanded: true,
          reveal: 1,
          topInset: 88,
          controller: controller,
          hourTrend: _FakeHourTrendRepository(dry: true),
          forecast: const WeatherForecast(
            updateTime: 0,
            forecast: [point, point, point],
          ),
          directory: const TownDirectory({
            '100': Town(
              code: '100',
              city: 'Test',
              town: 'North',
              lat: 25.0,
              lng: 121.5,
              cityLevel: 'City',
              townLevel: 'District',
            ),
          }),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.position.maxScrollExtent, 0);

      // Slide to the located dry-hour township while still expanded.
      store.select(1);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<HomeForecastSection>(find.byType(HomeForecastSection))
            .expansion,
        0,
      );
      expect(
        find.descendant(
          of: find.byType(HomeForecastSection),
          matching: find.text('Feels like 33°'),
        ),
        findsNothing,
      );
    },
  );
}
