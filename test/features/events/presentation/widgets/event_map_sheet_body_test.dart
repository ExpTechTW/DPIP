/// The event map's sheet is the card's detail, from the request that drew the
/// area: the list heading stands in until it lands, and a failure can be
/// retried — which asks again and redraws the area from the new answer.
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town_boundaries.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/events/presentation/event_map_focus.dart';
import 'package:dpip/features/events/presentation/widgets/event_map_sheet_body.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/map_event_handoff.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../event_card_fixtures.dart';

late AppLocalizations _l10n;

class _Events implements EventRepository {
  Result<EventCardDetail> next = const Err(NotFoundFailure('none'));
  int asked = 0;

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
    asked++;
    return next;
  }
}

MapEventFocus _loading() => const MapEventFocus(
  id: 7,
  title: 'Heavy rain advisory',
  subtitle: 'Taipei City',
  icon: Icons.warning_amber_outlined,
  loading: true,
);

EventCardDetail _detail() => EventCardDetail(
  lang: 'en',
  reports: [
    eventReport(
      id: 7,
      serial: 1,
      title: 'Heavy rain advisory (detail)',
      send: AppTime.utc.subtract(const Duration(hours: 1)),
      area: const [100],
    ),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  EventMapRequest request,
  _Events events,
) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<EventRepository>.value(value: events),
        Provider<Future<TownBoundaries>>.value(
          value: Future.value(
            TownBoundaries.fromDecoded({
              '100': {
                'b': [121.5, 25.0, 121.6, 25.1],
                'p': <Object>[],
              },
            }),
          ),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ListenableBuilder(
            listenable: request.handoff,
            builder: (_, _) => SingleChildScrollView(
              child: EventMapSheetBody(
                request: request,
                focus: request.handoff.focus!,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    _l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets('the heading stands in until the detail lands', (tester) async {
    final pending = Completer<Result<EventCardDetail>>();
    final request = EventMapRequest(
      handoff: MapEventHandoff()..show(_loading()),
      detail: pending.future,
    );
    await _pump(tester, request, _Events());
    expect(find.text('Heavy rain advisory'), findsOneWidget);
    expect(find.text(_l10n.commonLoading), findsOneWidget);

    pending.complete(Ok(_detail()));
    await tester.pumpAndSettle();
    expect(find.text('Heavy rain advisory (detail)'), findsWidgets);
    expect(find.text(_l10n.eventDetailReports), findsOneWidget);
  });

  testWidgets('a failure can be retried, and the area follows', (tester) async {
    final handoff = MapEventHandoff()..show(_loading());
    handoff.resolve(_loading().withFailure());
    final events = _Events()..next = Ok(_detail());
    final request = EventMapRequest(
      handoff: handoff,
      detail: Future.value(const Err(NotFoundFailure('gone'))),
    );
    await _pump(tester, request, events);
    await tester.pumpAndSettle();
    expect(find.text(_l10n.mapEventAreaFailed), findsOneWidget);

    await tester.tap(find.text(_l10n.commonRetry));
    await tester.pumpAndSettle();
    expect(events.asked, 1);
    expect(find.text('Heavy rain advisory (detail)'), findsWidgets);
    expect(handoff.focus!.townCodes, [100]);
    expect(handoff.focus!.failed, isFalse);
  });
}
