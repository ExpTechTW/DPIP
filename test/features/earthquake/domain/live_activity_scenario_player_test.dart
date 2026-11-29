/// A scenario must never leave a test earthquake on screen: finished, stopped
/// or failed, the activity it started is ended.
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

      expect(await player.play(plan), isTrue, reason: scenario.id.name);
      expect(runner.active, isFalse);
      expect(runner.calls.first, startsWith('start '));
      expect(runner.calls.last, 'end ${LiveActivityPlan.dismissAfter}');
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
    expect(runner.active, isTrue);
    expect(player.isPlaying, isTrue);

    await player.stop();
    expect(await playing, isFalse);
    expect(runner.active, isFalse);
    expect(runner.calls.last, 'end ${Duration.zero}');
    expect(player.isPlaying, isFalse);
  });

  test('an activity that went away ends the scenario', () async {
    final runner = _FakeRunner(updates: false);
    final player = LiveActivityScenarioPlayer(runner, sleep: (_) async {});

    expect(
      await player.play(_plan(LiveActivityScenarioId.cwaReports)),
      isFalse,
    );
    expect(runner.active, isFalse);
  });

  test('a runner that throws still has its activity ended', () async {
    final runner = _FakeRunner(throwOnUpdate: true);
    final player = LiveActivityScenarioPlayer(runner, sleep: (_) async {});

    expect(
      await player.play(_plan(LiveActivityScenarioId.cwaReports)),
      isFalse,
    );
    expect(runner.active, isFalse);
  });

  test('a start the platform refuses ends nothing and plays nothing', () async {
    final runner = _FakeRunner(starts: false);
    final player = LiveActivityScenarioPlayer(runner, sleep: (_) async {});

    expect(
      await player.play(_plan(LiveActivityScenarioId.tremCancel)),
      isFalse,
    );
    expect(runner.calls, hasLength(1));
    expect(runner.active, isFalse);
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
      isFalse,
    );
    await player.stop();
    await first;
    expect(runner.active, isFalse);
    await player.stop(); // nothing playing: a no-op
  });
}

/// An activity that is either up or not, recording what it was asked.
final class _FakeRunner implements LiveActivityRunner {
  _FakeRunner({
    this.starts = true,
    this.updates = true,
    this.throwOnUpdate = false,
  });

  final bool starts;
  final bool updates;
  final bool throwOnUpdate;
  final calls = <String>[];
  bool active = false;

  @override
  LiveActivityPlatform get platform => LiveActivityPlatform.ios;

  @override
  Future<bool> start(
    LiveActivitySource source,
    String eventId,
    String d, {
    DateTime? staleAt,
  }) async {
    calls.add('start $eventId');
    active = starts;
    return starts;
  }

  @override
  Future<bool> update(String d, {DateTime? staleAt}) async {
    calls.add('update');
    if (throwOnUpdate) throw StateError('runner failed');
    if (!updates) active = false;
    return updates;
  }

  @override
  Future<void> end(String d, {required Duration dismissAfter}) async {
    calls.add('end $dismissAfter');
    active = false;
  }
}
