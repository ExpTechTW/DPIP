/// The collapsed home sheet is the only place an active notice is a single
/// row. An empty feed that looks like a failure, or a retry that never asks
/// again, would hide a live warning or leave the sheet stuck on the empty line.
library;

import 'dart:async';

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
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_hazard.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/events/presentation/event_labels.dart';
import 'package:dpip/features/events/presentation/widgets/event_card_tile.dart';
import 'package:dpip/features/home/presentation/home_active_events_controller.dart';
import 'package:dpip/features/home/presentation/widgets/home_active_events_section.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../events/presentation/event_card_fixtures.dart';

class _Clock implements Clock, Elapsed, ServerTimeSource {
  DateTime time = DateTime.utc(2026, 1, 15, 4);

  @override
  DateTime now() => time;
  @override
  Duration get elapsed => Duration.zero;
  @override
  Future<Result<int>> serverTimeMs() async =>
      Ok(time.add(const Duration(hours: 2)).millisecondsSinceEpoch);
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

/// The row the app layer hands the section (see `app_router.dart`).
Widget _row(
  BuildContext context,
  EventCard card, {
  required String? regionCode,
  required Color foreground,
  required Color secondary,
}) => EventCardTile(
  card: card,
  regionCode: regionCode,
  compact: true,
  foreground: foreground,
  secondary: secondary,
);

Future<void> _pump(
  WidgetTester tester, {
  required RegionStore regions,
  required _Events repo,
  bool expanded = false,
  HomeEventRowBuilder row = _row,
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
        Provider<HomeEventRowBuilder>.value(value: row),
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
      row: (
        _,
        card, {
        required regionCode,
        required foreground,
        required secondary,
      }) => InkWell(onTap: () => taps.add(card.id), child: Text(card.title)),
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
