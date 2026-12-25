/// Renders the real Home sheet with **several active events at once** and
/// writes one PNG per scene, so the list's layout, wrapping, dividers and
/// status chips can be looked at on the actual UI without a simulator.
///
/// `tool/dev/test.sh --run-skipped --tags preview
/// test/features/home/presentation/widgets/home_events_preview_test.dart`
/// → `build/home_events_preview/` (rest, expanded, and the section alone in
/// both its collapsed and expanded forms).
///
/// Edit [_activeEvents] to change what is simulated; every scene reads it.
@Tags(['preview'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town.dart';
import 'package:dpip/core/geo/town_directory.dart';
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
import 'package:dpip/features/earthquake/domain/eew.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_hazard.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/events/presentation/widgets/event_card_tile.dart';
import 'package:dpip/features/events/presentation/widgets/event_timeline.dart';
import 'package:dpip/features/home/presentation/home_active_events_controller.dart';
import 'package:dpip/features/home/presentation/home_sheet_extent.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/widgets/home_active_events_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_sheet.dart';
import 'package:dpip/features/weather/domain/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend_repository.dart';
import 'package:dpip/features/weather/domain/weather_forecast.dart';
import 'package:dpip/features/weather/domain/weather_realtime.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../events/presentation/event_card_fixtures.dart';

/// The clock every scene is drawn at: 2026-08-12 15:40 Taipei.
final DateTime _now = DateTime.utc(2026, 8, 12, 7, 40);

/// Seven active cards, one per shape the home row can take: a report with no
/// lifetime, three with a known deadline, an open-ended tsunami warning, a
/// later report (`serial` >= 2) and a manual announcement.
List<EventCard> _activeEvents(DateTime now) {
  DateTime at(int minutesAgo) => now.subtract(Duration(minutes: minutesAgo));
  return [
    eventCard(
      id: 2001,
      type: 'thunderstorm',
      hazard: EventHazard.thunderstorm,
      lang: 'zh-TW',
      title: '大雷雨即時訊息',
      subtitle: '雷雨即時訊息',
      send: at(2),
      expires: now.add(const Duration(minutes: 30)),
    ),
    eventCard(
      id: 2002,
      type: 'earthquake',
      hazard: EventHazard.earthquake,
      lang: 'zh-TW',
      title: '地震報告',
      subtitle: '花蓮縣近海 規模 4.2',
      send: at(5),
      expires: now.add(const Duration(days: 1)),
    ),
    eventCard(
      id: 2003,
      type: 'tsunami.warning',
      hazard: EventHazard.tsunami,
      lang: 'zh-TW',
      serial: 3,
      kind: EventReportKind.update,
      title: '海嘯警報',
      subtitle: '海嘯警報 [15:35]',
      send: at(10),
      expiresOpen: true,
    ),
    eventCard(
      id: 2004,
      type: 'roadClose',
      hazard: EventHazard.roadClosure,
      lang: 'zh-TW',
      serial: 2,
      kind: EventReportKind.update,
      title: '道路封閉',
      subtitle: '臺中市西屯區道路封閉',
      send: at(12),
      expires: now.add(const Duration(hours: 4)),
    ),
    eventCard(
      id: 2005,
      type: 'heavy-rain',
      hazard: EventHazard.heavyRain,
      lang: 'zh-TW',
      title: '大雨特報',
      subtitle: '低壓帶影響，易有短延時強降雨，請注意雷擊與強陣風',
      send: at(18),
      expires: now.add(const Duration(hours: 6)),
    ),
    eventCard(
      id: 2006,
      type: 'debrisFlowLandSlide',
      hazard: EventHazard.debrisFlow,
      lang: 'zh-TW',
      title: '土石流黃色警戒',
      subtitle: '土石流黃色警戒發布',
      send: at(25),
      expires: now.add(const Duration(hours: 12)),
    ),
    eventCard(
      id: 2007,
      type: 'announcement',
      hazard: EventHazard.announcement,
      lang: 'zh-TW',
      title: '【演練】地震避難演練',
      subtitle: '臺北市 10:00 地震避難演練',
      send: at(45),
      expires: now.add(const Duration(days: 1)),
    ),
  ];
}

class _FixedClock implements Clock {
  _FixedClock(this.at);

  final DateTime at;

  @override
  DateTime now() => at;
}

class _FakeElapsed implements Elapsed {
  @override
  Duration get elapsed => Duration.zero;
}

class _NoTimeSource implements ServerTimeSource {
  const _NoTimeSource();

  @override
  Future<Result<int>> serverTimeMs() async =>
      const Err(UnexpectedFailure('preview'));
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

class _FakeWeatherRepository implements MeteorWeatherRepository {
  @override
  Future<Result<WeatherRealtime?>> realtime(double lat, double lng) async => Ok(
    WeatherRealtime(
      id: '466910',
      station: const WeatherRealtimeStation(
        name: '三重',
        latitude: 25.07,
        longitude: 121.49,
        altitude: 10,
        distance: 1.2,
      ),
      time: _now.millisecondsSinceEpoch ~/ 1000,
      data: const WeatherRealtimeData(
        weather: '多雲',
        weatherCode: 200,
        temperature: 24.4,
        humidity: 80,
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

class _FakeHourTrendRepository implements RainHourTrendRepository {
  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async =>
      Ok(RainHourTrend.dry(startUtc: _now));
}

class _FakeEventRepository implements EventRepository {
  _FakeEventRepository(this.cards);

  final List<EventCard> cards;

  @override
  Future<Result<List<EventCard>>> events({String? regionCode}) async =>
      Ok(cards);

  @override
  Future<Result<List<EventCard>>> activeEvents({String? regionCode}) async =>
      Ok(cards);

  @override
  Future<Result<EventCardDetail>> detail({
    required int id,
    String? regionCode,
  }) async => const Err(NetworkFailure('preview'));
}

const _directory = TownDirectory(<String, Town>{
  '103': Town(
    code: '103',
    city: '臺北',
    town: '大同',
    lat: 25.0661934,
    lng: 121.515268,
    cityLevel: '市',
    townLevel: '區',
  ),
});

/// The app's own list builder (`_homeEventList` in `app_router.dart`).
Widget _homeEventList(
  BuildContext context,
  List<EventCard> cards, {
  required String? regionCode,
  required Color foreground,
  required Color secondary,
  required Color divider,
}) => EventTimelineList(
  cards: cards,
  regionCode: regionCode,
  foreground: foreground,
  secondary: secondary,
  divider: divider,
);

/// A saved 大同區 selection — the screenshot's manual location.
RegionStore _savedDatong() => RegionStore(
  SettingsStore.inMemory({
    'home.savedRegionCodes': ['103'],
  }),
)..select(2);

List<ChangeNotifierProvider<HomeWeatherController>> _weatherProviders(
  RegionStore store,
) => [
  ChangeNotifierProvider<HomeWeatherController>(
    create: (_) => HomeWeatherController(
      _FakeWeatherRepository(),
      _FakeHourTrendRepository(),
      store,
      _directory,
    ),
  ),
];

// The test engine draws no glass refraction, so the sheet is the real widget
// in the real theme; what it cannot show is the frosted blur of the sky.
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
  for (final path in const [
    '/System/Library/Fonts/Hiragino Sans GB.ttc',
    '/System/Library/Fonts/STHeiti Medium.ttc',
    '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
  ]) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final bytes = file.readAsBytesSync();
    final loader = FontLoader('Roboto')
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    return;
  }
}

/// Waits for the fake feeds and (on the sheet scenes) the sky's real-time
/// loading, then photographs [key] into `build/home_events_preview/`.
Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  final dir = Directory('build/home_events_preview')
    ..createSync(recursive: true);
  File('${dir.path}/$name.png').writeAsBytesSync(bytes!);
  // ignore: avoid_print
  print('wrote ${dir.path}/$name.png');
}

Widget _app({
  required List<EventCard> events,
  required RegionStore store,
  required Widget child,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: AppTheme.light,
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('zh', 'TW'),
  home: MultiProvider(
    providers: [
      ChangeNotifierProvider<RegionStore>.value(value: store),
      Provider<TownDirectory>.value(value: _directory),
      Provider<EventRepository>.value(value: _FakeEventRepository(events)),
      ChangeNotifierProvider<HomeActiveEventsController>(
        create: (_) =>
            HomeActiveEventsController(_FakeEventRepository(events), store),
      ),
      Provider<HomeEventListBuilder>.value(value: _homeEventList),
      ..._weatherProviders(store),
    ],
    child: child,
  ),
);

Future<void> _pumpSheet(
  WidgetTester tester, {
  required double extent,
  required List<EventCard> events,
}) async {
  final store = _savedDatong();
  final sheetExtent = HomeSheetExtent()..value = extent;
  final scroll = ScrollController();
  addTearDown(store.dispose);
  addTearDown(sheetExtent.dispose);
  addTearDown(scroll.dispose);
  await tester.pumpWidget(
    _app(
      events: events,
      store: store,
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<HomeSheetExtent>.value(value: sheetExtent),
          ChangeNotifierProvider<RealtimeNotifier<List<Eew>>>(
            create: (_) => RealtimeNotifier<List<Eew>>(
              RealtimeChannel<List<Eew>>(
                source: _StaticEewSource(),
                clock: _FixedClock(_now),
                elapsed: _FakeElapsed(),
                ticker: _FakeTicker(),
                config: RealtimeConfig.eew,
                label: 'events-preview-eew',
              ),
            ),
          ),
        ],
        child: Scaffold(
          body: RepaintBoundary(
            key: _key,
            child: ColoredBox(
              color: AppTheme.light.colorScheme.surface,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(
                  widthFactor: 1,
                  heightFactor: extent,
                  child: HomeSheet(
                    scrollController: scroll,
                    extent: sheetExtent,
                    weatherMode: WeatherMode.clear,
                    skyTimeMode: SkyTimeMode.noon,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  // The sky loads its shaders/sprites off real futures; give it and the fake
  // feeds time to land before the still is taken.
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _pumpSection(
  WidgetTester tester, {
  required bool expanded,
  required List<EventCard> events,
}) async {
  final store = _savedDatong();
  addTearDown(store.dispose);
  await tester.pumpWidget(
    _app(
      events: events,
      store: store,
      child: Scaffold(
        backgroundColor: AppTheme.light.colorScheme.surface,
        body: RepaintBoundary(
          key: _key,
          child: ColoredBox(
            color: AppTheme.light.colorScheme.surface,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: HomeActiveEventsSection(
                expanded: expanded,
                reveal: 0,
                weatherMode: WeatherMode.auto,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

final GlobalKey _key = GlobalKey();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
    AppTime.install(
      ServerClock(_FixedClock(_now), _FakeElapsed(), const _NoTimeSource()),
    );
  });

  const dpr = 3.0;

  testWidgets('home sheet at rest with seven active events', (tester) async {
    tester.view.physicalSize = const Size(402, 874) * dpr;
    tester.view.devicePixelRatio = dpr;
    tester.view.padding = const FakeViewPadding(
      top: 59 * dpr,
      bottom: 34 * dpr,
    );
    addTearDown(tester.view.reset);

    final events = _activeEvents(_now);
    await _pumpSheet(tester, extent: HomeSheetExtent.rest, events: events);
    expect(tester.takeException(), isNull);
    expect(find.byType(EventCardTile), findsNWidgets(events.length));
    await _capture(tester, _key, 'home_events_rest');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('home sheet expanded, scrolled to the active events', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874) * dpr;
    tester.view.devicePixelRatio = dpr;
    tester.view.padding = const FakeViewPadding(
      top: 59 * dpr,
      bottom: 34 * dpr,
    );
    addTearDown(tester.view.reset);

    final events = _activeEvents(_now);
    await _pumpSheet(tester, extent: HomeSheetExtent.max, events: events);
    await Scrollable.ensureVisible(
      tester.element(find.byType(HomeActiveEventsSection)),
      alignment: 0.05,
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.byType(EventCardTile), findsNWidgets(events.length));
    await _capture(tester, _key, 'home_events_expanded');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('active events section, collapsed, all rows', (tester) async {
    tester.view.physicalSize = const Size(402, 1400) * dpr;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);

    final events = _activeEvents(_now);
    await _pumpSection(tester, expanded: false, events: events);
    expect(tester.takeException(), isNull);
    expect(find.byType(EventCardTile), findsNWidgets(events.length));
    await _capture(tester, _key, 'events_section_collapsed');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('active events section, expanded, all rows', (tester) async {
    tester.view.physicalSize = const Size(402, 1400) * dpr;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);

    final events = _activeEvents(_now);
    await _pumpSection(tester, expanded: true, events: events);
    expect(tester.takeException(), isNull);
    expect(find.byType(EventCardTile), findsNWidgets(events.length));
    await _capture(tester, _key, 'events_section_expanded');
    await tester.pumpWidget(const SizedBox());
  });
}
