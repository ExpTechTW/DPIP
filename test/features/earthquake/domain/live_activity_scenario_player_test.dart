/// A scenario must never leave a test earthquake on screen: finished, stopped
/// or failed, every activity it started is ended — and a scenario of two
/// quakes keeps both up at once.
library;

import 'dart:async';

import 'package:dpip/features/earthquake/domain/live_activity_scenario_player.dart';
import 'package:dpip/features/earthquake/domain/live_activity_scenarios.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.fromMillisecondsSinceEpoch(1795888108000, isUtc: true);

LiveActivityPlan _plan(LiveActivityScenarioId id) => planLiveActivityScenario(
  liveActivityScenarios.firstWhere((s) => s.id == id),
  now: _now,
);

void main() {
  test('a finished scenario plays every action and leaves nothing', () async {
    for (final scenario in liveActivityScenarios) {
      final runner = _FakeRunner();
      final waits = <Duration>[];
      final player = LiveActivityScenarioPlayer(
        runner,
        sleep: (d) async => waits.add(d),
      );
      final plan = _plan(scenario.id);

      expect(
        await player.play(plan),
        LiveActivityPlayResult.played,
        reason: scenario.id.name,
      );
      expect(runner.active, isEmpty);
      expect(runner.calls.first, startsWith('start '));
      expect(runner.calls.last, endsWith(' ${LiveActivityPlan.dismissAfter}'));
      expect(runner.calls, hasLength(plan.actions.length));
      // The waits add up to the plan's own timeline.
      expect(
        waits.fold(Duration.zero, (sum, d) => sum + d),
        plan.actions.last.at,
      );
      expect(player.isPlaying, isFalse);
    }
  });

  test('a stopped scenario ends its activity at once', () async {
    final runner = _FakeRunner();
    final gate = Completer<void>();
    final player = LiveActivityScenarioPlayer(
      runner,
      sleep: (_) => gate.future,
    );

    final playing = player.play(_plan(LiveActivityScenarioId.cwaReports));
    await pumpEventQueue();
    expect(runner.active, isNotEmpty);
    expect(player.isPlaying, isTrue);

    await player.stop();
    expect(await playing, LiveActivityPlayResult.failed);
    expect(runner.active, isEmpty);
    expect(runner.calls.last, endsWith(' ${Duration.zero}'));
    expect(player.isPlaying, isFalse);
  });

  test('an activity that went away ends the scenario', () async {
    final runner = _FakeRunner(updates: false);
    final player = LiveActivityScenarioPlayer(runner, sleep: (_) async {});

    expect(
      await player.play(_plan(LiveActivityScenarioId.cwaReports)),
      LiveActivityPlayResult.failed,
    );
    expect(runner.active, isEmpty);
  });

  test('a runner that throws still has its activity ended', () async {
    final runner = _FakeRunner(throwOnUpdate: true);
    final player = LiveActivityScenarioPlayer(runner, sleep: (_) async {});

    expect(
      await player.play(_plan(LiveActivityScenarioId.cwaReports)),
      LiveActivityPlayResult.failed,
    );
    expect(runner.active, isEmpty);
  });

  test('a start the platform refuses ends nothing and plays nothing', () async {
    final runner = _FakeRunner(refused: {'*': LiveActivityStart.failed});
    final player = LiveActivityScenarioPlayer(runner, sleep: (_) async {});

    expect(
      await player.play(_plan(LiveActivityScenarioId.tremCancel)),
      LiveActivityPlayResult.failed,
    );
    expect(runner.calls, hasLength(1));
    expect(runner.active, isEmpty);
  });

  test('one scenario at a time', () async {
    final runner = _FakeRunner();
    final gate = Completer<void>();
    final player = LiveActivityScenarioPlayer(
      runner,
      sleep: (_) => gate.future,
    );

    final first = player.play(_plan(LiveActivityScenarioId.cwaReports));
    await pumpEventQueue();
    expect(
      await player.play(_plan(LiveActivityScenarioId.tremCancel)),
      LiveActivityPlayResult.failed,
    );
    await player.stop();
    await first;
    expect(runner.active, isEmpty);
    await player.stop(); // nothing playing: a no-op
  });

  group('two quakes at once', () {
    LiveActivityAction action(
      int seconds,
      LiveActivityActionKind kind,
      String eventId,
      String d,
    ) => LiveActivityAction(
      at: Duration(seconds: seconds),
      kind: kind,
      eventId: eventId,
      d: d,
    );
    final plan = LiveActivityPlan(
      id: LiveActivityScenarioId.tremCancel,
      source: LiveActivitySource.trem,
      actions: [
        action(0, LiveActivityActionKind.start, 'test-a', 'a 1/1'),
        action(5, LiveActivityActionKind.start, 'test-b', 'b 2/2'),
        action(5, LiveActivityActionKind.update, 'test-a', 'a 1/2'),
        action(10, LiveActivityActionKind.end, 'test-a', 'a 1/2'),
        action(10, LiveActivityActionKind.update, 'test-b', 'b 1/1'),
        action(15, LiveActivityActionKind.end, 'test-b', 'b 1/1'),
      ],
    );

    test(
      'each action acts on its own activity; both are up together',
      () async {
        final runner = _FakeRunner();
        final seen = <Set<String>>[];
        final player = LiveActivityScenarioPlayer(
          runner,
          sleep: (_) async => seen.add({...runner.active.keys}),
        );

        expect(plan.eventIds, ['test-a', 'test-b']);
        expect(await player.play(plan), LiveActivityPlayResult.played);
        expect(runner.calls, [
          'start test-a',
          'start test-b',
          'update test-a a 1/2',
          'end test-a ${LiveActivityPlan.dismissAfter}',
          'update test-b b 1/1',
          'end test-b ${LiveActivityPlan.dismissAfter}',
        ]);
        expect(seen, anyElement(equals({'test-a', 'test-b'})));
        expect(runner.active, isEmpty);
      },
    );

    test('stopped with both up, both are ended at once', () async {
      final runner = _FakeRunner();
      final gate = Completer<void>();
      var waits = 0;
      final player = LiveActivityScenarioPlayer(
        runner,
        sleep: (_) => ++waits < 2 ? Future<void>.value() : gate.future,
      );

      final playing = player.play(plan);
      await pumpEventQueue();
      expect(runner.active, {'test-a': 'a 1/2', 'test-b': 'b 2/2'});

      await player.stop();
      expect(await playing, LiveActivityPlayResult.failed);
      expect(runner.active, isEmpty);
      expect(runner.calls.where((c) => c.startsWith('end ')), {
        'end test-a ${Duration.zero}',
        'end test-b ${Duration.zero}',
      });
    });

    test('one that went away leaves the other to play to its end', () async {
      final runner = _FakeRunner(goneOnUpdate: {'test-b'});
      final player = LiveActivityScenarioPlayer(runner, sleep: (_) async {});

      expect(await player.play(plan), LiveActivityPlayResult.failed);
      expect(runner.calls, [
        'start test-a',
        'start test-b',
        'update test-a a 1/2',
        'end test-a ${LiveActivityPlan.dismissAfter}',
        'update test-b b 1/1',
        // Made sure of at the end.
        'end test-b ${Duration.zero}',
      ]);
      expect(runner.active, isEmpty);
    });

    /// The bug: the app had gone to the background by the second start,
    /// iOS refused it, and the player then took the first one down too.
    test('a second start refused in the background leaves the first to '
        'play to its end', () async {
      final runner = _FakeRunner(
        refused: {'test-b': LiveActivityStart.notInForeground},
      );
      final player = LiveActivityScenarioPlayer(runner, sleep: (_) async {});

      expect(await player.play(plan), LiveActivityPlayResult.notInForeground);
      expect(runner.calls, [
        'start test-a',
        'start test-b',
        'update test-a a 1/2',
        'end test-a ${LiveActivityPlan.dismissAfter}',
      ]);
      expect(runner.active, isEmpty);
    });

    test('any other refusal also plays the rest, and says it failed', () async {
      final runner = _FakeRunner(refused: {'test-b': LiveActivityStart.failed});
      final player = LiveActivityScenarioPlayer(runner, sleep: (_) async {});

      expect(await player.play(plan), LiveActivityPlayResult.failed);
      expect(runner.calls, hasLength(4));
      expect(runner.calls.last, 'end test-a ${LiveActivityPlan.dismissAfter}');
    });
  });
}

/// Activities that are either up or not, by eventId, recording what they
/// were asked.
final class _FakeRunner implements LiveActivityRunner {
  _FakeRunner({
    this.refused = const {},
    this.updates = true,
    this.throwOnUpdate = false,
    this.goneOnUpdate = const {},
  });

  /// What the platform says to these eventIds' starts; `*` for every one.
  final Map<String, LiveActivityStart> refused;
  final bool updates;
  final bool throwOnUpdate;

  /// These eventIds' activities are gone by their first update.
  final Set<String> goneOnUpdate;
  final calls = <String>[];

  /// What each activity up shows.
  final active = <String, String>{};

  @override
  LiveActivityPlatform get platform => LiveActivityPlatform.ios;

  @override
  Future<LiveActivityStart> start(
    LiveActivitySource source,
    String eventId,
    String d, {
    DateTime? staleAt,
  }) async {
    calls.add('start $eventId');
    final refusal = refused[eventId] ?? refused['*'];
    if (refusal != null) return refusal;
    active[eventId] = d;
    return LiveActivityStart.started;
  }

  @override
  Future<bool> update(String eventId, String d, {DateTime? staleAt}) async {
    calls.add('update $eventId $d');
    if (throwOnUpdate) throw StateError('runner failed');
    if (!updates || goneOnUpdate.contains(eventId)) {
      active.remove(eventId);
      return false;
    }
    active[eventId] = d;
    return true;
  }

  @override
  Future<void> end(
    String eventId,
    String d, {
    required Duration dismissAfter,
  }) async {
    calls.add('end $eventId $dismissAfter');
    active.remove(eventId);
  }
}
