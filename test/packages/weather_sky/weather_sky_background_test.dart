import 'package:dpip/app/theme/app_glass.dart';
import 'package:dpip/features/home/presentation/weather_sky_host.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:weather_sky/weather_sky.dart';

/// The animated sky must not repaint when it is stopped: the scroll-blur
/// subtree above it rebuilds on every scroll tick while the sky is frozen
/// underneath, and a fresh painter instance every tick would re-render the
/// whole full-screen shader stack for no visible change.
void main() {
  testWidgets('a stopped backdrop reuses its painter across rebuilds', (
    tester,
  ) async {
    await pumpLoaded(
      tester,
      const MaterialApp(
        home: WeatherSkyBackground(
          host: weatherSkyHost,
          takesDarkInk: skyTakesDarkInk,
          active: false,
        ),
      ),
    );

    CustomPainter painterOf() => _painterOf(tester);

    final first = painterOf();
    // An identical rebuild of the widget (what a scroll tick above produces)
    // must not swap the painter.
    await tester.pumpWidget(
      const MaterialApp(
        home: WeatherSkyBackground(
          host: weatherSkyHost,
          takesDarkInk: skyTakesDarkInk,
          active: false,
        ),
      ),
    );
    await tester.pump();
    expect(identical(first, painterOf()), isTrue);

    // Re-activating the animation advances the clock, so the next frame gets a
    // fresh painter again.
    await tester.pumpWidget(
      const MaterialApp(
        home: WeatherSkyBackground(
          host: weatherSkyHost,
          takesDarkInk: skyTakesDarkInk,
          active: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(identical(first, painterOf()), isFalse);
  });

  testWidgets('the cloud deck re-renders at most twelve times a second', (
    tester,
  ) async {
    // A full-size sky makes one pump slower than the deck period, so a
    // correct 12 fps clock and a once-per-frame clock count the same. A
    // small surface keeps the pump well under a period.
    tester.view.physicalSize = const Size(240, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await pumpLoaded(
      tester,
      const MaterialApp(
        home: WeatherSkyBackground(
          host: weatherSkyHost,
          takesDarkInk: skyTakesDarkInk,
          active: true,
        ),
      ),
    );
    // Let the opening raster land so the measurement window is the steady
    // clock, not the first bake.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump();
    debugResetSkyDeckRenders();

    final clock = Stopwatch()..start();
    var pumps = 0;
    // Wall time has to pass: the deck's clock is a Stopwatch, and a burst of
    // pumps would otherwise finish inside one period.
    while (clock.elapsedMilliseconds < 500) {
      await tester.pump(const Duration(milliseconds: 16));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 16)),
      );
      pumps++;
    }
    final elapsed = clock.elapsedMilliseconds / 1000.0;
    // One extra for a bake that was already due at the window's first tick,
    // and one for a raster that finishes just inside the window.
    final cap = (elapsed / kSkyDeckPeriod).ceil() + 2;
    expect(pumps, greaterThan(8));
    expect(debugSkyDeckRenders, greaterThanOrEqualTo(1));
    expect(debugSkyDeckRenders, lessThan(pumps));
    expect(debugSkyDeckRenders, lessThanOrEqualTo(cap));
  });

  testWidgets('paced rain frames do not lay the backdrop out again', (
    tester,
  ) async {
    // Rain paints on [kSkyRainInterval]. Those frames replace the picture
    // under the [LayoutBuilder] above, and that must not run layout again:
    // a layout pass rebuilds the semantics tree.
    var now = 0.0;
    WeatherSkyBackground.debugFrameNow = () => now;
    addTearDown(() => WeatherSkyBackground.debugFrameNow = null);

    final layouts = _LayoutTally();
    await pumpLoaded(
      tester,
      MaterialApp(
        home: LayoutBuilder(
          builder: (context, constraints) => _LayoutCount(
            tally: layouts,
            child: const WeatherSkyBackground(
              host: weatherSkyHost,
              takesDarkInk: skyTakesDarkInk,
              active: true,
              mode: WeatherMode.rain,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final laidOut = layouts.count;
    expect(laidOut, greaterThan(0));

    final firstPaint = _painterOf(tester);
    for (var i = 0; i < 4; i++) {
      now += 0.016;
      await tester.pump(kSkyRainInterval);
    }
    expect(layouts.count, laidOut);
    expect(identical(_painterOf(tester), firstPaint), isFalse);
  });

  for (final (mode, every) in const [
    (WeatherMode.rain, 1),
    (WeatherMode.snow, 2),
  ]) {
    testWidgets('a steady ${mode.name} sky repaints without a rebuild', (
      tester,
    ) async {
      // A tick is a paint and nothing else. It used to come through an
      // [AnimatedBuilder], which put a build and a post-frame callback on
      // the UI thread for every frame of rain.
      var now = 0.0;
      WeatherSkyBackground.debugFrameNow = () => now;
      addTearDown(() => WeatherSkyBackground.debugFrameNow = null);
      tester.view.display.refreshRate = 60;
      addTearDown(tester.view.display.resetRefreshRate);
      const vsync = Duration(microseconds: 16667);

      final layouts = _LayoutTally();
      await pumpLoaded(
        tester,
        MaterialApp(
          home: _LayoutCount(
            tally: layouts,
            child: WeatherSkyBackground(
              host: weatherSkyHost,
              takesDarkInk: skyTakesDarkInk,
              active: true,
              mode: mode,
            ),
          ),
        ),
      );
      final sky = find.byType(WeatherSkyBackground);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.descendant(of: sky, matching: find.byType(RepaintBoundary)),
      );
      final customPaint = find.descendant(
        of: sky,
        matching: find.byType(CustomPaint),
      );
      final widget = tester.widget<CustomPaint>(customPaint);

      // Every element built from here on, in or under the sky.
      final skyElement = tester.element(sky);
      final built = <Element>[];
      debugOnRebuildDirtyWidget = (element, builtOnce) {
        var inSky = identical(element, skyElement);
        if (!inSky) {
          element.visitAncestorElements((ancestor) {
            inSky = identical(ancestor, skyElement);
            return !inSky;
          });
        }
        if (inSky) built.add(element);
      };
      addTearDown(() => debugOnRebuildDirtyWidget = null);
      boundary.debugResetMetrics();
      final laidOut = layouts.count;

      const ticks = 12;
      final pictures = <WeatherSkyPainter>{_painterOf(tester)};
      for (var i = 1; i <= ticks * every; i++) {
        now += 0.016667;
        await tester.pump(vsync);
        pictures.add(_painterOf(tester));
        expect(tester.binding.hasScheduledFrame, isFalse, reason: 'vsync $i');
      }
      debugOnRebuildDirtyWidget = null;

      // One new picture per tick, each painted alone inside the sky's own
      // repaint boundary.
      expect(pictures, hasLength(ticks + 1));
      expect(boundary.debugAsymmetricPaintCount, ticks);
      expect(boundary.debugSymmetricPaintCount, 0);
      // And nothing else: no element rebuilt, no layout, the same widget
      // and delegate throughout.
      expect(built, isEmpty);
      expect(layouts.count, laidOut);
      expect(
        identical(tester.widget<CustomPaint>(customPaint), widget),
        isTrue,
      );
      // The step is the whole gap since the last picture.
      expect(_painterOf(tester).dt, closeTo(0.016667 * every, 1e-9));
    });
  }

  testWidgets('a stopped sky still follows its hour and its humidity', (
    tester,
  ) async {
    // A stopped sky has no next tick. The sheet freezes it while the list is
    // scrolled and retakes its snapshot from whatever is painted, so a pinned
    // hour or a new humidity has to be painted by the build that brings it.
    Widget sky(SkyTimeMode time, {double humidity = 0.65}) => MaterialApp(
      home: WeatherSkyBackground(
        host: weatherSkyHost,
        takesDarkInk: skyTakesDarkInk,
        active: false,
        timeMode: time,
        humidity: humidity,
      ),
    );
    await pumpLoaded(tester, sky(SkyTimeMode.noon));
    SkyFrame frame() => _painterOf(tester).frame;
    final noon = frame();

    await tester.pumpWidget(sky(SkyTimeMode.night));
    await tester.pump();
    final night = frame();
    expect(night.keyframePosition, isNot(noon.keyframePosition));

    await tester.pumpWidget(sky(SkyTimeMode.night, humidity: 0.95));
    await tester.pump();
    expect(identical(frame(), night), isFalse);
    expect(frame().sky.mieScatter, isNot(night.sky.mieScatter));
  });

  testWidgets('a new weather is a new sky at once, not at the next minute', (
    tester,
  ) async {
    // The resolved keyframe is cached by the minute. The minute is only the
    // clock's share of that key: when the weather changes, the sky on screen
    // has to be the new weather's in the very next frame.
    Widget sky(WeatherMode mode, {double? rain}) => MaterialApp(
      home: WeatherSkyBackground(
        host: weatherSkyHost,
        takesDarkInk: skyTakesDarkInk,
        mode: mode,
        rainIntensity: rain,
        timeMode: SkyTimeMode.noon,
      ),
    );
    await pumpLoaded(tester, sky(WeatherMode.clear));
    SkyFrame frame() => _painterOf(tester).frame;

    ResolvedSky expected(List<SkyKeyframe> table) =>
        resolveSky(table, position: frame().keyframePosition, humidity: 0.65);
    void expectTable(List<SkyKeyframe> table) {
      final want = expected(table);
      final got = frame().sky;
      expect(got.sunIntensity, want.sunIntensity);
      expect(got.mieScatter, want.mieScatter);
      expect(got.cloud.baseGain, want.cloud.baseGain);
      expect(got.cloud.sun, want.cloud.sun);
    }

    expectTable(sunnyKeyframes);

    await tester.pumpWidget(sky(WeatherMode.fog));
    await tester.pump();
    expectTable(foggyKeyframes);
    expect(
      frame().sky.mieScatter,
      isNot(expected(sunnyKeyframes).mieScatter),
      reason: 'the two tables must differ for this to prove anything',
    );

    // The rain's strength picks its sky: a drizzle, plain rain and a downpour
    // are three different tables under the one mode.
    await tester.pumpWidget(sky(WeatherMode.rain, rain: 0.2));
    await tester.pump();
    expectTable(rainyLightKeyframes);
    await tester.pumpWidget(sky(WeatherMode.rain, rain: 0.35));
    await tester.pump();
    expectTable(rainyMediumKeyframes);
    await tester.pumpWidget(sky(WeatherMode.rain, rain: 0.85));
    await tester.pump();
    expectTable(rainyHeavyKeyframes);
    await tester.pumpWidget(sky(WeatherMode.rain, rain: 1.0));
    await tester.pump();
    expectTable(rainyExtremeKeyframes);
    // A storm keeps its own sky whatever the rain under it.
    await tester.pumpWidget(sky(WeatherMode.thunderstorm, rain: 0.15));
    await tester.pump();
    expectTable(rainyExtremeKeyframes);
  });

  testWidgets('a rainbow follows the rain into a sunlit sky, and only then', (
    tester,
  ) async {
    var now = 0.0;
    WeatherSkyBackground.debugFrameNow = () => now;
    addTearDown(() => WeatherSkyBackground.debugFrameNow = null);

    Widget sky(WeatherMode mode, [SkyTimeMode time = SkyTimeMode.morning]) =>
        MaterialApp(
          home: WeatherSkyBackground(
            host: weatherSkyHost,
            takesDarkInk: skyTakesDarkInk,
            mode: mode,
            timeMode: time,
          ),
        );
    Future<double> bowAt(double time) async {
      now = time;
      await tester.pump(const Duration(milliseconds: 100));
      return _painterOf(tester).frame.rainbow;
    }

    await pumpLoaded(tester, sky(WeatherMode.rain));
    expect(await bowAt(1), 0, reason: 'no sun under the rain itself');

    // The rain clears at t = 10.
    now = 10;
    await tester.pumpWidget(sky(WeatherMode.cloudy));
    expect(await bowAt(10), 0, reason: 'it fades in from nothing');
    final rising = await bowAt(12);
    expect(rising, greaterThan(0));
    final full = await bowAt(10 + kSkyRainbowRise + 5);
    expect(full, greaterThan(rising));
    expect(full, lessThanOrEqualTo(0.85));
    expect(
      await bowAt(10 + kSkyRainbowRise + kSkyRainbowHold + kSkyRainbowFall + 1),
      0,
      reason: 'the envelope runs once and ends',
    );
    expect(await bowAt(200), 0);

    // Rain into an overcast sky leaves no sun to make one.
    await tester.pumpWidget(sky(WeatherMode.rain));
    await tester.pump();
    now = 300;
    await tester.pumpWidget(sky(WeatherMode.overcast));
    expect(await bowAt(310), 0);

    // Nor does a clearing at night, or under a sun too high to see it.
    for (final time in [SkyTimeMode.night, SkyTimeMode.noon]) {
      await tester.pumpWidget(sky(WeatherMode.rain, time));
      await tester.pump();
      now += 100;
      await tester.pumpWidget(sky(WeatherMode.clear, time));
      expect(await bowAt(now + 10), 0, reason: '$time');
    }

    // A clear sky that was never wet has nothing to show either.
    await tester.pumpWidget(sky(WeatherMode.fog));
    await tester.pump();
    now += 100;
    await tester.pumpWidget(sky(WeatherMode.clear));
    expect(await bowAt(now + 10), 0);
  });

  testWidgets('only the deck on screen has its sprites decoded', (
    tester,
  ) async {
    Set<int> loaded() {
      final sprites = _painterOf(tester).cloudSprites;
      return {
        for (var i = 0; i < sprites.length; i++)
          if (sprites[i] != null) i,
      };
    }

    Set<int> used(CloudLayout layout) => {
      for (final cloud in layout.clouds) cloud.sprite,
    };

    await pumpLoaded(
      tester,
      const MaterialApp(
        home: WeatherSkyBackground(
          host: weatherSkyHost,
          takesDarkInk: skyTakesDarkInk,
          mode: WeatherMode.clear,
        ),
      ),
    );
    // The first frame already has its whole deck: nothing pops in.
    expect(loaded(), used(CloudLayout.fair));
    expect(loaded().length, lessThan(_painterOf(tester).cloudSprites.length));

    // Another weather brings its own sprites in, and keeps the ones it found.
    await tester.pumpWidget(
      const MaterialApp(
        home: WeatherSkyBackground(
          host: weatherSkyHost,
          takesDarkInk: skyTakesDarkInk,
          mode: WeatherMode.rain,
        ),
      ),
    );
    final want = {...used(CloudLayout.fair), ...used(CloudLayout.rain)};
    for (var i = 0; i < 40 && loaded().length < want.length; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(loaded(), want);
  });

  testWidgets('sand is its own layer, not a thicker fog', (tester) async {
    await pumpLoaded(
      tester,
      const MaterialApp(
        home: WeatherSkyBackground(
          host: weatherSkyHost,
          takesDarkInk: skyTakesDarkInk,
          mode: WeatherMode.sand,
        ),
      ),
    );
    final sandy = _painterOf(tester).frame;
    expect(sandy.sand, greaterThan(kSkyHazeThreshold));
    expect(
      sandy.fog,
      lessThanOrEqualTo(kSkyHazeThreshold),
      reason: 'a fog sheet under the dust would only grey it',
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: WeatherSkyBackground(
          host: weatherSkyHost,
          takesDarkInk: skyTakesDarkInk,
          mode: WeatherMode.fog,
        ),
      ),
    );
    await tester.pump();
    final foggy = _painterOf(tester).frame;
    expect(foggy.fog, greaterThan(kSkyHazeThreshold));
    expect(foggy.sand, 0);

    // The fog the wet looks carry only greys their clouds.
    for (final mode in [
      WeatherMode.rain,
      WeatherMode.snow,
      WeatherMode.overcast,
      WeatherMode.thunderstorm,
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: WeatherSkyBackground(
            host: weatherSkyHost,
            takesDarkInk: skyTakesDarkInk,
            mode: mode,
          ),
        ),
      );
      await tester.pump();
      final frame = _painterOf(tester).frame;
      expect(frame.fog, lessThanOrEqualTo(kSkyHazeThreshold), reason: '$mode');
      expect(frame.sand, 0, reason: '$mode');
    }
  });
}

/// The picture the sky has on screen. The [CustomPaint] keeps one
/// [SkyPicturePainter] for its whole life; a tick replaces what it holds.
WeatherSkyPainter _painterOf(WidgetTester tester) {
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

/// Counts [RenderBox.performLayout] for the box wrapped around the sky.
class _LayoutTally {
  int count = 0;
}

class _LayoutCount extends SingleChildRenderObjectWidget {
  const _LayoutCount({required this.tally, required super.child});

  final _LayoutTally tally;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLayoutCount(tally);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLayoutCount renderObject,
  ) {
    renderObject.tally = tally;
  }
}

class _RenderLayoutCount extends RenderProxyBox {
  _RenderLayoutCount(this.tally);

  _LayoutTally tally;

  @override
  void performLayout() {
    tally.count += 1;
    super.performLayout();
  }
}
