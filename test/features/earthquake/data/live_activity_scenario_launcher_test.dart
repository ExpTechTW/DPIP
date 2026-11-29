import 'dart:async';

import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/features/earthquake/data/live_activity_scenario_launcher.dart';
import 'package:dpip/features/earthquake/domain/live_activity_scenario_player.dart';
import 'package:dpip/features/earthquake/domain/live_activity_scenarios.dart';
import 'package:dpip/features/earthquake/domain/seismic_travel_time.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.fromMillisecondsSinceEpoch(1795888108000, isUtc: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('test/live_activity_scenario');

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('the iOS runner speaks the native method names and keys', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    const runner = IosLiveActivityRunner(channel: channel);

    expect(runner.platform, LiveActivityPlatform.ios);
    expect(
      await runner.start(
        LiveActivitySource.trem,
        'test-x',
        '1|1',
        staleAt: _now,
      ),
      LiveActivityStart.started,
    );
    expect(await runner.update('test-x', '1|2', staleAt: null), isTrue);
    await runner.end('test-x', '1|2', dismissAfter: const Duration(seconds: 4));

    expect(calls.map((c) => c.method), ['start', 'update', 'end']);
    expect(calls[0].arguments, {
      'provider': 'trem',
      'eventId': 'test-x',
      'd': '1|1',
      'staleAt': 1795888108000,
    });
    expect(calls[1].arguments, {
      'eventId': 'test-x',
      'd': '1|2',
      'staleAt': null,
    });
    expect(calls[2].arguments, {
      'eventId': 'test-x',
      'd': '1|2',
      'dismissAfterMs': 4000,
    });
  });

  test(
    'the iOS runner tells a refusal in the background from any other',
    () async {
      const runner = IosLiveActivityRunner(channel: channel);
      Object? answer = true;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (answer case final PlatformException error) throw error;
        return answer;
      });
      Future<LiveActivityStart> start() =>
          runner.start(LiveActivitySource.trem, 'test-x', '1');

      expect(await start(), LiveActivityStart.started);
      answer = PlatformException(code: 'visibility', message: 'visibility');
      expect(await start(), LiveActivityStart.notInForeground);
      answer = PlatformException(code: 'refused', message: 'denied');
      expect(await start(), LiveActivityStart.failed);
      answer = false;
      expect(await start(), LiveActivityStart.failed);
    },
  );

  test('the iOS runner reports a missing or failing plugin as false', () async {
    const runner = IosLiveActivityRunner(channel: channel);
    expect(
      await runner.start(LiveActivitySource.cwa, 'test-x', '1'),
      LiveActivityStart.failed,
    );

    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'boom');
    });
    expect(await runner.update('test-x', '1'), isFalse);
  });

  test('the launcher plans with the observer and table, then plays', () async {
    final runner = _RecordingRunner();
    final launcher = DeviceLiveActivityScenarioLauncher(
      runner: runner,
      table: Future.value(const SeismicTravelTimeTable({})),
      observer: () async => null,
      now: () => _now,
      sleep: (_) async {},
    );

    expect(launcher.platform, LiveActivityPlatform.ios);
    expect(
      await launcher.play(liveActivityScenarios.first),
      LiveActivityPlayResult.played,
    );
    expect(runner.starts.single, startsWith('test-cwaReports-'));
    expect(runner.ended, isTrue);
  });

  test('a table that never loads only costs the origin adjustment', () async {
    final runner = _RecordingRunner();
    final launcher = DeviceLiveActivityScenarioLauncher(
      runner: runner,
      table: Completer<SeismicTravelTimeTable>().future,
      observer: () async => const LatLng(23.98, 121.6),
      now: () => _now,
      sleep: (_) async {},
    );

    expect(
      await launcher.play(liveActivityScenarios.last),
      LiveActivityPlayResult.played,
    );
    expect(runner.ended, isTrue);
  });

  test('stop cuts the playing scenario short', () async {
    final runner = _RecordingRunner();
    final gate = Completer<void>();
    final launcher = DeviceLiveActivityScenarioLauncher(
      runner: runner,
      table: Future.value(const SeismicTravelTimeTable({})),
      observer: () async => null,
      now: () => _now,
      sleep: (_) => gate.future,
    );

    final playing = launcher.play(liveActivityScenarios.first);
    await pumpEventQueue();
    expect(
      await launcher.play(liveActivityScenarios.last),
      LiveActivityPlayResult.failed,
    );
    await launcher.stop();
    expect(await playing, LiveActivityPlayResult.failed);
    expect(runner.ended, isTrue);
  });
}

final class _RecordingRunner implements LiveActivityRunner {
  final starts = <String>[];
  bool ended = false;

  @override
  LiveActivityPlatform get platform => LiveActivityPlatform.ios;

  @override
  Future<LiveActivityStart> start(
    LiveActivitySource source,
    String eventId,
    String d, {
    DateTime? staleAt,
  }) async {
    starts.add(eventId);
    return LiveActivityStart.started;
  }

  @override
  Future<bool> update(String eventId, String d, {DateTime? staleAt}) async =>
      true;

  @override
  Future<void> end(
    String eventId,
    String d, {
    required Duration dismissAfter,
  }) async {
    ended = true;
  }
}
