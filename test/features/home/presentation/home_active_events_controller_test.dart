/// The collapsed sheet lists the events for the area the user is on. Showing
/// the national feed when GPS has no town is as misleading as dropping a
/// still-active warning just because a same-town refresh failed.
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/server_clock.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_card_json.dart';
import 'package:dpip/features/events/domain/event_hazard.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/home/presentation/home_active_event_snapshot.dart';
import 'package:dpip/features/home/presentation/home_active_events_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../events/presentation/event_card_fixtures.dart';

class _Clock extends Fake implements ServerClock {
  @override
  bool get isSynced => true;

  @override
  Stream<void> get calibrations => const Stream.empty();

  @override
  DateTime now() => DateTime.utc(2026, 5);
}

final _quake = eventCard(
  id: 7,
  hazard: EventHazard.earthquake,
  type: 'earthquake.eew',
  title: 'Quake',
  subtitle: 'Felt widely',
  send: AppTime.utc.subtract(const Duration(minutes: 5)),
  expires: AppTime.utc.add(const Duration(days: 1)),
);

class _Events implements EventRepository {
  _Events(this.active);

  Result<List<EventCard>> active;
  Completer<void>? gate;
  String? lastCode;
  int calls = 0;
  bool throwOnFetch = false;

  @override
  Future<Result<List<EventCard>>> activeEvents({String? regionCode}) async {
    calls++;
    if (throwOnFetch) throw StateError('unexpected fetch error');
    lastCode = regionCode;
    final value = active;
    final gate = this.gate;
    if (gate != null) await gate.future;
    return value;
  }

  @override
  Future<Result<List<EventCard>>> events({String? regionCode}) async =>
      const Ok([]);

  @override
  Future<Result<EventCardDetail>> detail({
    required int id,
    String? regionCode,
  }) async => const Err(NetworkFailure('unused'));
}

void main() {
  setUp(() => AppTime.install(_Clock()));

  test('repairing an expired revision before sync cannot revive it on device rollback', () {
    final device = AppTime.utc;
    final server = device.subtract(const Duration(seconds: 5));
    final original = eventCard(send: server, expiresOpen: true);
    final repaired = eventCard(serial: 2, send: server, expires: device);
    for (final previous in [null, original]) {
      final snapshot = HomeActiveEventSnapshot(awaitingCalibration: true);
      snapshot.replace([?previous], device);
      snapshot.replace(
        PartialEventCards(
          [],
          deadlines: [
            (id: 1, revision: (serial: 2, send: server), expires: device),
          ],
        ),
        device,
      );
      snapshot.replace(PartialEventCards([repaired]), server);
      expect(snapshot.events(server), isEmpty);
      snapshot.confirmTime(server);
      expect(snapshot.events(server), [repaired]);
    }
  });

  test(
    'provisional expiry belongs to the displayed revision, not a later renewal',
    () {
      final device = AppTime.utc;
      final server = device.subtract(const Duration(minutes: 1));
      final snapshot = HomeActiveEventSnapshot(awaitingCalibration: true);
      snapshot.replace([eventCard(send: server, expires: device)], device);
      expect(snapshot.events(device), isEmpty);
      snapshot.replace(
        PartialEventCards(
          [],
          deadlines: [
            (id: 1, revision: (serial: 2, send: device), expires: null),
          ],
        ),
        device,
      );
      expect(snapshot.events(device), isEmpty);
      final renewal = eventCard(serial: 2, send: device, expiresOpen: true);
      snapshot.replace(PartialEventCards([renewal]), device);
      expect(snapshot.events(device), [renewal]);
      snapshot.confirmTime(server);
      expect(snapshot.events(server), [renewal]);
    },
  );

  test('an unreadable open update blocks an older partial without extending the previous text', () {
    final now = AppTime.utc;
    final soon = now.add(const Duration(seconds: 5));
    final end = now.add(const Duration(minutes: 1));
    final damaged = EventCardList.fromJson({
      'lang': 'en',
      'cards': [
        {
          'id': 1,
          'serial': 3,
          'kind': 'update',
          'type': 'heavy-rain',
          'status': 1,
          'author': 'test',
          'lang': 'en',
          'title': null,
          'subtitle': 'Synthetic',
          'send': now.millisecondsSinceEpoch,
          'expires': kEventExpiresOpenMs,
        },
        {'id': 9, 'kind': 'cancel'},
      ],
    }, realtime: true);
    expect(damaged.cards, isA<PartialEventCards>());
    final stale = eventCard(send: now, serial: 2, expires: soon);
    final readable = eventCard(send: now, serial: 3, expiresOpen: true);
    for (final original in [
      eventCard(send: now, expiresOpen: true),
      eventCard(send: now, expires: end),
      null,
    ]) {
      final snapshot = HomeActiveEventSnapshot();
      snapshot.replace([?original], now);
      snapshot.replace(damaged.cards, now);
      snapshot.replace(PartialEventCards([stale]), now);
      expect(snapshot.events(soon), [?original]);
      expect(snapshot.expire(soon), original?.expires);
      expect(snapshot.events(end), [
        if (original != null && original.expiresOpen) original,
      ]);
      snapshot.replace(PartialEventCards([readable]), end);
      expect(snapshot.events(end), [readable]);
      expect(snapshot.expire(end), isNull);
    }
  });

  test('a readable renewal owns its later deadline even if its text was initially broken', () {
    final now = AppTime.utc;
    final first = now.add(const Duration(minutes: 1));
    final second = now.add(const Duration(minutes: 2));
    final original = eventCard(send: now, expires: first);
    final renewal = eventCard(send: now, serial: 2, expires: second);
    for (final instant in [now, first]) {
      final snapshot = HomeActiveEventSnapshot();
      snapshot.replace([original], now);
      snapshot.replace(
        PartialEventCards(
          [],
          deadlines: [
            (id: 1, revision: (serial: 2, send: now), expires: second),
          ],
        ),
        now,
      );
      expect(snapshot.events(now).single.expires, first);
      if (instant == first) expect(snapshot.events(first), isEmpty);
      snapshot.replace(PartialEventCards([renewal]), instant);
      expect(snapshot.events(first), [renewal]);
      expect(snapshot.events(second), isEmpty);
    }
  });

  test('same-version translations may shorten but cannot extend or reopen a report', () {
    final snapshot = HomeActiveEventSnapshot();
    final now = AppTime.utc;
    final first = now.add(const Duration(seconds: 30));
    final later = now.add(const Duration(minutes: 5));
    snapshot.replace([eventCard(send: now, expires: first)], now);
    final translated = eventCard(send: now, lang: 'ja', expires: later);
    snapshot.replace(PartialEventCards([translated]), now);
    expect(snapshot.events(now).single.lang, 'ja');
    expect(snapshot.events(now).single.expires, first);
    expect(snapshot.events(first), isEmpty);
    snapshot.replace(
      PartialEventCards(
        [],
        deadlines: [(id: 1, revision: (serial: 1, send: now), expires: later)],
      ),
      first,
    );
    snapshot.replace(PartialEventCards([translated]), first);
    expect(snapshot.events(first), isEmpty);
    snapshot.replace([translated], first);
    expect(snapshot.events(first), [
      translated,
    ], reason: 'complete responses are authoritative');
  });

  test('partial streams cannot grow forever or evict withdrawals, complete lists recover', () {
    final now = AppTime.utc;
    final snapshot = HomeActiveEventSnapshot();
    EventCard open(int id) => eventCard(id: id, send: now, expiresOpen: true);
    snapshot.replace([open(0), open(1)], now);
    snapshot.replace(PartialEventCards([], cancelledIds: {0}), now);
    for (var i = 2; i < 1100; i++) {
      snapshot.replace(PartialEventCards([open(i)]), now);
    }
    expect(snapshot.events(now).length, lessThanOrEqualTo(1024));
    expect(snapshot.events(now).last.id, 1);
    snapshot.replace(
      PartialEventCards([], cancelledIds: {for (var i = 2; i < 1100; i++) i}),
      now,
    );
    snapshot.replace(PartialEventCards([open(0), open(2000)]), now);
    expect(snapshot.events(now).single.id, 1);
    snapshot.replace([open(2000)], now);
    expect(snapshot.events(now).single.id, 2000);
  });

  test('unrenderable updates bound deadlines and versions even before a readable row', () {
    final now = AppTime.utc;
    final snapshot = HomeActiveEventSnapshot();
    final end = now.add(const Duration(minutes: 1));
    final old = eventCard(id: 7, send: now, expiresOpen: true);
    final expires = (id: 7, revision: (serial: 3, send: now), expires: end);
    final partial = PartialEventCards([], deadlines: [expires]);
    snapshot.replace([old], now);
    snapshot.replace(partial, now);
    final card = snapshot.events(now).single;
    expect(card.expiresOpen, isFalse);
    expect(card.expires, end);
    snapshot.replace(
      PartialEventCards([
        eventCard(id: 7, serial: 2, send: now, expiresOpen: true),
      ]),
      now,
    );
    expect(snapshot.events(end), isEmpty);
    snapshot.clear();
    snapshot.replace(partial, end);
    snapshot.replace(PartialEventCards([old]), end);
    expect(snapshot.events(end), isEmpty);
    snapshot.replace([eventCard(id: 7, send: now, expires: end)], now);
    snapshot.replace(
      PartialEventCards(
        [],
        deadlines: [
          (
            id: 7,
            revision: expires.revision,
            expires: end.add(const Duration(days: 1)),
          ),
        ],
      ),
      now,
    );
    snapshot.replace(
      PartialEventCards([
        eventCard(id: 7, serial: 2, send: now, expiresOpen: true),
      ]),
      now,
    );
    expect(snapshot.events(end), isEmpty);
  });

  test('a region listener before the controller cannot read A under B or trigger duplicate loads', () async {
    final regions = RegionStore(SettingsStore.inMemory())
      ..setCurrentCode('433');
    final repo = _Events(Ok([_quake]));
    late HomeActiveEventsController controller;
    late List<EventCard> seen;
    regions.addListener(() {
      seen = controller.events;
      unawaited(controller.refresh());
    });
    controller = HomeActiveEventsController(repo, regions);
    addTearDown(controller.dispose);
    await pumpEventQueue();
    repo.active = const Ok([]);
    regions.setCurrentCode('242');
    expect(seen, isEmpty);
    expect(repo.calls, 2);
    await pumpEventQueue();
    expect(controller.events, isEmpty);
  });

  test('dispose between completion and its continuation cannot replace the snapshot', () async {
    final regions = RegionStore(SettingsStore.inMemory())..select(0);
    final repo = _Events(Ok([_quake]));
    final controller = HomeActiveEventsController(repo, regions);
    await pumpEventQueue();
    final gate = Completer<void>();
    repo
      ..gate = gate
      ..active = const Ok([]);
    final pending = controller.refresh();
    gate.complete();
    controller.dispose();
    await pending;
    expect(controller.events, [_quake]);
    expect(controller.failure, isNull);
  });

  test('a shorter unreadable update still ends an open warning', () async {
    final regions = RegionStore(SettingsStore.inMemory())..select(0);
    final initial = eventCard(
      id: 7,
      send: DateTime.utc(2025),
      expiresOpen: true,
    );
    final repo = _Events(Ok([initial]));
    final controller = HomeActiveEventsController(repo, regions);
    addTearDown(controller.dispose);
    await pumpEventQueue();
    final partial = EventCardList.fromJson({
      'lang': 'en',
      'cards': [
        {
          'id': 7,
          'serial': 2,
          'kind': 'update',
          'title': null,
          'send': DateTime.utc(2025, 2).millisecondsSinceEpoch,
          'expires': DateTime.utc(2025, 3).millisecondsSinceEpoch,
        },
      ],
    }, realtime: true);
    repo.active = Ok(partial.cards);
    await controller.refresh();
    expect(controller.events, isEmpty);
    expect(controller.failure, isA<DecodeFailure>());
  });

  test('same serial older send cannot undo a later end or renewal', () async {
    final regions = RegionStore(SettingsStore.inMemory())..select(0);
    final sent = DateTime.utc(2025);
    final old = eventCard(send: sent, expiresOpen: true);
    final ended = eventCard(
      send: sent.add(const Duration(hours: 1)),
      expires: sent,
    );
    final repo = _Events(Ok([ended]));
    final controller = HomeActiveEventsController(repo, regions);
    addTearDown(controller.dispose);
    await pumpEventQueue();
    repo.active = Ok(PartialEventCards([old]));
    await controller.refresh();
    expect(controller.events, isEmpty);
    final renewal = eventCard(send: DateTime.utc(2025, 2), expiresOpen: true);
    repo.active = Ok(PartialEventCards([renewal, ended]));
    await controller.refresh();
    expect(controller.events, [renewal]);
  });

  test(
    'cancellation and complete empty both defeat older same-town successes',
    () async {
      final regions = RegionStore(SettingsStore.inMemory())
        ..setCurrentCode('433');
      final repo = _Events(Ok([_quake]));
      final controller = HomeActiveEventsController(repo, regions);
      addTearDown(controller.dispose);
      await pumpEventQueue();
      for (final result in [
        PartialEventCards([
          eventCard(id: 7, kind: EventReportKind.cancel, send: _quake.send),
        ]),
        <EventCard>[],
      ]) {
        final gate = Completer<void>();
        repo
          ..gate = gate
          ..active = Ok([_quake]);
        final old = controller.refresh();
        repo
          ..gate = null
          ..active = Ok(result);
        await controller.refresh();
        gate.complete();
        await old;
        expect(controller.events, isEmpty);
        expect(controller.failure != null, result is PartialEventCards);
      }
    },
  );

  test(
    'same township across sources shares the pending generation until GPS loss',
    () async {
      final regions = RegionStore(SettingsStore.inMemory())
        ..setCurrentCode('433')
        ..addSaved('433');
      final repo = _Events(Ok([_quake]));
      final controller = HomeActiveEventsController(repo, regions);
      addTearDown(controller.dispose);
      await pumpEventQueue();
      final gate = Completer<void>();
      repo.gate = gate;
      final pending = controller.refresh();
      regions.select(2);
      expect(controller.events, [_quake]);
      regions.select(1);
      expect(controller.events, [_quake]);
      expect(repo.calls, 2);
      regions.setCurrentCode(null);
      expect(controller.hasArea, isFalse);
      expect(controller.events, isEmpty);
      gate.complete();
      await pending;
      expect(controller.events, isEmpty);
      expect(repo.calls, 2);
    },
  );

  test(
    'thrown fetch, failed retry, recovery and late callback after disposal',
    () async {
      final regions = RegionStore(SettingsStore.inMemory())..select(0);
      final repo = _Events(Ok([_quake]));
      final controller = HomeActiveEventsController(repo, regions);
      await pumpEventQueue();
      repo.throwOnFetch = true;
      await controller.refresh();
      expect(controller.failure, isA<UnexpectedFailure>());
      expect(controller.loading, isFalse);
      expect(controller.events, [_quake]);
      repo
        ..throwOnFetch = false
        ..active = const Err(TimeoutFailure('timeout'));
      await controller.refresh();
      expect(controller.failure, isA<TimeoutFailure>());
      expect(controller.events, [_quake]);
      repo.active = const Ok([]);
      await controller.refresh();
      expect(controller.events, isEmpty);
      expect(controller.failure, isNull);
      final retry = controller.refresh;
      controller.dispose();
      await retry();
      expect(repo.calls, 4);
    },
  );

  test(
    'missing GPS clears nationwide notices even if the return fails',
    () async {
      final regions = RegionStore(SettingsStore.inMemory())..select(0);
      final repo = _Events(Ok([_quake]));
      final controller = HomeActiveEventsController(repo, regions);
      await pumpEventQueue();
      expect(repo.lastCode, isNull);
      expect(controller.events.single.title, 'Quake');
      expect(controller.loading, isFalse);

      regions.setCurrentCode(null);
      regions.select(1);
      await pumpEventQueue();
      expect(controller.events, isEmpty);
      expect(controller.failure, isNull);

      repo.active = const Err(NetworkFailure('down'));
      regions.select(0);
      await controller.refresh();
      expect(controller.failure, isA<NetworkFailure>());
      expect(controller.events, isEmpty);
      controller.dispose();
    },
  );

  test(
    'same-town revalidation retains warnings until a complete replacement',
    () async {
      final regions = RegionStore(SettingsStore.inMemory())
        ..setCurrentCode('433');
      final repo = _Events(Ok([_quake]));
      final controller = HomeActiveEventsController(repo, regions);
      addTearDown(controller.dispose);
      await pumpEventQueue();
      final gate = Completer<void>();
      final replacement = eventCard(
        id: 8,
        send: _quake.send,
        expiresOpen: true,
      );
      repo
        ..gate = gate
        ..active = Ok([replacement]);
      final pending = controller.refresh();
      expect(repo.calls, 2);
      expect(repo.lastCode, '433');
      expect(controller.loading, isTrue);
      expect(controller.events, [_quake]);
      gate.complete();
      await pending;
      expect(controller.events, [replacement]);
      expect(controller.failure, isNull);
      repo.active = const Ok([]);
      await controller.refresh();
      expect(controller.events, isEmpty);
      expect(controller.failure, isNull);
    },
  );

  test(
    'offline retains A only until a switch, even when B also fails',
    () async {
      final regions = RegionStore(SettingsStore.inMemory())
        ..setCurrentCode('433');
      final repo = _Events(Ok([_quake]));
      final controller = HomeActiveEventsController(repo, regions);
      addTearDown(controller.dispose);
      await pumpEventQueue();
      repo.active = const Err(NetworkFailure('offline'));
      await controller.refresh();
      expect(controller.failure, isA<NetworkFailure>());
      expect(controller.events, [_quake]);
      regions.setCurrentCode('242');
      expect(repo.lastCode, '242');
      expect(controller.events, isEmpty);
      expect(controller.failure, isNull);
      expect(controller.loading, isTrue);
      await pumpEventQueue();
      expect(controller.failure, isA<NetworkFailure>());
      expect(controller.events, isEmpty);
    },
  );

  test('a response for a region the user has left is ignored', () async {
    final regions = RegionStore(SettingsStore.inMemory())..select(0);
    final gate = Completer<void>();
    final repo = _Events(Ok([_quake]))..gate = gate;
    final controller = HomeActiveEventsController(repo, regions);
    expect(controller.loading, isTrue);
    regions.setCurrentCode(null);
    regions.select(1);
    expect(controller.loading, isFalse);
    await controller.refresh();
    expect(repo.calls, 1);
    gate.complete();
    await pumpEventQueue();
    expect(controller.events, isEmpty);
    expect(repo.calls, 1);
    controller.dispose();
  });

  test(
    'A → B → A ignores both older requests after an empty success',
    () async {
      final regions = RegionStore(SettingsStore.inMemory())
        ..setCurrentCode('433');
      final a = Completer<void>();
      final b = Completer<void>();
      final repo = _Events(Ok([_quake]))..gate = a;
      final controller = HomeActiveEventsController(repo, regions);
      addTearDown(controller.dispose);
      expect(repo.lastCode, '433');

      repo
        ..active = const Err(NetworkFailure('offline'))
        ..gate = b;
      regions.setCurrentCode('242');
      expect(repo.lastCode, '242');
      repo
        ..active = const Ok([])
        ..gate = null;
      regions.setCurrentCode('433');
      expect(repo.lastCode, '433');
      expect(repo.calls, 3);
      await pumpEventQueue();
      expect(controller.loading, isFalse);
      expect(controller.events, isEmpty);

      var notifications = 0;
      controller.addListener(() => notifications++);
      b.complete();
      a.complete();
      await pumpEventQueue();
      expect(controller.events, isEmpty);
      expect(controller.failure, isNull);
      expect(notifications, 0);
    },
  );

  test(
    'only the latest same-area refresh may finish or clear loading',
    () async {
      final regions = RegionStore(SettingsStore.inMemory())..select(0);
      final repo = _Events(Ok([_quake]));
      final controller = HomeActiveEventsController(repo, regions);
      addTearDown(controller.dispose);
      await pumpEventQueue();
      expect(controller.events, [_quake]);
      final first = Completer<void>();
      final latest = Completer<void>();
      repo
        ..gate = first
        ..active = const Ok([]);
      final old = controller.refresh();
      expect(controller.events, [_quake]);
      repo
        ..gate = latest
        ..active = const Err(TimeoutFailure('timeout'));
      final current = controller.refresh();
      first.complete();
      await old;
      expect(controller.loading, isTrue);
      expect(controller.events, [_quake]);
      latest.complete();
      await current;
      expect(controller.loading, isFalse);
      expect(controller.failure, isA<TimeoutFailure>());
      expect(controller.events, [_quake]);
    },
  );

  test('late success cannot publish or notify after disposal', () async {
    final regions = RegionStore(SettingsStore.inMemory())..select(0);
    final gate = Completer<void>();
    final repo = _Events(Ok([_quake]))..gate = gate;
    final controller = HomeActiveEventsController(repo, regions);
    controller.dispose();
    gate.complete();
    await pumpEventQueue();
    expect(controller.events, isEmpty);
    regions.select(1);
    expect(repo.calls, 1);
  });

  test('partial lists replace by ID, keep omissions and respect withdrawals and expiry', () async {
    final regions = RegionStore(SettingsStore.inMemory())..select(0);
    final sent = DateTime.utc(2026);
    EventCard open(int id, {int serial = 1}) =>
        eventCard(id: id, serial: serial, send: sent, expiresOpen: true);
    final omitted = open(1);
    final repo = _Events(Ok([omitted, open(2), open(3), open(4)]));
    final controller = HomeActiveEventsController(repo, regions);
    addTearDown(controller.dispose);
    await pumpEventQueue();

    final updated = open(2, serial: 3);
    final added = open(5);
    repo.active = Ok(
      PartialEventCards([
        updated,
        eventCard(
          id: 3,
          serial: 2,
          send: sent,
          kind: EventReportKind.cancel,
          expiresOpen: true,
        ),
        eventCard(id: 4, serial: 2, send: sent, expires: sent),
        added,
      ]),
    );
    await controller.refresh();
    expect(controller.failure, isA<DecodeFailure>());
    expect(controller.events, [added, updated, omitted]);

    repo.active = Ok(PartialEventCards([open(2), open(3), open(4)]));
    await controller.refresh();
    expect(controller.events, [added, updated, omitted]);
    repo.active = const Err(NetworkFailure('offline'));
    await controller.refresh();
    expect(controller.events, [added, updated, omitted]);
    expect(controller.failure, isA<NetworkFailure>());
    repo.active = const Ok([]);
    await controller.refresh();
    expect(controller.events, isEmpty);
    expect(controller.failure, isNull);
  });

  test(
    'a withdrawal needs an ID but no display text, even if no row decodes',
    () async {
      final regions = RegionStore(SettingsStore.inMemory())..select(0);
      final repo = _Events(Ok([_quake]));
      final controller = HomeActiveEventsController(repo, regions);
      addTearDown(controller.dispose);
      await pumpEventQueue();
      final unreadable = EventCardList.fromJson({
        'lang': 'en',
        'cards': [
          {'id': '7', 'kind': 'cancel'},
          {'id': 8, 'title': 'unreadable'},
        ],
      }, realtime: true);
      repo.active = Ok(unreadable.cards);
      await controller.refresh();
      expect(controller.events, isEmpty);
      expect(controller.failure, isA<DecodeFailure>());
      repo.active = Ok(PartialEventCards([_quake]));
      await controller.refresh();
      expect(controller.events, isEmpty);
      expect(controller.failure, isA<DecodeFailure>());
    },
  );

  test('only cards in force now are listed, newest first', () async {
    final now = AppTime.utc;
    final regions = RegionStore(SettingsStore.inMemory())..select(0);
    final repo = _Events(
      Ok([
        // The server's order: ascending id.
        eventCard(
          id: 1,
          title: 'Older',
          send: now.subtract(const Duration(hours: 3)),
          expires: now.add(const Duration(hours: 1)),
        ),
        eventCard(
          id: 2,
          title: 'Ended',
          send: now.subtract(const Duration(hours: 2)),
          expires: now.subtract(const Duration(minutes: 1)),
        ),
        eventCard(
          id: 3,
          title: 'Open-ended',
          send: now.subtract(const Duration(hours: 1)),
          expiresOpen: true,
        ),
        eventCard(
          id: 4,
          title: 'Cancelled',
          kind: EventReportKind.cancel,
          send: now.subtract(const Duration(minutes: 10)),
          expires: now.subtract(const Duration(minutes: 10)),
        ),
        eventCard(
          id: 5,
          title: 'Cancelled without an end time',
          kind: EventReportKind.cancel,
          send: now.subtract(const Duration(minutes: 10)),
          // A cancellation wins even over a contradictory open lifetime.
          expiresOpen: true,
        ),
      ]),
    );
    final controller = HomeActiveEventsController(repo, regions);
    await pumpEventQueue();
    expect(controller.events.map((card) => card.title), [
      'Open-ended',
      'Older',
    ]);
    controller.dispose();
  });
}
