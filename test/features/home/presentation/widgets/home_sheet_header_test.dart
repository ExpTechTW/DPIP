/// Verifies the home header's weather-readout gating: readings (and the
/// "view on map" link + station data time) show only while they belong to the
/// *selected* area. The controller holds a previous area's observation while
/// the new fetch runs — this is what must never appear as the new area's.
library;

import 'dart:async';

import 'package:dpip/app/theme/app_glass.dart';
import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/location_mode.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/widgets/home_content.dart';
import 'package:dpip/features/home/presentation/widgets/home_sheet_header.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/observation/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/camera/map_station_handoff.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _directory = TownDirectory(<String, Town>{
  '100': Town(
    code: '100',
    city: '臺北市',
    town: '北區',
    lat: 25.0,
    lng: 121.5,
    cityLevel: '市',
    townLevel: '區',
  ),
  '200': Town(
    code: '200',
    city: '高雄市',
    town: '南區',
    lat: 24.0,
    lng: 120.5,
    cityLevel: '市',
    townLevel: '區',
  ),
});

/// A [MeteorWeatherRepository] whose `realtime` results are completed by hand,
/// so a test can hold a fetch in flight while the area switches underneath it.
class _GatedWeatherRepository implements MeteorWeatherRepository {
  final Map<String, Completer<Result<WeatherRealtime?>>> _gates = {};

  /// Resolves the realtime fetch for the township centred at ([lat], [lng]).
  void complete(double lat, double lng, WeatherRealtime value) {
    _gates.remove('$lat,$lng')?.complete(Ok(value));
  }

  @override
  Future<Result<WeatherRealtime?>> realtime(double lat, double lng) {
    final gate = Completer<Result<WeatherRealtime?>>();
    _gates['$lat,$lng'] = gate;
    return gate.future;
  }

  @override
  Future<Result<WeatherForecast>> forecast(String code) async =>
      Ok(WeatherForecast(updateTime: 0, forecast: const []));

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeHourTrendRepository implements RainHourTrendRepository {
  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async =>
      Ok(RainHourTrend(startSecond: 0, mm: List.filled(60, 0)));
}

/// Built through `fromJson` so the 5-char realtime id exercises the same
/// directory-key padding the live API payload goes through.
WeatherRealtime _realtime(String station, double temp) =>
    WeatherRealtime.fromJson({
      'id': 'C0X16',
      'station': {
        'name': station,
        'lat': 25.0,
        'lon': 121.5,
        'altitude': 10,
        'distance': 1.0,
      },
      'time': 1789398000,
      'data': {
        'weather': '晴',
        'weatherCode': 100,
        'temperature': temp,
        'humidity': 50,
        'rain': 0,
        'wind': {'speed': 0.0, 'beaufort': 0},
        'gust': {'speed': -99, 'beaufort': -99},
      },
    });

Future<RegionStore> _store() async {
  return RegionStore(
    SettingsStore.inMemory({
      'home.savedRegionCodes': ['100', '200'],
    }),
  );
}

/// WCAG contrast of [ink] laid over an opaque [ground].
double _contrast(Color ink, Color ground) {
  final a = Color.alphaBlend(ink, ground).computeLuminance();
  final b = ground.computeLuminance();
  final (hi, lo) = a > b ? (a, b) : (b, a);
  return (hi + 0.05) / (lo + 0.05);
}

/// Pumps the header with a router (the view-on-map link navigates by name) and
/// the home weather providers it reads. The controller is built over [repo],
/// whose realtime results the test completes by hand. [gpsFix] is optional —
/// a test that wants a slow/hung GPS read injects it here.
Widget _wrap(
  RegionStore store,
  _GatedWeatherRepository repo,
  MapStationHandoff handoff, {
  Future<({double lat, double lng})?> Function()? gpsFix,
  bool expanded = false,
  double textScale = 1,
  LocationMode? mode,
  ValueListenable<Color?>? sky,
  double reveal = 0,
  ValueListenable<double>? revealOf,
  ValueListenable<double>? dimOf,
  ThemeData? theme,
}) {
  // A test that changes the sky, the reveal or the scroll dim under a mounted
  // header passes a listenable for it: pumping a second `_wrap` would build a
  // second router, and the header under it would be a new one.
  final inputs = Listenable.merge([sky, revealOf, dimOf]);
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => MultiProvider(
          providers: [
            ChangeNotifierProvider<RegionStore>.value(value: store),
            Provider<TownDirectory>.value(value: _directory),
            ChangeNotifierProvider<MapStationHandoff>.value(value: handoff),
            if (mode != null)
              ChangeNotifierProvider<LocationMode>.value(value: mode),
            ChangeNotifierProvider<HomeWeatherController>(
              create: (_) => HomeWeatherController(
                repo,
                _FakeHourTrendRepository(),
                store,
                _directory,
                gpsFix: gpsFix,
              ),
            ),
          ],
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: ListenableBuilder(
                    listenable: inputs,
                    builder: (_, _) => HomeSheetHeader(
                      expanded: expanded,
                      reveal: revealOf?.value ?? reveal,
                      dim: dimOf?.value ?? 0,
                      sky: sky?.value,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      // The view-on-map link lands here; the stub exists so `goNamed` resolves.
      GoRoute(
        path: '/map',
        name: 'map',
        builder: (_, _) => const Scaffold(body: SizedBox()),
      ),
      GoRoute(
        path: '/location-mode',
        name: AppRoutes.locationMode,
        builder: (_, _) => const Scaffold(body: Text('location-page')),
      ),
    ],
  );
  return MaterialApp.router(
    theme: theme,
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('zh', 'TW'),
    routerConfig: router,
  );
}

void main() {
  // The full-screen reading is one unbreakable token beside an icon that does
  // not scale with text: at a large accessibility size on a narrow phone the
  // row overflowed and the last digits of the temperature were cut off. 2.0 is
  // the system's own maximum on Android, before the app's own step is applied.
  testWidgets('expanded: the hero temperature fits a narrow phone at 2x text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = await _store()
      ..select(2); // '100'
    final repo = _GatedWeatherRepository();
    final handoff = MapStationHandoff();
    await tester.pumpWidget(
      _wrap(store, repo, handoff, expanded: true, textScale: 2),
    );

    repo.complete(25.0, 121.5, _realtime('信義', 28.7));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('28.7'), findsOneWidget);
  });

  testWidgets(
    'collapsed: metrics sit side by side and fit a narrow phone at 2x text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = await _store()
        ..select(2); // '100'
      final repo = _GatedWeatherRepository();
      final handoff = MapStationHandoff();
      await tester.pumpWidget(_wrap(store, repo, handoff, textScale: 2));

      repo.complete(25.0, 121.5, _realtime('信義', 28.7));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final l10n = await AppLocalizations.delegate.load(
        const Locale('zh', 'TW'),
      );
      final rainTop = tester.getTopLeft(find.text(l10n.weatherPrecipitation));
      final humidityTop = tester.getTopLeft(find.text(l10n.weatherHumidity));
      expect(humidityTop.dy, closeTo(rainTop.dy, 1.0));
      expect(humidityTop.dx, greaterThan(rainTop.dx));
    },
  );

  // The name used to ease to a new ink through its own animated style while
  // everything else in the header changed at once.
  testWidgets('when the sky flips the ink, every ink crosses on one tween', (
    tester,
  ) async {
    final store = await _store()
      ..select(2); // '100'
    final repo = _GatedWeatherRepository();
    // A clear night behind the header, then a sky bright enough for dark ink.
    final sky = ValueNotifier<Color?>(const Color(0xFF181B39));
    addTearDown(sky.dispose);
    await tester.pumpWidget(
      _wrap(
        store,
        repo,
        MapStationHandoff(),
        expanded: true,
        sky: sky,
        reveal: 1,
      ),
    );
    repo.complete(25.0, 121.5, _realtime('信義', 28.7));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('zh', 'TW'));
    Color name() => tester
        .widget<Text>(find.text(_directory.byCode('100')!.fullName))
        .style!
        .color!;
    Color reading() {
      final text = tester.widget<Text>(find.textContaining('28.7'));
      return (text.textSpan! as TextSpan).children!.first.style!.color!;
    }

    Color label() =>
        tester.widget<Text>(find.text(l10n.weatherHumidity)).style!.color!;
    Color link() =>
        tester.widget<Text>(find.text(l10n.homeViewOnMap)).style!.color!;

    expect(name().toARGB32(), 0xFFFFFFFF);
    expect(reading(), name());
    expect(link(), name());
    final labelOnDark = label();
    expect(labelOnDark.a, closeTo(0.88, 1e-6));

    sky.value = const Color(0xFFCFD8E7);
    await tester.pump();
    // Nothing has jumped: the frame the sky changes on is still the old ink.
    expect(name().toARGB32(), 0xFFFFFFFF);
    expect(label(), labelOnDark);

    await tester.pump(const Duration(milliseconds: 60));
    // Part of the way across, all of them the same part of the way.
    final mid = name();
    expect(mid.computeLuminance(), inExclusiveRange(0.05, 0.95));
    expect(reading(), mid);
    expect(link(), mid);
    expect(label().a, inExclusiveRange(0.80, 0.88));
    expect(label().withValues(alpha: 1), mid);

    await tester.pumpAndSettle();
    expect(name().toARGB32(), 0xFF121212);
    expect(reading(), name());
    expect(link(), name());
    expect(label().a, closeTo(0.80, 1e-6));
  });

  // Scrolling used to wind the header's reveal back with the cards', so in
  // light theme its ink sank toward the theme's near-black while the sky
  // behind it only got darker: 1.0 to 1.7 : 1 on a clear noon, rain and night.
  testWidgets('light theme, list scrolled: the ink stays white on the dimmed '
      'sky', (tester) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('zh', 'TW'));
    for (final hero in const [
      Color(0xFF3B5DA3), // clear noon
      Color(0xFF374869), // rain, mid-afternoon
      Color(0xFF181B39), // clear night
    ]) {
      final store = await _store()
        ..select(2); // '100'
      final repo = _GatedWeatherRepository();
      final sky = ValueNotifier<Color?>(hero);
      final dim = ValueNotifier<double>(0);
      await tester.pumpWidget(
        _wrap(
          store,
          repo,
          MapStationHandoff(),
          expanded: true,
          sky: sky,
          dimOf: dim,
          reveal: 1,
          theme: AppTheme.light,
        ),
      );
      repo.complete(25.0, 121.5, _realtime('信義', 28.7));
      await tester.pumpAndSettle();

      Color name() => tester
          .widget<Text>(find.text(_directory.byCode('100')!.fullName))
          .style!
          .color!;
      Color label() =>
          tester.widget<Text>(find.text(l10n.weatherHumidity)).style!.color!;

      expect(name().toARGB32(), 0xFFFFFFFF, reason: '$hero at rest');
      final atRest = label();

      // Every step of the scroll's dim, to its deepest.
      for (final step in [0.25, 0.5, 0.75, 1.0]) {
        dim.value = HomeScrollFocus.maxDim * step;
        await tester.pump();
        expect(name().toARGB32(), 0xFFFFFFFF, reason: '$hero at $step');
        expect(label(), atRest, reason: '$hero at $step');
        // On the sky as it is drawn there, that is small-type contrast.
        final ground = heroBackdrop(hero, dim: dim.value);
        expect(
          _contrast(name(), ground),
          greaterThan(7.0),
          reason: '$hero at $step',
        );
        expect(
          _contrast(label(), ground),
          greaterThan(4.5),
          reason: '$hero at $step',
        );
      }
      // Nothing was left animating: the ink never moved.
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpWidget(const SizedBox());
      sky.dispose();
      dim.dispose();
    }
  });

  testWidgets('a sky bright enough for dark ink goes white under the scroll '
      'dim, on the one tween', (tester) async {
    final store = await _store()
      ..select(2); // '100'
    final repo = _GatedWeatherRepository();
    const bright = Color(0xFFCFD8E7);
    final sky = ValueNotifier<Color?>(bright);
    final dim = ValueNotifier<double>(0);
    addTearDown(sky.dispose);
    addTearDown(dim.dispose);
    await tester.pumpWidget(
      _wrap(
        store,
        repo,
        MapStationHandoff(),
        expanded: true,
        sky: sky,
        dimOf: dim,
        reveal: 1,
        theme: AppTheme.light,
      ),
    );
    repo.complete(25.0, 121.5, _realtime('信義', 28.7));
    await tester.pumpAndSettle();
    Color name() => tester
        .widget<Text>(find.text(_directory.byCode('100')!.fullName))
        .style!
        .color!;
    expect(name().toARGB32(), 0xFF121212);

    // A quarter of the dim leaves it a light sky; all of it does not.
    dim.value = HomeScrollFocus.maxDim * 0.25;
    await tester.pumpAndSettle();
    expect(name().toARGB32(), 0xFF121212);

    dim.value = HomeScrollFocus.maxDim;
    await tester.pump();
    expect(name().toARGB32(), 0xFF121212);
    await tester.pump(const Duration(milliseconds: 60));
    expect(name().computeLuminance(), inExclusiveRange(0.05, 0.95));
    await tester.pumpAndSettle();
    expect(name().toARGB32(), 0xFFFFFFFF);
    expect(
      _contrast(name(), heroBackdrop(bright, dim: dim.value)),
      greaterThan(4.5),
    );
  });

  // A light theme under a dark sky: the two inks are of opposite polarity,
  // and a fade by the reveal took the ink through the same mid-grey its
  // ground was passing through.
  testWidgets('a half-open sheet holds the theme ink, then hands over to the '
      "sky's in ${AppMotion.fast.inMilliseconds} ms", (tester) async {
    final store = await _store()
      ..select(2); // '100'
    final repo = _GatedWeatherRepository();
    const night = Color(0xFF181B39);
    final sky = ValueNotifier<Color?>(night);
    final reveal = ValueNotifier<double>(0);
    addTearDown(sky.dispose);
    addTearDown(reveal.dispose);
    final theme = AppTheme.light;
    final colors = theme.colorScheme;
    await tester.pumpWidget(
      _wrap(
        store,
        repo,
        MapStationHandoff(),
        expanded: true,
        sky: sky,
        revealOf: reveal,
        theme: theme,
      ),
    );
    repo.complete(25.0, 121.5, _realtime('信義', 28.7));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('zh', 'TW'));
    Color name() => tester
        .widget<Text>(find.text(_directory.byCode('100')!.fullName))
        .style!
        .color!;
    Color label() =>
        tester.widget<Text>(find.text(l10n.weatherHumidity)).style!.color!;
    Color link() =>
        tester.widget<Text>(find.text(l10n.homeViewOnMap)).style!.color!;
    Color ground() => Color.lerp(colors.surface, night, reveal.value)!;

    expect(name(), colors.onSurface);

    // Every step of the reveal the sheet can hand down, both ways. Settled
    // at each: what is asserted is the ink a paused drag rests on.
    var worst = double.infinity;
    var switches = 0;
    var onSky = false;
    for (final i in [
      for (var i = 0; i <= 64; i++) i,
      for (var i = 63; i >= 0; i--) i,
    ]) {
      reveal.value = i / 64;
      await tester.pumpAndSettle();
      final ink = name();
      expect(
        ink.toARGB32(),
        anyOf(colors.onSurface.toARGB32(), 0xFFFFFFFF),
        reason: 'reveal ${reveal.value}',
      );
      if ((ink.toARGB32() == 0xFFFFFFFF) != onSky) {
        onSky = !onSky;
        switches++;
      }
      expect(link(), ink);
      final contrast = _contrast(ink, ground());
      if (contrast < worst) worst = contrast;
      expect(
        _contrast(label(), ground()),
        greaterThan(3.6),
        reason: 'label at ${reveal.value}',
      );
    }
    expect(worst, greaterThan(3.7));
    expect(switches, 2); // over on the way up, back on the way down

    // The hand-over itself: a step in the reveal, eased over time.
    reveal.value = 0.5;
    await tester.pumpAndSettle();
    expect(name(), colors.onSurface);
    reveal.value = 0.7;
    await tester.pump();
    expect(name(), colors.onSurface);
    await tester.pump(const Duration(milliseconds: 60));
    final mid = name();
    expect(mid, isNot(colors.onSurface));
    expect(mid.toARGB32(), isNot(0xFFFFFFFF));
    expect(link(), mid);
    await tester.pump(AppMotion.fast - const Duration(milliseconds: 60));
    expect(name().toARGB32(), 0xFFFFFFFF);
    expect(link(), name());
    expect(label().a, closeTo(0.88, 1e-6));
    // The frame after its last, the tween has let go of the ticker.
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
  });

  // Dark theme under the same sky has nothing to hand over: both inks are
  // light, and the fade by the reveal is kept.
  testWidgets('same polarity: the ink still fades with the reveal', (
    tester,
  ) async {
    final store = await _store()
      ..select(2); // '100'
    final repo = _GatedWeatherRepository();
    final sky = ValueNotifier<Color?>(const Color(0xFF181B39));
    final reveal = ValueNotifier<double>(0);
    addTearDown(sky.dispose);
    addTearDown(reveal.dispose);
    final theme = AppTheme.dark;
    final colors = theme.colorScheme;
    await tester.pumpWidget(
      _wrap(
        store,
        repo,
        MapStationHandoff(),
        expanded: true,
        sky: sky,
        revealOf: reveal,
        theme: theme,
      ),
    );
    repo.complete(25.0, 121.5, _realtime('信義', 28.7));
    await tester.pumpAndSettle();
    Color name() => tester
        .widget<Text>(find.text(_directory.byCode('100')!.fullName))
        .style!
        .color!;

    for (final value in [0.0, 0.25, 0.5, 0.75, 1.0]) {
      reveal.value = value;
      await tester.pump();
      // On the very frame: no tween stands between the reveal and the ink.
      expect(name(), Color.lerp(colors.onSurface, Colors.white, value));
    }
  });

  testWidgets('collapsed: station data time shows, view-on-map link does not', (
    tester,
  ) async {
    final store = await _store()
      ..select(2); // the '100' saved township
    final repo = _GatedWeatherRepository();
    final handoff = MapStationHandoff();
    await tester.pumpWidget(_wrap(store, repo, handoff));

    repo.complete(25.0, 121.5, _realtime('信義', 28.7));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('zh', 'TW'));
    expect(find.textContaining('信義'), findsOneWidget);
    expect(find.text(l10n.homeViewOnMap), findsNothing);
  });

  testWidgets(
    'switching area hides the previous area reading until the new one lands',
    (tester) async {
      final store = await _store()
        ..select(2); // '100'
      final repo = _GatedWeatherRepository();
      final handoff = MapStationHandoff();
      await tester.pumpWidget(_wrap(store, repo, handoff));

      repo.complete(25.0, 121.5, _realtime('信義', 28.7));
      await tester.pumpAndSettle();

      // Switch to '200' while its fetch is still in flight: the header must not
      // show the previous area's station — dashes until the new reading arrives.
      store.next();
      await tester.pump();

      expect(find.textContaining('信義'), findsNothing);

      repo.complete(24.0, 120.5, _realtime('鳳山', 31.2));
      await tester.pumpAndSettle();

      expect(find.textContaining('鳳山'), findsOneWidget);
    },
  );

  testWidgets(
    'expanded: view-on-map shows below the metrics and queues a hand-off',
    (tester) async {
      final store = await _store()
        ..select(2); // '100'
      final repo = _GatedWeatherRepository();
      final handoff = MapStationHandoff();
      await tester.pumpWidget(_wrap(store, repo, handoff, expanded: true));

      repo.complete(25.0, 121.5, _realtime('信義', 28.7));
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('zh', 'TW'),
      );
      expect(find.text(l10n.homeViewOnMap), findsOneWidget);

      await tester.tap(find.text(l10n.homeViewOnMap));
      await tester.pump();

      final pending = handoff.takePending();
      expect(pending, isNotNull);
      expect(pending!.layerId, 'temperature');
      // The 5-char realtime id is padded to the directory's 6-char key on
      // decode — this is the id the map layer's station sheet can resolve.
      expect(pending.stationId, 'C0X160');
    },
  );

  testWidgets('a GPS fix that never resolves does not hold up the reading', (
    tester,
  ) async {
    final store = await _store()
      ..select(2); // '100'
    final repo = _GatedWeatherRepository();
    final handoff = MapStationHandoff();
    // A hung GPS read (the live fix can sit in its 10s timeout window) is a
    // debug-log-only dependency and must never block the sheet's data.
    final hungFix = Completer<({double lat, double lng})?>();
    await tester.pumpWidget(
      _wrap(store, repo, handoff, gpsFix: () => hungFix.future),
    );

    // Real data resolves instantly; the hung GPS fix is still outstanding.
    repo.complete(25.0, 121.5, _realtime('信義', 28.7));
    await tester.pumpAndSettle();

    expect(find.textContaining('信義'), findsOneWidget);
  });

  testWidgets('所在地 set by hand says so, and a tap opens the way back', (
    tester,
  ) async {
    final store = await _store()
      ..setCurrentCode('100')
      ..select(1); // 所在地
    final mode = LocationMode(SettingsStore.inMemory({}), _directory);
    await mode.setManual(_directory.byCode('100')!);
    await tester.pumpWidget(
      _wrap(store, _GatedWeatherRepository(), MapStationHandoff(), mode: mode),
    );
    await tester.pump();
    final l10n = await AppLocalizations.delegate.load(const Locale('zh', 'TW'));
    expect(find.text(l10n.homeManualLocationHint), findsOneWidget);

    await tester.tap(find.text(l10n.homeManualLocationHint));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('location-page'), findsOneWidget);
  });

  testWidgets('a saved township is not 所在地 and carries no manual hint', (
    tester,
  ) async {
    final store = await _store()
      ..setCurrentCode('100')
      ..select(2); // the '100' saved township
    final mode = LocationMode(SettingsStore.inMemory({}), _directory);
    await mode.setManual(_directory.byCode('100')!);
    await tester.pumpWidget(
      _wrap(store, _GatedWeatherRepository(), MapStationHandoff(), mode: mode),
    );
    await tester.pump();
    final l10n = await AppLocalizations.delegate.load(const Locale('zh', 'TW'));
    expect(find.text(l10n.homeManualLocationHint), findsNothing);
  });
}
