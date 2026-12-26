import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/location_status.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/clock.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/realtime_channel.dart';
import 'package:dpip/core/realtime/realtime_config.dart';
import 'package:dpip/core/realtime/realtime_notifier.dart';
import 'package:dpip/core/realtime/realtime_source.dart';
import 'package:dpip/core/realtime/server_clock.dart';
import 'package:dpip/core/realtime/server_time_source.dart';
import 'package:dpip/core/realtime/ticker.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/home_eew_section.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeClock implements Clock {
  _FakeClock(this.current);
  DateTime current;
  @override
  DateTime now() => current;
}

class _FakeElapsed implements Elapsed {
  Duration value = Duration.zero;
  void advance(Duration d) => value += d;
  @override
  Duration get elapsed => value;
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

class _StaticSource extends RealtimeSource<List<Eew>> {
  _StaticSource(this.data);
  final List<Eew> data;

  @override
  Future<Result<List<Eew>>> fetch() async => Ok(data);

  @override
  DateTime? timestampOf(List<Eew> value) => null;

  @override
  bool sameData(List<Eew>? a, List<Eew>? b) => listEquals(a, b);
}

Eew _alert() => Eew(
  agency: 'CWA',
  id: 'test',
  serial: 2,
  status: 0,
  isFinal: false,
  info: const EewInfo(
    time: 1786362600000,
    longitude: 121.5,
    latitude: 23.5,
    depth: 10,
    magnitude: 6.0,
    location: '花蓮縣',
    max: 4,
  ),
);

Future<
  ({
    RealtimeNotifier<List<Eew>> notifier,
    RealtimeChannel<List<Eew>> channel,
    _FakeElapsed elapsed,
  })
>
_liveNotifier(List<Eew> data) async {
  final elapsed = _FakeElapsed();
  final channel = RealtimeChannel<List<Eew>>(
    source: _StaticSource(data),
    clock: _FakeClock(DateTime.utc(2026, 8, 12, 12)),
    elapsed: elapsed,
    ticker: _FakeTicker(),
    config: RealtimeConfig.eew,
    label: 'test-eew',
  );
  await channel.refreshNow();
  return (
    notifier: RealtimeNotifier<List<Eew>>(channel),
    channel: channel,
    elapsed: elapsed,
  );
}

Widget _wrap(
  RealtimeNotifier<List<Eew>> notifier,
  RegionStore store, {
  Widget section = const HomeEewSection(),
}) => MaterialApp(
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('en'),
  theme: ThemeData(brightness: Brightness.light),
  home: MultiProvider(
    providers: [
      ChangeNotifierProvider<RealtimeNotifier<List<Eew>>>.value(
        value: notifier,
      ),
      ChangeNotifierProvider<RegionStore>.value(value: store),
      Provider<TownDirectory>.value(value: const TownDirectory({})),
      Provider<Future<SeismicTravelTimeTable>>.value(
        value: Future<SeismicTravelTimeTable>.value(
          const SeismicTravelTimeTable({}),
        ),
      ),
      Provider<LocationService>.value(
        value: LocationService(
          const TownDirectory({}),
          isAvailable: () async => false,
          fix: () async => null,
          lastKnown: () async => null,
          status: () async => LocationStatus.denied,
        ),
      ),
    ],
    child: Scaffold(body: section),
  ),
);

Future<RegionStore> _store() async {
  return RegionStore(SettingsStore.inMemory({}));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows the alert card while a live alert is active', (
    tester,
  ) async {
    final setup = await _liveNotifier([_alert()]);
    final store = await _store();
    await tester.pumpWidget(_wrap(setup.notifier, store));

    expect(setup.notifier.state.status.name, 'live');
    expect(find.text('花蓮縣'), findsOneWidget);
    // The serial in the section header (the card itself shows the badge, not
    // a second serial).
    expect(find.text('Report 2'), findsOneWidget);
    // Tear down so the card's countdown timer is cancelled.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('alert card follows the changing weather palette', (
    tester,
  ) async {
    final setup = await _liveNotifier([_alert()]);
    final store = await _store();
    for (final sky in [const Color(0xFFBCE5FA), const Color(0xFF14243A)]) {
      await tester.pumpWidget(
        _wrap(
          setup.notifier,
          store,
          section: HomeEewSection(reveal: 1, sky: sky),
        ),
      );
      final context = tester.element(find.byType(HomeEewSection));
      final palette = HomeWeatherPalette.resolve(
        Theme.of(context).colorScheme,
        reveal: 1,
        sky: sky,
        weatherMode: WeatherMode.auto,
      );
      expect(tester.widget<Card>(find.byType(Card)).color, palette.cardFill);
      expect(
        tester.widget<Text>(find.text('花蓮縣')).style?.color,
        palette.foreground,
      );
      expect(
        tester.widget<Text>(find.text('Report 2')).style?.color,
        palette.secondary,
      );
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('title and serial sit inside the card, not on the backdrop', (
    tester,
  ) async {
    final setup = await _liveNotifier([_alert()]);
    final store = await _store();
    await tester.pumpWidget(_wrap(setup.notifier, store));

    // The gap between the home sheet's cards is the scroll-dimmed weather sky,
    // not a surface — theme on-surface ink is unreadable there in the light
    // theme. Both header texts must be on the card's opaque plate.
    for (final label in ['Earthquake early warning', 'Report 2']) {
      expect(
        find.ancestor(of: find.text(label), matching: find.byType(Card)),
        findsOneWidget,
        reason: '"$label" must render inside the alert card',
      );
    }

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('renders nothing when the feed is calm (no alerts)', (
    tester,
  ) async {
    final setup = await _liveNotifier(const []);
    final store = await _store();
    await tester.pumpWidget(_wrap(setup.notifier, store));

    expect(find.text('花蓮縣'), findsNothing);
    expect(find.text('Report 2'), findsNothing);
  });

  testWidgets('a feed aged past live hides its alert and says the feed is '
      'down instead of going quiet', (tester) async {
    final setup = await _liveNotifier([_alert()]);
    final store = await _store();
    // Advance past the staleness threshold with no fresh contact, then
    // recompute: the feed keeps its data but is no longer live, and a stale
    // safety feed must not be presented as a current alert.
    setup.elapsed.advance(const Duration(seconds: 4)); // > staleAfter(3)
    setup.channel.recomputeStatus();
    await tester.pumpWidget(_wrap(setup.notifier, store));

    expect(setup.notifier.state.status.name, 'stale');
    expect(find.text('花蓮縣'), findsNothing);
    expect(
      find.text('Earthquake alerts disconnected — reconnecting…'),
      findsOneWidget,
    );

    // Given up on: still said, never blank.
    setup.elapsed.advance(const Duration(seconds: 20));
    setup.channel.recomputeStatus();
    await tester.pump();
    await tester.pump();
    expect(setup.notifier.state.status.name, 'offline');
    expect(
      find.text('Earthquake alerts disconnected — reconnecting…'),
      findsOneWidget,
    );
  });

  testWidgets('a calm feed with nothing to report shows nothing at all', (
    tester,
  ) async {
    final setup = await _liveNotifier(const []);
    final store = await _store();
    await tester.pumpWidget(_wrap(setup.notifier, store));
    expect(
      find.text('Earthquake alerts disconnected — reconnecting…'),
      findsNothing,
    );
    expect(tester.getSize(find.byType(HomeEewSection)), Size.zero);
  });

  testWidgets('a feed down with no alert is still active, so Home leaves '
      'room for the notice', (tester) async {
    final setup = await _liveNotifier(const []);
    setup.elapsed.advance(const Duration(seconds: 30));
    setup.channel.recomputeStatus();
    final store = await _store();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: _providers(
          setup.notifier,
          store,
          child: Builder(
            builder: (context) =>
                Text(HomeEewSection.isActive(context) ? 'active' : 'idle'),
          ),
        ),
      ),
    );
    expect(find.text('active'), findsOneWidget);
  });

  testWidgets('isActive matches a live alert and a tap opens the monitor', (
    tester,
  ) async {
    final setup = await _liveNotifier([_alert()]);
    final store = await _store();
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => _providers(
            setup.notifier,
            store,
            child: Builder(
              builder: (context) {
                final active = HomeEewSection.isActive(context);
                return Scaffold(
                  body: Column(
                    children: [
                      Text(active ? 'active' : 'idle'),
                      const Expanded(child: HomeEewSection()),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        GoRoute(
          path: '/${AppRoutes.eewPath}',
          name: AppRoutes.eew,
          builder: (_, _) => const Scaffold(body: Text('eew-route')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        routerConfig: router,
      ),
    );
    expect(find.text('active'), findsOneWidget);
    await tester.tap(find.text('Earthquake early warning'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('eew-route'), findsOneWidget);
  });

  testWidgets('a township and a GPS fix both show the local estimate', (
    tester,
  ) async {
    AppTime.install(
      ServerClock(
        _FakeClock(DateTime.utc(2020, 1, 1)),
        _FakeElapsed(),
        const _UnusedTime(),
      ),
    );
    final setup = await _liveNotifier([_alert()]);
    final store = await _store();
    store.addSaved('6300100');
    store.select(2);
    const town = Town(
      code: '6300100',
      city: '臺北',
      town: '中正',
      lat: 25.03,
      lng: 121.52,
      cityLevel: '市',
      townLevel: '區',
    );
    final directory = TownDirectory(const {'6300100': town});
    final table = Completer<SeismicTravelTimeTable>();
    final fix = Completer<GpsFix?>();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: _providers(
          setup.notifier,
          store,
          directory: directory,
          location: LocationService(
            directory,
            isAvailable: () async => true,
            fix: () => fix.future,
            lastKnown: () async => null,
            status: () async => LocationStatus.ready,
          ),
          travelTimes: table.future,
          child: const TickerMode(enabled: false, child: HomeEewSection()),
        ),
      ),
    );
    await tester.pump();
    // Township centroid while the GPS fix is still pending.
    expect(find.text('S-wave'), findsOneWidget);
    expect(find.textContaining(' s'), findsWidgets);

    table.complete(_table());
    await tester.pump();
    expect(find.text('Estimated at my location'), findsOneWidget);

    fix.complete((lat: 23.5, lng: 121.5));
    await tester.pump();
    expect(find.text('S-wave'), findsOneWidget);

    AppTime.install(
      ServerClock(
        _FakeClock(DateTime.utc(2030, 1, 1)),
        _FakeElapsed(),
        const _UnusedTime(),
      ),
    );
    store.select(0);
    await tester.pump();
    expect(find.text('Arrived'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a cancelled alert shows as cancelled, with no estimate or '
      'countdown even where a township is selected', (tester) async {
    final setup = await _liveNotifier([_alert().copyWith(status: 3)]);
    final store = await _store();
    store.addSaved('6300100');
    store.select(2);
    final directory = TownDirectory(const {
      '6300100': Town(
        code: '6300100',
        city: '臺北',
        town: '中正',
        lat: 25.03,
        lng: 121.52,
        cityLevel: '市',
        townLevel: '區',
      ),
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: _providers(
          setup.notifier,
          store,
          directory: directory,
          travelTimes: Future.value(_table()),
          child: const Scaffold(body: HomeEewSection()),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('花蓮縣'), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(
      find.text('The issuing agency cancelled this alert'),
      findsOneWidget,
    );
    expect(find.text('S-wave'), findsNothing);
    expect(find.text('Estimated at my location'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an alert still in progress outranks a cancelled one', (
    tester,
  ) async {
    final setup = await _liveNotifier([
      _alert().copyWith(id: 'gone', status: 3),
      _alert().copyWith(
        id: 'live',
        info: _alert().info.copyWith(location: '臺東縣'),
      ),
    ]);
    final store = await _store();
    await tester.pumpWidget(_wrap(setup.notifier, store));

    expect(find.text('臺東縣'), findsOneWidget);
    expect(find.text('花蓮縣'), findsNothing);
    expect(find.text('Cancelled'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('of several alerts, the card shows the most relevant one, not '
      'the feed\'s first', (tester) async {
    final setup = await _liveNotifier([
      _alert().copyWith(
        id: 'weak',
        info: _alert().info.copyWith(location: '宜蘭縣', max: 2),
      ),
      _alert().copyWith(
        id: 'strong',
        info: _alert().info.copyWith(location: '臺東縣', max: 6),
      ),
    ]);
    final store = await _store();
    await tester.pumpWidget(_wrap(setup.notifier, store));

    expect(find.text('臺東縣'), findsOneWidget);
    expect(find.text('宜蘭縣'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a fix that arrives after dispose does not rebuild', (
    tester,
  ) async {
    final setup = await _liveNotifier([_alert()]);
    final store = await _store();
    final table = Completer<SeismicTravelTimeTable>();
    final fix = Completer<GpsFix?>();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: _providers(
          setup.notifier,
          store,
          location: LocationService(
            const TownDirectory({}),
            isAvailable: () async => true,
            fix: () => fix.future,
            lastKnown: () async => null,
            status: () async => LocationStatus.denied,
          ),
          travelTimes: table.future,
          child: const HomeEewSection(),
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox());
    table.complete(_table());
    fix.complete((lat: 23.5, lng: 121.5));
    await tester.pump();
    expect(find.text('花蓮縣'), findsNothing);
  });
}

Widget _providers(
  RealtimeNotifier<List<Eew>> notifier,
  RegionStore store, {
  TownDirectory directory = const TownDirectory({}),
  LocationService? location,
  Future<SeismicTravelTimeTable>? travelTimes,
  required Widget child,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<RealtimeNotifier<List<Eew>>>.value(
        value: notifier,
      ),
      ChangeNotifierProvider<RegionStore>.value(value: store),
      Provider<TownDirectory>.value(value: directory),
      Provider<Future<SeismicTravelTimeTable>>.value(
        value:
            travelTimes ??
            Future<SeismicTravelTimeTable>.value(
              const SeismicTravelTimeTable({}),
            ),
      ),
      Provider<LocationService>.value(
        value:
            location ??
            LocationService(
              directory,
              isAvailable: () async => false,
              fix: () async => null,
              lastKnown: () async => null,
              status: () async => LocationStatus.denied,
            ),
      ),
    ],
    child: child,
  );
}

SeismicTravelTimeTable _table() => const SeismicTravelTimeTable({
  10: [(p: 0, r: 0, s: 0), (p: 10, r: 50, s: 20), (p: 40, r: 200, s: 80)],
});

class _UnusedTime implements ServerTimeSource {
  const _UnusedTime();

  @override
  Future<Result<int>> serverTimeMs() async =>
      const Err(UnexpectedFailure('unused'));
}
