/// Counts how the app is used, on the device and nowhere else.
///
/// The year-in-review screen needs three things: how often the app was opened,
/// when in the day that happened, and which screens were visited. This class
/// is the only writer of that history — it files each event into
/// [UsageStore]'s `usage_count` table and keeps a [Stopwatch] for the time the
/// app spent in the foreground.
///
/// **The numbers never leave the device.** No request carries them, no report
/// includes them, and the screen that shows them says so. That is also why the
/// table is so plain: a day, a bucket and a count, with no machine or user
/// identifier to make it personal.
library;

import 'dart:async';

import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/storage/usage_store.dart';

/// Records app opens, foreground time and screen visits.
class UsageRecorder {
  UsageRecorder(this._store);

  final UsageStore _store;

  /// Foreground time so far; started and stopped by the lifecycle callbacks.
  ///
  /// A [Stopwatch] rather than two timestamps: it measures elapsed time on a
  /// monotonic clock, so a device whose clock is corrected mid-session — or
  /// jumping timezone — cannot turn a minute of use into an hour.
  final Stopwatch _foreground = Stopwatch();

  bool _inForeground = false;

  /// The app came to the foreground: count one open, and start the clock.
  ///
  /// Idempotent. A cold start counts it from `initState` and then receives a
  /// `resumed` state on some platforms; counting twice would inflate the year's
  /// total by one for every launch.
  void onForeground() {
    if (_inForeground) return;
    _inForeground = true;
    final now = AppTime.utc8;
    final day = _taipeiDay(now);
    unawaited(_store.increment(day, usageOpenBucket));
    unawaited(_store.increment(day, usageHourBucket(now.hour)));
    _foreground.start();
  }

  /// The app left the foreground: file the seconds it spent in it.
  ///
  /// Called from `paused`, `hidden` and `detached` — the first of them banks the
  /// seconds, so a process killed in the background has not lost the session;
  /// the later states then find the clock stopped. Deliberately **not**
  /// `inactive`: on iOS that also fires for the app switcher and system sheets,
  /// which would both bank and re-count an open on the way back.
  void onBackground() {
    if (!_inForeground) return;
    _inForeground = false;
    _foreground.stop();
    final seconds = _foreground.elapsed.inSeconds;
    _foreground.reset();
    if (seconds <= 0) return;
    unawaited(
      _store.increment(
        _taipeiDay(AppTime.utc8),
        usageForegroundSecondsBucket,
        seconds,
      ),
    );
  }

  /// One visit to [route], named as `AppRoutes` names it.
  ///
  /// The route name is an identifier (`yearReview`), not user-facing text: the
  /// screen that shows it maps the ones it has a label for and drops the rest.
  void recordScreen(String route) {
    if (route.isEmpty) return;
    unawaited(
      _store.increment(_taipeiDay(AppTime.utc8), usageScreenBucket(route)),
    );
  }

  /// `YYYY-MM-DD` for [taipei] (a wall clock already shifted to +8).
  ///
  /// The day is Taipei's, not the device's timezone's, so a device abroad still
  /// files its opens on the calendar the rest of the app and the backend use.
  static String _taipeiDay(DateTime taipei) =>
      '${taipei.year.toString().padLeft(4, '0')}-'
      '${taipei.month.toString().padLeft(2, '0')}-'
      '${taipei.day.toString().padLeft(2, '0')}';
}

/// Turns a stream of "what is on screen now" into one visit per **new** screen.
///
/// The router delegate notifies for many reasons that are not navigation — a
/// rebuild, a redirect, a resize — and a listener that counted every
/// notification would file dozens of visits per tap. It also re-notifies for
/// the same location while the user stays on it, which is most of the time.
///
/// Null (no route name yet, or a route that has none) is not a visit and does
/// not clear the memory: an error page or a dialog must not make the tab behind
/// it count again when it closes.
class ScreenVisitDeduper {
  String? _last;

  /// The screen to record for [name], or null when there is nothing new.
  String? admit(String? name) {
    if (name == null || name.isEmpty) return null;
    if (name == _last) return null;
    _last = name;
    return name;
  }
}
