import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/realtime/clock.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/realtime_channel.dart';
import 'package:dpip/core/realtime/realtime_config.dart';
import 'package:dpip/core/realtime/realtime_notifier.dart';
import 'package:dpip/core/realtime/realtime_source.dart';
import 'package:dpip/core/realtime/realtime_state.dart';
import 'package:dpip/core/realtime/ticker.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/home/presentation/widgets/home_monitor_banner.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/camera/map_camera_handoff.dart';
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
  serial: 6,
  status: 0,
  isFinal: false,
  info: const EewInfo(
    time: 1786362600000,
    longitude: 121.1,
    latitude: 22.9,
    depth: 10,
    magnitude: 5.1,
    location: '臺東縣',
    max: 4,
  ),
);

Future<RealtimeNotifier<List<Eew>>> _notifier(List<Eew> data) async {
  final channel = RealtimeChannel<List<Eew>>(
    source: _StaticSource(data),
    clock: _FakeClock(DateTime.utc(2026, 8, 12, 12)),
    elapsed: _FakeElapsed(),
    ticker: _FakeTicker(),
    config: RealtimeConfig.eew,
    label: 'test-eew',
  );
  await channel.refreshNow();
  return RealtimeNotifier<List<Eew>>(channel);
}

class _MapTag extends StatelessWidget {
  const _MapTag();
  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('MAP'));
}

GoRouter _router(Widget home) => GoRouter(
  initialLocation: '/home',
  routes: [
    GoRoute(path: '/home', name: 'home', builder: (_, _) => home),
    GoRoute(path: '/map', name: 'map', builder: (_, _) => const _MapTag()),
  ],
);

Widget _wrap(RealtimeNotifier<List<Eew>> notifier, MapCameraHandoff handoff) =>
    MultiProvider(
      providers: [
        ChangeNotifierProvider<RealtimeNotifier<List<Eew>>>.value(
          value: notifier,
        ),
        ChangeNotifierProvider<MapCameraHandoff>.value(value: handoff),
        ChangeNotifierProvider<RegionStore>(
          create: (_) => RegionStore(SettingsStore.inMemory({})),
        ),
        Provider<TownDirectory>.value(value: const TownDirectory({})),
      ],
      child: MaterialApp.router(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        routerConfig: _router(const Scaffold(body: HomeMonitorBanner())),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('renders nothing while calm — no alert, no tap target', (
    tester,
  ) async {
    final notifier = await _notifier(const []);
    final handoff = MapCameraHandoff();
    await tester.pumpWidget(_wrap(notifier, handoff));

    expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    expect(
      find.descendant(
        of: find.byType(HomeMonitorBanner),
        matching: find.byType(Material),
      ),
      findsNothing,
    );
    expect(tester.getSize(find.byType(HomeMonitorBanner)), Size.zero);
  });

  testWidgets('shows the active alert and hands off the monitor layer on tap, '
      "styled as an error card", (tester) async {
    final notifier = await _notifier([_alert()]);
    final handoff = MapCameraHandoff();
    await tester.pumpWidget(_wrap(notifier, handoff));

    final l10n = AppLocalizations.of(
      tester.element(find.byType(HomeMonitorBanner)),
    );
    expect(find.text('臺東縣'), findsOneWidget);
    expect(find.text(l10n.eewSerial(6)), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

    final colors = Theme.of(tester.element(find.byType(HomeMonitorBanner)))
        .colorScheme;
    final material = tester.widget<Material>(
      find.descendant(
        of: find.byType(HomeMonitorBanner),
        matching: find.byType(Material),
      ),
    );
    expect(material.color, colors.errorContainer);
    expect(material.elevation, greaterThan(0));

    await tester.tap(find.byType(HomeMonitorBanner));
    await tester.pumpAndSettle();

    // Lands on the map route...
    expect(find.text('MAP'), findsOneWidget);
    // ...having queued the monitor layer for it to pick up.
    final request = handoff.takePending();
    expect(request, isNotNull);
    expect(request!.layerId, 'monitor');
  });

  testWidgets('a cancelled alert stays up on neutral colours and says it was '
      'cancelled', (tester) async {
    final notifier = await _notifier([_alert().copyWith(status: 3)]);
    await tester.pumpWidget(_wrap(notifier, MapCameraHandoff()));

    final context = tester.element(find.byType(HomeMonitorBanner));
    final l10n = AppLocalizations.of(context);
    expect(find.text('臺東縣'), findsOneWidget);
    expect(find.text(l10n.eewCancelled), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    final material = tester.widget<Material>(
      find.descendant(
        of: find.byType(HomeMonitorBanner),
        matching: find.byType(Material),
      ),
    );
    expect(material.color, isNot(Theme.of(context).colorScheme.errorContainer));
  });

  testWidgets('an alert still in progress outranks a cancelled one', (
    tester,
  ) async {
    final cancelled = _alert().copyWith(id: 'gone', status: 3);
    final live = _alert().copyWith(
      id: 'live',
      serial: 2,
      info: _alert().info.copyWith(location: '花蓮縣'),
    );
    final notifier = await _notifier([cancelled, live]);
    await tester.pumpWidget(_wrap(notifier, MapCameraHandoff()));

    expect(find.text('花蓮縣'), findsOneWidget);
    expect(find.text('臺東縣'), findsNothing);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
  });

  testWidgets('of several alerts, the banner names the most relevant one', (
    tester,
  ) async {
    final weak = _alert().copyWith(
      id: 'weak',
      info: _alert().info.copyWith(location: '宜蘭縣', max: 2),
    );
    final strong = _alert().copyWith(
      id: 'strong',
      info: _alert().info.copyWith(location: '花蓮縣', max: 6),
    );
    final notifier = await _notifier([weak, strong]);
    await tester.pumpWidget(_wrap(notifier, MapCameraHandoff()));

    expect(find.text('花蓮縣'), findsOneWidget);
    expect(find.text('宜蘭縣'), findsNothing);
  });

  testWidgets('a feed aged past live fills the slot with a feed-down notice, '
      'not its alert and not nothing', (tester) async {
    final elapsed = _FakeElapsed();
    final offline = RealtimeChannel<List<Eew>>(
      source: _StaticSource([_alert()]),
      clock: _FakeClock(DateTime.utc(2026, 8, 12, 12)),
      elapsed: elapsed,
      ticker: _FakeTicker(),
      config: RealtimeConfig.eew,
      label: 'test-eew-offline',
    );
    addTearDown(offline.dispose);
    // An alert was up, then nothing for longer than the give-up threshold.
    await offline.refreshNow();
    elapsed.value = const Duration(seconds: 30);
    offline.recomputeStatus();
    final notifier = RealtimeNotifier<List<Eew>>(offline);
    expect(notifier.state.status, RealtimeStatus.offline);

    await tester.pumpWidget(_wrap(notifier, MapCameraHandoff()));
    final l10n = AppLocalizations.of(
      tester.element(find.byType(HomeMonitorBanner)),
    );
    expect(find.text(l10n.eewFeedDown), findsOneWidget);
    expect(find.text('臺東縣'), findsNothing);
    expect(find.byType(InkWell), findsNothing);
    expect(
      tester.getSize(find.byType(HomeMonitorBanner)).height,
      greaterThan(0),
    );
  });
}
