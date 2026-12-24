/// The collapsed home sheet is the only place an active notice is a single
/// row. An empty feed that looks like a failure, or a retry that never asks
/// again, would hide a live warning or leave the sheet stuck on the empty line.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/clock.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/server_clock.dart';
import 'package:dpip/core/realtime/server_time_source.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/events/data/event_repository_impl.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_hazard.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/events/presentation/event_labels.dart';
import 'package:dpip/features/events/presentation/widgets/event_card_tile.dart';
import 'package:dpip/features/events/presentation/widgets/event_timeline.dart';
import 'package:dpip/features/home/presentation/home_active_events_controller.dart';
import 'package:dpip/features/home/presentation/widgets/home_active_events_section.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../events/data/event_feed_fixture.dart';
import '../../../events/presentation/event_card_fixtures.dart';

class _Clock implements Clock, Elapsed, ServerTimeSource {
  DateTime time = DateTime.utc(2026, 1, 15, 4);
  Completer<Result<int>>? sample;

  @override
  DateTime now() => time;
  @override
  Duration elapsed = Duration.zero;
  @override
  Future<Result<int>> serverTimeMs() async {
    if (sample case final pending?) return pending.future;
    return Ok(time.add(const Duration(hours: 2)).millisecondsSinceEpoch);
  }
}

class _Events implements EventRepository {
  Result<List<EventCard>> next = const Ok([]);
  int calls = 0;
  Completer<void>? gate;

  @override
  Future<Result<List<EventCard>>> events({String? regionCode}) async =>
      const Ok([]);

  @override
  Future<Result<List<EventCard>>> activeEvents({String? regionCode}) async {
    calls++;
    final response = next;
    if (gate case final pending?) await pending.future;
    return response;
  }

  @override
  Future<Result<EventCardDetail>> detail({
    required int id,
    String? regionCode,
  }) async => const Err(NetworkFailure('unused'));
}

/// Sent at 09:05 Taipei time today (01:05 UTC), in force for a day.
EventCard _event(int id, String title, String subtitle) {
  final today = AppTime.taipei(AppTime.utc);
  return eventCard(
    id: id,
    hazard: EventHazard.earthquake,
    type: 'earthquake.eew',
    title: title,
    subtitle: subtitle,
    send: DateTime.utc(today.year, today.month, today.day, 1, 5),
    expires: AppTime.utc.add(const Duration(days: 1)),
  );
}

/// The list the app layer hands the section (see `app_router.dart`).
Widget _list(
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

Future<void> _pump(
  WidgetTester tester, {
  required RegionStore regions,
  required EventRepository repo,
  bool expanded = false,
  HomeEventListBuilder list = _list,
  Locale locale = const Locale('en'),
  double scale = 1,
  double width = 400,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<HomeEventListBuilder>.value(value: list),
        ChangeNotifierProvider<RegionStore>.value(value: regions),
        ChangeNotifierProvider<HomeActiveEventsController>(
          create: (_) => HomeActiveEventsController(repo, regions),
        ),
      ],
      child: MaterialApp(
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: HomeActiveEventsSection(
              expanded: expanded,
              reveal: expanded ? 1 : 0,
              sky: const Color(0xFF224466),
              weatherMode: WeatherMode.auto,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  late _Clock clock;
  setUp(() {
    clock = _Clock();
    AppTime.install(ServerClock(clock, clock, clock));
  });

  group('realtime HTTP to Home', () {
    late EventFeed feed;
    late EventRepository repo;
    late RegionStore regions;
    late AppLocalizations l10n;

    HomeActiveEventsController controller(WidgetTester tester) => tester
        .element(find.byType(HomeActiveEventsSection))
        .read<HomeActiveEventsController>();

    // Dio queues zero-delay timers. Drain them without advancing the clock
    // used for the expiry boundary, then verify the request actually settled.
    Future<void> finishRequest(WidgetTester tester) async {
      final home = controller(tester);
      for (var i = 0; home.loading && i < 10; i++) {
        await tester.pump(Duration.zero);
      }
      expect(home.loading, isFalse);
      await tester.pump();
    }

    Future<void> refresh(WidgetTester tester) async {
      final pending = controller(tester).refresh();
      await finishRequest(tester);
      await pending;
    }

    setUp(() async {
      clock.time = DateTime.utc(2026, 12, 22, 9, 23, 5);
      feed = EventFeed([wireWarning]);
      repo = EventRepositoryImpl(feed.api, locale: () => const Locale('en'));
      regions = RegionStore(SettingsStore.inMemory())..setCurrentCode('100');
      addTearDown(regions.dispose);
      l10n = await AppLocalizations.delegate.load(const Locale('en'));
    });

    testWidgets(
      'first calibration recovers an active warning hidden by a fast device clock',
      (tester) async {
        final server = clock.time;
        clock.time = server.add(const Duration(minutes: 1));
        final sample = clock.sample = Completer<Result<int>>();
        final sync = AppTime.sync();
        await _pump(tester, regions: regions, repo: repo);
        await finishRequest(tester);
        expect(find.byType(EventCardTile), findsNothing);
        expect(find.text(l10n.homeActiveEventsEmpty), findsNothing);
        expect(find.text(l10n.commonRetry), findsOneWidget);

        final calibrated = AppTime.calibrations!.first;
        sample.complete(Ok(server.millisecondsSinceEpoch));
        await sync;
        await calibrated;
        expect(AppTime.utc, server);
        expect(controller(tester).events.map((c) => c.id), [71]);
        await tester.pump();
        expect(find.text('Test advisory'), findsOneWidget);
        expect(controller(tester).failure, isNull);
        clock.elapsed = const Duration(seconds: 5);
        await tester.pump(clock.elapsed);
        expect(find.byType(EventCardTile), findsNothing);
        expect(find.text(l10n.homeActiveEventsEmpty), findsOneWidget);
        // This is an actual calibrated expiry. A later backwards step
        // cannot give it a second lifetime.
        await AppTime.sync();
        await tester.pump();
        expect(AppTime.utc, server);
        expect(find.byType(EventCardTile), findsNothing);
        expect(feed.paths, hasLength(1));
      },
    );

    testWidgets(
      'switching township discards provisional expiries before calibration',
      (tester) async {
        final server = clock.time;
        clock.time = server.add(const Duration(minutes: 1));
        await _pump(tester, regions: regions, repo: repo);
        await finishRequest(tester);
        expect(find.text(l10n.commonRetry), findsOneWidget);
        feed.cards = [];
        regions.setCurrentCode('200');
        await finishRequest(tester);
        expect(find.text(l10n.homeActiveEventsEmpty), findsOneWidget);
        clock.sample = Completer<Result<int>>()
          ..complete(Ok(server.millisecondsSinceEpoch));
        final calibrated = AppTime.calibrations!.first;
        await AppTime.sync();
        await calibrated;
        await tester.pump();
        expect(find.byType(EventCardTile), findsNothing);
        expect(find.text(l10n.homeActiveEventsEmpty), findsOneWidget);
        expect(feed.paths.last, '/api/v2/dpip/en/realtime/200');
      },
    );

    testWidgets(
      'first calibration respects partial cancellations and earlier deadlines',
      (tester) async {
        final server = clock.time;
        clock.time = server.add(const Duration(minutes: 1));
        feed.cards.addAll([
          {...wireWarning, 'id': 72, 'title': 'Withdrawn'},
          {...wireWarning, 'id': 73, 'title': 'Ended'},
          {
            ...wireWarning,
            'id': 74,
            'title': 'Later',
            'expires': '2026-12-22 18:00:00 UTC+8',
          },
        ]);
        await _pump(tester, regions: regions, repo: repo);
        await finishRequest(tester);
        expect(find.text('Later'), findsOneWidget);
        feed.cards = [
          {'id': 72, 'kind': 'cancel'},
          {
            ...wireWarning,
            'id': 73,
            'serial': 2,
            'title': null,
            'expires': '2026-12-22 17:23:05 UTC+8',
          },
        ];
        await refresh(tester);
        clock.sample = Completer<Result<int>>()
          ..complete(Ok(server.millisecondsSinceEpoch));
        final calibrated = AppTime.calibrations!.first;
        await AppTime.sync();
        await calibrated;
        expect(AppTime.utc, server);
        expect(controller(tester).events.map((c) => c.id), [74, 71]);
        await tester.pump();
        expect(find.text('Test advisory'), findsOneWidget);
        expect(find.text('Later'), findsOneWidget);
        expect(find.text('Withdrawn'), findsNothing);
        expect(find.text('Ended'), findsNothing);
        expect(find.text(l10n.commonRetry), findsOneWidget);
        expect(feed.paths, hasLength(2));
      },
    );

    testWidgets(
      'offline refresh keeps the active row until the exact UTC+8 deadline',
      (tester) async {
        feed.cards.add({
          ...wireWarning,
          'id': 72,
          'title': 'Already expired',
          'expires': '2026-12-22 17:23:05 UTC+8',
        });
        await _pump(tester, regions: regions, repo: repo);
        await finishRequest(tester);
        final home = controller(tester);
        expect(home.failure, isNull);
        expect(find.text('Already expired'), findsNothing);
        expect(find.text('Test advisory'), findsOneWidget);
        expect(find.text(l10n.eventStatusActive), findsOneWidget);
        final tile = tester.widget<EventCardTile>(find.byType(EventCardTile));
        expect(tile.card.id, 71);
        expect(tile.card.expires, DateTime.utc(2026, 12, 22, 9, 23, 10));
        expect(tile.regionCode, '100');

        final gate = Completer<void>();
        feed
          ..gate = gate
          ..status = 503;
        final pending = home.refresh();
        await tester.pump(Duration.zero);
        expect(find.byType(InlineLoading), findsOneWidget);
        expect(find.text('Test advisory'), findsOneWidget);
        gate.complete();
        await finishRequest(tester);
        await pending;
        expect(home.failure, isA<NetworkFailure>());
        expect(find.text(l10n.commonRetry), findsOneWidget);
        final requests = feed.paths.length;
        const almost = Duration(milliseconds: 4999);
        clock.time = clock.time.add(almost);
        await tester.pump(almost);
        expect(find.text('Test advisory'), findsOneWidget);
        clock.time = clock.time.add(const Duration(milliseconds: 1));
        await tester.pump(const Duration(milliseconds: 1));
        expect(find.byType(EventCardTile), findsNothing);
        expect(find.text(l10n.commonFetchFailed), findsOneWidget);
        expect(find.text(l10n.homeActiveEventsEmpty), findsNothing);
        expect(feed.paths, hasLength(requests));
      },
    );

    // Some updates remain on the list for a day after a lift. Project the
    // source reports onto list fields without relying on detail-only status.
    Map<String, Object?> report(String name, int serial) {
      final file = File('test/fixtures/events_v2/${name}_detail.json');
      final body = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final rows = (body['cards'] as List).cast<Map<String, dynamic>>();
      return Map.of(rows.singleWhere((r) => r['serial'] == serial))
        ..remove('addition')
        ..remove('area');
    }

    for (final synced in [false, true]) {
      testWidgets(
        'consecutive damaged updates still advance the revision (synced=$synced)',
        (tester) async {
          final second = report('tsunami_warning', 2);
          final third = report('tsunami_warning', 3);
          final lift = report('tsunami_warning', 4);
          clock.time = DateTime.fromMillisecondsSinceEpoch(
            lift['send']! as int,
            isUtc: true,
          );
          if (synced) await AppTime.sync();
          feed.cards = [second];
          await _pump(tester, regions: regions, repo: repo);
          await finishRequest(tester);
          expect(find.text('海嘯警報'), findsOneWidget);
          for (final broken in [
            Map.of(third)..remove('expires'),
            Map.of(lift)
              ..remove('expires')
              ..remove('type'),
          ]) {
            feed.cards = [broken];
            await refresh(tester);
            expect(find.byType(EventCardTile), findsNothing);
          }
          feed.cards = [third, {}];
          await refresh(tester);
          expect(find.text('海嘯警報'), findsNothing);
          expect(find.text(l10n.commonRetry), findsOneWidget);
          if (!synced) {
            final calibrated = AppTime.calibrations!.first;
            await AppTime.sync();
            await calibrated;
            await tester.pump();
            expect(find.byType(EventCardTile), findsNothing);
          }
          feed.cards = [lift, {}];
          await refresh(tester);
          expect(find.text('海嘯警報解除'), findsOneWidget);
          expect(find.text(l10n.eventStatusActive), findsNothing);
        },
      );
    }

    for (final (name, serial, original, update) in [
      ('tsunami_warning', 3, '海嘯警報', '海嘯警報解除'),
      ('earthquake_detection', 1, '強震監視器', '檢知取消'),
    ]) {
      testWidgets('$name update cannot carry forward the opposite warning', (
        tester,
      ) async {
        final previous = report(name, serial);
        final latest = report(name, serial + 1);
        clock.time = DateTime.fromMillisecondsSinceEpoch(
          latest['send']! as int,
          isUtc: true,
        );
        feed.cards = [previous];
        await _pump(tester, regions: regions, repo: repo);
        await finishRequest(tester);
        expect(find.text(original), findsOneWidget);
        final home = controller(tester);

        feed.cards = [Map.of(latest)..remove('subtitle')];
        await refresh(tester);
        expect(home.failure, isA<DecodeFailure>());
        expect(find.text(original), findsNothing);
        expect(find.text(update), findsOneWidget);
        expect(find.text(l10n.eventStatusActive), findsNothing);
        expect(home.events.single.serial, serial + 1);
        expect(
          home.events.single.expires!.millisecondsSinceEpoch,
          latest['expires'],
        );

        // A damaged title or display deadline must not revive the previous
        // warning. Only the same or a newer readable version can replace it.
        for (final damaged in [
          Map.of(latest)..remove('type'),
          {...latest, 'title': null},
          Map.of(latest)..remove('expires'),
          {...latest, 'expires': 'bad'},
          {...latest, 'type': ' ', 'expires': 'bad'},
          Map.of(latest)
            ..remove('type')
            ..remove('kind')
            ..remove('expires'),
          Map.of(latest)
            ..remove('type')
            ..remove('expires'),
        ]) {
          feed.cards = [previous];
          await refresh(tester);
          expect(find.text(original), findsOneWidget);
          feed.cards = [damaged];
          await refresh(tester);
          expect(home.failure, isA<DecodeFailure>());
          expect(find.byType(EventCardTile), findsNothing);
          expect(find.text(l10n.homeActiveEventsEmpty), findsNothing);
          expect(find.text(l10n.commonRetry), findsOneWidget);
          feed.cards = [
            {...latest, 'title': null},
          ];
          await refresh(tester);
          expect(find.byType(EventCardTile), findsNothing);
          feed.cards = [previous, {}];
          await refresh(tester);
          expect(find.text(original), findsNothing);
          feed.cards = [latest, {}];
          await refresh(tester);
          expect(find.text(update), findsOneWidget);
          expect(find.text(l10n.eventStatusActive), findsNothing);
          feed.cards = [damaged];
          await refresh(tester);
          expect(find.text(update), findsOneWidget);
        }
        // The update itself may be the only evidence of the event type.
        feed.cards = [
          {...previous, 'type': ''},
        ];
        await refresh(tester);
        expect(find.text(original), findsOneWidget);
        feed.cards = [
          {...latest, 'title': null},
        ];
        await refresh(tester);
        expect(find.byType(EventCardTile), findsNothing);
        expect(find.text(l10n.commonRetry), findsOneWidget);
      });

      testWidgets(
        '$name display time cannot prove an unknown report is in effect',
        (tester) async {
          feed.cards = [
            {
              ...wireWarning,
              'type': name.replaceAll('_', '.'),
              'title': update,
              'serial': serial + 1,
            }..remove('kind'),
          ];
          await _pump(tester, regions: regions, repo: repo);
          await finishRequest(tester);
          expect(find.text(update), findsOneWidget);
          expect(find.text(l10n.eventStatusActive), findsNothing);
        },
      );
    }

    testWidgets('an unidentified update cannot retire an ordinary warning', (
      tester,
    ) async {
      await _pump(tester, regions: regions, repo: repo);
      await finishRequest(tester);
      feed.cards = [
        {'id': 71, 'serial': 2, 'send': wireWarning['send']},
      ];
      await refresh(tester);
      expect(find.text('Test advisory'), findsOneWidget);
      expect(find.text(l10n.commonRetry), findsOneWidget);
    });

    testWidgets(
      'a damaged update ends an open warning without confirming all clear',
      (tester) async {
        feed.cards = [
          {...wireWarning, 'expires': kEventExpiresOpenMs},
        ];
        await _pump(tester, regions: regions, repo: repo);
        await finishRequest(tester);
        expect(find.text('Test advisory'), findsOneWidget);
        feed.cards = [
          {...wireWarning, 'kind': 'update', 'serial': 2, 'title': null},
        ];
        final home = controller(tester);
        await refresh(tester);
        expect(home.failure, isA<DecodeFailure>());
        expect(
          home.events.single.expires,
          DateTime.utc(2026, 12, 22, 9, 23, 10),
        );
        expect(find.text('Test advisory'), findsOneWidget);
        const remaining = Duration(seconds: 5);
        clock.time = clock.time.add(remaining);
        await tester.pump(remaining);
        expect(find.byType(EventCardTile), findsNothing);
        expect(find.text(l10n.commonFetchFailed), findsOneWidget);
        expect(find.text(l10n.homeActiveEventsEmpty), findsNothing);
        expect(feed.paths, hasLength(2));
      },
    );

    testWidgets(
      'withdrawal, a township switch and complete empty are authoritative',
      (tester) async {
        final second = {...wireWarning, 'id': 72, 'title': 'Second'};
        feed.cards.add(second);
        await _pump(tester, regions: regions, repo: repo);
        await finishRequest(tester);
        expect(find.byType(EventCardTile), findsNWidgets(2));
        feed.cards = [
          {...wireWarning, 'kind': 'cancel', 'serial': 2},
          {},
        ];
        await refresh(tester);
        expect(find.text('Test advisory'), findsNothing);
        expect(find.text('Second'), findsOneWidget);
        expect(find.text(l10n.commonRetry), findsOneWidget);
        final gate = Completer<void>();
        feed
          ..cards = [wireWarning]
          ..gate = gate;
        regions.setCurrentCode('200');
        await tester.pump(Duration.zero);
        expect(find.byType(EventCardTile), findsNothing);
        expect(find.text(l10n.homeActiveEventsEmpty), findsNothing);
        gate.complete();
        await finishRequest(tester);
        expect(feed.paths.last, '/api/v2/dpip/en/realtime/200');
        expect(find.text('Test advisory'), findsOneWidget);
        expect(find.text('Second'), findsNothing);
        feed.cards = [];
        await refresh(tester);
        expect(find.byType(EventCardTile), findsNothing);
        expect(find.text(l10n.commonFetchFailed), findsNothing);
        expect(find.text(l10n.homeActiveEventsEmpty), findsOneWidget);
      },
    );
  });

  testWidgets(
    'retired IDs at capacity keep retry visible until a complete feed arrives',
    (tester) async {
      await AppTime.sync();
      final regions = RegionStore(SettingsStore.inMemory())..select(0);
      addTearDown(regions.dispose);
      final repo = _Events()
        ..next = Ok(
          PartialEventCards([
            for (var i = 1; i <= 1024; i++)
              eventCard(id: i, send: clock.time, expires: clock.time),
          ]),
        );
      await _pump(tester, regions: regions, repo: repo);
      final home = tester
          .element(find.byType(HomeActiveEventsSection))
          .read<HomeActiveEventsController>();
      final incoming = _event(1025, 'New warning', 'Synthetic');
      repo.next = Ok(PartialEventCards([incoming]));
      await home.refresh();
      await tester.pump();
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(find.byType(EventCardTile), findsNothing);
      expect(find.text(l10n.homeActiveEventsEmpty), findsNothing);
      expect(find.text(l10n.commonFetchFailed), findsOneWidget);
      expect(find.text(l10n.commonRetry), findsOneWidget);

      repo.next = Ok([incoming]);
      await tester.tap(find.text(l10n.commonRetry));
      await tester.pump();
      expect(find.text('New warning'), findsOneWidget);
      expect(find.text(l10n.commonFetchFailed), findsNothing);
    },
  );

  testWidgets(
    'a late time calibration retires an offline warning without waiting for the device deadline',
    (tester) async {
      final regions = RegionStore(SettingsStore.inMemory())..select(0);
      addTearDown(regions.dispose);
      final repo = _Events()
        ..next = Ok([
          eventCard(
            send: clock.time,
            expires: clock.time.add(const Duration(hours: 1)),
          ),
        ]);
      await _pump(tester, regions: regions, repo: repo);
      repo.next = const Err(NetworkFailure('offline'));
      final context = tester.element(find.byType(HomeActiveEventsSection));
      await context.read<HomeActiveEventsController>().refresh();
      await tester.pump();
      expect(find.byType(EventCardTile), findsOneWidget);
      await AppTime.sync();
      await tester.pump();
      expect(find.byType(EventCardTile), findsNothing);
      expect(repo.calls, 2);
    },
  );

  testWidgets(
    'deadlines update the UI while pending and after failure without another request',
    (tester) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final regions = RegionStore(SettingsStore.inMemory())..select(0);
      addTearDown(regions.dispose);
      const tick = Duration(seconds: 5);
      final now = clock.time;
      final repo = _Events()
        ..next = Ok([
          eventCard(id: 1, title: 'First', send: now, expires: now.add(tick)),
          eventCard(
            id: 2,
            title: 'Second',
            send: now,
            expires: now.add(tick * 2),
          ),
        ]);
      await _pump(tester, regions: regions, repo: repo);
      expect(find.byType(EventCardTile), findsNWidgets(2));
      final gate = Completer<void>();
      repo
        ..gate = gate
        ..next = const Err(NetworkFailure('offline'));
      final context = tester.element(find.byType(HomeActiveEventsSection));
      final pending = context.read<HomeActiveEventsController>().refresh();
      await tester.pump();
      expect(find.byType(EventCardTile), findsNWidgets(2));
      clock.time = now.add(tick);
      await tester.pump(tick);
      expect(find.text('First'), findsNothing);
      expect(find.text('Second'), findsOneWidget);
      expect(find.byType(InlineLoading), findsOneWidget);
      gate.complete();
      await pending;
      await tester.pump();
      expect(find.text('First'), findsNothing);
      expect(find.text('Second'), findsOneWidget);
      expect(find.text(l10n.commonFetchFailed), findsOneWidget);
      clock.time = now.add(tick * 2);
      await tester.pump(tick);
      expect(find.byType(EventCardTile), findsNothing);
      expect(find.text(l10n.commonFetchFailed), findsOneWidget);
      expect(find.text(l10n.commonRetry), findsOneWidget);
      expect(find.text(l10n.homeActiveEventsEmpty), findsNothing);
      expect(repo.calls, 2);
      clock.time = now;
      await context.read<HomeActiveEventsController>().refresh();
      await tester.pump();
      expect(
        find.byType(EventCardTile),
        findsNothing,
        reason: 'clock rollback must not resurrect expired rows',
      );
    },
  );

  testWidgets('a press on a replaced row cannot open another warning', (
    tester,
  ) async {
    final regions = RegionStore(SettingsStore.inMemory())..select(0);
    addTearDown(regions.dispose);
    final repo = _Events()..next = Ok([_event(1, 'First', 'Notice')]);
    final taps = <int>[];
    await _pump(
      tester,
      regions: regions,
      repo: repo,
      list:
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
                KeyedSubtree(
                  key: ValueKey((regionCode, card.id)),
                  child: InkWell(
                    onTap: () => taps.add(card.id),
                    child: Text(card.title),
                  ),
                ),
            ],
          ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('First')),
    );
    final context = tester.element(find.byType(HomeActiveEventsSection));
    repo.next = Ok([_event(2, 'Second', 'Notice')]);
    await context.read<HomeActiveEventsController>().refresh();
    await tester.pump();
    expect(find.text('Second'), findsOneWidget);
    await gesture.up();
    expect(taps, isEmpty);
    await tester.tap(find.text('Second'));
    expect(taps, [2]);
  });

  testWidgets(
    'long retry labels leave room for the failure message at large type',
    (tester) async {
      const locale = Locale('fil');
      final l10n = await AppLocalizations.delegate.load(locale);
      final regions = RegionStore(SettingsStore.inMemory())..select(0);
      addTearDown(regions.dispose);
      final repo = _Events()..next = const Err(NetworkFailure('offline'));
      await _pump(
        tester,
        regions: regions,
        repo: repo,
        expanded: true,
        locale: locale,
        scale: 2.9,
        width: 288,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.text(l10n.commonFetchFailed)).width,
        greaterThan(100),
      );
      expect(find.bySemanticsLabel(l10n.commonRetry), findsOneWidget);
    },
  );

  testWidgets('failure, retry, then two notices', (tester) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final regions = RegionStore(SettingsStore.inMemory());
    addTearDown(regions.dispose);
    final repo = _Events()..next = const Err(NetworkFailure('down'));

    regions.select(0);
    await _pump(tester, regions: regions, repo: repo, expanded: true);
    await tester.pump();
    expect(find.text(l10n.homeActiveEventsEmpty), findsNothing);
    expect(find.text(l10n.commonFetchFailed), findsOneWidget);
    expect(find.text(l10n.commonRetry), findsOneWidget);
    expect(repo.calls, 1);

    repo.next = Ok([
      _event(1, 'Quake near Hualien', 'Felt widely'),
      _event(2, '', ''),
    ]);
    await tester.tap(find.text(l10n.commonRetry));
    await tester.pump();
    await tester.pump();
    expect(find.text('Quake near Hualien'), findsOneWidget);
    expect(find.text('Felt widely'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('09:05'), findsWidgets);
    expect(find.byType(EventCardTile), findsNWidgets(2));
    // Earthquakes carry no in-force state.
    expect(find.text(EventCardStatus.active.label(l10n)), findsNothing);
    expect(repo.calls, 2);
  });

  for (final expanded in [false, true]) {
    testWidgets(
      'same-town cards survive loading, failure and retry (expanded=$expanded)',
      (tester) async {
        final l10n = await AppLocalizations.delegate.load(const Locale('en'));
        final regions = RegionStore(SettingsStore.inMemory())
          ..setCurrentCode('433');
        addTearDown(regions.dispose);
        final repo = _Events()..next = Ok([_event(7, 'Warning', 'Active')]);
        await _pump(tester, regions: regions, repo: repo, expanded: expanded);
        final context = tester.element(find.byType(HomeActiveEventsSection));
        final controller = context.read<HomeActiveEventsController>();
        expect(find.text('Warning'), findsOneWidget);
        final gate = Completer<void>();
        repo
          ..gate = gate
          ..next = const Err(NetworkFailure('offline'));
        final pending = controller.refresh();
        await tester.pump();
        expect(find.byType(InlineLoading), findsOneWidget);
        expect(find.bySemanticsLabel(l10n.commonLoading), findsOneWidget);
        expect(find.text(l10n.commonLoading), findsNothing);
        expect(find.text('Warning'), findsOneWidget);
        expect(find.text(l10n.homeActiveEventsEmpty), findsNothing);
        gate.complete();
        await pending;
        await tester.pump();
        expect(find.byType(InlineLoading), findsNothing);
        expect(find.text('Warning'), findsOneWidget);
        expect(find.text(l10n.commonFetchFailed), findsOneWidget);
        expect(find.text(l10n.homeActiveEventsEmpty), findsNothing);
        expect(find.bySemanticsLabel(l10n.commonRetry), findsOneWidget);

        final retry = Completer<void>();
        repo
          ..gate = retry
          ..next = const Ok([]);
        await tester.tap(find.text(l10n.commonRetry));
        await tester.pump();
        expect(repo.calls, 3);
        expect(find.byType(InlineLoading), findsOneWidget);
        expect(find.text('Warning'), findsOneWidget);
        retry.complete();
        await tester.pump();
        await tester.pump();
        expect(find.byType(EventCardTile), findsNothing);
        expect(find.text(l10n.commonFetchFailed), findsNothing);
        expect(find.text(l10n.homeActiveEventsEmpty), findsOneWidget);
      },
    );

    testWidgets('a switch shows loading until success (expanded=$expanded)', (
      tester,
    ) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final regions = RegionStore(SettingsStore.inMemory())..select(0);
      addTearDown(regions.dispose);
      final repo = _Events()..next = Ok([_event(1, 'National', 'Notice')]);
      await _pump(tester, regions: regions, repo: repo, expanded: expanded);
      await tester.pump();
      expect(find.text('National'), findsOneWidget);
      expect(
        tester.widget<EventCardTile>(find.byType(EventCardTile)).regionCode,
        isNull,
      );

      final pending = Completer<void>();
      repo
        ..gate = pending
        ..next = const Ok([]);
      regions
        ..setCurrentCode('433')
        ..select(1);
      await tester.pump();
      expect(find.byType(EventCardTile), findsNothing);
      expect(find.text(l10n.commonLoading), findsOneWidget);
      expect(find.text(l10n.homeActiveEventsEmpty), findsNothing);
      expect(find.byIcon(Icons.check_circle_outline), findsNothing);
      pending.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text(l10n.homeActiveEventsEmpty), findsOneWidget);
      expect(find.text(l10n.commonLoading), findsNothing);

      repo
        ..gate = null
        ..next = Ok([_event(2, 'Local', 'Notice')]);
      regions.setCurrentCode('242');
      await tester.pump();
      await tester.pump();
      expect(find.text('Local'), findsOneWidget);
      expect(
        tester.widget<EventCardTile>(find.byType(EventCardTile)).regionCode,
        '242',
      );
      regions.setCurrentCode(null);
      await tester.pump();
      expect(find.byType(EventCardTile), findsNothing);
      expect(find.text(l10n.homeActiveEventsEmpty), findsNothing);
    });
  }

  testWidgets('partial feed shows valid warnings but cannot confirm empty', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final regions = RegionStore(SettingsStore.inMemory())..select(0);
    addTearDown(regions.dispose);
    final repo = _Events()
      ..next = Ok(PartialEventCards([_event(7, 'Warning', 'Active')]));
    await _pump(tester, regions: regions, repo: repo);
    expect(find.text('Warning'), findsOneWidget);
    expect(find.text(l10n.commonFetchFailed), findsOneWidget);
    final now = AppTime.utc;
    repo.next = Ok(
      PartialEventCards([
        eventCard(
          title: 'Expired',
          send: now.subtract(const Duration(hours: 1)),
          expires: now.subtract(const Duration(seconds: 1)),
        ),
        eventCard(
          id: 7,
          title: 'Cancelled',
          kind: EventReportKind.cancel,
          send: now,
          expiresOpen: true,
        ),
      ]),
    );
    final context = tester.element(find.byType(HomeActiveEventsSection));
    await context.read<HomeActiveEventsController>().refresh();
    await tester.pump();
    expect(find.text(l10n.commonFetchFailed), findsOneWidget);
    expect(find.text(l10n.homeActiveEventsEmpty), findsNothing);
    expect(find.byType(EventCardTile), findsNothing);
  });

  testWidgets('a card that has ended is not shown as active', (tester) async {
    await AppTime.sync();
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final regions = RegionStore(SettingsStore.inMemory());
    addTearDown(regions.dispose);
    final now = AppTime.utc;
    final repo = _Events()
      ..next = Ok([
        eventCard(
          title: 'Ended a minute ago',
          send: now.subtract(const Duration(hours: 1)),
          expires: now.subtract(const Duration(minutes: 1)),
        ),
      ]);

    regions.select(0);
    await _pump(tester, regions: regions, repo: repo);
    await tester.pump();
    expect(find.text('Ended a minute ago'), findsNothing);
    expect(find.text(l10n.homeActiveEventsEmpty), findsOneWidget);
  });
}
