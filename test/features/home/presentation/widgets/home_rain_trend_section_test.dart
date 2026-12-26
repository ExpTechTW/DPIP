/// The home rain card is the only place the next hour's minutes become a
/// sentence. A dry hour that still draws bars, or a failed fetch with no
/// retry, would either invent rain or leave the sheet stuck on a grey pane.
library;

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/widgets/home_rain_trend_section.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/observation/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _Weather implements MeteorWeatherRepository {
  @override
  Future<Result<WeatherRealtime?>> realtime(double lat, double lng) async =>
      const Ok(null);

  @override
  Future<Result<WeatherForecast>> forecast(String code) async =>
      Ok(WeatherForecast(updateTime: 0, forecast: const []));

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Trend implements RainHourTrendRepository {
  Result<RainHourTrend> next = const Err(NetworkFailure('down'));
  int calls = 0;

  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async {
    calls++;
    return next;
  }
}

RainHourTrend _series(double peak, {int wetUntil = 10}) {
  return RainHourTrend(
    startSecond: AppTime.utc.millisecondsSinceEpoch ~/ 1000,
    mm: [for (var i = 0; i < 60; i++) i < wetUntil ? peak : 0],
  );
}

Future<HomeWeatherController> _pump(
  WidgetTester tester, {
  required _Trend trends,
  RainHourTrend? trend,
  RainHourTrendSummary? summary,
  Size size = const Size(400, 900),
  Locale locale = const Locale('en'),
  double reveal = 0,
  double rain = 0,
  Color? sky,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final regions = RegionStore(SettingsStore.inMemory());
  const directory = TownDirectory({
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
  final controller = HomeWeatherController(
    _Weather(),
    trends,
    regions,
    directory,
  );
  addTearDown(controller.dispose);
  addTearDown(regions.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<RegionStore>.value(value: regions),
        ChangeNotifierProvider<HomeWeatherController>.value(value: controller),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: HomeRainTrendSection(
            trend: trend,
            summary: summary,
            reveal: reveal,
            rain: rain,
            sky: sky,
            weatherMode: WeatherMode.rain,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return controller;
}

void main() {
  for (final narrow in [false, true]) {
    testWidgets(
      'retained rain stays readable with a working retry (narrow=$narrow)',
      (tester) async {
        final l10n = await AppLocalizations.delegate.load(const Locale('en'));
        final trends = _Trend()..next = Ok(_series(2));
        if (narrow) {
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        }
        final c = await _pump(
          tester,
          trends: trends,
          size: narrow ? const Size(320, 760) : const Size(400, 900),
        );
        tester
            .element(find.byType(HomeRainTrendSection))
            .read<RegionStore>()
            .setCurrentCode('6300100');
        await tester.pump();
        await tester.pump();
        trends.next = const Err(TimeoutFailure('offline'));
        await c.refresh();
        await tester.pump();
        expect(
          find.text(l10n.homeRainTrendScattered).hitTestable(),
          findsOneWidget,
        );
        expect(
          find.text(l10n.homeRainTrendTitle).hitTestable(),
          findsOneWidget,
        );
        expect(
          find
              .textContaining(l10n.homeRainTrendUpdated('').trim())
              .hitTestable(),
          findsOneWidget,
        );
        expect(find.text(l10n.commonRetry).hitTestable(), findsOneWidget);
        trends.next = Ok(_series(20, wetUntil: 60));
        await tester.tap(find.text(l10n.commonRetry));
        await tester.pump();
        await tester.pump();
        expect(
          find.text(l10n.homeRainTrendHeavySustained).hitTestable(),
          findsOneWidget,
        );
        expect(find.text(l10n.commonRetry), findsNothing);
        expect(trends.calls, 3);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('localized rain retry fits after a cache miss at large scale', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.9;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final trends = _Trend();
    await _pump(
      tester,
      trends: trends,
      locale: const Locale('fil'),
      size: const Size(288, 1800),
    );
    final context = tester.element(find.byType(HomeRainTrendSection));
    context.read<RegionStore>().setCurrentCode('6300100');
    await tester.pump();
    await tester.pump();
    final retry = find.text(AppLocalizations.of(context).commonRetry);
    expect(retry.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    trends.next = Ok(_series(8));
    await tester.tap(retry);
    await tester.pump();
    await tester.pump();
    expect(retry, findsNothing);
    expect(trends.calls, 2);
  });

  testWidgets('an exhausted rain window cannot replay the original warning', (
    tester,
  ) async {
    final strings = await AppLocalizations.delegate.load(const Locale('en'));
    final old = RainHourTrend(
      startSecond: AppTime.utc.millisecondsSinceEpoch ~/ 1000 - 3600,
      mm: [20, ...List<double>.filled(59, 0)],
    );
    await _pump(tester, trends: _Trend(), trend: old);
    expect(find.text(strings.homeRainTrendHeavyStopping(1)), findsNothing);
    expect(find.text(strings.homeRainTrendNoData), findsWidgets);
  });

  testWidgets('grades and a dry hour', (tester) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final trends = _Trend();

    await _pump(tester, trends: trends, trend: _series(0));
    expect(find.text(l10n.homeRainTrendTitle), findsNothing);

    await _pump(
      tester,
      trends: trends,
      trend: _series(2),
      reveal: 1,
      rain: 0.4,
      sky: const Color(0xFF88AADD),
    );
    expect(find.text(l10n.homeRainTrendScattered), findsOneWidget);

    await _pump(tester, trends: trends, trend: _series(8, wetUntil: 20));
    expect(find.text(l10n.homeRainTrendLightStopping(20)), findsOneWidget);

    await _pump(tester, trends: trends, trend: _series(20, wetUntil: 60));
    expect(find.text(l10n.homeRainTrendHeavySustained), findsOneWidget);
    expect(find.textContaining(':'), findsWidgets);
  });

  testWidgets('no fix is an empty pane; a failed township offers retry', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final trends = _Trend();
    await _pump(tester, trends: trends);
    expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
    expect(find.text(l10n.homeRainTrendNoData), findsOneWidget);
    final regions = tester
        .element(find.byType(HomeRainTrendSection))
        .read<RegionStore>();
    regions.setCurrentCode('6300100');
    await tester.pump();
    await tester.pump();
    expect(find.text(l10n.homeForecastEmpty), findsOneWidget);
    expect(trends.calls, 1);

    trends.next = Ok(_series(3));
    await tester.tap(find.text(l10n.commonRetry));
    await tester.pump();
    await tester.pump();
    expect(find.text(l10n.homeRainTrendScattered), findsOneWidget);
    expect(trends.calls, 2);
  });

  testWidgets('light rain that lasts, and heavy rain that stops', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final trends = _Trend();

    await _pump(tester, trends: trends, trend: _series(8, wetUntil: 60));
    expect(find.text(l10n.homeRainTrendLightSustained), findsOneWidget);

    await _pump(tester, trends: trends, trend: _series(20, wetUntil: 20));
    expect(find.text(l10n.homeRainTrendHeavyStopping(20)), findsOneWidget);
  });

  testWidgets('minutes before the forecast window are a narrow no-data band', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final trends = _Trend();
    // Keep clear of the whole-minute boundary when truncating to seconds.
    final start = AppTime.utc.add(const Duration(minutes: 2, seconds: 30));
    final trend = RainHourTrend(
      startSecond: start.millisecondsSinceEpoch ~/ 1000,
      mm: [for (var i = 0; i < 60; i++) i < 20 ? 8.0 : 0],
    );

    await _pump(tester, trends: trends, trend: trend, reveal: 1);
    expect(find.text(l10n.homeRainTrendNoData), findsWidgets);
    expect(find.byType(RotatedBox), findsWidgets);

    // Same series again: the chart state is kept, and the repaint conditions
    // after the data identity all have to be read.
    await _pump(tester, trends: trends, trend: trend, reveal: 1);
    // Two uncovered minutes precede the twenty wet minutes.
    expect(trend.elapsedMinutes, -2);
    expect(find.text(l10n.homeRainTrendLightStopping(22)), findsOneWidget);
  });
}
