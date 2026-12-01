/// The Android scenario runner: each step reaches the native side as the
/// Live Update a real `lu` push would draw, in send order.
library;

import 'package:dpip/core/notifications/live_update/live_update_local_estimate.dart';
import 'package:dpip/core/notifications/live_update/live_update_notifier.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/features/earthquake/data/live_activity_scenario_launcher.dart';
import 'package:dpip/features/earthquake/data/live_update_scenario_runner.dart';
import 'package:dpip/features/earthquake/domain/live_activity_scenario_player.dart';
import 'package:dpip/features/earthquake/domain/live_activity_scenarios.dart';
import 'package:dpip/features/earthquake/domain/seismic_travel_time.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _start = DateTime.fromMillisecondsSinceEpoch(1795888108000, isUtc: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('test/live_update_scenario');

  late List<MethodCall> calls;
  late String outcome;
  late DateTime clock;

  AndroidLiveUpdateRunner runner() => AndroidLiveUpdateRunner(
    estimator: const _NoPosition(),
    notifier: LiveUpdateNotifier(channel: channel, isAndroid: true),
    now: () => clock,
  );

  List<Map<Object?, Object?>> posts() => [
    for (final call in calls)
      if (call.method == 'post') call.arguments as Map<Object?, Object?>,
  ];

  setUp(() {
    calls = [];
    outcome = 'posted';
    clock = _start;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'post' ? outcome : null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('each step is a push of the event, its ts always rising', () async {
    final live = runner();
    final d =
        '1|1|0|${_start.millisecondsSinceEpoch ~/ 1000}|23.95|121.71|'
        '花蓮縣近海（測試）|5.9|10|4';

    expect(live.platform, LiveActivityPlatform.android);
    expect(
      await live.start(LiveActivitySource.cwa, 'test-x', d),
      LiveActivityStart.started,
    );
    // Two steps inside the same second still go out in order.
    expect(await live.update('test-x', d), isTrue);
    clock = _start.add(const Duration(seconds: 6));
    await live.end('test-x', d, dismissAfter: const Duration(seconds: 4));

    final sent = posts();
    expect(sent.map((p) => p['key']), everyElement('cwa:test-x'));
    expect(sent.map((p) => p['ts']), [1795888108, 1795888109, 1795888114]);
    expect(sent.first['lines'], contains(contains('花蓮縣近海（測試）')));
    // The end stays for the user to swipe away, as a real end does.
    expect(calls.map((c) => c.method), isNot(contains('cancel')));
    expect(sent.map((p) => p['ended']), [false, false, true]);
    expect(sent.last['timeoutAt'], isNull);
  });

  test('a scenario cut short is taken down at once', () async {
    final live = runner();
    final d =
        '1|3|0|${_start.millisecondsSinceEpoch ~/ 1000}|23.95|121.71|'
        '花蓮縣近海（測試）|5.8|20|4|4||0';

    await live.start(LiveActivitySource.trem, 'test-y', d);
    await live.end('test-y', d, dismissAfter: Duration.zero);

    expect(calls.last.method, 'cancel');
    expect(calls.last.arguments, 'trem:test-y');
  });

  test('a device that cannot show it fails the start', () async {
    outcome = 'notPromotable';
    final d =
        '1|1|0|${_start.millisecondsSinceEpoch ~/ 1000}|23.95|121.71|'
        '花蓮縣近海（測試）|5.9|10|4';

    expect(
      await runner().start(LiveActivitySource.cwa, 'test-z', d),
      LiveActivityStart.failed,
    );
  });

  test('a swiped one ends the scenario', () async {
    final live = runner();
    final d =
        '1|1|0|${_start.millisecondsSinceEpoch ~/ 1000}|23.95|121.71|'
        '花蓮縣近海（測試）|5.9|10|4';
    await live.start(LiveActivitySource.cwa, 'test-w', d);

    outcome = 'dismissed';
    expect(await live.update('test-w', d), isFalse);
  });

  test(
    'two quakes at once are two notifications, each with its own ts',
    () async {
      final live = runner();
      String d(int index, int count) =>
          '1|3|0|${_start.millisecondsSinceEpoch ~/ 1000}|23.95|121.71|'
          '花蓮縣近海（測試）|5.8|20|4|4||0|$index|$count';

      expect(
        await live.start(LiveActivitySource.trem, 'test-a', d(1, 1)),
        LiveActivityStart.started,
      );
      expect(
        await live.start(LiveActivitySource.trem, 'test-b', d(2, 2)),
        LiveActivityStart.started,
      );
      expect(await live.update('test-a', d(1, 2)), isTrue);
      clock = _start.add(const Duration(seconds: 6));
      await live.end('test-a', d(1, 2), dismissAfter: Duration.zero);
      expect(await live.update('test-b', d(1, 1)), isTrue);
      // An event never started, or already ended, is not sent.
      expect(await live.update('test-a', d(1, 1)), isFalse);
      expect(await live.update('test-c', d(1, 1)), isFalse);

      final sent = posts();
      expect(sent.map((p) => p['key']), [
        'trem:test-a',
        'trem:test-b',
        'trem:test-a',
        'trem:test-a',
        'trem:test-b',
      ]);
      expect(sent.map((p) => p['ts']), [
        1795888108,
        1795888108,
        1795888109,
        1795888114,
        1795888114,
      ]);
      expect(calls.last.method, 'post');
      expect(calls.where((c) => c.method == 'cancel').map((c) => c.arguments), [
        'trem:test-a',
      ]);
    },
  );

  group('offered only where a Live Update can ever be drawn', () {
    Future<LiveActivityScenarioLauncher?> offered(
      Future<int?> Function() sdkInt,
    ) => liveUpdateScenarioLauncher(
      sdkInt: sdkInt,
      create: () => DeviceLiveActivityScenarioLauncher(
        runner: runner(),
        table: Future.value(const SeismicTravelTimeTable({})),
        observer: () async => null,
        now: () => clock,
      ),
    );

    test('from Android 16 (API 36) on', () async {
      expect(await offered(() async => 36), isNotNull);
      expect(await offered(() async => 37), isNotNull);
    });

    test('not on Android 15 (API 35) or below', () async {
      expect(await offered(() async => 35), isNull);
      expect(await offered(() async => 26), isNull);
    });

    test('not when the API level is unknown or unreadable', () async {
      expect(await offered(() async => null), isNull);
      expect(await offered(() async => throw StateError('no channel')), isNull);
    });

    test('nothing is built for a device that cannot use it', () async {
      var built = 0;
      await liveUpdateScenarioLauncher(
        sdkInt: () async => 35,
        create: () {
          built++;
          throw StateError('built below Android 16');
        },
      );
      expect(built, 0);
    });
  });

  test('every scenario plays through to its end as pushes', () async {
    for (final scenario in liveActivityScenarios) {
      calls.clear();
      clock = _start;
      final launcher = DeviceLiveActivityScenarioLauncher(
        runner: runner(),
        table: Future.value(const SeismicTravelTimeTable({})),
        observer: () async => null,
        now: () => clock,
        sleep: (wait) async => clock = clock.add(wait),
      );

      expect(
        await launcher.play(scenario),
        LiveActivityPlayResult.played,
        reason: scenario.id.name,
      );
      final sent = posts();
      // Each quake is its own notification, its ts rising on its own.
      final keys = {for (final p in sent) p['key']! as String};
      final source = scenario.source == LiveActivitySource.trem
          ? 'trem'
          : 'cwa';
      final base = 'test-${scenario.id.name}-${_start.millisecondsSinceEpoch}';
      expect(
        keys,
        scenario.ending == LiveActivityEnding.twoQuakes
            ? {'$source:$base-a', '$source:$base-b'}
            : {'$source:$base'},
        reason: scenario.id.name,
      );
      for (final key in keys) {
        final ts = [
          for (final p in sent)
            if (p['key'] == key) p['ts']! as int,
        ];
        for (var i = 1; i < ts.length; i++) {
          expect(ts[i], greaterThan(ts[i - 1]), reason: key);
        }
      }
      expect(calls.map((c) => c.method), isNot(contains('cancel')));
    }
  });
}

/// No stored position: the estimate is unknown, as on a device without one.
final class _NoPosition implements LiveUpdateLocalEstimator {
  const _NoPosition();

  @override
  Future<LiveUpdateLocalEstimate?> estimate(LiveUpdatePush push) async => null;
}
