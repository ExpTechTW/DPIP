/// Plays a [LiveActivityPlan] through a platform's [LiveActivityRunner].
library;

import 'dart:async';

import 'package:dpip/features/earthquake/domain/live_activity_scenarios.dart';

/// Where a scenario plays; decides the test page's group title.
enum LiveActivityPlatform {
  /// A Live Activity.
  ios,

  /// A Live Update.
  android,
}

/// The one thing a platform supplies: activities it can start, update and
/// end, generated on the device with no server and no push. Each is known by
/// its eventId, and several can be up at once (a scenario of two quakes);
/// starting one leaves the others alone.
abstract interface class LiveActivityRunner {
  LiveActivityPlatform get platform;

  /// Starts [eventId]'s activity; false when the platform cannot (switched
  /// off, unsupported).
  Future<bool> start(
    LiveActivitySource source,
    String eventId,
    String d, {
    DateTime? staleAt,
  });

  /// Shows [d] on [eventId]'s activity; false when it is gone (dismissed, or
  /// the system ended it when the app ran out of background time).
  Future<bool> update(String eventId, String d, {DateTime? staleAt});

  /// Ends [eventId]'s activity, removing it [dismissAfter] later.
  Future<void> end(String eventId, String d, {required Duration dismissAfter});
}

/// The test page's handle: play a scenario on this device.
abstract interface class LiveActivityScenarioLauncher {
  LiveActivityPlatform get platform;

  /// Plays [scenario] to its end; false when it could not start or was cut
  /// short. Whichever way it finishes, no activity is left behind.
  Future<bool> play(LiveActivityScenario scenario);

  /// Cuts the scenario playing now short, ending its activity.
  Future<void> stop();
}

/// Drives one plan at a time, and always ends what it started: a scenario
/// that finishes, fails or is stopped leaves no activity behind, however many
/// it had up.
final class LiveActivityScenarioPlayer {
  LiveActivityScenarioPlayer(
    this._runner, {
    Future<void> Function(Duration)? sleep,
  }) : _sleep = sleep ?? Future<void>.delayed;

  final LiveActivityRunner _runner;
  final Future<void> Function(Duration) _sleep;

  Completer<void>? _stop;

  bool get isPlaying => _stop != null;

  Future<bool> play(LiveActivityPlan plan) async {
    if (_stop != null) return false;
    final stop = _stop = Completer<void>();
    // What each activity started and not yet ended shows, by eventId.
    final shown = <String, String>{};
    var elapsed = Duration.zero;
    try {
      for (final action in plan.actions) {
        final wait = action.at - elapsed;
        if (wait > Duration.zero) {
          await Future.any([_sleep(wait), stop.future]);
        }
        elapsed = action.at;
        if (stop.isCompleted) return false;
        switch (action.kind) {
          case LiveActivityActionKind.start:
            final started = await _runner.start(
              plan.source,
              action.eventId,
              action.d,
              staleAt: action.staleAt,
            );
            if (!started) return false;
            shown[action.eventId] = action.d;
          case LiveActivityActionKind.update:
            final updated = await _runner.update(
              action.eventId,
              action.d,
              staleAt: action.staleAt,
            );
            if (!updated) return false;
            shown[action.eventId] = action.d;
          case LiveActivityActionKind.end:
            shown.remove(action.eventId);
            await _runner.end(
              action.eventId,
              action.d,
              dismissAfter: LiveActivityPlan.dismissAfter,
            );
        }
      }
      return true;
    } on Object {
      // A runner that fails mid-scenario: the finally below still takes the
      // activity down.
      return false;
    } finally {
      // Cut short, by a stop or an activity that went away: take every one
      // still up down now rather than leave a test earthquake on the Lock
      // Screen.
      for (final MapEntry(key: eventId, value: d) in shown.entries) {
        await _runner.end(eventId, d, dismissAfter: Duration.zero);
      }
      _stop = null;
    }
  }

  /// Cuts the plan playing now short; [play] then ends its activity and
  /// returns false.
  Future<void> stop() async {
    final stop = _stop;
    if (stop == null || stop.isCompleted) return;
    stop.complete();
  }
}
