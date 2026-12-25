/// A card's row is where a reader decides whether an event still concerns
/// them, so its state label must never call a withdrawn or finished event
/// current, and a hazard this build does not know must still be listed.
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town_boundaries.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_hazard.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/events/presentation/event_hazard_style.dart';
import 'package:dpip/features/events/presentation/event_labels.dart';
import 'package:dpip/features/events/presentation/widgets/event_card_tile.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/features/events/presentation/event_map_focus.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../event_card_fixtures.dart';

late AppLocalizations _l10n;

/// Hands out one detail, once [gate] (when set) completes.
class _Events implements EventRepository {
  Result<EventCardDetail> next = const Err(NotFoundFailure('none'));
  Completer<void>? gate;
  final asked = <(int, String?)>[];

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
  }) async {
    asked.add((id, regionCode));
    await gate?.future;
    return next;
  }
}

/// Two townships side by side: 100 over 121.5–121.6 E, 103 over 121.6–121.7 E.
final _boundaries = TownBoundaries.fromDecoded({
  '100': {
    'b': [121.5, 25.0, 121.6, 25.1],
    'p': <Object>[],
  },
  '103': {
    'b': [121.6, 25.0, 121.7, 25.2],
    'p': <Object>[],
  },
});

/// What [_pump] wired up: the detail the tile reads, and every opening of the
/// event map route.
typedef _Harness = ({_Events events, List<GoRouterState> maps});

/// Pumps [card] in a router whose event map route records what it was opened
/// with.
Future<_Harness> _pump(
  WidgetTester tester,
  EventCard card, {
  String? regionCode,
  Future<TownBoundaries>? boundaries,
}) async {
  final maps = <GoRouterState>[];
  final events = _Events();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: EventCardTile(card: card, regionCode: regionCode),
        ),
      ),
      GoRoute(
        path: AppRoutes.eventMapPath,
        name: AppRoutes.eventMap,
        builder: (_, state) {
          maps.add(state);
          return const Scaffold(body: Text('map'));
        },
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<EventRepository>.value(value: events),
        Provider<Future<TownBoundaries>>.value(
          value: boundaries ?? Future.value(_boundaries),
        ),
      ],
      child: MaterialApp.router(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (events: events, maps: maps);
}

void main() {
  setUpAll(() async {
    _l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  final now = AppTime.utc;

  testWidgets('a card in force reads "in effect"', (tester) async {
    await _pump(
      tester,
      eventCard(
        send: now.subtract(const Duration(hours: 1)),
        expires: now.add(const Duration(hours: 2)),
      ),
    );
    expect(find.text(_l10n.eventStatusActive), findsOneWidget);
    expect(find.text('Heavy rain advisory'), findsOneWidget);
    expect(find.text('Taipei City'), findsOneWidget);
    expect(find.byIcon(EventHazard.heavyRain.icon), findsOneWidget);
    // The first report carries no report number.
    expect(find.textContaining(_l10n.eventReportSerial(1)), findsNothing);
  });

  testWidgets('a cancelled card reads "cancelled", never "ended"', (
    tester,
  ) async {
    await _pump(
      tester,
      eventCard(
        serial: 3,
        kind: EventReportKind.cancel,
        send: now.subtract(const Duration(minutes: 10)),
        expires: now.subtract(const Duration(minutes: 10)),
      ),
    );
    expect(find.text(_l10n.eventStatusCancelled), findsOneWidget);
    expect(find.text(_l10n.eventStatusEnded), findsNothing);
    expect(find.text(_l10n.eventStatusActive), findsNothing);
  });

  testWidgets('a cancellation wins even while the end time is ahead', (
    tester,
  ) async {
    await _pump(
      tester,
      eventCard(
        kind: EventReportKind.cancel,
        send: now.subtract(const Duration(minutes: 10)),
        expires: now.add(const Duration(hours: 1)),
      ),
    );
    expect(find.text(_l10n.eventStatusCancelled), findsOneWidget);
    expect(find.text(_l10n.eventStatusActive), findsNothing);
  });

  testWidgets('an open end time reads "no end time yet"', (tester) async {
    await _pump(
      tester,
      eventCard(
        hazard: EventHazard.tsunami,
        type: 'tsunami.warning',
        send: now.subtract(const Duration(days: 2)),
        expiresOpen: true,
      ),
    );
    expect(find.text(_l10n.eventStatusOpenEnded), findsOneWidget);
    expect(find.text(_l10n.eventStatusEnded), findsNothing);
  });

  testWidgets('a card past its end time reads "ended"', (tester) async {
    await _pump(
      tester,
      eventCard(
        send: now.subtract(const Duration(days: 1)),
        expires: now.subtract(const Duration(hours: 1)),
      ),
    );
    expect(find.text(_l10n.eventStatusEnded), findsOneWidget);
    expect(find.text(_l10n.eventStatusActive), findsNothing);
  });

  testWidgets('a card with no end time at all is not shown as in force', (
    tester,
  ) async {
    await _pump(
      tester,
      eventCard(send: now.subtract(const Duration(hours: 1))),
    );
    expect(find.text(_l10n.eventStatusEnded), findsOneWidget);
  });

  testWidgets('an earthquake shows no in-force state', (tester) async {
    for (final (expires, open) in [
      (now.add(const Duration(hours: 2)), false),
      (now.subtract(const Duration(hours: 1)), false),
      (null, true),
    ]) {
      await _pump(
        tester,
        eventCard(
          type: 'earthquake',
          hazard: EventHazard.earthquake,
          title: 'Earthquake report',
          send: now.subtract(const Duration(hours: 2)),
          expires: expires,
          expiresOpen: open,
        ),
      );
      expect(find.text('Earthquake report'), findsOneWidget);
      for (final label in [
        _l10n.eventStatusActive,
        _l10n.eventStatusEnded,
        _l10n.eventStatusOpenEnded,
      ]) {
        expect(find.text(label), findsNothing, reason: '$expires $open');
      }
    }
  });

  testWidgets('an informational tsunami card shows no in-force state', (
    tester,
  ) async {
    for (final type in ['tsunami_note', 'tsunami.info']) {
      await _pump(
        tester,
        eventCard(
          type: type,
          hazard: EventHazard.tsunami,
          title: 'Tsunami information',
          send: now.subtract(const Duration(hours: 1)),
          expires: now.add(const Duration(hours: 23)),
        ),
      );
      expect(find.text('Tsunami information'), findsOneWidget);
      expect(find.text(_l10n.eventStatusActive), findsNothing, reason: type);
    }
  });

  testWidgets('only types the upstream gives a time range show a state', (
    tester,
  ) async {
    // The server's own display periods: no state, whatever the end time says.
    for (final (type, hazard) in [
      ('heavy_rain.short', EventHazard.heavyRain),
      ('heavy_rain.short_extreme', EventHazard.heavyRain),
      ('wind.strong', EventHazard.wind),
      ('wind.damaging', EventHazard.wind),
      ('thunderstorm.lightning', EventHazard.thunderstorm),
      ('river_rise.watch', EventHazard.riverRise),
      ('river_rise.warning', EventHazard.riverRise),
      ('fog.visibility', EventHazard.fog),
      ('seawave', EventHazard.swell),
      ('announcement', EventHazard.announcement),
      ('some.future_type', EventHazard.unknown),
    ]) {
      await _pump(
        tester,
        eventCard(
          type: type,
          hazard: hazard,
          title: 'Display period',
          send: now.subtract(const Duration(hours: 1)),
          expires: now.add(const Duration(hours: 2)),
        ),
      );
      expect(find.text('Display period'), findsOneWidget);
      expect(find.text(_l10n.eventStatusActive), findsNothing, reason: type);
    }

    // Upstream ranges: CWA advisories, NCDR CAP alerts.
    for (final (type, hazard) in [
      ('extremely-torrential-rain', EventHazard.heavyRain),
      ('thunderstorm', EventHazard.thunderstorm),
      ('reservoirDischarge', EventHazard.damRelease),
      ('workSchlClos', EventHazard.closure),
    ]) {
      await _pump(
        tester,
        eventCard(
          type: type,
          hazard: hazard,
          title: 'Upstream range',
          send: now.subtract(const Duration(hours: 1)),
          expires: now.add(const Duration(hours: 2)),
        ),
      );
      expect(find.text(_l10n.eventStatusActive), findsOneWidget, reason: type);
    }
  });

  testWidgets('a cancellation still reads "cancelled" outside the list', (
    tester,
  ) async {
    await _pump(
      tester,
      eventCard(
        kind: EventReportKind.cancel,
        type: 'wind.strong',
        hazard: EventHazard.wind,
        send: now.subtract(const Duration(minutes: 10)),
        expires: now.subtract(const Duration(minutes: 10)),
      ),
    );
    expect(find.text(_l10n.eventStatusCancelled), findsOneWidget);
  });

  testWidgets('a cancelled earthquake still reads "cancelled"', (tester) async {
    await _pump(
      tester,
      eventCard(
        kind: EventReportKind.cancel,
        type: 'earthquake.eew',
        hazard: EventHazard.earthquake,
        send: now.subtract(const Duration(minutes: 10)),
        expires: now.subtract(const Duration(minutes: 10)),
      ),
    );
    expect(find.text(_l10n.eventStatusCancelled), findsOneWidget);
  });

  testWidgets('the second report on shows its number', (tester) async {
    await _pump(
      tester,
      eventCard(
        serial: 4,
        kind: EventReportKind.update,
        send: now.subtract(const Duration(hours: 1)),
        expires: now.add(const Duration(hours: 1)),
      ),
    );
    expect(
      find.text(
        '${_l10n.eventHazardHeavyRain} · ${_l10n.eventReportSerial(4)}',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a card in its original text carries the untranslated tag', (
    tester,
  ) async {
    await _pump(
      tester,
      eventCard(
        send: now.subtract(const Duration(hours: 1)),
        expires: now.add(const Duration(hours: 1)),
        lang: 'zh-TW',
        requestedLang: 'en',
      ),
    );
    expect(find.text(_l10n.eventUntranslatedTag), findsOneWidget);
  });

  testWidgets('a translated card has no untranslated tag', (tester) async {
    await _pump(
      tester,
      eventCard(
        send: now.subtract(const Duration(hours: 1)),
        expires: now.add(const Duration(hours: 1)),
        requestedLang: 'en',
      ),
    );
    expect(find.text(_l10n.eventUntranslatedTag), findsNothing);
  });

  testWidgets('an unknown hazard is listed with the warning mark', (
    tester,
  ) async {
    await _pump(
      tester,
      eventCard(
        hazard: EventHazard.fromCode('meteor_shower'),
        hazardCode: 'meteor_shower',
        type: 'meteor_shower.watch',
        title: 'Something new',
        send: now.subtract(const Duration(hours: 1)),
        expires: now.add(const Duration(hours: 1)),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Something new'), findsOneWidget);
    expect(find.text(_l10n.eventHazardOther), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_outlined), findsOneWidget);
  });

  testWidgets('a tap opens the event map, then draws its townships', (
    tester,
  ) async {
    final harness = await _pump(
      tester,
      eventCard(
        id: 1800000001,
        send: now.subtract(const Duration(hours: 1)),
        expires: now.add(const Duration(hours: 1)),
      ),
      regionCode: '100',
    );
    final events = harness.events
      ..gate = Completer<void>()
      ..next = Ok(
        EventCardDetail(
          lang: 'en',
          reports: [
            eventReport(
              id: 1800000001,
              serial: 1,
              send: now.subtract(const Duration(hours: 1)),
              area: const [100, 103],
            ),
          ],
        ),
      );
    await tester.tap(find.byType(EventCardTile));
    await tester.pumpAndSettle();

    // On its map at once, with the area still on its way.
    expect(find.text('map'), findsOneWidget);
    expect(harness.maps, hasLength(1));
    final route = harness.maps.single;
    expect(route.pathParameters['id'], '1800000001');
    expect(route.uri.queryParameters['region'], '100');
    final handoff = (route.extra! as EventMapRequest).handoff;
    final loading = handoff.focus!;
    expect(loading.id, 1800000001);
    expect(loading.regionCode, '100');
    expect(loading.loading, isTrue);
    expect(loading.hasArea, isFalse);
    expect(events.asked, [(1800000001, '100')]);

    events.gate!.complete();
    await tester.pumpAndSettle();
    final resolved = handoff.focus!;
    expect(resolved.loading, isFalse);
    expect(resolved.townCodes, [100, 103]);
    // Both townships' boxes, 60% of the span wider on every side.
    final bounds = resolved.bounds!;
    expect(bounds.southwest.longitude, closeTo(121.38, 1e-9));
    expect(bounds.northeast.longitude, closeTo(121.82, 1e-9));
    expect(bounds.southwest.latitude, closeTo(24.88, 1e-9));
    expect(bounds.northeast.latitude, closeTo(25.32, 1e-9));
  });

  testWidgets('a failed detail leaves the banner saying so, not loading', (
    tester,
  ) async {
    final harness = await _pump(
      tester,
      eventCard(
        send: now.subtract(const Duration(hours: 1)),
        expires: now.add(const Duration(hours: 1)),
      ),
    );
    await tester.tap(find.byType(EventCardTile));
    await tester.pumpAndSettle();
    final focus =
        (harness.maps.single.extra! as EventMapRequest).handoff.focus!;
    expect(focus.loading, isFalse);
    expect(focus.failed, isTrue);
    expect(focus.bounds, isNull);
  });

  testWidgets('boundaries that fail to load end the loading as a failure', (
    tester,
  ) async {
    final harness = await _pump(
      tester,
      eventCard(
        send: now.subtract(const Duration(hours: 1)),
        expires: now.add(const Duration(hours: 1)),
      ),
      boundaries: Future<TownBoundaries>.error(StateError('no boundaries'))
        ..ignore(),
    );
    harness.events.next = Ok(
      EventCardDetail(
        lang: 'en',
        reports: [
          eventReport(
            id: 1,
            serial: 1,
            send: now.subtract(const Duration(hours: 1)),
            area: const [100],
          ),
        ],
      ),
    );
    await tester.tap(find.byType(EventCardTile));
    await tester.pumpAndSettle();
    final focus =
        (harness.maps.single.extra! as EventMapRequest).handoff.focus!;
    expect(tester.takeException(), isNull);
    expect(focus.loading, isFalse);
    expect(focus.failed, isTrue);
  });

  test('every hazard has an icon, a tone and a label', () {
    for (final hazard in EventHazard.values) {
      expect(hazard.label(_l10n), isNotEmpty, reason: hazard.name);
      expect(hazard.icon, isNotNull, reason: hazard.name);
      expect(hazard.tone, isNotNull, reason: hazard.name);
    }
    // Reserved codes keep the "other" name but draw their own picture; an
    // unknown code is a warning triangle.
    expect(EventHazard.typhoon.label(_l10n), _l10n.eventHazardOther);
    expect(EventHazard.typhoon.icon, isNot(EventHazard.unknown.icon));
    expect(EventHazard.unknown.icon, Icons.warning_amber_outlined);
    expect(EventHazard.earthquake.tone, EventHazardTone.seismic);
  });

  group('eventTimeLabel', () {
    // 2026-11-27 12:00 Taipei.
    final noon = DateTime.utc(2026, 11, 27, 4);

    test('the same Taipei day is a clock time', () {
      expect(
        eventTimeLabel(
          DateTime.utc(2026, 11, 26, 16, 30),
          nowUtc: noon,
          locale: 'en_US',
        ),
        '00:30',
      );
    });

    test('an earlier day carries its date', () {
      expect(
        eventTimeLabel(
          DateTime.utc(2026, 11, 26, 15, 59),
          nowUtc: noon,
          locale: 'en_US',
        ),
        '11/26 23:59',
      );
    });
  });
}
