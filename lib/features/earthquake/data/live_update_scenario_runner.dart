import 'dart:math' as math;

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/notifications/live_update/live_update_local_estimate.dart';
import 'package:dpip/core/notifications/live_update/live_update_notifier.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/core/notifications/live_update/live_update_push.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/earthquake/domain/live_activity_scenario_player.dart';
import 'package:dpip/features/earthquake/domain/live_activity_scenarios.dart';

/// The first Android that can draw a Live Update: API 36, Android 16
/// (`LiveUpdateNotifier.MIN_SDK` on the native side).
const liveUpdateMinSdk = 36;

/// [create]'s launcher on a device that can ever draw a Live Update —
/// Android 16 (API [liveUpdateMinSdk]) and later — and null on any other, so
/// the test page offers no group that could never play. An API level that
/// cannot be read counts as too old. A device new enough but with promoted
/// notifications or notifications turned off still gets the launcher: there,
/// a scenario that fails tells the user something.
Future<LiveActivityScenarioLauncher?> liveUpdateScenarioLauncher({
  required Future<int?> Function() sdkInt,
  required LiveActivityScenarioLauncher Function() create,
}) async {
  int? sdk;
  try {
    sdk = await sdkInt();
  } on Object catch (error) {
    Log.warning('Live Update scenarios: API level unreadable ($error)');
  }
  return sdk != null && sdk >= liveUpdateMinSdk ? create() : null;
}

/// The Android runner: every step of a scenario is the `lu` push a real event
/// would send, handed to the same entry point a real push reaches
/// ([handleLiveUpdatePush]) — so the parser, the display rules, the local
/// estimate and the native `ts` ordering all run as they do for a push, only
/// with no server and nothing received.
///
/// Each scenario earthquake is its own event, and so its own notification
/// (keyed by source and eventId), with its own rising `ts`.
///
/// Times are on the app's calibrated clock, as a real push's are: plan the
/// scenario with `AppTime.utc` too, and the countdown lands where the plan
/// put it. The scenario's `staleAt` is not needed here — the notification
/// redraws itself with 抵達 when its own countdown ends
/// (`LiveUpdateNotifier.kt`).
final class AndroidLiveUpdateRunner implements LiveActivityRunner {
  AndroidLiveUpdateRunner({
    required this._estimator,
    LiveUpdateNotifier? notifier,
    DateTime Function()? now,
  }) : _notifier = notifier ?? LiveUpdateNotifier(),
       _now = now ?? (() => AppTime.utc);

  final LiveUpdateLocalEstimator _estimator;
  final LiveUpdateNotifier _notifier;
  final DateTime Function() _now;

  LiveUpdateSource? _source;

  /// The last `ts` sent for each of this scenario's events.
  final _ts = <String, int>{};

  @override
  LiveActivityPlatform get platform => LiveActivityPlatform.android;

  @override
  Future<LiveActivityStart> start(
    LiveActivitySource source,
    String eventId,
    String d, {
    DateTime? staleAt,
  }) async {
    _source = switch (source) {
      LiveActivitySource.cwa => LiveUpdateSource.cwa,
      LiveActivitySource.trem => LiveUpdateSource.trem,
    };
    _ts[eventId] = 0;
    return await _send(eventId, LiveUpdateAction.update, d)
        ? LiveActivityStart.started
        : LiveActivityStart.failed;
  }

  @override
  Future<bool> update(String eventId, String d, {DateTime? staleAt}) =>
      _send(eventId, LiveUpdateAction.update, d);

  /// Sends the end, which removes the notification a few seconds later
  /// (`liveUpdateEndLinger`, the same for a real end); a scenario cut short
  /// ([dismissAfter] zero) takes it down at once.
  @override
  Future<void> end(
    String eventId,
    String d, {
    required Duration dismissAfter,
  }) async {
    final source = _source;
    await _send(eventId, LiveUpdateAction.end, d);
    _ts.remove(eventId);
    if (source != null && dismissAfter <= Duration.zero) {
      await _notifier.cancel(liveUpdateKey(source, eventId));
    }
  }

  Future<bool> _send(String eventId, LiveUpdateAction action, String d) async {
    final source = _source;
    final last = _ts[eventId];
    if (source == null || last == null) return false;
    final now = _now();
    // Strictly increasing per event, as the sender's is: two steps inside
    // one second still keep their order.
    final ts = _ts[eventId] = math.max(
      now.millisecondsSinceEpoch ~/ Duration.millisecondsPerSecond,
      last + 1,
    );
    final outcome = await handleLiveUpdatePush(
      {LiveUpdatePush.dataKey: '${source.code}|$eventId|${action.code}|$ts|$d'},
      estimator: _estimator,
      notifier: _notifier,
      now: now,
    );
    return outcome == LiveUpdateOutcome.posted;
  }
}
