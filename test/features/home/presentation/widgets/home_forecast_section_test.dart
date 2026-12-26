/// The forecast card is the only 24-hour readout on Home. A township with no
/// hours must not offer a retry, a failed fetch must, and pulling the sheet
/// up is what reveals the feels-like band — a collapsed card that already
/// shows it, or an expanded one that hides it, lies about the hour.
///
/// It is also rebuilt on every tick of a sheet drag, and its 24 hour chips
/// were what made those frames long: the strip may build chips when its ink
/// takes a step or the selection moves, and never because the card grew or
/// the plate under it changed colour.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/clock.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/server_clock.dart';
import 'package:dpip/core/realtime/server_time_source.dart';
import 'package:dpip/core/settings/display_settings.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/widgets/forecast/forecast_hour_strip.dart';
import 'package:dpip/features/home/presentation/widgets/home_forecast_section.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/observation/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/features/weather/domain/observation/weather_snapshot.dart';
import 'package:dpip/features/weather/domain/observation/weather_station.dart';
import 'package:dpip/features/weather/domain/observation/weather_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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

WeatherForecastPoint _point(String time, double temperature, {int pop = 30}) =>
    WeatherForecastPoint(
      time: time,
      temperature: temperature,
      apparentTemp: temperature + 1,
      humidity: 61,
      weather: '多雲',
      weatherCode: 200,
      pop: pop,
      wind: const ForecastWind(direction: 'NE', speed: 3, beaufort: 2),
    );

/// The air temperature [_day] gives [hour], which its feels-like is one above.
double _dayTemperature(int hour) => hour < 3 ? 7.0 + hour : 10.0 + hour;

/// A full day of hours, `00:00` to `23:00`, every temperature its own.
///
/// The labels are of mixed lengths on purpose, and the first hours carry the
/// short ones: one-digit temperatures and a one-digit rain chance to begin
/// with, two digits after, and a three-digit `100%` far along the strip. A
/// strip that sized itself from its first chip would be too short for the
/// rest once the text is large enough for the longer labels to wrap.
WeatherForecast _day() => WeatherForecast(
  updateTime: 1,
  forecast: [
    for (var hour = 0; hour < 24; hour++)
      _point(
        '${hour.toString().padLeft(2, '0')}:00',
        _dayTemperature(hour),
        pop: switch (hour) {
          < 3 => 0,
          20 => 100,
          _ => 30,
        },
      ),
  ],
);

/// A sky bright enough to take dark ink, so that in dark theme all three of
/// the card's inks travel as the reveal rises.
const Color _brightSky = Color(0xFFCFE4F7);

final ThemeData _lightTheme = ThemeData();
final ThemeData _darkTheme = ThemeData(brightness: Brightness.dark);

class _Weather implements MeteorWeatherRepository {
  _Weather(this.forecastResult);

  Result<WeatherForecast> forecastResult;
  Completer<void>? delay;

  @override
  Future<Result<WeatherRealtime?>> realtime(
    double latitude,
    double longitude,
  ) async => const Ok(null);

  @override
  Future<Result<WeatherForecast>> forecast(String code) async {
    if (delay != null) await delay!.future;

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
  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async =>
      Ok(RainHourTrend(startSecond: 0, mm: List<double>.filled(60, 0)));
}

Future<HomeWeatherController> _pump(
  WidgetTester tester, {
  required RegionStore regions,
  required _Weather weather,
  double expansion = 1,
}) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = HomeWeatherController(
    weather,
    _Trend(),
    regions,
    _towns(),
  );
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<HomeWeatherController>.value(value: controller),
      ],
      child: MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: HomeForecastSection(expansion: expansion)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

/// The card as the sheet's list holds it: as wide as the screen and as tall
/// as it wants to be.
Widget _card(
  HomeWeatherController controller, {
  double reveal = 0,
  double expansion = 1,
  Color? sky,
  Locale? locale,
  bool dark = false,
  double textScale = 1,
}) => MultiProvider(
  providers: [
    ChangeNotifierProvider<HomeWeatherController>.value(value: controller),
  ],
  child: MaterialApp(
    locale: locale,
    theme: dark ? _darkTheme : _lightTheme,
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Scaffold(
      body: SingleChildScrollView(
        child: HomeForecastSection(
          reveal: reveal,
          expansion: expansion,
          sky: sky,
        ),
      ),
    ),
  ),
);

/// A controller loading [_day], on a phone-width screen. The caller pumps
/// the card.
HomeWeatherController _dayController(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final regions = RegionStore(SettingsStore.inMemory())
    ..addSaved(_code)
    ..select(2);
  final controller = HomeWeatherController(
    _Weather(Ok(_day())),
    _Trend(),
    regions,
    _towns(),
  );
  addTearDown(controller.dispose);
  return controller;
}

/// The strip: the one list in the card.
final Finder _strip = find.byType(ListView);

/// Every tappable chip the strip has built — the ones it keeps ready just
/// past its edges too, which a finder leaves out unless told otherwise.
final Finder _chips = find.descendant(
  of: _strip,
  matching: find.byType(InkWell, skipOffstage: false),
  skipOffstage: false,
);

/// A chip's label. Scoped to the strip because the strip also lays out two
/// chip faces it never paints, to measure its height from, and they carry
/// real labels.
Finder _chipLabel(String label) =>
    find.descendant(of: _strip, matching: find.text(label));

ScrollPosition _stripPosition(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: _strip, matching: find.byType(Scrollable)),
    )
    .position;

AppLocalizations _l10n(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(HomeForecastSection)));

void main() {
  // The chips' day and night glyphs come from the sun's times, which the card
  // re-reads each minute. Held still, so that a minute turning over on the
  // wall clock in the middle of a sweep is not counted as a chip build.
  setUp(() {
    AppTime.install(
      ServerClock(const _Noon(), const _Elapsed(), const _Source()),
    );
  });

  testWidgets(
    'large localized retry fits with a retained or expired forecast',
    (tester) async {
      // HomeContent insets a 320-wide screen by 16 on each side. The app
      // multiplier composes with the platform text scale.
      tester.view.physicalSize = const Size(288, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final regions = RegionStore(SettingsStore.inMemory())
        ..addSaved(_code)
        ..select(2);
      addTearDown(regions.dispose);
      final weather = _Weather(Ok(_day()));
      var elapsed = Duration.zero;
      final controller = HomeWeatherController(
        weather,
        _Trend(),
        regions,
        _towns(),
        elapsed: () => elapsed,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _card(controller, locale: const Locale('fil'), textScale: 2.9),
      );
      await tester.pump();
      final strings = _l10n(tester);
      expect(strings.localeName, 'fil');
      weather.forecastResult = const Err(TimeoutFailure('offline'));
      for (final expired in [false, true]) {
        if (expired) elapsed = const Duration(minutes: 5);
        await controller.refresh();
        await tester.pump();
        expect(controller.forecast == null, expired);
        final retry = find.text(strings.commonRetry);
        await tester.ensureVisible(retry);
        await tester.pump();
        expect(retry.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      weather.forecastResult = Ok(_day());
      await tester.tap(find.text(strings.commonRetry));
      await tester.pump();
      await tester.pump();
      expect(find.text(strings.commonRetry), findsNothing);
      expect(controller.forecast, isNotNull);
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      'warm pending, update and retry keep the forecast visible (dark=$dark)',
      (tester) async {
        final regions = RegionStore(SettingsStore.inMemory())
          ..addSaved(_code)
          ..select(2);
        addTearDown(regions.dispose);
        final weather = _Weather(
          Ok(WeatherForecast(updateTime: 1, forecast: [_point('14:00', 28)])),
        );
        final controller = HomeWeatherController(
          weather,
          _Trend(),
          regions,
          _towns(),
        );
        addTearDown(controller.dispose);
        await tester.pumpWidget(_card(controller, dark: dark));
        await tester.pump();
        final l10n = AppLocalizations.of(
          tester.element(find.byType(HomeForecastSection)),
        );
        expect(find.text(l10n.homeForecastTitle), findsOneWidget);
        weather.delay = Completer<void>();
        weather.forecastResult = Ok(
          WeatherForecast(updateTime: 2, forecast: [_point('15:00', 31)]),
        );

        final pending = controller.refresh();
        regions.select(0);
        regions.select(2);
        await tester.pump();
        expect(find.text(l10n.homeForecastTitle), findsOneWidget);
        expect(_chipLabel('28°').hitTestable(), findsOneWidget);
        weather.delay!.complete();
        await pending;
        // The refresh belonged to the previous selection. Flush the joined
        // listener and paint its scheduled frame on the current selection.
        await tester.pump();
        expect(controller.forecast?.updateTime, 2);
        await tester.pump();
        expect(_chipLabel('31°').hitTestable(), findsOneWidget);
        expect(find.textContaining('28°'), findsNothing);
        weather.forecastResult = const Err(TimeoutFailure('offline'));
        await controller.refresh();
        await tester.pump();
        expect(_chipLabel('31°').hitTestable(), findsOneWidget);
        expect(find.text(l10n.commonRetry), findsOneWidget);
        weather.forecastResult = Ok(_day().copyWith(updateTime: 3));
        await tester.tap(find.text(l10n.commonRetry));
        await tester.pump();
        await tester.pump();
        expect(find.text(l10n.commonRetry), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('nationwide asks for a township', (tester) async {
    final regions = RegionStore(SettingsStore.inMemory())..select(0);
    await _pump(
      tester,
      regions: regions,
      weather: _Weather(const Err(NetworkFailure('x'))),
    );
    final l10n = AppLocalizations.of(
      tester.element(find.byType(HomeForecastSection)),
    );
    expect(find.text(l10n.homeForecastUnavailable), findsOneWidget);
  });

  testWidgets('an empty series has no retry; a failure does', (tester) async {
    final regions = RegionStore(SettingsStore.inMemory())
      ..addSaved(_code)
      ..select(2);
    final weather = _Weather(
      Ok(WeatherForecast(updateTime: 1, forecast: const [])),
    );
    final controller = await _pump(tester, regions: regions, weather: weather);
    final l10n = AppLocalizations.of(
      tester.element(find.byType(HomeForecastSection)),
    );
    expect(find.text(l10n.homeForecastEmpty), findsOneWidget);
    expect(find.text(l10n.commonRetry), findsNothing);

    weather.forecastResult = const Err(NetworkFailure('down'));
    await controller.refresh();
    await tester.pumpAndSettle();
    expect(find.text(l10n.commonRetry), findsOneWidget);
    weather.forecastResult = Ok(
      WeatherForecast(updateTime: 2, forecast: [_point('14:00', 28)]),
    );
    await tester.tap(find.text(l10n.commonRetry));
    await tester.pumpAndSettle();
    expect(find.text(l10n.homeForecastTitle), findsOneWidget);
    controller.dispose();
  });

  testWidgets('the detail band opens only once the card is expanded', (
    tester,
  ) async {
    final regions = RegionStore(SettingsStore.inMemory())
      ..addSaved(_code)
      ..select(2);
    final weather = _Weather(
      Ok(
        WeatherForecast(
          updateTime: 1,
          forecast: [_point('14:00', 22), _point('15:00', 31)],
        ),
      ),
    );
    final controller = await _pump(
      tester,
      regions: regions,
      weather: weather,
      expansion: 0,
    );
    final l10n = AppLocalizations.of(
      tester.element(find.byType(HomeForecastSection)),
    );
    expect(find.text(l10n.homeForecastTitle), findsOneWidget);
    expect(find.text(l10n.homeForecastHighLow('31', '22')), findsOneWidget);
    // Collapsed, the curve has no axis yet — the title row carries the range.
    expect(find.text(l10n.homeForecastAxisTemp('31')), findsNothing);
    expect(find.text(l10n.homeForecastFeelsLike('23')), findsNothing);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<HomeWeatherController>.value(
            value: controller,
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: HomeForecastSection(expansion: 1)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(l10n.homeForecastFeelsLike('23')), findsOneWidget);
    // Open, the high and low move beside the curve, each with its unit.
    expect(find.text(l10n.homeForecastAxisTemp('31')), findsOneWidget);
    expect(find.text(l10n.homeForecastAxisTemp('22')), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(l10n.homeForecastAxisTemp('31'))).dy,
      lessThan(
        tester.getTopLeft(find.text(l10n.homeForecastAxisTemp('22'))).dy,
      ),
    );
    await tester.tap(_chipLabel('15h'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.homeForecastFeelsLike('32')), findsOneWidget);
    expect(find.textContaining('多雲'), findsWidgets);
    controller.dispose();
  });

  testWidgets('the ink steps across the reveal while the plate follows it', (
    tester,
  ) async {
    final controller = _dayController(tester);
    Widget at(double reveal) =>
        _card(controller, reveal: reveal, sky: _brightSky, dark: true);
    await tester.pumpWidget(at(0));
    await tester.pumpAndSettle();
    final l10n = _l10n(tester);
    Color? plate() =>
        (tester
                    .widget<DecoratedBox>(
                      find
                          .descendant(
                            of: find.byType(HomeForecastSection),
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration)
            .color;
    Color? ink() =>
        tester.widget<Text>(find.text(l10n.homeForecastTitle)).style?.color;

    // What a drag does: the reveal at a different value on every frame.
    const frames = 60;
    final inks = <Color?>{};
    var framesThatBuiltChips = 0;
    for (var frame = 0; frame <= frames; frame++) {
      final before = ForecastHourStrip.debugChipBuilds;
      await tester.pumpWidget(at(frame / frames));
      if (ForecastHourStrip.debugChipBuilds != before) {
        framesThatBuiltChips++;
      }
      inks.add(ink());
    }
    // The ink does travel — in dark theme, under a bright sky, it ends up
    // dark — but on a ladder, and chips are built only where it takes a step.
    expect(inks.length, greaterThan(1));
    expect(framesThatBuiltChips, greaterThan(0));
    expect(framesThatBuiltChips, lessThanOrEqualTo(8));
    expect(framesThatBuiltChips, inks.length - 1);

    // Two reveals on the same step: the plate has moved, the ink has not, and
    // not one chip was built for it.
    await tester.pumpWidget(at(0.26));
    final inkBefore = ink();
    final plateBefore = plate();
    final buildsBefore = ForecastHourStrip.debugChipBuilds;
    await tester.pumpWidget(at(0.30));
    expect(plate(), isNot(plateBefore));
    expect(ink(), inkBefore);
    expect(ForecastHourStrip.debugChipBuilds, buildsBefore);
  });

  testWidgets('growing the card builds no chip', (tester) async {
    final controller = _dayController(tester);
    Widget at(double expansion) => _card(
      controller,
      reveal: 0.5,
      expansion: expansion,
      sky: _brightSky,
      dark: true,
    );
    await tester.pumpWidget(at(0));
    await tester.pumpAndSettle();
    final collapsed = tester.getSize(find.byType(HomeForecastSection)).height;
    final before = ForecastHourStrip.debugChipBuilds;

    const frames = 30;
    for (var frame = 0; frame <= frames; frame++) {
      await tester.pumpWidget(at(frame / frames));
    }
    // The detail band opens on its own clock once the card is half grown.
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byType(HomeForecastSection)).height,
      greaterThan(collapsed),
    );
    expect(ForecastHourStrip.debugChipBuilds, before);
  });

  testWidgets('only the chips near the viewport are built', (tester) async {
    final controller = _dayController(tester);
    final before = ForecastHourStrip.debugChipBuilds;
    await tester.pumpWidget(_card(controller));
    await tester.pumpAndSettle();
    final built = ForecastHourStrip.debugChipBuilds - before;

    expect(controller.forecast?.forecast, hasLength(24));
    expect(built, greaterThan(0));
    expect(built, lessThan(24));
    // Each of them once: the fetch settling afterwards built none again.
    expect(_chips, findsNWidgets(built));
    // The first hour is there, and the last is not until it is scrolled to.
    final l10n = _l10n(tester);
    expect(_chipLabel(l10n.chartHourLabel(0)), findsOneWidget);
    expect(_chipLabel(l10n.chartHourLabel(23)), findsNothing);
    final position = _stripPosition(tester);
    while (position.pixels < position.maxScrollExtent) {
      position.jumpTo(
        math.min(position.pixels + 200, position.maxScrollExtent),
      );
      await tester.pump();
    }
    expect(_chipLabel(l10n.chartHourLabel(23)), findsOneWidget);
    expect(_chipLabel(l10n.chartHourLabel(0)), findsNothing);
  });

  testWidgets('the strip fits its chips at every text size', (tester) async {
    final controller = _dayController(tester);
    // Smallest first, 特大 last.
    final steps = [...TextScaleStep.values]
      ..sort((a, b) => a.factor.compareTo(b.factor));
    final heights = <double>[];
    for (final step in steps) {
      await tester.pumpWidget(_card(controller, textScale: step.factor));
      await tester.pumpAndSettle();
      final l10n = _l10n(tester);
      final position = _stripPosition(tester)..jumpTo(0);
      await tester.pump();
      final height = tester.getSize(_strip).height;
      heights.add(height);

      // Every chip of the day, the long labels far along the strip included:
      // a chip taller than the strip overflows it, and a shorter one would
      // leave its wash short of the strip's edge.
      while (true) {
        expect(tester.takeException(), isNull, reason: step.name);
        final chips = tester.renderObjectList<RenderBox>(_chips).toList();
        expect(chips, isNotEmpty);
        for (final chip in chips) {
          expect(chip.size.height, height, reason: step.name);
        }
        if (position.pixels >= position.maxScrollExtent) break;
        position.jumpTo(
          math.min(position.pixels + 200, position.maxScrollExtent),
        );
        await tester.pump();
      }
      expect(_chipLabel(l10n.chartHourLabel(23)), findsOneWidget);
    }
    // The strip is measured, not a constant: it grows with every step.
    for (var i = 1; i < heights.length; i++) {
      expect(heights[i], greaterThan(heights[i - 1]));
    }
  });

  testWidgets('a tap selects a chip and leaves the strip where it was', (
    tester,
  ) async {
    final controller = _dayController(tester);
    Widget at(double reveal) =>
        _card(controller, reveal: reveal, sky: _brightSky, dark: true);
    await tester.pumpWidget(at(0));
    await tester.pumpAndSettle();
    final l10n = _l10n(tester);
    String feelsLike(int hour) => l10n.homeForecastFeelsLike(
      (_dayTemperature(hour) + 1).round().toString(),
    );

    // The hours whose chip carries the selected wash.
    List<int> washed() => [
      for (var hour = 0; hour < 24; hour++)
        if (tester
            .widgetList<Material>(
              find.ancestor(
                of: _chipLabel(l10n.chartHourLabel(hour)),
                matching: find.descendant(
                  of: _strip,
                  matching: find.byType(Material),
                ),
              ),
            )
            .any((material) => material.color != Colors.transparent))
          hour,
    ];

    expect(find.text(feelsLike(0)), findsOneWidget);
    expect(washed(), [0]);

    await tester.tap(_chipLabel(l10n.chartHourLabel(3)));
    await tester.pumpAndSettle();
    expect(find.text(feelsLike(3)), findsOneWidget);
    expect(washed(), [3]);

    final position = _stripPosition(tester);
    expect(position.pixels, 0);
    await tester.drag(_strip, const Offset(-400, 0));
    await tester.pumpAndSettle();
    final scrolled = position.pixels;
    expect(scrolled, greaterThan(300));

    await tester.tap(_chipLabel(l10n.chartHourLabel(8)));
    await tester.pumpAndSettle();
    expect(find.text(feelsLike(8)), findsOneWidget);
    expect(washed(), [8]);
    expect(_stripPosition(tester), same(position));
    expect(position.pixels, scrolled);

    // The other thing that rebuilds the strip: its ink taking a step.
    final builds = ForecastHourStrip.debugChipBuilds;
    await tester.pumpWidget(at(0.5));
    await tester.pumpAndSettle();
    expect(ForecastHourStrip.debugChipBuilds, greaterThan(builds));
    expect(washed(), [8]);
    expect(_stripPosition(tester), same(position));
    expect(position.pixels, scrolled);
  });
}

/// Four in the morning UTC, which is noon in Taipei.
class _Noon implements Clock {
  const _Noon();

  @override
  DateTime now() => DateTime.utc(2026, 1, 15, 4);
}

class _Elapsed implements Elapsed {
  const _Elapsed();

  @override
  Duration get elapsed => Duration.zero;
}

class _Source implements ServerTimeSource {
  const _Source();

  @override
  Future<Result<int>> serverTimeMs() async =>
      const Err(UnexpectedFailure('unused'));
}
