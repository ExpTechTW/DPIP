import 'package:dpip/app/theme/app_glass.dart';
import 'package:dpip/features/home/presentation/weather_sky_host.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:weather_sky/weather_sky.dart';

/// The sky's repaint budget, and the fact that the gap between paints does
/// not schedule a Flutter frame. A timer wakes the ticker; until it fires
/// the engine is not asked for a vsync.
void main() {
  const strike = LightningFrame(age: 0.2, flash: 1, bolt: 1, seed: 2);
  final below = kSkyPrecipitationThreshold / 2;

  /// The three budgets, and the vsyncs each one spans on a 60 and a 120 Hz
  /// panel.
  const paces = <(double hz, int ms, int vsyncs)>[
    (60, 16, 1),
    (60, 33, 2),
    (60, 66, 4),
    (120, 16, 2),
    (120, 33, 4),
    (120, 66, 8),
  ];

  group('the pace in vsyncs', () {
    test('an interval is a whole number of vsyncs of the display', () {
      for (final (hz, ms, vsyncs) in paces) {
        expect(
          skyPaceVsyncs(Duration(milliseconds: ms), hz),
          vsyncs,
          reason: '$ms ms at $hz Hz',
        );
      }
    });

    test('the interval is a floor, with slack for a panel that runs fast', () {
      // 16 ms is 1.44 vsyncs at 90 Hz. One would be 11 ms, under the budget.
      expect(skyPaceVsyncs(const Duration(milliseconds: 16), 90), 2);
      expect(skyPaceVsyncs(const Duration(milliseconds: 33), 90), 3);
      // 2.01 vsyncs at 61 Hz is still every second one.
      expect(skyPaceVsyncs(const Duration(milliseconds: 33), 61), 2);
      // Never no vsync at all.
      expect(skyPaceVsyncs(Duration.zero, 60), 1);
      expect(skyPaceVsyncs(const Duration(milliseconds: -5), 60), 1);
    });

    test('the lead is under a refresh period, and never over 6 ms', () {
      // Three quarters of a period where that is short enough.
      expect(skyPaceLead(144), const Duration(microseconds: 5208));
      expect(skyPaceLead(240), const Duration(microseconds: 3125));
      // 6 ms from there down: a 60 Hz panel that is running at 120 Hz has
      // a vsync every 8.3 ms, and the wake must not get ahead of one.
      expect(skyPaceLead(120), const Duration(milliseconds: 6));
      expect(skyPaceLead(60), const Duration(milliseconds: 6));
      for (final (hz, ms, _) in paces) {
        // The wait does not depend on which of the two rates is reported.
        expect(
          skyPaceWait(Duration(milliseconds: ms), hz),
          skyPaceWait(Duration(milliseconds: ms), 60),
          reason: '$ms ms at $hz Hz',
        );
      }
      for (final (hz, ms, vsyncs) in paces) {
        final period = Duration.microsecondsPerSecond / hz;
        final wait = skyPaceWait(Duration(milliseconds: ms), hz);
        expect(
          wait.inMicroseconds,
          closeTo(vsyncs * period - skyPaceLead(hz).inMicroseconds, 1),
          reason: '$ms ms at $hz Hz',
        );
        // After the last vsync to skip, before the one that is due.
        expect(wait.inMicroseconds, greaterThan((vsyncs - 1) * period));
        expect(wait.inMicroseconds, lessThan(vsyncs * period));
      }
    });

    test('a frame is due by its count of vsyncs, not its milliseconds', () {
      for (final (hz, ms, vsyncs) in paces) {
        final interval = Duration(milliseconds: ms);
        Duration after(double periods) => Duration(
          microseconds: (periods * Duration.microsecondsPerSecond / hz).round(),
        );
        // Two 60 Hz vsyncs read 32 to 34 ms on a millisecond clock. All of
        // them are the second vsync.
        for (final jitter in const [-0.1, 0.0, 0.1]) {
          expect(
            skyPaceDue(after(vsyncs + jitter), interval, hz),
            isTrue,
            reason: '$ms ms at $hz Hz, vsync $vsyncs, jitter $jitter',
          );
          expect(
            skyPaceDue(after(vsyncs - 1 + jitter), interval, hz),
            isFalse,
            reason: '$ms ms at $hz Hz, vsync ${vsyncs - 1}, jitter $jitter',
          );
        }
      }
    });

    /// The vsyncs between frames when a timer paced for [reported] Hz
    /// wakes a display running at [actual] Hz.
    ///
    /// A frame asked for lands on the next vsync. The tick that arms the
    /// timer runs a little after its own vsync, and the timer counts whole
    /// milliseconds and fires up to one late.
    Set<int> gaps(int ms, {required double reported, required double actual}) {
      const tickDelays = <int>[0, 400, 1500, 3000];
      const timerLate = <int>[0, 350, 1000];
      final period = Duration.microsecondsPerSecond / actual;
      final wait = skyPaceWait(Duration(milliseconds: ms), reported);
      final seen = <int>{};
      var vsync = 0;
      for (var frame = 0; frame < 240; frame++) {
        final tick = vsync * period + tickDelays[frame % tickDelays.length];
        final asked =
            tick +
            wait.inMilliseconds * Duration.microsecondsPerMillisecond +
            timerLate[(frame ~/ tickDelays.length) % timerLate.length];
        final next = (asked / period).floor() + 1;
        final since = Duration(microseconds: ((next - vsync) * period).round());
        // The frame the wake asked for is one the strict gate lets through.
        expect(
          skyPaceDue(since, Duration(milliseconds: ms), reported),
          isTrue,
          reason: '$ms ms, $reported Hz reported, $actual Hz, frame $frame',
        );
        seen.add(next - vsync);
        vsync = next;
      }
      return seen;
    }

    test('a timer woken on synthetic vsyncs lands on exactly the due one', () {
      // Every mix of a late tick and a late timer has to land on the same
      // vsync.
      for (final (hz, ms, vsyncs) in paces) {
        expect(gaps(ms, reported: hz, actual: hz), {
          vsyncs,
        }, reason: '$ms ms at $hz Hz');
      }
    });

    test('a panel running at the other rate keeps the same pace', () {
      // Android hands Dart the rate it read with the display metrics. A
      // panel that has since changed mode is paced by what it does, not by
      // what was reported.
      for (final (hz, ms, vsyncs) in paces) {
        final stale = hz == 60 ? 120.0 : 60.0;
        expect(gaps(ms, reported: stale, actual: hz), {
          vsyncs,
        }, reason: '$ms ms at $hz Hz, reported as $stale');
      }
    });

    test('a display that reports no usable rate is paced as 60 Hz', () {
      for (final rate in <double?>[
        null,
        0,
        -60,
        5,
        5000,
        double.nan,
        double.infinity,
      ]) {
        expect(skyRefreshRate(rate), kSkyFallbackRefreshRate, reason: '$rate');
      }
      expect(kSkyFallbackRefreshRate, 60);
      for (final rate in <double>[59.94, 60, 90, 120, 144]) {
        expect(skyRefreshRate(rate), rate);
      }
    });
  });

  group('skyFrameInterval', () {
    test('rain or a strike paints every 16 ms', () {
      expect(
        skyFrameInterval(
          rain: kSkyPrecipitationThreshold,
          snow: 0,
          lightning: LightningFrame.none,
        ),
        const Duration(milliseconds: 16),
      );
      expect(
        skyFrameInterval(rain: 0, snow: 0, lightning: strike),
        const Duration(milliseconds: 16),
      );
    });

    test('snow paints every 33 ms', () {
      // Rain under the painter's gate must not steal the fast budget.
      expect(
        skyFrameInterval(
          rain: below,
          snow: kSkyPrecipitationThreshold,
          lightning: LightningFrame.none,
        ),
        const Duration(milliseconds: 33),
      );
    });

    test('clouds, stars and sun paint every 66 ms', () {
      expect(
        skyFrameInterval(
          rain: below,
          snow: below,
          lightning: LightningFrame.none,
        ),
        const Duration(milliseconds: 66),
      );
    });

    test('rain and a strike outrank snow', () {
      expect(
        skyFrameInterval(
          rain: kSkyPrecipitationThreshold,
          snow: 1,
          lightning: LightningFrame.none,
        ),
        const Duration(milliseconds: 16),
      );
      expect(
        skyFrameInterval(rain: 0, snow: 1, lightning: strike),
        const Duration(milliseconds: 16),
      );
    });
  });

  testWidgets('skipped frames accumulate dt', (tester) async {
    var now = 0.0;
    WeatherSkyBackground.debugFrameNow = () => now;
    addTearDown(() => WeatherSkyBackground.debugFrameNow = null);

    _paceAt(tester, 60);
    late StateSetter rebuild;
    var mode = WeatherMode.snow;
    await pumpLoaded(
      tester,
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return WeatherSkyBackground(
              host: weatherSkyHost,
              takesDarkInk: skyTakesDarkInk,
              active: true,
              mode: mode,
            );
          },
        ),
      ),
    );

    final held = skyPainter(tester);
    // The load ran on the overridden clock, so this picture is the zero
    // anchor and the gaps below are the whole time since it.
    expect(held.frame.time, 0);

    // Snow's budget is 33 ms, which is every second 60 Hz vsync. The pump
    // is the vsync; the sky clock is [now]. The first vsync after a picture
    // is skipped: the picture stays put and the paint mark must not move.
    now = 0.016;
    await tester.pump(_vsync(60));
    expect(identical(skyPainter(tester), held), isTrue);

    // A rebuild from above lands between the two, with the same weather. It
    // is not a tick, so it neither paints nor moves the mark.
    now = 0.020;
    rebuild(() => mode = WeatherMode.snow);
    await tester.pump();
    expect(identical(skyPainter(tester), held), isTrue);

    // The second vsync paints. 33 ms since the painted frame is under the
    // 1/20 s clamp. A mark that advanced on the skipped vsync or on the
    // rebuild would report 17 or 13 ms here.
    now = 0.033;
    await tester.pump(_vsync(60));
    final painted = skyPainter(tester);
    expect(identical(painted, held), isFalse);
    expect(painted.dt, 0.033);
  });

  testWidgets('a weather or resume change paints before the interval', (
    tester,
  ) async {
    var now = 0.0;
    WeatherSkyBackground.debugFrameNow = () => now;
    addTearDown(() => WeatherSkyBackground.debugFrameNow = null);
    _paceAt(tester, 60);

    await pumpLoaded(
      tester,
      const MaterialApp(
        home: WeatherSkyBackground(
          host: weatherSkyHost,
          takesDarkInk: skyTakesDarkInk,
          active: true,
          mode: WeatherMode.clear,
        ),
      ),
    );
    final held = skyPainter(tester);
    expect(held.frame.time, 0);

    // One vsync on is inside the calm budget, so only the change itself
    // can justify a new picture.
    now = 0.010;
    await tester.pump(_vsync(60));
    expect(identical(skyPainter(tester), held), isTrue);

    // The new look is on the frame that brought it, not a tick later.
    await tester.pumpWidget(
      const MaterialApp(
        home: WeatherSkyBackground(
          host: weatherSkyHost,
          takesDarkInk: skyTakesDarkInk,
          active: true,
          mode: WeatherMode.rain,
        ),
      ),
    );
    final raining = skyPainter(tester);
    expect(identical(raining, held), isFalse);
    expect(raining.dt, 0.010);

    await tester.pumpWidget(
      const MaterialApp(
        home: WeatherSkyBackground(
          host: weatherSkyHost,
          takesDarkInk: skyTakesDarkInk,
          active: false,
          mode: WeatherMode.rain,
        ),
      ),
    );
    await tester.pump(_vsync(60));
    expect(identical(skyPainter(tester), raining), isTrue);

    now = 0.012;
    await tester.pumpWidget(
      const MaterialApp(
        home: WeatherSkyBackground(
          host: weatherSkyHost,
          takesDarkInk: skyTakesDarkInk,
          active: true,
          mode: WeatherMode.rain,
        ),
      ),
    );
    final resumed = skyPainter(tester);
    expect(identical(resumed, raining), isFalse);
    expect(resumed.dt, closeTo(0.002, 1e-9));

    // From there the rain is on its own clock: the next vsync is a tick.
    now = 0.029;
    await tester.pump(_vsync(60));
    final next = skyPainter(tester);
    expect(identical(next, resumed), isFalse);
    expect(next.dt, closeTo(0.017, 1e-9));
  });

  testWidgets('a calm sky schedules no frame until the pace timer', (
    tester,
  ) async {
    _paceAt(tester, 60);
    await pumpLoaded(
      tester,
      const MaterialApp(
        home: WeatherSkyBackground(
          host: weatherSkyHost,
          takesDarkInk: skyTakesDarkInk,
          active: true,
          mode: WeatherMode.clear,
        ),
      ),
    );
    // The opening picture has painted and its build has armed the timer.
    // Nothing further is scheduled.
    expect(tester.binding.hasScheduledFrame, isFalse);

    final wait = skyPaceWait(
      skyFrameInterval(rain: 0, snow: 0, lightning: LightningFrame.none),
      60,
    );
    final early = wait - const Duration(milliseconds: 5);
    // delayed advances the fake clock without flushing a frame, so a timer
    // that restarted the ticker leaves hasScheduledFrame set.
    await tester.binding.delayed(early);
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.binding.delayed(const Duration(milliseconds: 10));
    expect(tester.binding.hasScheduledFrame, isTrue);
    // Consume the tick the timer requested. Leaving it pending fails the
    // test for a stray frame callback.
    await tester.pump();
  });

  testWidgets('a mode change schedules a frame immediately', (tester) async {
    var now = 0.0;
    WeatherSkyBackground.debugFrameNow = () => now;
    addTearDown(() => WeatherSkyBackground.debugFrameNow = null);

    late StateSetter setMode;
    var mode = WeatherMode.clear;
    await pumpLoaded(
      tester,
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            setMode = setState;
            return WeatherSkyBackground(
              host: weatherSkyHost,
              takesDarkInk: skyTakesDarkInk,
              active: true,
              mode: mode,
            );
          },
        ),
      ),
    );
    expect(tester.binding.hasScheduledFrame, isFalse);
    final held = skyPainter(tester);

    mode = WeatherMode.rain;
    setMode(() {});
    // The pace timer has not fired. The update itself scheduled the frame.
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump();
    expect(identical(skyPainter(tester), held), isFalse);
  });

  testWidgets('active: false schedules nothing and leaves no timer', (
    tester,
  ) async {
    late StateSetter setActive;
    var active = false;
    await pumpLoaded(
      tester,
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            setActive = setState;
            return WeatherSkyBackground(
              host: weatherSkyHost,
              takesDarkInk: skyTakesDarkInk,
              active: active,
              mode: WeatherMode.clear,
            );
          },
        ),
      ),
    );
    expect(tester.binding.hasScheduledFrame, isFalse);
    // delayed, not pump: a timer that restarted the ticker would leave a
    // frame scheduled. pump would draw that frame and hide it.
    await tester.binding.delayed(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);

    active = true;
    setActive(() {});
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);

    active = false;
    setActive(() {});
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.binding.delayed(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('callbacks registered together share one fire', (tester) async {
    final fired = <String>[];
    void first() => fired.add('first');
    void second() => fired.add('second');
    addTearDown(() {
      SkyFramePulse.shared.cancel(first);
      SkyFramePulse.shared.cancel(second);
    });

    const wait = Duration(milliseconds: 20);
    SkyFramePulse.shared.wake(wait, first);
    SkyFramePulse.shared.wake(wait, second);

    await tester.pump(const Duration(milliseconds: 19));
    expect(fired, isEmpty);

    await tester.pump(const Duration(milliseconds: 1));
    expect(fired, ['first', 'second']);
  });

  testWidgets('a shorter wake brings the shared timer forward', (tester) async {
    final fired = <String>[];
    void late() => fired.add('late');
    void early() => fired.add('early');
    addTearDown(() {
      SkyFramePulse.shared.cancel(late);
      SkyFramePulse.shared.cancel(early);
    });

    SkyFramePulse.shared.wake(const Duration(milliseconds: 50), late);
    SkyFramePulse.shared.wake(const Duration(milliseconds: 10), early);

    await tester.pump(const Duration(milliseconds: 9));
    expect(fired, isEmpty);

    await tester.pump(const Duration(milliseconds: 1));
    expect(fired, ['late', 'early']);
  });

  testWidgets('cancelling the last callback leaves no timer', (tester) async {
    final fired = <String>[];
    void first() => fired.add('first');
    void second() => fired.add('second');
    addTearDown(() {
      SkyFramePulse.shared.cancel(first);
      SkyFramePulse.shared.cancel(second);
    });

    const wait = Duration(milliseconds: 40);
    SkyFramePulse.shared.wake(wait, first);
    SkyFramePulse.shared.wake(wait, second);
    // One waiter remains, so the shared timer stays and fires both that
    // were still registered — here, only the second.
    SkyFramePulse.shared.cancel(first);
    await tester.pump(wait);
    expect(fired, ['second']);

    SkyFramePulse.shared.wake(wait, first);
    SkyFramePulse.shared.cancel(first);
    // Short of [wait], so a timer that survived the last cancel is still
    // pending when the binding checks, and [first] has not run.
    await tester.pump(wait - const Duration(milliseconds: 1));
    expect(fired, ['second']);
  });

  testWidgets('SkyPacedTicker keeps elapsed across one frame per interval', (
    tester,
  ) async {
    _paceAt(tester, 60);
    final ticks = <Duration>[];
    final ticker = await _mountPaced(tester, ticks.add);

    ticker.start();
    await tester.pump();
    expect(ticks, [Duration.zero]);
    expect(ticker.isActive, isTrue);
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);

    // The pulse has not asked for the next frame yet.
    final wait = skyPaceWait(kSkyRainInterval, 60);
    await tester.binding.delayed(wait - const Duration(milliseconds: 1));
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);
    expect(ticks, [Duration.zero]);

    // By the interval the early wake has scheduled exactly one frame.
    await tester.binding.delayed(
      kSkyRainInterval - wait + const Duration(milliseconds: 1),
    );
    expect(SchedulerBinding.instance.hasScheduledFrame, isTrue);

    await tester.pump();
    expect(ticks, [Duration.zero, kSkyRainInterval]);
    ticker.dispose();
  });

  for (final (hz, ms, vsyncs) in paces) {
    // The display reports its own rate, or the other one: the rate Dart is
    // given can be behind a panel that has changed mode.
    for (final reported in <double>[hz, if (hz == 60) 120 else 60]) {
      final name =
          '$ms ms at ${hz.round()} Hz'
          '${reported == hz ? '' : ' reported as ${reported.round()} Hz'}'
          ' is one tick per $vsyncs vsync${vsyncs == 1 ? '' : 's'}';
      testWidgets(name, (tester) async {
        _paceAt(tester, reported);
        final ticked = <int>[];
        final strictTicked = <int>[];
        var vsync = 0;
        final ticker = SkyPacedTicker(
          const TestVSync(),
          (_) => ticked.add(vsync),
          interval: Duration(milliseconds: ms),
        );
        final strict = SkyPacedTicker(
          const TestVSync(),
          (_) => strictTicked.add(vsync),
          interval: Duration(milliseconds: ms),
          strict: true,
        );
        addTearDown(ticker.dispose);
        addTearDown(strict.dispose);

        ticker.start();
        strict.start();
        await tester.pump();
        // Every vsync of the display is pumped. The tickers ask for a frame
        // on the ones they are due on and on no other.
        for (vsync = 1; vsync <= vsyncs * 6; vsync++) {
          await tester.pump(_vsync(hz));
          expect(
            SchedulerBinding.instance.hasScheduledFrame,
            isFalse,
            reason: 'vsync $vsync',
          );
        }
        final due = [for (var i = 0; i <= 6; i++) i * vsyncs];
        expect(ticked, due);
        expect(strictTicked, due);
        ticker.dispose();
        strict.dispose();
      });
    }
  }

  testWidgets('a strict ticker is not brought forward by a faster one', (
    tester,
  ) async {
    _paceAt(tester, 60);
    var vsync = 0;
    final fastTicks = <int>[];
    final slowTicks = <int>[];
    final looseTicks = <int>[];
    final fast = SkyPacedTicker(const TestVSync(), (_) => fastTicks.add(vsync));
    final slow = SkyPacedTicker(
      const TestVSync(),
      (_) => slowTicks.add(vsync),
      interval: const Duration(milliseconds: 66),
      strict: true,
    );
    final loose = SkyPacedTicker(
      const TestVSync(),
      (_) => looseTicks.add(vsync),
      interval: const Duration(milliseconds: 66),
    );
    addTearDown(fast.dispose);
    addTearDown(slow.dispose);
    addTearDown(loose.dispose);

    fast.start();
    slow.start();
    loose.start();
    await tester.pump();
    for (vsync = 1; vsync <= 8; vsync++) {
      await tester.pump(_vsync(60));
    }
    // The pulse wakes all three on the fast one's wait. The strict ticker
    // waits its own interval out; the other takes every wake.
    expect(fastTicks, [0, 1, 2, 3, 4, 5, 6, 7, 8]);
    expect(slowTicks, [0, 4, 8]);
    expect(looseTicks, fastTicks);

    // With the fast one gone, what is left of the strict interval is still
    // waited to the vsync it was due on.
    fast.stop();
    loose.stop();
    for (vsync = 9; vsync <= 16; vsync++) {
      await tester.pump(_vsync(60));
    }
    expect(slowTicks, [0, 4, 8, 12, 16]);
    slow.dispose();
  });

  testWidgets('a deferred ticker first ticks one interval after its frame', (
    tester,
  ) async {
    _paceAt(tester, 60);
    var vsync = 0;
    final ticked = <int>[];
    final ticker = SkyPacedTicker(
      const TestVSync(),
      (_) => ticked.add(vsync),
      interval: const Duration(milliseconds: 33),
      strict: true,
    );
    addTearDown(ticker.dispose);

    // Deferred from inside a frame, the way a build that has just painted
    // does it. That frame is the one the wait is counted from.
    SchedulerBinding.instance.scheduleFrameCallback((_) => ticker.defer());
    await tester.pump();
    expect(ticker.isActive, isTrue);
    expect(ticked, isEmpty);
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);

    for (vsync = 1; vsync <= 4; vsync++) {
      await tester.pump(_vsync(60));
    }
    expect(ticked, [2, 4]);

    // Deferred again a vsync after a tick, the wait starts over from there.
    SchedulerBinding.instance.scheduleFrameCallback((_) => ticker.defer());
    vsync = 5;
    await tester.pump(_vsync(60));
    for (vsync = 6; vsync <= 9; vsync++) {
      await tester.pump(_vsync(60));
    }
    expect(ticked, [2, 4, 7, 9]);
    ticker.dispose();
  });

  testWidgets('stopping inside onTick does not arm another wake', (
    tester,
  ) async {
    var ticks = 0;
    late SkyPacedTicker ticker;
    await tester.pumpWidget(
      _PaceHost(
        onCreated: (vsync) {
          ticker = SkyPacedTicker(vsync, (_) {
            ticks += 1;
            ticker.stop();
          });
        },
      ),
    );
    addTearDown(ticker.dispose);

    ticker.start();
    await tester.pump();
    expect(ticks, 1);
    expect(ticker.isActive, isFalse);
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);

    await tester.pump(const Duration(seconds: 1));
    expect(ticks, 1);
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);
    ticker.dispose();
  });

  testWidgets('SkyPacedTicker does not tick while TickerMode is off', (
    tester,
  ) async {
    final ticks = <Duration>[];
    late SkyPacedTicker ticker;
    late StateSetter setEnabled;
    var enabled = false;

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          setEnabled = setState;
          return TickerMode(
            enabled: enabled,
            child: _PaceHost(
              onCreated: (vsync) {
                ticker = SkyPacedTicker(vsync, ticks.add);
              },
            ),
          );
        },
      ),
    );
    addTearDown(ticker.dispose);

    ticker.start();
    await tester.pump();
    await tester.pump(kSkyRainInterval);
    expect(ticks, isEmpty);
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);

    enabled = true;
    setEnabled(() {});
    // The mode change unmutes during this frame, so the tick is the next one.
    await tester.pump();
    expect(ticks, isEmpty);
    await tester.pump();
    expect(ticks, [Duration.zero]);
    ticker.dispose();
  });
}

Future<SkyPacedTicker> _mountPaced(
  WidgetTester tester,
  void Function(Duration elapsed) onTick,
) async {
  late SkyPacedTicker ticker;
  await tester.pumpWidget(
    _PaceHost(
      onCreated: (vsync) {
        ticker = SkyPacedTicker(vsync, onTick);
      },
    ),
  );
  addTearDown(ticker.dispose);
  return ticker;
}

class _PaceHost extends StatefulWidget {
  const _PaceHost({required this.onCreated});

  final void Function(TickerProvider vsync) onCreated;

  @override
  State<_PaceHost> createState() => _PaceHostState();
}

class _PaceHostState extends State<_PaceHost>
    with SingleTickerProviderStateMixin {
  @override
  void initState() {
    super.initState();
    widget.onCreated(this);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// The picture the sky has on screen. The [CustomPaint] keeps one
/// [SkyPicturePainter] for its whole life; a tick replaces what it holds.
WeatherSkyPainter skyPainter(WidgetTester tester) {
  final painter = tester
      .widget<CustomPaint>(
        find.descendant(
          of: find.byType(WeatherSkyBackground),
          matching: find.byType(CustomPaint),
        ),
      )
      .painter!;
  return (painter as SkyPicturePainter).current;
}

/// Puts the test display at [hz] until the test ends.
void _paceAt(WidgetTester tester, double hz) {
  tester.view.display.refreshRate = hz;
  addTearDown(tester.view.display.resetRefreshRate);
}

/// One refresh period at [hz]: the step a pump takes to stand for a vsync.
Duration _vsync(double hz) =>
    Duration(microseconds: (Duration.microsecondsPerSecond / hz).round());

/// Pumps [widget] and waits for the backdrop's shader/sprite load — a real
/// async load that the fake test clock cannot advance on its own.
Future<void> pumpLoaded(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(widget);
  final sky = find.byType(WeatherSkyBackground);
  final paint = find.descendant(of: sky, matching: find.byType(CustomPaint));
  for (var i = 0; i < 40 && tester.widgetList(paint).isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
  expect(paint, findsOneWidget, reason: 'the sky shaders should load');
}
