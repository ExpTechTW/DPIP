import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dpip/app/theme/app_glass.dart';
import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/realtime/clock.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/realtime_channel.dart';
import 'package:dpip/core/realtime/realtime_config.dart';
import 'package:dpip/core/realtime/realtime_notifier.dart';
import 'package:dpip/core/realtime/realtime_source.dart';
import 'package:dpip/core/realtime/ticker.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/settings/sky_time_mode.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/home/presentation/home_active_events_controller.dart';
import 'package:dpip/features/home/presentation/home_chrome.dart';
import 'package:dpip/features/home/presentation/home_sheet_extent.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/widgets/home_active_events_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_content.dart';
import 'package:dpip/features/home/presentation/widgets/home_forecast_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_rain_trend_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_sheet.dart';
import 'package:dpip/features/home/presentation/widgets/home_sheet_header.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/rain_on_card.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_lut_cache.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/weather_sky_background.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/observation/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeWeatherRepository implements MeteorWeatherRepository {
  const _FakeWeatherRepository({this.forecastValue});

  final WeatherForecast? forecastValue;

  @override
  Future<Result<WeatherRealtime?>> realtime(double lat, double lng) async =>
      const Ok(null);

  @override
  Future<Result<WeatherForecast>> forecast(String code) async =>
      Ok(forecastValue ?? WeatherForecast(updateTime: 0, forecast: const []));

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeHourTrendRepository implements RainHourTrendRepository {
  _FakeHourTrendRepository({this.dry = false});

  final bool dry;

  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async => Ok(
    dry
        ? RainHourTrend.dry(startUtc: DateTime.utc(2026, 8, 11))
        : RainHourTrend(startSecond: 1786362600, mm: List.filled(60, 0.5)),
  );
}

class _FakeEventRepository implements EventRepository {
  @override
  Future<Result<List<EventCard>>> events({String? regionCode}) async =>
      const Ok([]);

  @override
  Future<Result<List<EventCard>>> activeEvents({String? regionCode}) async =>
      const Ok([]);

  @override
  Future<Result<EventCardDetail>> detail({
    required int id,
    String? regionCode,
  }) async => const Err(NetworkFailure('offline'));
}

/// A never-started EEW channel (connecting, no data) — the calm state, so the
/// sheet's EEW section renders nothing and these tests keep passing unchanged.
class _FakeClock implements Clock {
  @override
  DateTime now() => DateTime.utc(2026, 8, 12);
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

/// Pumps [HomeSheet] wired the same way `HomePage` wires it — the [extent]
/// notifier is both the app-wide provider and the widget's own constructor
/// argument, so a test can drive it exactly like a real drag would.
///
/// [sized] also gives the sheet the height a draggable sheet gives it: the
/// [extent]'s share of the screen, a new box on every tick of a drag.
///
/// A test that pumps this more than once passes its own [scrollController],
/// or each pump would hand the sheet a new one.
Widget _wrap(
  RegionStore store,
  HomeSheetExtent extent, {
  WeatherMode weatherMode = WeatherMode.auto,
  ScrollController? scrollController,
  bool sized = false,
  ThemeData? theme,
  bool dryHour = false,
  WeatherForecast? forecast,
  TownDirectory directory = const TownDirectory(<String, Town>{}),
}) {
  final events = _FakeEventRepository();
  final Widget sheet = HomeSheet(
    scrollController: scrollController ?? ScrollController(),
    extent: extent,
    weatherMode: weatherMode,
    skyTimeMode: SkyTimeMode.auto,
  );
  return MaterialApp(
    theme: theme,
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: MultiProvider(
      providers: [
        ChangeNotifierProvider<RegionStore>.value(value: store),
        ChangeNotifierProvider<HomeSheetExtent>.value(value: extent),
        Provider<TownDirectory>.value(value: directory),
        Provider<EventRepository>.value(value: events),
        ChangeNotifierProvider<HomeWeatherController>(
          create: (_) => HomeWeatherController(
            _FakeWeatherRepository(forecastValue: forecast),
            _FakeHourTrendRepository(dry: dryHour),
            store,
            directory,
          ),
        ),
        ChangeNotifierProvider<HomeActiveEventsController>(
          create: (_) => HomeActiveEventsController(events, store),
        ),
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
      child: Scaffold(
        body: !sized
            ? sheet
            : ValueListenableBuilder<double>(
                valueListenable: extent,
                child: sheet,
                builder: (context, e, child) => Align(
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    widthFactor: 1,
                    heightFactor: e,
                    child: child,
                  ),
                ),
              ),
      ),
    ),
  );
}

Future<RegionStore> _store() async {
  return RegionStore(
    SettingsStore.inMemory({
      'home.savedRegionCodes': ['100'],
    }),
  );
}

/// 所在地 with a township resolved, so the full-screen sheet carries its hero
/// block and the cards below it — a list with somewhere to scroll to.
Future<RegionStore> _locatedStore() async {
  return (await _store())
    ..select(1)
    ..setCurrentCode('100');
}

/// Pumps the sheet for a located area and raises it to full.
///
/// Settled at rest first, where the sky is not playing and the fake
/// repositories' answers can land; from full on it is bounded pumps only,
/// because a live sky never settles.
Future<void> _pumpFull(
  WidgetTester tester,
  HomeSheetExtent extent, {
  ScrollController? scrollController,
  bool sized = false,
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    _wrap(
      await _locatedStore(),
      extent,
      scrollController: scrollController,
      sized: sized,
      theme: theme,
    ),
  );
  await tester.pumpAndSettle();
  extent.value = HomeSheetExtent.max;
  await tester.pump();
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The sky's ambients are process-wide, and a sky that finishes loading in
  // one test leaves its own behind for the next.
  setUp(_forgetSky);
  tearDown(_forgetSky);

  /// The content layer derives `expanded` / `reveal` / the top inset straight
  /// from the sheet's extent (see `home_sheet.dart`), separately from the
  /// chrome's own per-tick rebuild — this pins that the derivation still
  /// lands on the same values that the widget's own `HomeChrome` thresholds
  /// imply, across the sheet's whole travel.
  testWidgets(
    'HomeContent tracks extent the same at rest, mid-drag, and full',
    (tester) async {
      final extent = HomeSheetExtent();
      await tester.pumpWidget(_wrap(await _store(), extent));
      await tester.pumpAndSettle();

      HomeContent content() =>
          tester.widget<HomeContent>(find.byType(HomeContent));
      // The inset is handed down whole, with the share of it that applies
      // as a listenable beside it — the padding the list really has is the
      // two multiplied.
      double inset() => content().topInset * content().topInsetFactor!.value;
      double listTop() => tester
          .widget<ListView>(
            find.descendant(
              of: find.byType(HomeContent),
              matching: find.byType(ListView),
            ),
          )
          .padding!
          .resolve(TextDirection.ltr)
          .top;

      // Rest: below every threshold — collapsed, no weather reveal.
      expect(content().expanded, isFalse);
      expect(content().reveal, 0);
      expect(inset(), 0);
      expect(listTop(), 0);

      // Mid-drag, still below HomeChrome's weather/flush thresholds (0.85/0.9):
      // the content layer must not have picked up any reveal yet.
      extent.value = 0.6;
      await tester.pump();
      expect(content().expanded, isFalse);
      expect(content().reveal, 0);
      expect(inset(), 0);
      expect(listTop(), 0);

      // Past the weather threshold but short of full: reveal ramps, still
      // collapsed (not yet at the top epsilon).
      extent.value = 0.95;
      await tester.pump();
      expect(content().expanded, isFalse);
      expect(content().reveal, closeTo(2 / 3, 1 / 64));
      expect(inset(), closeTo(content().topInset / 2, 1e-9));
      expect(listTop(), inset());

      // Full: flush, expanded, fully revealed.
      extent.value = HomeSheetExtent.max;
      await tester.pump();
      expect(content().expanded, isTrue);
      expect(content().reveal, 1);
      expect(inset(), content().topInset);
      expect(inset(), greaterThan(0));
      expect(listTop(), inset());
    },
  );

  testWidgets('scrolling freezes and unfreezes the weather backdrop', (
    tester,
  ) async {
    final extent = HomeSheetExtent();
    await tester.pumpWidget(_wrap(await _store(), extent));
    // Full-screen so the weather backdrop is live. `pump` (not
    // `pumpAndSettle`): the live sky's own ticker never settles.
    extent.value = HomeSheetExtent.max;
    await tester.pump();
    expect(_sky(tester).active, isTrue);

    // Scrolling the content list freezes the backdrop — the blur about to
    // cover it hides the hold, and the shader stops re-rendering every frame.
    final position = _listPosition(tester);
    position.jumpTo(120);
    await tester.pump();
    expect(_sky(tester).active, isFalse);

    // Returning to the top resumes the animation where it left off.
    position.jumpTo(0);
    await tester.pump();
    expect(_sky(tester).active, isTrue);
  });

  testWidgets('one answer to "scrolled" freezes the sky, blurs it and parks '
      'the rain on the cards', (tester) async {
    final extent = HomeSheetExtent();
    await _pumpFull(tester, extent);

    final position = _listPosition(tester);
    // The harness really has a list to scroll, or nothing below means much.
    expect(position.maxScrollExtent, greaterThan(HomeScrollFocus.rampExtent));
    expect(_cards(tester), isNotEmpty);

    // A few pixels in. The backdrop has not taken its first step of blur, so
    // nothing may have stopped: a sky held still with no blur over it is a
    // sky seen to be frozen.
    const before = 10.0;
    expect(HomeScrollFocus.isScrolled(before), isFalse);
    position.jumpTo(before);
    await tester.pump();
    expect(_sky(tester).active, isTrue);
    expect(_blur(tester).enabled, isFalse);
    expect(_cards(tester).every((card) => card.active), isTrue);

    // The first step. The same answer stops the sky and puts the blur over
    // it, and the list is at rest there, so the cards hold too.
    const after = 18.0;
    expect(HomeScrollFocus.isScrolled(after), isTrue);
    position.jumpTo(after);
    await tester.pump();
    expect(_sky(tester).active, isFalse);
    expect(_blur(tester).enabled, isTrue);
    expect(_cards(tester).any((card) => card.active), isFalse);

    // And all three come back together.
    position.jumpTo(before);
    await tester.pump();
    expect(_sky(tester).active, isTrue);
    expect(_blur(tester).enabled, isFalse);
    expect(_cards(tester).every((card) => card.active), isTrue);
  });

  testWidgets('the rain on the cards steps while the list is moving and '
      'holds once it has come to rest scrolled', (tester) async {
    final extent = HomeSheetExtent();
    await _pumpFull(tester, extent);

    final position = _listPosition(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(HomeContent)),
    );
    await gesture.moveBy(const Offset(0, -30));
    await gesture.moveBy(const Offset(0, -60));
    await tester.pump();

    // Scrolled, by the sky's own answer — and the water is still at most of
    // its strength here, under a finger that is still moving it.
    expect(HomeScrollFocus.isScrolled(position.pixels), isTrue);
    expect(position.pixels, lessThan(HomeScrollFocus.rampExtent));
    expect(_sky(tester).active, isFalse);
    expect(_cards(tester).every((card) => card.active), isTrue);

    // Let go. Nothing else on the page is animating now, and the water must
    // not be the one thing still asking for frames.
    await gesture.up();
    await tester.pump();
    await tester.pump();
    expect(position.isScrollingNotifier.value, isFalse);
    expect(HomeScrollFocus.isScrolled(position.pixels), isTrue);
    expect(_cards(tester).any((card) => card.active), isFalse);
  });

  testWidgets('a scrolled sheet draws a held picture of the sky and takes the '
      'sky itself off stage', (tester) async {
    final extent = HomeSheetExtent();
    await _pumpFull(tester, extent);
    expect(_skyOffstage(tester), isFalse);
    expect(_held(tester).image, isNull);

    // The first scrolled frame is still the sky itself under the blur — the
    // picture is taken of that frame, once it has been painted.
    final position = _listPosition(tester);
    position.jumpTo(40);
    await tester.pump();
    expect(_sky(tester).active, isFalse);
    expect(_skyOffstage(tester), isFalse);
    expect(_blur(tester).enabled, isTrue);
    expect(_held(tester).image, isNull);

    // From the next frame on it is the picture: the sky is not drawn, and
    // neither is a full-screen blur.
    await tester.pump();
    expect(_skyOffstage(tester), isTrue);
    expect(_blur(tester).enabled, isFalse);
    final first = _held(tester).image;
    expect(first, isNotNull);
    // A quarter of the sky's box each way, or half a pixel per logical pixel
    // where that is more: the test screen has a density of 3.
    final box = tester.getSize(find.byType(HomeSheet));
    expect(first!.width, (box.width * 0.75).ceil());
    expect(first.height, (box.height * 0.75).ceil());

    // A further step of the ramp is the same picture blurred again, not a
    // second photograph and not the sky back under a blur.
    position.jumpTo(HomeScrollFocus.rampExtent);
    await tester.pump();
    expect(_skyOffstage(tester), isTrue);
    expect(_blur(tester).enabled, isFalse);
    final second = _held(tester).image;
    expect(second, isNotNull);
    expect(second!.isCloneOf(first), isFalse);
    expect(second.width, first.width);

    // Back at the top the sky is on stage and playing in the very frame the
    // picture goes.
    position.jumpTo(0);
    await tester.pump();
    expect(_skyOffstage(tester), isFalse);
    expect(_held(tester).image, isNull);
    expect(_blur(tester).enabled, isFalse);
    expect(_sky(tester).active, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a change of weather while scrolled retakes the picture', (
    tester,
  ) async {
    final extent = HomeSheetExtent();
    final store = await _locatedStore();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_wrap(store, extent, scrollController: controller));
    await tester.pumpAndSettle();
    extent.value = HomeSheetExtent.max;
    await tester.pump();
    await tester.pump();
    controller.jumpTo(120);
    await tester.pump();
    await tester.pump();
    expect(_skyOffstage(tester), isTrue);
    final before = _held(tester).image;
    expect(before, isNotNull);

    // A new look. The picture is of the old one, so the sky itself goes
    // back under the blur — still held, it is still scrolled — while it
    // draws what it has become.
    await tester.pumpWidget(
      _wrap(
        store,
        extent,
        scrollController: controller,
        weatherMode: WeatherMode.cloudy,
      ),
    );
    expect(_sky(tester).mode, WeatherMode.cloudy);
    expect(_sky(tester).active, isFalse);
    expect(_skyOffstage(tester), isFalse);
    expect(_blur(tester).enabled, isTrue);
    expect(_held(tester).image, isNull);

    // Short of the time it is given to settle, nothing is taken.
    await tester.pump(const Duration(milliseconds: 900));
    expect(_skyOffstage(tester), isFalse);
    expect(_held(tester).image, isNull);

    // Then a new picture, and the sky leaves the stage again.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(_skyOffstage(tester), isTrue);
    expect(_blur(tester).enabled, isFalse);
    final after = _held(tester).image;
    expect(after, isNotNull);
    expect(after!.isCloneOf(before!), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a sky that finishes loading behind its own picture is put '
      'back and photographed again', (tester) async {
    final extent = HomeSheetExtent();
    await _pumpFull(tester, extent);
    // Loaded, the sky paints; until then it is one flat colour.
    bool loaded() => find
        .descendant(
          of: _skyFinder,
          matching: find.byType(CustomPaint),
          skipOffstage: false,
        )
        .evaluate()
        .isNotEmpty;
    expect(loaded(), isFalse);

    // Scrolled before the load has finished: the picture taken is of the
    // flat colour, and it is what the sheet now draws.
    _listPosition(tester).jumpTo(120);
    await tester.pump();
    await tester.pump();
    expect(_skyOffstage(tester), isTrue);
    final before = _held(tester).image;
    expect(before, isNotNull);

    // The load is real async. Off stage, nothing the sky paints can be seen
    // from outside it — but becoming a sky at all can.
    for (var i = 0; i < 100 && !loaded(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    }
    expect(loaded(), isTrue);
    await tester.pump();
    expect(_skyOffstage(tester), isFalse);
    expect(_blur(tester).enabled, isTrue);
    expect(_sky(tester).active, isFalse);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(_skyOffstage(tester), isTrue);
    final after = _held(tester).image;
    expect(after, isNotNull);
    expect(after!.isCloneOf(before!), isFalse);
  });

  testWidgets('a sheet that comes down while scrolled lets the picture go', (
    tester,
  ) async {
    final extent = HomeSheetExtent();
    await _pumpFull(tester, extent);
    _listPosition(tester).jumpTo(120);
    await tester.pump();
    await tester.pump();
    expect(_held(tester).image, isNotNull);

    // Below the reveal there is no sky on screen to stand in for.
    extent.value = 0.6;
    await tester.pump();
    expect(_held(tester).image, isNull);
    expect(_sky(tester).active, isFalse);
  });

  // Scrolling winds the cards' reveal back so they turn into plates of the
  // theme again. The header has no plate: handing it the same wound-back
  // reveal put the light theme's dark ink on a sky dimmed by half.
  testWidgets('a scrolled sheet leaves the header its reveal and tells it '
      'how dark the sky has gone', (tester) async {
    SkyLutCache.heroAmbient.value = _clearNoonHero;
    final extent = HomeSheetExtent();
    await _pumpFull(tester, extent, theme: AppTheme.light);
    final colors = AppTheme.light.colorScheme;
    // The sheet went from rest to full in one frame; the ink's hand-over to
    // the sky is eased over time, so give it that.
    await tester.pump(AppMotion.fast);
    await tester.pump(const Duration(milliseconds: 1));

    HomeSheetHeader header() =>
        tester.widget<HomeSheetHeader>(find.byType(HomeSheetHeader));
    RainOnCard wetHeader() => tester.widget<RainOnCard>(
      find.ancestor(
        of: find.byType(HomeSheetHeader),
        matching: find.byType(RainOnCard),
      ),
    );
    // The header's largest ink: the area name is not in this harness's
    // directory, so the temperature's dash stands in — any text in it does.
    Color ink() {
      final texts = tester.widgetList<Text>(
        find.descendant(
          of: find.byType(HomeSheetHeader),
          matching: find.byType(Text),
        ),
      );
      return texts.first.style!.color!;
    }

    expect(header().reveal, 1);
    expect(header().dim, 0);
    expect(header().sky, _clearNoonHero);
    expect(wetHeader().opacity, 1);
    expect(ink().toARGB32(), 0xFFFFFFFF);

    final position = _listPosition(tester);
    for (final offset in [18.0, 70.0, 120.0, 140.0, 400.0]) {
      if (offset > position.maxScrollExtent) continue;
      position.jumpTo(offset);
      await tester.pump();
      expect(header().reveal, 1, reason: 'at $offset');
      expect(header().dim, HomeScrollFocus.dim(offset), reason: 'at $offset');
      // The water on the header still fades with the scroll, as it did.
      expect(
        wetHeader().opacity,
        closeTo(1 - HomeScrollFocus.dial(offset), 1e-9),
        reason: 'at $offset',
      );
      // White on the sky as the sheet draws it there — not the theme's ink.
      expect(ink().toARGB32(), 0xFFFFFFFF, reason: 'at $offset');
      expect(ink(), isNot(colors.onSurface));
      final ground = heroBackdrop(_clearNoonHero, dim: header().dim);
      expect(
        (1.05) / (ground.computeLuminance() + 0.05),
        greaterThan(7.0),
        reason: 'at $offset',
      );
    }
    expect(header().dim, HomeScrollFocus.maxDim);
  });

  testWidgets('the hero scrim is one painted box over the sky, in step with '
      'the sky behind the header', (tester) async {
    SkyLutCache.heroAmbient.value = _fogMorningHero;
    final extent = HomeSheetExtent();
    await _pumpFull(tester, extent);

    final scrim = heroScrimAlpha(_fogMorningHero);
    expect(scrim, closeTo(0.19, 0.02));
    expect(_shade(tester).decoration, heroShade(scrim: scrim));
    // A gradient in a box. No mask, no layer of its own, no second blur.
    final inSheet = find.byType(HomeSheet);
    expect(
      find.descendant(of: inSheet, matching: find.byType(ShaderMask)),
      findsNothing,
    );
    // The sheet's own frost over the map is the only backdrop filter there
    // was before, and still is.
    expect(
      find
          .descendant(of: inSheet, matching: find.byType(BackdropFilter))
          .evaluate()
          .length,
      lessThanOrEqualTo(1),
    );
    expect(_blur(tester).enabled, isFalse);
    // It is drawn with the sky, under the one opacity that reveals both.
    Opacity reveal() => tester.widget<Opacity>(
      find.ancestor(of: _shadeFinder, matching: find.byType(Opacity)).first,
    );
    expect(reveal().opacity, 1);
    expect(
      find.ancestor(of: _skyFinder, matching: find.byType(Opacity)).first,
      findsOneWidget,
    );
    expect(
      tester.widget<Opacity>(
        find.ancestor(of: _skyFinder, matching: find.byType(Opacity)).first,
      ),
      same(reveal()),
    );

    // A darker sky: night needs none, and nothing is painted.
    SkyLutCache.heroAmbient.value = _clearNightHero;
    await tester.pump();
    expect(_shade(tester).decoration, const BoxDecoration());

    // A mid-tone one again, by its own share.
    SkyLutCache.heroAmbient.value = _sandNoonHero;
    await tester.pump();
    expect(
      _shade(tester).decoration,
      heroShade(scrim: heroScrimAlpha(_sandNoonHero)),
    );

    // Coming down, it fades with the sky it is over.
    extent.value = 0.95;
    await tester.pump();
    expect(reveal().opacity, closeTo(HomeChrome.weatherReveal(0.95), 1 / 64));
    extent.value = 0.6;
    await tester.pump();
    expect(reveal().opacity, 0);
  });

  testWidgets('scrolled, the shade is the larger of scrim and dim — and the '
      'held picture carries the same one', (tester) async {
    SkyLutCache.heroAmbient.value = _fogMorningHero;
    final scrim = heroScrimAlpha(_fogMorningHero);
    final extent = HomeSheetExtent();
    await _pumpFull(tester, extent);
    final position = _listPosition(tester);

    /// The held picture's colour at ([x], [y]) of its box, as shares.
    Future<Color> heldAt(double x, double y) async {
      final image = _held(tester).image!;
      final bytes = await tester.runAsync<ByteData?>(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      final at =
          ((y * (image.height - 1)).round() * image.width +
              (x * (image.width - 1)).round()) *
          4;
      return Color.fromARGB(
        bytes!.getUint8(at + 3),
        bytes.getUint8(at),
        bytes.getUint8(at + 1),
        bytes.getUint8(at + 2),
      );
    }

    // First step of the scroll: the dim (0.11) is still under the scrim
    // (0.19), so the header's band does not change at all and the rest of the
    // sky comes up to meet it.
    position.jumpTo(40);
    await tester.pump();
    var dim = HomeScrollFocus.dim(40);
    expect(dim, closeTo(0.1125, 1e-9));
    expect(dim, lessThan(scrim));
    expect(_held(tester).image, isNull);
    final live = heroShade(scrim: scrim, dim: dim);
    expect(_shade(tester).decoration, live);
    final gradient = live.gradient! as LinearGradient;
    expect(gradient.colors.first.a, closeTo(scrim, 1e-6));
    expect(gradient.colors.last.a, closeTo(dim, 1e-6));

    // The frame after, the picture stands in — with that shade in it, and
    // none painted over it a second time.
    await tester.pump();
    expect(_held(tester).image, isNotNull);
    expect(_shade(tester).decoration, const BoxDecoration());
    // The sky in this harness has not loaded: it is one flat colour, so the
    // picture is that colour under the shade and nothing else. In the
    // header's band it is darker than at the foot by exactly the two alphas.
    var top = await heldAt(0.5, 0.2);
    var foot = await heldAt(0.5, 0.85);
    expect(top.a, 1);
    expect(foot.a, 1);
    expect(foot.r, greaterThan(0.05), reason: 'a sky to measure against');
    for (final (a, b) in [(top.r, foot.r), (top.g, foot.g), (top.b, foot.b)]) {
      expect(a / b, closeTo((1 - scrim) / (1 - dim), 0.03));
    }

    // Further down the dim passes the scrim and the whole sky is one shade.
    position.jumpTo(HomeScrollFocus.rampExtent);
    await tester.pump();
    dim = HomeScrollFocus.dim(HomeScrollFocus.rampExtent);
    expect(dim, HomeScrollFocus.maxDim);
    expect(dim, greaterThan(scrim));
    expect(_shade(tester).decoration, const BoxDecoration());
    top = await heldAt(0.5, 0.2);
    foot = await heldAt(0.5, 0.85);
    expect(top.r / foot.r, closeTo(1, 0.03));
    // …the same as a sky with no scrim at all is dimmed to.
    expect(heroShade(scrim: scrim, dim: dim), heroShade(scrim: 0, dim: dim));

    // A sky that changes under the picture gets a picture with its own.
    final before = _held(tester).image;
    SkyLutCache.heroAmbient.value = _clearNightHero;
    await tester.pump();
    position.jumpTo(40);
    await tester.pump();
    final after = _held(tester).image;
    expect(after, isNotNull);
    expect(after!.isCloneOf(before!), isFalse);
    top = await heldAt(0.5, 0.2);
    foot = await heldAt(0.5, 0.85);
    expect(top.r / foot.r, closeTo(1, 0.03));

    // Back at the top the sky is live under its own scrim again.
    SkyLutCache.heroAmbient.value = _fogMorningHero;
    position.jumpTo(0);
    await tester.pump();
    expect(_held(tester).image, isNull);
    expect(_shade(tester).decoration, heroShade(scrim: scrim));
    expect(tester.takeException(), isNull);
  });

  testWidgets('an extent tick inside the reveal range rebuilds no dashboard '
      'content', (tester) async {
    // A sky that takes the hero scrim, in the theme whose ink opposes it: the
    // sheet with everything the header's legibility added switched on.
    void fog() {
      SkyLutCache.heroAmbient.value = _fogMorningHero;
      SkyLutCache.cardAmbient.value = const Color(0xFFB3B7AC);
      SkyLutCache.heroAmbientIsLight.value = false;
    }

    // The sky in this harness really loads, and bakes ambients of its own
    // when it does. Put the fog back after each wait for it, on a frame that
    // is not being counted.
    Future<void> settleLoads() async {
      await _settleLoads(tester);
      fog();
      await tester.pump();
      expect(_shade(tester).decoration, heroShade(scrim: _fogScrim));
    }

    fog();
    final extent = HomeSheetExtent();
    await tester.pumpWidget(
      _wrap(await _locatedStore(), extent, sized: true, theme: AppTheme.light),
    );
    await tester.pumpAndSettle();

    /// Widgets built by setting the extent to [to] and drawing a frame,
    /// counted by type — a first build as much as a rebuild.
    Future<Map<Type, int>> tick(double to) async {
      final rebuilt = <Type, int>{};
      debugOnRebuildDirtyWidget = (element, _) {
        rebuilt.update(
          element.widget.runtimeType,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      };
      try {
        extent.value = to;
        await tester.pump();
      } finally {
        debugOnRebuildDirtyWidget = null;
      }
      return rebuilt;
    }

    const dashboard = <Type>[
      HomeContent,
      HomeSheetHeader,
      HomeRainTrendSection,
      HomeForecastSection,
      HomeActiveEventsSection,
      RainOnCard,
      WeatherSkyBackground,
      // The sky's own stack — the blur, the held picture and the shade the
      // hero scrim is painted in — is built from these two and nothing else
      // is: it moves with the scroll and the sky, never with the extent.
      ImageFiltered,
      RawImage,
    ];
    double sheetHeight() => tester.getSize(find.byType(HomeSheet)).height;
    HomeContent content() =>
        tester.widget<HomeContent>(find.byType(HomeContent));

    // Below the reveal altogether: the sheet is only changing height. Every
    // card used to be rebuilt for that alone.
    await tick(0.6);
    await settleLoads();
    var height = sheetHeight();
    var rebuilt = await tick(0.61);
    expect(sheetHeight(), greaterThan(height));
    for (final type in dashboard) {
      expect(rebuilt[type], isNull, reason: '$type at 0.61');
    }

    // Inside it, and inside the range the top inset grows over. The sheet is
    // taller, the sky a shade more revealed, the list's padding a pixel
    // deeper — and none of that is a reason to visit a card.
    await tick(0.93);
    height = sheetHeight();
    final reveal = content().reveal;
    final factor = content().topInsetFactor!.value;
    rebuilt = await tick(0.9305);
    expect(sheetHeight(), greaterThan(height));
    expect(content().topInsetFactor!.value, greaterThan(factor));
    expect(content().reveal, reveal);
    for (final type in dashboard) {
      expect(rebuilt[type], isNull, reason: '$type at 0.9305');
    }
    // The list's own shell is what took the new padding.
    expect(rebuilt[ListView], 1, reason: '$rebuilt');

    // Expanded, where the hero block's floor follows the sheet's height —
    // and where the hero's own cards have only just been mounted.
    await tick(0.99);
    await settleLoads();
    expect(find.byType(HomeRainTrendSection), findsOneWidget);
    for (final e in [0.9905, 0.991, 0.9915]) {
      height = sheetHeight();
      rebuilt = await tick(e);
      expect(content().expanded, isTrue);
      expect(sheetHeight(), greaterThan(height));
      for (final type in dashboard) {
        expect(rebuilt[type], isNull, reason: '$type at $e');
      }
    }

    // The counter does see the dashboard when there is a reason: a tick far
    // enough to move the reveal a step rebuilds it, once.
    rebuilt = await tick(0.95);
    expect(content().reveal, isNot(reveal));
    expect(rebuilt[HomeContent], 1);
    expect(rebuilt[HomeSheetHeader], 1);
    // And still not the sky, which takes its opacity at a leaf of its own —
    // nor the scrim over it, which rides that same opacity.
    expect(rebuilt[WeatherSkyBackground], isNull);
    expect(rebuilt[RawImage], isNull);
    expect(_shade(tester).decoration, heroShade(scrim: _fogScrim));
  });

  testWidgets(
    'repeatedly dragging the sheet open through the reveal window keeps the '
    'hero forecast card at its compact resting height',
    (tester) async {
      final extent = HomeSheetExtent();
      const point = WeatherForecastPoint(
        time: '14:00',
        temperature: 26,
        apparentTemp: 25,
        humidity: 97,
        weather: 'Cloudy',
        weatherCode: 102,
        pop: 20,
        wind: ForecastWind(direction: 'SE', speed: 2, beaufort: 2),
      );
      await tester.pumpWidget(
        _wrap(
          await _locatedStore(),
          extent,
          sized: true,
          dryHour: true,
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

      // Simulate repeated full & partial drags across the 0.85 reveal threshold
      // and the 0.98 expanded threshold.
      for (final sequence in const [
        [0.6, 0.88, 0.94, 0.97, 1.0],
        [0.92, 0.96, 1.0],
        [0.45, 0.90, 0.95, 1.0],
      ]) {
        for (final value in sequence) {
          extent.value = value;
          await tester.pump();
        }
        await tester.pump();
        final section = tester.widget<HomeForecastSection>(
          find.byType(HomeForecastSection),
        );
        expect(section.expansion, 0, reason: 'after sequence $sequence');
        expect(
          find.descendant(
            of: find.byType(HomeForecastSection),
            matching: find.text('Feels like 25°'),
          ),
          findsNothing,
        );
      }
    },
  );

  // End-to-end with a real `DraggableScrollableSheet(snap: true)` wired the
  // same way `HomePage` wires it: repeated flings and drags between rest and
  // full must always settle at the exact same compact forecast card height.
  testWidgets(
    'real DraggableScrollableSheet repeated expand/collapse settles at the '
    'compact forecast card height every time',
    (tester) async {
      tester.view.physicalSize = const Size(1179, 2556); // 393 × 852 at 3×
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final extent = HomeSheetExtent();
      final store = await _locatedStore();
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
        temperature: 26,
        apparentTemp: 25,
        humidity: 97,
        weather: 'Cloudy',
        weatherCode: 102,
        pop: 20,
        wind: ForecastWind(direction: 'SE', speed: 2, beaufort: 2),
      );
      final events = _FakeEventRepository();

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: MultiProvider(
            providers: [
              ChangeNotifierProvider<RegionStore>.value(value: store),
              ChangeNotifierProvider<HomeSheetExtent>.value(value: extent),
              Provider<TownDirectory>.value(value: directory),
              Provider<EventRepository>.value(value: events),
              ChangeNotifierProvider<HomeWeatherController>(
                create: (_) => HomeWeatherController(
                  const _FakeWeatherRepository(
                    forecastValue: WeatherForecast(
                      updateTime: 0,
                      forecast: [point, point, point],
                    ),
                  ),
                  _FakeHourTrendRepository(dry: true),
                  store,
                  directory,
                ),
              ),
              ChangeNotifierProvider<HomeActiveEventsController>(
                create: (_) => HomeActiveEventsController(events, store),
              ),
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
            child: Scaffold(
              body: NotificationListener<DraggableScrollableNotification>(
                onNotification: (n) {
                  extent.value = n.extent;
                  return false;
                },
                child: DraggableScrollableSheet(
                  snap: true,
                  initialChildSize: HomeSheet.restExtent,
                  minChildSize: HomeSheet.restExtent,
                  maxChildSize: HomeSheet.maxExtent,
                  builder: (context, scrollController) => HomeSheet(
                    scrollController: scrollController,
                    extent: extent,
                    weatherMode: WeatherMode.rain,
                    skyTimeMode: SkyTimeMode.night,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      double? expectedHeight;
      for (var round = 0; round < 3; round++) {
        // Fling upward from rest so `snap: true` finishes the trip to 1.0.
        await tester.fling(
          find.byType(HomeContent),
          const Offset(0, -180),
          1400,
        );
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }

        expect(extent.value, closeTo(HomeSheetExtent.max, 1e-3));
        expect(_listPosition(tester).pixels, 0);
        final section = tester.widget<HomeForecastSection>(
          find.byType(HomeForecastSection),
        );
        expect(section.expansion, 0, reason: 'round $round expansion');
        expect(
          find.descendant(
            of: find.byType(HomeForecastSection),
            matching: find.text('Feels like 25°'),
          ),
          findsNothing,
          reason: 'round $round detail band',
        );
        final height = tester.getSize(find.byType(HomeForecastSection)).height;
        expectedHeight ??= height;
        expect(height, closeTo(expectedHeight, 0.5), reason: 'round $round');

        // Fling back down to rest for the next cycle.
        await tester.fling(
          find.byType(HomeContent),
          const Offset(0, 220),
          1400,
        );
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(extent.value, closeTo(HomeSheetExtent.rest, 1e-3));
      }
    },
  );
}

/// Gives the effects' shaders the real time they load on. Each one that
/// lands rebuilds the widget it belongs to, on whichever frame comes next —
/// which must not be a frame a test is counting rebuilds on.
Future<void> _settleLoads(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
  }
}

// The sky behind the header (`SkyLutCache.heroAmbient`) in three looks.
const _clearNoonHero = Color(0xFF3B5DA3); // L 0.11
const _clearNightHero = Color(0xFF181B39); // L 0.01
const _fogMorningHero = Color(0xFF6D7B8C); // L 0.19
const _sandNoonHero = Color(0xFF8E6736); // L 0.16

final double _fogScrim = heroScrimAlpha(_fogMorningHero);

void _forgetSky() {
  SkyLutCache.heroAmbient.value = null;
  SkyLutCache.cardAmbient.value = null;
  SkyLutCache.heroAmbientIsLight.value = null;
}

WeatherSkyBackground _sky(WidgetTester tester) =>
    tester.widget<WeatherSkyBackground>(_skyFinder);

/// The box the sheet paints its shade in: the last thing in the backdrop's
/// stack, above the sky and the held picture.
Finder get _shadeFinder =>
    find.descendant(of: _backdrop, matching: find.byType(DecoratedBox)).last;

DecoratedBox _shade(WidgetTester tester) =>
    tester.widget<DecoratedBox>(_shadeFinder);

/// Off stage is where the sky is while a picture stands in for it, so every
/// lookup has to be willing to find it there.
final Finder _skyFinder = find.byType(
  WeatherSkyBackground,
  skipOffstage: false,
);

/// The stack the backdrop is drawn from: the sky under its blur, the held
/// picture, the dim.
Finder get _backdrop =>
    find.ancestor(of: _skyFinder, matching: find.byType(Stack)).first;

bool _skyOffstage(WidgetTester tester) => tester
    .widget<Offstage>(
      find.ancestor(of: _skyFinder, matching: find.byType(Offstage)).first,
    )
    .offstage;

ImageFiltered _blur(WidgetTester tester) => tester.widget<ImageFiltered>(
  find.ancestor(of: _skyFinder, matching: find.byType(ImageFiltered)).first,
);

RawImage _held(WidgetTester tester) => tester.widget<RawImage>(
  find.descendant(of: _backdrop, matching: find.byType(RawImage)),
);

/// Every rain effect on the dashboard: the header's and the hero card's.
Iterable<RainOnCard> _cards(WidgetTester tester) =>
    tester.widgetList<RainOnCard>(find.byType(RainOnCard, skipOffstage: false));

ScrollPosition _listPosition(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(HomeContent),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;
