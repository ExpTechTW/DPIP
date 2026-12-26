import 'dart:ui' show ImageFilter;

import 'package:dpip/features/home/presentation/weather_sky_host.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:weather_sky/weather_sky.dart';

/// `RainOnGlass` wraps the home sheet's own content, which is the surface the
/// user drags to collapse the sheet. A decorative filter must never eat that
/// gesture.
void main() {
  testWidgets('a scrollable inside RainOnGlass still scrolls', (tester) async {
    final controller = ScrollController();
    await tester.pumpWidget(
      MaterialApp(
        home: RainOnGlass(
          host: weatherSkyHost,
          intensity: 0.8,
          child: ListView.builder(
            controller: controller,
            itemCount: 60,
            itemBuilder: (context, i) =>
                SizedBox(height: 50, child: Text('row $i')),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.drag(find.text('row 1'), const Offset(0, -300));
    // The droplet ticker repeats forever, so `pumpAndSettle` would never
    // return — pump a fixed number of frames instead.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(
      controller.offset,
      greaterThan(0),
      reason: 'drag did not scroll: offset ${controller.offset}',
    );
    controller.dispose();
  });

  testWidgets('taps reach a button inside RainOnGlass', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: RainOnGlass(
          host: weatherSkyHost,
          intensity: 0.8,
          child: Center(
            child: ElevatedButton(
              onPressed: () => taps++,
              child: const Text('tap me'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('tap me'));
    await tester.pump();

    expect(taps, 1, reason: 'tap did not reach the button');
  });

  testWidgets('an unsupported shader filter stops scheduling frames', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: RainOnGlass(
          host: weatherSkyHost,
          intensity: 0.8,
          child: SizedBox.expand(),
        ),
      ),
    );

    // Widget tests use Skia, where ImageFilter.shader is unsupported. Once
    // that capability check fails, there is no drawable effect and therefore
    // no reason to keep a 60 fps ticker alive.
    await tester.pumpAndSettle(const Duration(milliseconds: 16));

    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('a card faded to zero opacity schedules no frames', (
    tester,
  ) async {
    // `build` never constructs the filter below opacity 0.004, so the Skia
    // capability check above never fires here — the only thing that can stop
    // the ticker is the opacity gate itself. Before it existed, this widget
    // spun a vsync loop forever on an invisible card.
    await tester.pumpWidget(
      const MaterialApp(
        home: RainOnGlass(
          host: weatherSkyHost,
          intensity: 0.8,
          opacity: 0,
          child: SizedBox.expand(),
        ),
      ),
    );
    // A bounded pump: with the bug the ticker repeats forever and
    // `pumpAndSettle` would never return.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('rain on the glass schedules the next frame one interval later', (
    tester,
  ) async {
    // The test backend has no shader image filter, so the ticker would
    // otherwise never start and there would be no paced gap to see.
    addTearDown(() => RainOnGlass.debugRunTickerWithoutShaderFilter = false);
    RainOnGlass.debugRunTickerWithoutShaderFilter = true;

    await tester.pumpWidget(
      const MaterialApp(
        home: RainOnGlass(
          host: weatherSkyHost,
          intensity: 0.8,
          child: SizedBox.expand(),
        ),
      ),
    );
    await _waitForTicker(tester);

    // The first tick. It asks for no frame of its own: the ticker stops
    // until the shared pulse wakes it.
    await tester.pump();
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);

    // The pulse has not asked for the next frame yet.
    final wait = skyPaceWait(_glassInterval, skyDisplayRefreshRate());
    await tester.binding.delayed(wait - const Duration(milliseconds: 1));
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);

    // By the interval the early wake has scheduled exactly one frame.
    await tester.binding.delayed(
      _glassInterval - wait + const Duration(milliseconds: 1),
    );
    expect(SchedulerBinding.instance.hasScheduledFrame, isTrue);

    await tester.pump();
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);
  });

  testWidgets('the glass steps a 30 Hz clock', (tester) async {
    addTearDown(() => RainOnGlass.debugRunTickerWithoutShaderFilter = false);
    RainOnGlass.debugRunTickerWithoutShaderFilter = true;
    addTearDown(debugResetWeatherRasterCounts);

    await tester.pumpWidget(
      const MaterialApp(
        home: RainOnGlass(
          host: weatherSkyHost,
          intensity: 0.8,
          child: SizedBox.expand(),
        ),
      ),
    );
    await _waitForTicker(tester);
    debugResetWeatherRasterCounts();

    // The first callback has no dt, so it is not a step.
    await tester.pump();
    expect(debugWeatherSolverSteps, 0);

    // One second of 120 Hz frames. The ticker takes roughly one in four of
    // them, and each of those is less than two quanta after the one before.
    const frame = Duration(milliseconds: 8);
    const frames = 125;
    var idle = 0;
    for (var i = 0; i < frames; i++) {
      final steps = debugWeatherSolverSteps;
      await tester.pump(frame);
      final stepped = debugWeatherSolverSteps - steps;
      expect(stepped, lessThanOrEqualTo(1));
      if (stepped == 0) idle++;
    }

    // Time moves in whole [kRainOnGlassStep] quanta and never runs ahead of
    // the frames that carried it. What it is behind by is the start — the
    // ticker's first two callbacks set its clock and step nothing — and the
    // part of a quantum still being carried.
    expect(kRainOnGlassStep, 1 / 30);
    final elapsed = (frame * frames).inMicroseconds / 1e6;
    final quanta = (elapsed / kRainOnGlassStep).floor();
    expect(debugWeatherSolverSteps, lessThanOrEqualTo(quanta));
    expect(debugWeatherSolverSteps, greaterThanOrEqualTo(quanta - 3));
    expect(idle, greaterThan(frames ~/ 2));
  });

  // Which vsync the ticker's clock starts on decides which way the sums
  // below round, so both are run: a clock that only keeps time from one of
  // them keeps it by luck.
  for (final start in [0, 1]) {
    testWidgets('at a steady 60 Hz the glass steps on every second frame, '
        'from vsync $start', (tester) async {
      addTearDown(() => RainOnGlass.debugRunTickerWithoutShaderFilter = false);
      RainOnGlass.debugRunTickerWithoutShaderFilter = true;
      addTearDown(debugResetWeatherRasterCounts);
      addTearDown(tester.view.display.reset);
      tester.view.display.refreshRate = 60;

      await tester.pumpWidget(
        const MaterialApp(
          home: RainOnGlass(
            host: weatherSkyHost,
            intensity: 0.8,
            child: SizedBox.expand(),
          ),
        ),
      );
      await _waitForTicker(tester);
      debugResetWeatherRasterCounts();

      // Frames at the times a 60 Hz panel really delivers them. A sixtieth
      // of a second is not a whole number of microseconds, so they come
      // 16 666 or 16 667 µs apart, and the two the ticker is paced across add
      // up to 33 333 or 33 334 — one side or the other of a step of 33 333.3.
      int vsync(int n) => (n * Duration.microsecondsPerSecond / 60).round();

      // The first callback has no dt, so it is not a step.
      var at = vsync(start);
      await tester.pump(Duration(microseconds: at));
      expect(debugWeatherSolverSteps, 0);

      // Two seconds of them. A step count read straight off those sums came
      // out 0, 2, 1, 0, 2, 1 at a frame rate that never wavered.
      final stepped = <int>[];
      for (var frame = 1; frame <= 120; frame++) {
        final due = vsync(start + frame);
        final before = debugWeatherSolverSteps;
        await tester.pump(Duration(microseconds: due - at));
        at = due;
        stepped.add(debugWeatherSolverSteps - before);
      }

      // The first few frames only set the ticker's clock. From its first
      // step on it is one step, one frame held, without exception.
      final first = stepped.indexOf(1);
      expect(first, inInclusiveRange(0, 4), reason: '$stepped');
      for (var i = first; i < stepped.length; i++) {
        expect(
          stepped[i],
          (i - first).isEven ? 1 : 0,
          reason: 'frame $i of $stepped',
        );
      }
    });
  }

  testWidgets('setting the glass filter does not run performLayout again', (
    tester,
  ) async {
    // The widget-test backend has no shader image filter, so the ticker
    // cannot be what changes the filter here. The render object is given one
    // directly, the way a step hands it one.
    final layouts = _LayoutCount();
    await tester.pumpWidget(
      MaterialApp(
        home: LayoutBuilder(
          builder: (context, constraints) {
            return _CountLayouts(
              count: layouts,
              child: const RainOnGlass(
                host: weatherSkyHost,
                intensity: 0.8,
                child: SizedBox.expand(),
              ),
            );
          },
        ),
      ),
    );

    final render = tester.renderObject<RenderRainGlassFiltered>(
      find.byType(RainGlassFiltered),
    );
    expect(render.filter, isNull);
    expect(render.debugNeedsPaint, isFalse);
    final afterFirst = layouts.performLayouts;
    expect(afterFirst, greaterThan(0));

    render.filter = ImageFilter.blur(sigmaX: 1, sigmaY: 1);
    expect(render.debugNeedsPaint, isTrue);
    expect(layouts.performLayouts, afterFirst);

    await tester.pump();
    expect(render.debugNeedsPaint, isFalse);
    expect(layouts.performLayouts, afterFirst);

    // A later step is a different filter instance on the same render object.
    render.filter = ImageFilter.blur(sigmaX: 2, sigmaY: 2);
    expect(
      render.debugNeedsPaint || render.debugNeedsCompositedLayerUpdate,
      isTrue,
    );
    expect(layouts.performLayouts, afterFirst);

    await tester.pump();
    expect(layouts.performLayouts, afterFirst);
  });

  testWidgets('a new filter updates the layer without repainting the child', (
    tester,
  ) async {
    await tester.pumpWidget(
      RainGlassFiltered(
        filter: ImageFilter.blur(sigmaX: 1, sigmaY: 1),
        child: const SizedBox.expand(),
      ),
    );
    final render = tester.renderObject<RenderRainGlassFiltered>(
      find.byType(RainGlassFiltered),
    );

    render.filter = ImageFilter.blur(sigmaX: 2, sigmaY: 2);

    expect(render.debugNeedsCompositedLayerUpdate, isTrue);
    expect(render.debugNeedsPaint, isFalse);
    await tester.pump();
    expect(render.debugNeedsCompositedLayerUpdate, isFalse);
  });
}

/// The glass ticker's own pace: one frame per [kRainOnGlassStep].
const Duration _glassInterval = Duration(milliseconds: 33);

/// Pumps until the shader has loaded and the ticker has asked for its first
/// frame, and leaves that frame for the caller to pump.
///
/// The load is real async, so no amount of fake time finishes it.
Future<void> _waitForTicker(WidgetTester tester) async {
  var armed = false;
  for (var i = 0; i < 40 && !armed; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    if (SchedulerBinding.instance.hasScheduledFrame) {
      armed = true;
      break;
    }
    await tester.pump();
    armed = SchedulerBinding.instance.hasScheduledFrame;
  }
  expect(armed, isTrue, reason: 'the glass ticker should ask for a frame');
}

class _LayoutCount {
  int performLayouts = 0;
}

class _CountLayouts extends SingleChildRenderObjectWidget {
  const _CountLayouts({required this.count, super.child});

  final _LayoutCount count;

  @override
  _RenderCountLayouts createRenderObject(BuildContext context) {
    return _RenderCountLayouts(count);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderCountLayouts renderObject,
  ) {
    renderObject.count = count;
  }
}

class _RenderCountLayouts extends RenderProxyBox {
  _RenderCountLayouts(this.count);

  _LayoutCount count;

  @override
  void performLayout() {
    count.performLayouts++;
    super.performLayout();
  }
}
