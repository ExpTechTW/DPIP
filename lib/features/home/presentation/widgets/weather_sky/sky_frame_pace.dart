import 'dart:async';
import 'dart:ui' as ui;

import 'package:dpip/features/home/presentation/widgets/weather_sky/weather_sky_painter.dart';
import 'package:flutter/scheduler.dart';

/// Repaint budget shared by rain and a lightning strike.
const Duration kSkyRainInterval = Duration(milliseconds: 16);

/// The refresh rate assumed for a display that does not report a usable one.
const double kSkyFallbackRefreshRate = 60;

/// [reported] when it is a rate a display can run at, otherwise
/// [kSkyFallbackRefreshRate].
///
/// An embedder with no display to ask reports zero, and a wake laid out
/// against a rate that is absurdly low would hold every frame for seconds.
/// Assuming 60 on a display that really is slower only asks for its next
/// vsync a little early.
double skyRefreshRate(double? reported) {
  if (reported == null ||
      !reported.isFinite ||
      reported < 20 ||
      reported > 1000) {
    return kSkyFallbackRefreshRate;
  }
  return reported;
}

/// The refresh rate of the display [view] is on, through [skyRefreshRate].
double skyRefreshRateOf(ui.FlutterView view) {
  try {
    return skyRefreshRate(view.display.refreshRate);
  } on Object {
    // The view's display is not registered: a host with no display API.
    return kSkyFallbackRefreshRate;
  }
}

/// The refresh rate of the app's first view, for a paced ticker whose owner
/// did not give it one.
double skyDisplayRefreshRate() {
  final dispatcher = SchedulerBinding.instance.platformDispatcher;
  final view = dispatcher.implicitView ?? dispatcher.views.firstOrNull;
  return view == null ? kSkyFallbackRefreshRate : skyRefreshRateOf(view);
}

/// How far past a whole number of vsyncs an interval may run and still be
/// paced as that many, in vsyncs.
///
/// The budgets sit just under whole 60 Hz frames (16, 33 and 66 ms against
/// 16.7, 33.3 and 66.7), so on a 60 or 120 Hz panel they round up with room
/// to spare. The slack is for a panel that runs a few percent fast: 33 ms is
/// 2.01 vsyncs at 61 Hz, and that is still every second one, not every
/// third.
const double _kPaceSlack = 0.1;

/// Whole vsyncs between two frames paced [interval] apart at [refreshRate].
///
/// The fewest whose span reaches [interval], so the interval stays a floor:
/// 16 ms is every vsync at 60 Hz and every second one at 120 Hz, 33 ms every
/// second and fourth, 66 ms every fourth and eighth.
///
/// A frame can only land on a vsync, so the count is the pace and the
/// milliseconds are not. The sky used to test a stopwatch gap against the
/// interval instead. Two 60 Hz vsyncs are 33.3 ms; the stopwatch read that
/// in whole milliseconds, as 33 or 34, and a 33 that the subtraction
/// returned as 32.999… failed `>= 33 ms`. That frame was held for a third
/// vsync. Snow measured 26.7 fps on a 60 Hz phone.
int skyPaceVsyncs(Duration interval, double refreshRate) {
  final vsyncs =
      interval.inMicroseconds * refreshRate / Duration.microsecondsPerSecond;
  final whole = (vsyncs - _kPaceSlack).ceil();
  return whole < 1 ? 1 : whole;
}

/// The most of a refresh period [skyPaceLead] takes.
const double _kPaceLead = 0.75;

/// The longest [skyPaceLead], whatever the refresh rate.
const Duration _kPaceLeadCap = Duration(milliseconds: 6);

/// How long before the due vsync a paced wake asks for its frame: three
/// quarters of a refresh period, and no more than 6 ms.
///
/// A frame that is asked for lands on the next vsync, so the wake has to
/// fall after the last vsync to skip and before the one that is due. A
/// timer is never early and can be late, which argues for a long lead.
///
/// The cap argues the other way. The period that counts is the one the
/// display really runs at, and the reported rate can be behind it. On
/// Android the rate Dart sees is read when the display metrics are sent,
/// not when the panel changes mode, so a phone that moves between 60 and
/// 120 Hz can still say 60 while it runs at 120. Three quarters of a 60 Hz
/// period is 12.5 ms, longer than a whole 120 Hz one: the wake would fall
/// ahead of a vsync it was meant to skip, and rain would paint 120 times a
/// second. At 6 ms the lead is under a 120 Hz period, and a 60 or a 120 Hz
/// panel gets the same wait whichever of the two rates it reports.
Duration skyPaceLead(double refreshRate) {
  final lead = Duration(
    microseconds: (Duration.microsecondsPerSecond / refreshRate * _kPaceLead)
        .round(),
  );
  return lead < _kPaceLeadCap ? lead : _kPaceLeadCap;
}

/// How long after a frame the wake fires so that the next frame lands
/// [skyPaceVsyncs] later: that many refresh periods, less [skyPaceLead].
Duration skyPaceWait(Duration interval, double refreshRate) {
  final period = Duration.microsecondsPerSecond / refreshRate;
  final due = Duration(
    microseconds: (skyPaceVsyncs(interval, refreshRate) * period).round(),
  );
  return due - skyPaceLead(refreshRate);
}

/// Whether a frame [since] the last one is the one [interval] comes due on.
///
/// Frame times are vsync times. The frame a wake asks for is
/// [skyPaceVsyncs] on from the last, which is [skyPaceLead] past the wait.
/// A frame that comes before the wait is up was asked for by something
/// else, on a vsync this pace skips.
bool skyPaceDue(Duration since, Duration interval, double refreshRate) =>
    since >= skyPaceWait(interval, refreshRate);

/// Minimum time between painted sky frames for this scene.
///
/// Clouds, stars and the sun drift slowly enough that a full-screen picture
/// on every vsync is wasted. Rain and a lightning strike do not: a near drop
/// falls a few percent of the screen in one frame, and a bolt is a flash.
/// Snow sits between them. Rain and a strike share the fast budget and are
/// checked first, so either one outranks snow — a rain-snow mix, or a bolt
/// over snow, stays on the rain clock.
///
/// The gates are the painter's own ([skyPrecipitationOn] and
/// [LightningFrame.isActive]). [kSkyRainInterval] and 33 ms are both under
/// the backdrop's 1/20 s particle clamp, so a paced rain or snow step is
/// not shortened and the flakes are not slowed. The calm budget can reach
/// that clamp; nothing on that path integrates `dt`.
Duration skyFrameInterval({
  required double rain,
  required double snow,
  required LightningFrame lightning,
  bool meteor = false,
}) {
  // A meteor crosses a third of the screen in under a second. On the calm
  // budget that is a dozen jumps; it borrows the fast one for as long as it
  // lasts.
  if (skyPrecipitationOn(rain) || lightning.isActive || meteor) {
    return kSkyRainInterval;
  }
  if (skyPrecipitationOn(snow)) {
    return const Duration(milliseconds: 33);
  }
  return const Duration(milliseconds: 66);
}

/// One wake shared by the sky animations.
///
/// Callbacks registered before the pending timer fires run in that one
/// fire, so the frames they ask for land on the same vsync. A shorter wait
/// replaces the timer; a longer one joins the callbacks already waiting.
final class SkyFramePulse {
  SkyFramePulse._();

  static final SkyFramePulse shared = SkyFramePulse._();

  final Set<VoidCallback> _waiting = {};
  Timer? _timer;
  Duration _wait = Duration.zero;

  /// Adds [callback] to the pending fire, arming or bringing the timer
  /// forward when [wait] is sooner than whatever is already scheduled.
  void wake(Duration wait, VoidCallback callback) {
    _waiting.add(callback);
    if (_timer == null || wait < _wait) {
      _timer?.cancel();
      _wait = wait;
      _timer = Timer(wait, _fire);
    }
  }

  /// Drops [callback]. The timer goes with the last one.
  void cancel(VoidCallback callback) {
    _waiting.remove(callback);
    if (_waiting.isEmpty) {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _fire() {
    _timer = null;
    final due = _waiting.toList(growable: false);
    _waiting.clear();
    for (final callback in due) {
      callback();
    }
  }
}

/// A ticker that asks for one frame per [interval] instead of one per vsync.
///
/// After each frame the inner ticker stops, and [SkyFramePulse] starts it
/// again [skyPaceWait] later, which is [skyPaceLead] before the vsync the
/// interval comes due on. The elapsed time passed to the callback runs from
/// [start] across those pauses: the inner ticker's own elapsed is zero on
/// every frame, because starting it resets its clock. The inner ticker comes
/// from the [TickerProvider], so a disabled ticker mode mutes it. A muted
/// ticker does not tick and therefore does not arm the pulse; enabling the
/// mode lets it tick again.
final class SkyPacedTicker {
  SkyPacedTicker(
    TickerProvider vsync,
    this._onTick, {
    this.interval = kSkyRainInterval,
    this.strict = false,
    this.refreshRate,
  }) {
    _inner = vsync.createTicker(_tick);
  }

  final TickerCallback _onTick;

  /// The time between ticks. It is read when a wake is armed, so a callback
  /// that changes it sets the wait for the tick that follows it.
  Duration interval;

  /// Whether a frame that comes before [interval] is up is waited out
  /// instead of ticked.
  ///
  /// [SkyFramePulse] fires every waiting ticker on the shortest wait, so a
  /// faster animation brings a slower one forward. An owner that integrates
  /// elapsed time can take those ticks. One that draws a full picture per
  /// tick sets this, and such a frame only arms the rest of the wait.
  final bool strict;

  /// The display's refresh rate, which [interval] is counted in vsyncs of.
  /// Null reads the app's first view, for an owner with no context to ask.
  double? refreshRate;

  late final Ticker _inner;
  bool _running = false;

  /// Frame time of the first tick since [start]. Later ticks subtract it,
  /// so the elapsed value keeps growing while the inner ticker is stopped.
  Duration? _origin;

  /// Frame time the wait in progress is measured from: the last tick, or
  /// the frame [defer] was called on. Null lets the next frame tick.
  Duration? _last;

  bool get isActive => _running;

  double get _rate => refreshRate ?? skyDisplayRefreshRate();

  /// Starts a new run. A ticker that is already running stays on its clock.
  void start() {
    if (_running) return;
    _running = true;
    _origin = null;
    _last = null;
    _inner.start();
  }

  /// Starts a run, or restarts the wait of one in progress, with the next
  /// tick one [interval] after the frame being drawn.
  ///
  /// For an owner that has drawn outside a tick, on the frame that brought
  /// it a new look, and wants the pace to follow from that picture. No frame
  /// is asked for here; [start] would ask for the next vsync, one the owner
  /// has nothing new to draw on.
  void defer() {
    if (!_running) {
      _running = true;
      _origin = null;
    }
    final scheduler = SchedulerBinding.instance;
    // The frame time exists only while a frame is being produced.
    _last = scheduler.schedulerPhase == SchedulerPhase.idle
        ? null
        : scheduler.currentFrameTimeStamp;
    _inner.stop();
    SkyFramePulse.shared
      ..cancel(_wake)
      ..wake(skyPaceWait(interval, _rate), _wake);
  }

  /// Stops the run and drops any wake already registered for it.
  void stop() {
    _running = false;
    SkyFramePulse.shared.cancel(_wake);
    _inner.stop();
  }

  /// Stops the run and releases the inner ticker.
  void dispose() {
    stop();
    _inner.dispose();
  }

  void _tick(Duration _) {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final rate = _rate;
    final last = _last;
    if (strict && last != null) {
      final since = now - last;
      if (!skyPaceDue(since, interval, rate)) {
        // A frame this ticker's own wake did not ask for. The wake goes
        // back to where it was.
        _inner.stop();
        SkyFramePulse.shared.wake(skyPaceWait(interval, rate) - since, _wake);
        return;
      }
    }
    _last = now;
    _origin ??= now;
    _onTick(now - _origin!);
    if (!_running) return;
    _inner.stop();
    SkyFramePulse.shared.wake(skyPaceWait(interval, rate), _wake);
  }

  void _wake() {
    if (_running && !_inner.isActive) {
      _inner.start();
    }
  }
}
