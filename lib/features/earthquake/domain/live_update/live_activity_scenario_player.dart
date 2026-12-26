/// Plays a [LiveActivityPlan] through a platform's [LiveActivityRunner].
library;

import 'dart:async';

import 'package:dpip/features/earthquake/domain/live_update/live_activity_scenarios.dart';

/// Where a scenario plays; decides the test page's group title.
enum LiveActivityPlatform {
  /// A Live Activity.
  ios,

  /// A Live Update.
  android,
}

/// How starting an activity went.
enum LiveActivityStart {
  started,

  /// Refused because the app is not in front: iOS starts a Live Activity
  /// only for an app in front (only a push can start one from the
  /// background).
  notInForeground,

  /// Refused for any other reason: switched off, unsupported, a platform
  /// error.
  failed,
}

/// How a scenario played, worst first last.
enum LiveActivityPlayResult {
  /// Every activity started and played to its end.
  played,

  /// At least one activity could not start because the app was no longer in
  /// front; the others played to their end.
  notInForeground,

  /// An activity could not start or went away, or the scenario was stopped or
  /// failed.
  failed,
}

/// The one thing a platform supplies: activities it can start, update and
/// end, generated on the device with no server and no push. Each is known by
/// its eventId, and several can be up at once (a scenario of two quakes);
/// starting one leaves the others alone.
abstract interface class LiveActivityRunner {
  LiveActivityPlatform get platform;

  /// Starts [eventId]'s activity, or says why it could not.
  Future<LiveActivityStart> start(
    LiveActivitySource source,
    String eventId,
    String d, {
    DateTime? staleAt,
  });

  /// Shows [d] on [eventId]'s activity; false when it is gone (dismissed, or
  /// the system ended it when the app ran out of background time).
  Future<bool> update(String eventId, String d, {DateTime? staleAt});

  /// Ends [eventId]'s activity showing [d]. With [keep], as a real `e`
  /// ends one: the card stays — on iOS with the system's default dismissal,
  /// on Android as the kept card out of the status bar — until whatever
  /// removes a real one. Without it, taken down at once: a scenario cut
  /// short.
  Future<void> end(String eventId, String d, {required bool keep});
}

/// The test page's handle: play a scenario on this device.
abstract interface class LiveActivityScenarioLauncher {
  LiveActivityPlatform get platform;

  /// Plays [scenario] to its end, and says how it went. One that plays to
  /// its end leaves its cards ended and kept, as a real event does; one cut
  /// short leaves nothing behind.
  Future<LiveActivityPlayResult> play(LiveActivityScenario scenario);

  /// Cuts the scenario playing now short, ending its activity.
  Future<void> stop();
}

/// Drives one plan at a time, and always ends what it started: a scenario
/// that plays to its end ends each card as a real `e` does and leaves it kept;
/// one that fails or is stopped takes every card still up down at once.

///
/// One activity that cannot start, or goes away, does not take the others
/// with it: its own later steps are skipped and the rest play on. Only a
/// stop ends everything at once — and the system running the app out of
/// background time, which on iOS ends every scenario activity natively.
final class LiveActivityScenarioPlayer {
  LiveActivityScenarioPlayer(
    this._runner, {
    Future<void> Function(Duration)? sleep,
  }) : _sleep = sleep ?? Future<void>.delayed;

  final LiveActivityRunner _runner;
  final Future<void> Function(Duration) _sleep;

  Completer<void>? _stop;

  bool get isPlaying => _stop != null;

  Future<LiveActivityPlayResult> play(LiveActivityPlan plan) async {
    if (_stop != null) return LiveActivityPlayResult.failed;
    final stop = _stop = Completer<void>();
    // What each activity started and not yet ended shows, by eventId.
    final shown = <String, String>{};
    // Activities that could not start, or went away: their steps are skipped.
    final dropped = <String>{};
    var result = LiveActivityPlayResult.played;
    void worsen(LiveActivityPlayResult to) {
      if (to.index > result.index) result = to;
    }

    var elapsed = Duration.zero;
    try {
      for (final action in plan.actions) {
        final wait = action.at - elapsed;
        if (wait > Duration.zero) {
          await Future.any([_sleep(wait), stop.future]);
        }
        elapsed = action.at;
        if (stop.isCompleted) return LiveActivityPlayResult.failed;
        if (dropped.contains(action.eventId)) continue;
        switch (action.kind) {
          case LiveActivityActionKind.start:
            final started = await _runner.start(
              plan.source,
              action.eventId,
              action.d,
              staleAt: action.staleAt,
            );
            switch (started) {
              case LiveActivityStart.started:
                shown[action.eventId] = action.d;
              case LiveActivityStart.notInForeground:
                dropped.add(action.eventId);
                worsen(LiveActivityPlayResult.notInForeground);
              case LiveActivityStart.failed:
                dropped.add(action.eventId);
                worsen(LiveActivityPlayResult.failed);
            }
          case LiveActivityActionKind.update:
            final updated = await _runner.update(
              action.eventId,
              action.d,
              staleAt: action.staleAt,
            );
            if (updated) {
              shown[action.eventId] = action.d;
            } else {
              // Gone — dismissed, or ended when the background time ran
              // out. It stays in [shown] so the finally below makes sure.
              dropped.add(action.eventId);
              worsen(LiveActivityPlayResult.failed);
            }
          case LiveActivityActionKind.end:
            shown.remove(action.eventId);
            await _runner.end(action.eventId, action.d, keep: true);
        }
      }
      return result;
    } on Object {
      // A runner that fails mid-scenario: the finally below still takes the
      // activities down.
      return LiveActivityPlayResult.failed;
    } finally {
      // Cut short, by a stop, a failure, or an activity that went away: take
      // every one still up down now rather than leave a test earthquake on
      // the Lock Screen.
      for (final MapEntry(key: eventId, value: d) in shown.entries) {
        await _runner.end(eventId, d, keep: false);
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
