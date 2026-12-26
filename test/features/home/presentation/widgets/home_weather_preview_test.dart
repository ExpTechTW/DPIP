@Tags(['preview'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dpip/app/theme/app_glass.dart';
import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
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
import 'package:dpip/core/settings/sky_time_mode.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/home/presentation/home_active_events_controller.dart';
import 'package:dpip/features/home/presentation/home_sheet_extent.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/widgets/home_content.dart';
import 'package:dpip/features/home/presentation/widgets/home_rain_trend_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_sheet.dart';
import 'package:dpip/features/home/presentation/widgets/home_sheet_header.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_lut_cache.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/observation/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Renders the real home sheet — [HomeSheet]: the sky, what the sheet lays
/// over it, and the dashboard — once per scene, at a real device size, so a
/// change to the sky, to the ink over it or to the card effects can be looked
/// at on the actual UI without a simulator. A scene is a weather and a theme,
/// and optionally a sheet paused short of full or a scrolled list.
///
/// `tool/dev/test.sh --run-skipped --tags preview
/// test/features/home/presentation/widgets/home_weather_preview_test.dart`
/// → `build/home_weather_preview/`, a PNG per scene and beside it a JSON of
/// where the header's text is and what ink it was given, for measuring
/// contrast off the picture.
///
/// What it is not: the test engine draws no glass refraction
/// (`ImageFilter.shader` is unsupported there), the weather text on the card
/// comes from one fixed fake observation whatever the sky shows, a still
/// says nothing about frame rate, and there is no map: where a sheet short
/// of full leaves the page showing, the theme's surface stands in for it.
class _FakeWeatherRepository implements MeteorWeatherRepository {
  @override
  Future<Result<WeatherRealtime?>> realtime(double lat, double lng) async =>
      const Ok(
        WeatherRealtime(
          id: '467410',
          station: WeatherRealtimeStation(
            name: _stationName,
            latitude: 23.0,
            longitude: 120.2,
            altitude: 40,
            distance: 1.2,
          ),
          time: 1786492800,
          data: WeatherRealtimeData(
            weather: '多雲',
            weatherCode: 200,
            temperature: 28.7,
            humidity: 89,
            rain: 0.0,
            wind: WeatherWind(),
            gust: WeatherWind(),
          ),
        ),
      );

  @override
  Future<Result<WeatherForecast>> forecast(String code) async =>
      Ok(WeatherForecast(updateTime: 0, forecast: const []));

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// The sample at 2026-08-12 00:00 UTC renders at 08:00 in Taipei.
const _stationName = '臺南';
const _stationTime = '08:00';

/// A mid-hour pulse so the preview chart has visible shape.
class _FakeHourTrendRepository implements RainHourTrendRepository {
  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async => Ok(
    RainHourTrend(
      startSecond: AppTime.utc.millisecondsSinceEpoch ~/ 1000,
      mm: [
        for (var i = 0; i < 60; i++)
          (i >= 22 && i <= 40)
              ? (0.5 + (0.9 * (1 - ((i - 31).abs() / 9))))
              : 0.4,
      ],
    ),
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

/// A never-started EEW channel: the calm state, so the EEW section and the
/// monitor banner draw nothing.
class _FakeClock implements Clock {
  @override
  DateTime now() => DateTime.utc(2026, 8, 12);
}

class _FakeElapsed implements Elapsed {
  @override
  Duration get elapsed => Duration.zero;
}

/// The app's clock held at one instant, for a scene that names its hour.
class _SceneClock implements Clock {
  _SceneClock(this.at);

  final DateTime at;

  @override
  DateTime now() => at;
}

class _NoTimeSource implements ServerTimeSource {
  const _NoTimeSource();

  @override
  Future<Result<int>> serverTimeMs() async =>
      const Err(UnexpectedFailure('unused'));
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
  @override
  Future<Result<List<Eew>>> fetch() async => const Ok([]);

  @override
  DateTime? timestampOf(List<Eew> value) => null;

  @override
  bool sameData(List<Eew>? a, List<Eew>? b) => listEquals(a, b);
}

/// One still: a sky, a theme, and where the sheet and its list are.
class _Scene {
  const _Scene(
    this.name,
    this.mode,
    this.time, {
    this.dark = false,
    this.reveal = 1,
    this.scroll = 0,
    this.hour,
  });

  final String name;
  final WeatherMode mode;
  final SkyTimeMode time;
  final bool dark;

  /// How far the sheet has revealed the weather (`HomeChrome.weatherReveal`):
  /// 1 is the sheet fully open, less is a drag paused short of it.
  final double reveal;

  /// How far the list is scrolled, in logical pixels.
  final double scroll;

  /// The Taipei hour to show the sky at, for an hour no [SkyTimeMode] pins:
  /// [time] is then [SkyTimeMode.auto] and the app's clock is set to it.
  /// There is no unsetting that clock, so these scenes come last.
  final double? hour;

  /// The sheet extent that gives [reveal].
  double get extent => 0.85 + 0.15 * reveal;
}

const _scenes = <_Scene>[
  _Scene('clear_noon', WeatherMode.clear, SkyTimeMode.noon),
  // The hour a clear sky is brightest behind the header, and the one clear
  // sky the hero scrim does much to: `noon` here is 11:18, where it does
  // nothing at all.
  _Scene('clear_afternoon', WeatherMode.clear, SkyTimeMode.afternoon),
  _Scene('clear_sunset', WeatherMode.clear, SkyTimeMode.sunset),
  _Scene('clear_night', WeatherMode.clear, SkyTimeMode.night, dark: true),
  _Scene('cloudy_morning', WeatherMode.cloudy, SkyTimeMode.morning),
  _Scene('overcast_noon', WeatherMode.overcast, SkyTimeMode.noon),
  _Scene('rain_afternoon', WeatherMode.rain, SkyTimeMode.afternoon),
  _Scene(
    'thunderstorm_afternoon',
    WeatherMode.thunderstorm,
    SkyTimeMode.afternoon,
    dark: true,
  ),
  _Scene('snow_noon', WeatherMode.snow, SkyTimeMode.noon),
  _Scene('fog_morning', WeatherMode.fog, SkyTimeMode.morning),
  _Scene('sand_noon', WeatherMode.sand, SkyTimeMode.noon),
  // The other theme brightness over the skies where the ink decision and the
  // card fill are hardest: dark theme on bright skies, light theme on a night.
  _Scene('clear_noon_dark', WeatherMode.clear, SkyTimeMode.noon, dark: true),
  _Scene('cloudy_noon_dark', WeatherMode.cloudy, SkyTimeMode.noon, dark: true),
  _Scene('fog_morning_dark', WeatherMode.fog, SkyTimeMode.morning, dark: true),
  _Scene('sand_noon_dark', WeatherMode.sand, SkyTimeMode.noon, dark: true),
  _Scene('snow_noon_dark', WeatherMode.snow, SkyTimeMode.noon, dark: true),
  _Scene('clear_night_light', WeatherMode.clear, SkyTimeMode.night),
  // The water on the card's edge over the dark theme's film of the same sky
  // `rain_afternoon` has over the light theme's plate.
  _Scene(
    'rain_afternoon_dark',
    WeatherMode.rain,
    SkyTimeMode.afternoon,
    dark: true,
  ),
  // The list scrolled to the end of the backdrop's ramp: the sky held, blurred
  // and dimmed, with the header still on screen over it.
  _Scene(
    'clear_noon_scrolled',
    WeatherMode.clear,
    SkyTimeMode.noon,
    scroll: HomeScrollFocus.rampExtent,
  ),
  _Scene(
    'rain_afternoon_scrolled',
    WeatherMode.rain,
    SkyTimeMode.afternoon,
    scroll: HomeScrollFocus.rampExtent,
  ),
  _Scene(
    'clear_night_light_scrolled',
    WeatherMode.clear,
    SkyTimeMode.night,
    scroll: HomeScrollFocus.rampExtent,
  ),
  // A drag paused part of the way into the reveal, where the theme's surface
  // is cross-fading to the sky under ink of the opposite polarity — and, last,
  // under ink of the same one.
  _Scene(
    'clear_noon_reveal40',
    WeatherMode.clear,
    SkyTimeMode.noon,
    reveal: 0.4,
  ),
  _Scene(
    'clear_night_light_reveal40',
    WeatherMode.clear,
    SkyTimeMode.night,
    reveal: 0.4,
  ),
  _Scene(
    'sand_noon_dark_reveal40',
    WeatherMode.sand,
    SkyTimeMode.noon,
    dark: true,
    reveal: 0.4,
  ),
  _Scene(
    'clear_noon_reveal60',
    WeatherMode.clear,
    SkyTimeMode.noon,
    reveal: 0.6,
  ),
  _Scene(
    'clear_night_light_reveal60',
    WeatherMode.clear,
    SkyTimeMode.night,
    reveal: 0.6,
  ),
  _Scene(
    'sand_noon_dark_reveal60',
    WeatherMode.sand,
    SkyTimeMode.noon,
    dark: true,
    reveal: 0.6,
  ),
  _Scene(
    'clear_noon_reveal80',
    WeatherMode.clear,
    SkyTimeMode.noon,
    reveal: 0.8,
  ),
  _Scene(
    'clear_night_light_reveal80',
    WeatherMode.clear,
    SkyTimeMode.night,
    reveal: 0.8,
  ),
  _Scene(
    'sand_noon_dark_reveal80',
    WeatherMode.sand,
    SkyTimeMode.noon,
    dark: true,
    reveal: 0.8,
  ),
  // Two in the afternoon, where a clear sky is at its brightest behind the
  // hero text and so carries the strongest scrim a clear day gets.
  _Scene('clear_peak', WeatherMode.clear, SkyTimeMode.auto, hour: 14),
];

/// A font with the glyphs the cards print, wherever this machine keeps one.
/// Without it every character is the test font's box.
const _textFonts = [
  '/System/Library/Fonts/Hiragino Sans GB.ttc',
  '/System/Library/Fonts/STHeiti Medium.ttc',
  '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
  '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
];

Future<void> _loadFonts() async {
  final manifest = json.decode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  for (final path in _textFonts) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final bytes = file.readAsBytesSync();
    final loader = FontLoader('Roboto')
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    return;
  }
}

List<int> _rgba(Color color) => [
  (color.r * 255).round(),
  (color.g * 255).round(),
  (color.b * 255).round(),
  (color.a * 255).round(),
];

/// What a measuring script needs to read contrast off the still: where each
/// piece of the header's text is, the ink it was drawn in, and the ink the
/// same text was given before the header stopped fading its ink with the
/// reveal and stopped winding the reveal back with the scroll — so the two
/// can be compared on one picture.
Map<String, Object?> _describe(
  WidgetTester tester,
  _Scene scene,
  double offset,
) {
  final header = find.byType(HomeSheetHeader);
  final colors = Theme.of(tester.element(header)).colorScheme;
  final reveal = tester.widget<HomeSheetHeader>(header).reveal;
  final hero = SkyLutCache.heroAmbient.value;
  final dim = HomeScrollFocus.dim(offset);

  final skyIsLight = heroSkyIsLightFrom(hero, scene.mode, dim: dim);
  final onSky = inkTakesSky(
    colors,
    reveal,
    sky: hero == null ? null : heroBackdrop(hero, dim: dim),
  );
  final inks = {
    'fg': inkOverWeather(
      colors,
      reveal,
      skyIsLight: skyIsLight,
      onSky: onSky ? 1 : 0,
    ),
    'sec': inkOverWeatherVariant(
      colors,
      reveal,
      skyIsLight: skyIsLight,
      onSky: onSky ? 1 : 0,
    ),
  };
  final wound = reveal * (1 - HomeScrollFocus.dial(offset));
  final wasLight = skyIsLightFrom(hero, scene.mode);
  final before = {
    'fg': inkOverWeather(colors, wound, skyIsLight: wasLight),
    'sec': inkOverWeatherVariant(colors, wound, skyIsLight: wasLight),
  };

  List<double> rectOf(Element element) {
    final box = element.renderObject! as RenderBox;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    return [rect.left, rect.top, rect.right, rect.bottom];
  }

  // The header's small print: the two labels and the station line.
  final l10n = AppLocalizations.of(tester.element(header));
  final secondary = {
    l10n.weatherPrecipitation,
    l10n.weatherHumidity,
    l10n.weatherDataTime(_stationName, _stationTime),
  };

  final elements = <Map<String, Object?>>[];
  for (final element
      in find.descendant(of: header, matching: find.byType(Text)).evaluate()) {
    final text = element.widget as Text;
    final span = text.textSpan as TextSpan?;
    final color =
        text.style?.color ??
        span?.children?.first.style?.color ??
        span?.style?.color;
    if (color == null) continue;
    // By what the text is, not by its colour alone: part of the way into a
    // reveal the two inks are one colour, and only one of them was.
    final label = text.data ?? span?.toPlainText();
    final role = secondary.contains(label) ? 'sec' : 'fg';
    final kind = inks[role] == color ? role : null;
    elements.add({
      'text': label,
      'kind': kind,
      'rect': rectOf(element),
      'ink': _rgba(color),
      if (kind != null) 'before': _rgba(before[kind]!),
    });
  }

  final card = find.byType(HomeRainTrendSection).evaluate().firstOrNull;
  return {
    'scene': scene.name,
    'dark': scene.dark,
    'reveal': reveal,
    'scroll': offset,
    'dim': dim,
    'scrim': heroScrimAlpha(hero),
    'onSky': onSky,
    'hero': hero == null ? null : _rgba(hero),
    'card': switch (SkyLutCache.cardAmbient.value) {
      final sky? => _rgba(sky),
      null => null,
    },
    'surface': _rgba(colors.surface),
    'pixelRatio': 2.0,
    'elements': elements,
    'rainCard': card == null ? null : rectOf(card),
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  for (final scene in _scenes) {
    testWidgets('home under ${scene.name}', (tester) async {
      // 402x874 logical at 3x, with an iPhone's status bar and home
      // indicator — the figures `home_hero_preview_test.dart` settled on.
      const dpr = 3.0;
      tester.view.physicalSize = const Size(1206, 2622);
      tester.view.devicePixelRatio = dpr;
      tester.view.padding = const FakeViewPadding(
        top: 59 * dpr,
        bottom: 34 * dpr,
      );
      addTearDown(tester.view.reset);

      final store = RegionStore(
        SettingsStore.inMemory({
          'home.savedRegionCodes': ['100'],
        }),
      );
      store
        ..select(1)
        ..setCurrentCode('100');
      const directory = TownDirectory(<String, Town>{
        '100': Town(
          code: '100',
          city: '臺南',
          town: '永康',
          lat: 23.0,
          lng: 120.2,
          cityLevel: '市',
          townLevel: '區',
        ),
      });
      final events = _FakeEventRepository();

      if (scene.hour case final hour?) {
        AppTime.install(
          ServerClock(
            _SceneClock(
              // Taipei is eight hours ahead of UTC.
              DateTime.utc(
                2026,
                8,
                12,
              ).add(Duration(minutes: ((hour - 8) * 60).round())),
            ),
            _FakeElapsed(),
            const _NoTimeSource(),
          ),
        );
      }
      final extent = HomeSheetExtent()..value = scene.extent;
      final scroll = ScrollController();
      addTearDown(extent.dispose);
      addTearDown(scroll.dispose);
      final theme = scene.dark ? AppTheme.dark : AppTheme.light;

      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh', 'TW'),
          home: MultiProvider(
            providers: [
              ChangeNotifierProvider<RegionStore>.value(value: store),
              ChangeNotifierProvider<HomeSheetExtent>.value(value: extent),
              Provider<TownDirectory>.value(value: directory),
              Provider<EventRepository>.value(value: events),
              ChangeNotifierProvider<HomeWeatherController>(
                create: (_) => HomeWeatherController(
                  _FakeWeatherRepository(),
                  _FakeHourTrendRepository(),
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
                    source: _StaticEewSource(),
                    clock: _FakeClock(),
                    elapsed: _FakeElapsed(),
                    ticker: _FakeTicker(),
                    config: RealtimeConfig.eew,
                    label: 'preview-eew',
                  ),
                ),
              ),
            ],
            // The sheet as the page lays it out: its extent's share of the
            // screen, from the bottom. What shows above it on the page is the
            // map; here, the theme's surface.
            child: Scaffold(
              body: RepaintBoundary(
                key: key,
                child: ColoredBox(
                  color: theme.colorScheme.surface,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      widthFactor: 1,
                      heightFactor: scene.extent,
                      child: HomeSheet(
                        scrollController: scroll,
                        extent: extent,
                        weatherMode: scene.mode,
                        skyTimeMode: scene.time,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      // The sky runs on a real stopwatch and loads its shaders, sprites and
      // cloud deck off real futures, so real time has to pass; the card
      // effects run on the test clock, so that has to be pumped. About three
      // seconds of each: long enough for rain to be mid-fall and for water to
      // have gathered on the card.
      for (var i = 0; i < 60; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      // The list is scrolled only now, over a sky that has finished loading:
      // the sheet photographs the sky on the first scrolled frame and shows
      // the photograph from the second.
      if (scene.scroll > 0) {
        scroll.jumpTo(scene.scroll);
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2.0);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return data!.buffer.asUint8List();
      });
      final dir = Directory('build/home_weather_preview')
        ..createSync(recursive: true);
      File('${dir.path}/${scene.name}.png').writeAsBytesSync(bytes!);
      File(
        '${dir.path}/${scene.name}.json',
      ).writeAsStringSync(json.encode(_describe(tester, scene, scroll.offset)));
      // ignore: avoid_print
      print('wrote ${dir.path}/${scene.name}.png');

      await tester.pumpWidget(const SizedBox());
    });
  }
}
