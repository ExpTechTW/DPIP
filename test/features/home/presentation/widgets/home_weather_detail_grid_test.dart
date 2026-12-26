import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/widgets/home_weather_detail_grid.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_readings.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/observation/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/features/weather/domain/observation/weather_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/camera/map_station_handoff.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:weather_sky/weather_sky.dart';

class _FakeWeatherRepository implements MeteorWeatherRepository {
  _FakeWeatherRepository({
    this.realtimeData,
    this.forecastData,
    this.trendData,
  });

  final WeatherRealtime? realtimeData;
  final WeatherForecast? forecastData;
  final WeatherTrend? trendData;

  @override
  Future<Result<WeatherRealtime?>> realtime(double lat, double lng) async =>
      Ok(realtimeData);

  @override
  Future<Result<WeatherForecast>> forecast(String code) async =>
      Ok(forecastData ?? const WeatherForecast(updateTime: 0, forecast: []));

  @override
  Future<Result<WeatherTrend>> trend(String id, {String range = '24h'}) async {
    final data = trendData;
    if (data == null) throw UnimplementedError();
    return Ok(data);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeHourTrendRepository implements RainHourTrendRepository {
  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async =>
      Ok(RainHourTrend.dry(startUtc: DateTime.utc(2026, 8, 11)));
}

TownDirectory _directory() => const TownDirectory({
  '100': Town(
    code: '100',
    city: '臺北',
    town: '信義',
    lat: 25.033,
    lng: 121.565,
    cityLevel: '市',
    townLevel: '區',
  ),
});

RegionStore _locatedStore() {
  final store = RegionStore(SettingsStore.inMemory());
  store
    ..setCurrentCode('100')
    ..select(1);
  return store;
}

const _richRealtime = WeatherRealtime(
  id: '466920',
  station: WeatherRealtimeStation(
    name: '臺北',
    latitude: 25.0377,
    longitude: 121.5149,
    altitude: 6.3,
    distance: 1.8,
  ),
  time: 1700000000,
  data: WeatherRealtimeData(
    weather: '多雲',
    weatherCode: 200,
    temperature: 27.8,
    humidity: 63,
    rain: 1.5,
    wind: WeatherWind(direction: '東南', speed: 3.4, beaufort: 3),
    gust: WeatherWind(speed: 6.8, beaufort: 4),
    visibility: 15.0,
    pressure: 1012.4,
    sunshine: 5.6,
  ),
);

WeatherForecast _richForecast() => WeatherForecast(
  updateTime: 1700000000000,
  forecast: [
    for (var i = 0; i < 24; i++)
      WeatherForecastPoint(
        time: '${i.toString().padLeft(2, '0')}:00',
        temperature: 22.0 + (i % 8),
        apparentTemp: 24.0 + (i % 8),
        humidity: 60 + (i % 25),
        weather: i % 3 == 0 ? '陣雨' : '多雲',
        weatherCode: i % 3 == 0 ? 400 : 200,
        pop: i == 15 ? 80 : (i % 4) * 15,
        wind: ForecastWind(
          direction: 'SE',
          speed: 2.5 + (i == 15 ? 4.0 : 0.0),
          beaufort: i == 15 ? 4 : 2,
        ),
      ),
  ],
);

Widget _wrap({
  required RegionStore store,
  required MeteorWeatherRepository repo,
  MapStationHandoff? handoff,
  double textScale = 1.0,
  VoidCallback? onMapRoute,
}) {
  final dir = _directory();
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (context, state) => Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: HomeWeatherDetailGrid(
              reveal: 1,
              sky: const Color(0xFF1A3A64),
              weatherMode: WeatherMode.cloudy,
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/map',
        name: AppRoutes.map,
        builder: (context, state) {
          onMapRoute?.call();
          return const Scaffold(body: Text('MAP'));
        },
      ),
    ],
  );
  return MultiProvider(
    providers: [
      Provider<TownDirectory>.value(value: dir),
      ChangeNotifierProvider<RegionStore>.value(value: store),
      ChangeNotifierProvider<HomeWeatherController>(
        create: (_) =>
            HomeWeatherController(repo, _FakeHourTrendRepository(), store, dir),
      ),
      if (handoff != null)
        ChangeNotifierProvider<MapStationHandoff>.value(value: handoff),
    ],
    child: MaterialApp.router(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
    ),
  );
}

void main() {
  group('HomeWeatherReadings.dewPointCelsius', () {
    test('returns accurate Magnus dew point and guards invalid inputs', () {
      expect(HomeWeatherReadings.dewPointCelsius(null, 60), isNull);
      expect(HomeWeatherReadings.dewPointCelsius(25, null), isNull);
      expect(HomeWeatherReadings.dewPointCelsius(25, 0), isNull);

      // At 100% RH, dew point equals dry-bulb temperature.
      expect(
        HomeWeatherReadings.dewPointCelsius(20.0, 100),
        closeTo(20.0, 0.01),
      );
      // 27.8°C at 63% RH → ~20.1°C.
      expect(
        HomeWeatherReadings.dewPointCelsius(27.8, 63),
        closeTo(20.11, 0.05),
      );
    });
  });

  group('HomeWeatherReadings.parseWindBearingDegrees', () {
    test('parses English, Chinese, and numeric wind directions', () {
      expect(HomeWeatherReadings.parseWindBearingDegrees(null), isNull);
      expect(HomeWeatherReadings.parseWindBearingDegrees('—'), isNull);
      expect(HomeWeatherReadings.parseWindBearingDegrees('N'), 0);
      expect(HomeWeatherReadings.parseWindBearingDegrees('ne'), 45);
      expect(HomeWeatherReadings.parseWindBearingDegrees('SSW'), 202.5);
      expect(HomeWeatherReadings.parseWindBearingDegrees('東南'), 135);
      expect(HomeWeatherReadings.parseWindBearingDegrees('偏東風'), 90);
      expect(HomeWeatherReadings.parseWindBearingDegrees('南南西'), 202.5);
      expect(HomeWeatherReadings.parseWindBearingDegrees('东北'), 45);
      expect(HomeWeatherReadings.parseWindBearingDegrees('270°'), 270);
      expect(HomeWeatherReadings.parseWindBearingDegrees('-90'), 270);
    });
  });

  group('ISA pressure & CWA sentinel helpers', () {
    test('computes altitude-adjusted ISA reference pressure', () {
      expect(
        HomeWeatherReadings.standardPressureHpa(0),
        closeTo(1013.25, 0.05),
      );
      // Alishan (~2413 m) ≈ 755.3 hPa; Yushan (~3845 m) ≈ 628.8 hPa.
      expect(
        HomeWeatherReadings.standardPressureHpa(2413.4),
        closeTo(755.3, 0.5),
      );
      expect(
        HomeWeatherReadings.standardPressureHpa(3844.8),
        closeTo(628.8, 0.5),
      );
    });

    test('filters CWA missing and faulty sensor sentinels', () {
      expect(HomeWeatherReadings.cleanSensorText(null), isNull);
      expect(HomeWeatherReadings.cleanSensorText(''), isNull);
      expect(HomeWeatherReadings.cleanSensorText('-'), isNull);
      expect(HomeWeatherReadings.cleanSensorText('無觀測'), isNull);
      expect(HomeWeatherReadings.cleanSensorText('儀器故障'), isNull);
      expect(HomeWeatherReadings.cleanSensorText('>30'), '>30');
      expect(HomeWeatherReadings.cleanSensorText('南南東'), '南南東');
    });
  });

  testWidgets(
    'falls back to 24h station trend pressure & 3h tendency on automatic stations',
    (tester) async {
      final store = _locatedStore();
      // Mirrors real CWA C0O990 (媽廟) payload: realtime omits pressure (-99)
      // and sets visibilityText="無觀測", while trend/C0O990 carries real pressure.
      const autoRealtime = WeatherRealtime(
        id: 'C0O990',
        station: WeatherRealtimeStation(
          name: '媽廟',
          latitude: 22.9918,
          longitude: 120.2935,
          altitude: 18,
          distance: 2.45,
        ),
        time: 1797163200,
        data: WeatherRealtimeData(
          weather: '晴',
          weatherCode: 100,
          temperature: 25.5,
          humidity: 77,
          rain: 0,
          wind: WeatherWind(direction: '南南東', speed: 1.4, beaufort: 1),
          gust: WeatherWind(),
          visibilityText: '無觀測',
        ),
      );
      const stationTrend = WeatherTrend(
        id: 'C0O990',
        range: '24h',
        times: [1797152400, 1797156000, 1797159600, 1797163200],
        temperature: [29.3, 27.8, 27.6, 25.5],
        humidity: [57, 63, 66, 77],
        pressure: [1010.8, 1011.0, 1012.2, 1012.3],
        windSpeed: [3.1, 1.8, 0.7, 1.4],
        windDirection: [192, 186, 215, 151],
      );

      await tester.pumpWidget(
        _wrap(
          store: store,
          repo: _FakeWeatherRepository(
            realtimeData: autoRealtime,
            trendData: stationTrend,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1012.3'), findsOneWidget);
      expect(find.text('Δ 3h'), findsOneWidget);
      expect(find.text('+1.5 hPa'), findsOneWidget);
      expect(find.text('1011–1012'), findsOneWidget);
      // CWA sentinel "無觀測" must be filtered out rather than rendered verbatim.
      expect(find.text('無觀測'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('renders full sensor, forecast, astro, tide, and station cards', (
    tester,
  ) async {
    final store = _locatedStore();
    final handoff = MapStationHandoff();
    var mapOpened = false;

    await tester.pumpWidget(
      _wrap(
        store: store,
        repo: _FakeWeatherRepository(
          realtimeData: _richRealtime,
          forecastData: _richForecast(),
        ),
        handoff: handoff,
        onMapRoute: () => mapOpened = true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3.4'), findsOneWidget);
    expect(find.text('6.8 m/s'), findsOneWidget);
    expect(find.text('63%'), findsOneWidget);
    expect(find.text('20.1°C'), findsOneWidget);
    expect(find.text('1.5 mm'), findsOneWidget);
    expect(find.text('1012.4'), findsOneWidget);
    expect(find.text('15.0 km'), findsOneWidget);
    expect(find.text('5.6 h'), findsOneWidget);
    expect(find.text('466920'), findsOneWidget);
    expect(find.text('臺北'), findsOneWidget);
    expect(find.text('Sun'), findsOneWidget);
    expect(find.text('Moon'), findsOneWidget);
    expect(find.text('Tide'), findsOneWidget);

    final viewOnMap = find.text('View on map');
    await tester.ensureVisible(viewOnMap);
    await tester.tap(viewOnMap);
    await tester.pumpAndSettle();

    expect(mapOpened, isTrue);
    final pending = handoff.takePending();
    expect(pending?.stationId, '466920');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'falls back to dashes cleanly when sensors and forecast are null',
    (tester) async {
      final store = _locatedStore();
      await tester.pumpWidget(
        _wrap(
          store: store,
          repo: _FakeWeatherRepository(
            realtimeData: const WeatherRealtime(
              id: 'C0X160',
              station: WeatherRealtimeStation(
                name: '空測站',
                latitude: 25.03,
                longitude: 121.56,
                altitude: 12,
                distance: 0.9,
              ),
              time: 1789398000,
              data: WeatherRealtimeData(
                weather: '晴',
                weatherCode: 100,
                wind: WeatherWind(),
                gust: WeatherWind(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('—'), findsWidgets);
      expect(find.text('C0X160'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final scale in const [1.45, 2.0]) {
    testWidgets('fits a narrow 320px phone without overflow at scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = _locatedStore();
      await tester.pumpWidget(
        _wrap(
          store: store,
          repo: _FakeWeatherRepository(
            realtimeData: _richRealtime,
            forecastData: _richForecast(),
          ),
          textScale: scale,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
