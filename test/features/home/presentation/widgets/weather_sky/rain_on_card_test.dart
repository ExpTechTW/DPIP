/// Rain on a card is a ticker, a position gate and one painted layer. A card
/// that starts dry, fades out, dries off or scrolls toward the toolbar has to
/// stop spending frames, and a step must cost the water's own layer and
/// nothing else.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dpip/app/theme/app_glass.dart';
import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/clock.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/server_clock.dart';
import 'package:dpip/core/realtime/server_time_source.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/rain_on_card.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/rain_on_glass.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_lut_cache.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/weather_raster.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// One paced tick: longer than the ticker's 16 ms interval, shorter than the
/// 50 ms a step is capped at.
const Duration _tick = Duration(milliseconds: 32);

const Color _cardColor = Color(0xFF224466);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 18:00 UTC is two in the morning in Taipei.
  final clock = _Clock(DateTime.utc(2026, 1, 15, 18));
  setUp(() {
    clock.current = DateTime.utc(2026, 1, 15, 18);
    AppTime.install(ServerClock(clock, const _Elapsed(), const _Source()));
    debugResetWeatherRasterCounts();
  });

  /// A 280 x 120 card in the middle of an 800 x 1600 screen.
  Future<void> pumpCard(
    WidgetTester tester, {
    double intensity = 0.5,
    double opacity = 1,
    bool active = true,
    bool glass = false,
    bool silhouette = false,
    Object? silhouetteToken,
    double width = 280,
    Widget child = const ColoredBox(color: _cardColor),
  }) {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: width,
            height: 120,
            child: RainOnCard(
              intensity: intensity,
              opacity: opacity,
              active: active,
              glass: glass,
              silhouette: silhouette,
              silhouetteToken: silhouetteToken,
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  // The water along a card's top edge was lit by the sky alone, and came out
  // about half as bright as that sky: on the light theme's opaque card, a
  // dark-blue line drawn along its top.
  group('what the film is tinted by', () {
    // The sky behind the hero's card on a rainy afternoon.
    const sky = Color(0xFF556272);

    test('an opaque light card: mostly the card', () {
      final surface = AppTheme.light.colorScheme.surfaceContainerLow;
      expect(surface.a, 1);
      final tint = RainOnCard.filmAmbient(sky: sky, surface: surface);
      expect(tint, Color.lerp(sky, surface, 0.6));
      // From a sky of luminance 0.12 to a tint of about half the card's.
      expect(sky.computeLuminance(), closeTo(0.12, 0.01));
      expect(tint.computeLuminance(), greaterThan(0.4));
      expect(tint.computeLuminance(), lessThan(surface.computeLuminance()));
    });

    test('a translucent dark film: still the sky', () {
      final colors = AppTheme.dark.colorScheme;
      final surface = glassSurface(colors, 1, sky: sky);
      // The dark theme's card is a film of that same sky, at 20 to 50 %.
      expect(surface.a, inInclusiveRange(0.2, 0.5));
      final tint = RainOnCard.filmAmbient(sky: sky, surface: surface);
      expect(tint, Color.lerp(sky, surface, surface.a * 0.6));
      expect(tint.a, closeTo(1 - surface.a * 0.6 * (1 - surface.a), 1e-6));
      // No further from the sky than a third of the way to the film, and
      // never lighter than it: the film under white ink is the darker one.
      final opaque = tint.withValues(alpha: 1);
      expect(
        opaque.computeLuminance(),
        inInclusiveRange(sky.computeLuminance() * 0.5, sky.computeLuminance()),
      );
    });

    test('by the opacity of what it lies on', () {
      const plate = Color(0xFFEEEEEE);
      for (final alpha in [0.0, 0.2, 0.5, 1.0]) {
        final surface = plate.withValues(alpha: alpha);
        expect(
          RainOnCard.filmAmbient(sky: sky, surface: surface),
          Color.lerp(sky, surface, alpha * 0.6),
          reason: 'alpha $alpha',
        );
      }
      expect(
        RainOnCard.filmAmbient(sky: sky, surface: plate.withValues(alpha: 0)),
        sky,
      );
      // No card face under it at all: the sky's own.
      expect(RainOnCard.filmAmbient(sky: sky), sky);
    });
  });

  // The value has to arrive at the shader, not only be computable: the same
  // water over the same sky, drawn with and without a light card under it.
  testWidgets('the film over a light card is drawn lighter', (tester) async {
    final held = (
      SkyLutCache.panelAmbient.value,
      SkyLutCache.cardAmbient.value,
    );
    addTearDown(() {
      SkyLutCache.panelAmbient.value = held.$1;
      SkyLutCache.cardAmbient.value = held.$2;
    });
    SkyLutCache.panelAmbient.value = const Color(0xFF1A2743);
    SkyLutCache.cardAmbient.value = const Color(0xFF556272);

    final scene = GlobalKey();
    const headroom = 40;
    Future<void> pump({Color? surface}) {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      return tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: scene,
              child: Padding(
                padding: const EdgeInsets.only(top: 40),
                child: SizedBox(
                  width: 280,
                  height: 120,
                  child: RainOnCard(
                    intensity: 0.85,
                    glass: false,
                    surface: surface,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    await pump();
    await _waitForShader(tester);
    for (var i = 0; i < 63; i++) {
      await tester.pump(_tick);
    }
    // No time passes between the two readings, so the water does not step:
    // the same film and the same beads, under two tints.
    final bare = await _meanAbove(tester, scene, headroom);
    await pump(surface: const Color(0xFFEFF5F4));
    final onLight = await _meanAbove(tester, scene, headroom);
    await pump(surface: const Color(0xFFEFF5F4).withValues(alpha: 0.2));
    final onFilm = await _meanAbove(tester, scene, headroom);

    expect(bare.coverage, greaterThan(200));
    expect(onLight.coverage, bare.coverage);
    expect(onFilm.coverage, bare.coverage);
    // The opaque light card lifts the water a long way; a thin film of the
    // same colour, by a fifth as much of the way.
    expect(onLight.luminance, greaterThan(bare.luminance * 1.5));
    expect(onFilm.luminance, greaterThan(bare.luminance));
    expect(onFilm.luminance, lessThan(onLight.luminance));

    await _unmount(tester);
  });

  testWidgets('the tree keeps one shape, raining or not', (tester) async {
    const content = Key('content');
    const child = ColoredBox(key: content, color: _cardColor);

    List<Widget> layers() => tester
        .widget<Stack>(
          find
              .descendant(
                of: find.byType(RainOnCard),
                matching: find.byType(Stack),
              )
              .first,
        )
        .children;

    await pumpCard(tester, intensity: 0, glass: true, child: child);
    await _waitForShader(tester);
    final element = tester.element(find.byKey(content));
    expect(layers(), [isA<RainOnGlass>(), isA<Positioned>()]);

    // Rain starting, fading out and stopping all leave the content's element
    // where it is. Re-parenting it is what killed a drag in flight.
    for (final (intensity, opacity) in [(0.5, 1.0), (0.9, 0.0), (0.0, 1.0)]) {
      await pumpCard(
        tester,
        intensity: intensity,
        opacity: opacity,
        glass: true,
        child: child,
      );
      await tester.pump(_tick);
      expect(layers(), [isA<RainOnGlass>(), isA<Positioned>()]);
      expect(tester.element(find.byKey(content)), same(element));
    }

    await _unmount(tester);
  });

  testWidgets('glass: false leaves the face alone', (tester) async {
    await pumpCard(tester);
    await _waitForShader(tester);
    await tester.pump(_tick);
    await tester.pump(_tick);

    expect(find.byType(RainOnGlass), findsNothing);
    // The edge water runs all the same.
    expect(debugWeatherSolverSteps, greaterThan(0));

    await _unmount(tester);
  });

  testWidgets('a step repaints the water, not the card under it', (
    tester,
  ) async {
    var cardPaints = 0;
    await pumpCard(
      tester,
      child: CustomPaint(
        painter: _CountingPainter(() => cardPaints++),
        child: const SizedBox.expand(),
      ),
    );
    await _waitForShader(tester);
    // The first tick records a zero dt; the ones after it step and throw.
    for (var i = 0; i < 8; i++) {
      await tester.pump(_tick);
    }
    debugResetWeatherRasterCounts();

    var rebuilds = 0;
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    debugOnRebuildDirtyWidget = (_, _) => rebuilds++;
    final painted = cardPaints;

    // 120 Hz frames. The paced ticker takes about every other one, and a
    // frame it skips does nothing at all.
    var idle = 0;
    var stepped = 0;
    for (var i = 0; i < 30; i++) {
      final steps = debugWeatherSolverSteps;
      await tester.pump(const Duration(milliseconds: 8));
      final taken = debugWeatherSolverSteps - steps;
      expect(taken, lessThanOrEqualTo(1));
      if (taken == 0) {
        idle++;
      } else {
        stepped++;
      }
    }
    debugOnRebuildDirtyWidget = null;

    expect(idle, greaterThan(0));
    expect(stepped, greaterThan(0));
    // No widget was rebuilt to show a step, and the card's own layer was
    // left as it was.
    expect(rebuilds, 0);
    expect(cardPaints, painted);

    await _unmount(tester);
  });

  testWidgets('water stands on the edge while it rains and dries after', (
    tester,
  ) async {
    final scene = GlobalKey();
    // Forty rows of nothing above a card that paints nothing itself, so
    // whatever shows up in them is water.
    const headroom = 40;
    Future<void> pump({required double intensity, double opacity = 1}) {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      return tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: scene,
              child: Padding(
                padding: const EdgeInsets.only(top: 40),
                child: SizedBox(
                  width: 280,
                  height: 120,
                  child: RainOnCard(
                    intensity: intensity,
                    opacity: opacity,
                    glass: false,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    await pump(intensity: 0.85);
    await _waitForShader(tester);
    expect(await _inkAbove(tester, scene, headroom), 0);

    // Two seconds of storm: the film is up and beads are in the air.
    for (var i = 0; i < 63; i++) {
      await tester.pump(_tick);
    }
    final night = await _inkAbove(tester, scene, headroom);
    expect(night, greaterThan(200));

    // Noon in Taipei lights the same water from the other side.
    clock.current = DateTime.utc(2026, 1, 15, 4, 1);
    await pump(intensity: 0.85);
    await tester.pump(_tick);
    expect(await _inkAbove(tester, scene, headroom), greaterThan(200));

    // Faded out, nothing is drawn; faded back in, the water is still there.
    await pump(intensity: 0.85, opacity: 0);
    await tester.pump(_tick);
    expect(await _inkAbove(tester, scene, headroom), 0);
    await pump(intensity: 0.85);
    await tester.pump(_tick);
    await tester.pump(_tick);
    expect(await _inkAbove(tester, scene, headroom), greaterThan(200));

    // The rain stops. The edge is still wet a second later, and dry within
    // fifteen.
    await pump(intensity: 0);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(await _inkAbove(tester, scene, headroom), greaterThan(0));
    for (var i = 0; i < 280; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(await _inkAbove(tester, scene, headroom), 0);

    await _unmount(tester);
  });

  testWidgets(
    'the ticker stops once the edge has dried, and rain restarts it',
    (tester) async {
      await pumpCard(tester);
      await _waitForShader(tester);
      for (var i = 0; i < 32; i++) {
        await tester.pump(_tick);
      }
      expect(debugWeatherSolverSteps, greaterThan(0));

      // Rain off. The card goes on stepping while the beads land and the film
      // dries, then stops by itself.
      await pumpCard(tester, intensity: 0);
      const step = Duration(milliseconds: 50);
      var lastStep = 0;
      for (var i = 1; i <= 300; i++) {
        final steps = debugWeatherSolverSteps;
        await tester.pump(step);
        if (debugWeatherSolverSteps != steps) lastStep = i;
      }
      // Still drying two seconds in; done well inside fifteen.
      expect(lastStep, greaterThan(40));
      expect(lastStep, lessThan(280));
      expect(tester.binding.transientCallbackCount, 0);
      expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);

      // A restarted ticker spends its first two callbacks setting its clock.
      final dry = debugWeatherSolverSteps;
      await pumpCard(tester);
      for (var i = 0; i < 4; i++) {
        await tester.pump(_tick);
      }
      expect(debugWeatherSolverSteps, greaterThan(dry));

      await _unmount(tester);
    },
  );

  testWidgets('a dry card never starts its ticker', (tester) async {
    await pumpCard(tester, intensity: 0, glass: true);
    await _waitForShader(tester);
    for (var i = 0; i < 10; i++) {
      await tester.pump(_tick);
    }

    expect(debugWeatherSolverSteps, 0);
    expect(tester.binding.transientCallbackCount, 0);
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);
  });

  testWidgets('a card faded to zero opacity schedules no frames', (
    tester,
  ) async {
    await pumpCard(tester, opacity: 0);
    await _waitForShader(tester);
    for (var i = 0; i < 10; i++) {
      await tester.pump(_tick);
    }
    expect(debugWeatherSolverSteps, 0);
    expect(tester.binding.transientCallbackCount, 0);

    // Fading in starts it.
    await pumpCard(tester);
    for (var i = 0; i < 4; i++) {
      await tester.pump(_tick);
    }
    final visible = debugWeatherSolverSteps;
    expect(visible, greaterThan(0));

    // Fading back out stops it, and the rebuilds a scroll goes on sending
    // do not bring it back: the resume that follows a stop has to apply the
    // same opacity test the stop did.
    await pumpCard(tester, opacity: 0);
    await tester.pump(_tick);
    final hidden = debugWeatherSolverSteps;
    for (var i = 0; i < 6; i++) {
      await pumpCard(tester, opacity: 0);
      await tester.pump(_tick);
    }
    expect(debugWeatherSolverSteps, hidden);
    expect(tester.binding.transientCallbackCount, 0);
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);
  });

  testWidgets('an inactive card holds, and steps again once active', (
    tester,
  ) async {
    await pumpCard(tester, active: false);
    await _waitForShader(tester);
    for (var i = 0; i < 10; i++) {
      await tester.pump(_tick);
    }
    expect(debugWeatherSolverSteps, 0);
    expect(tester.binding.transientCallbackCount, 0);

    await pumpCard(tester);
    for (var i = 0; i < 4; i++) {
      await tester.pump(_tick);
    }
    expect(debugWeatherSolverSteps, greaterThan(0));

    await _unmount(tester);
  });

  testWidgets('a card with no width has no edge to rain on', (tester) async {
    await pumpCard(tester, width: 0);
    await _waitForShader(tester);
    for (var i = 0; i < 6; i++) {
      await tester.pump(_tick);
    }
    expect(debugWeatherSolverSteps, 0);
    expect(tester.takeException(), isNull);

    await _unmount(tester);
  });

  testWidgets('scrolling the card 64 px up shuts the water off', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);

    Future<void> pump({required bool gated}) {
      tester.view.physicalSize = const Size(800, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      return tester.pumpWidget(
        MaterialApp(
          home: ListView(
            controller: scroll,
            children: [
              const SizedBox(height: 240),
              RainOnCard(
                intensity: 0.5,
                gated: gated,
                child: const SizedBox(
                  height: 80,
                  child: ColoredBox(color: _cardColor),
                ),
              ),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      );
    }

    RainOnGlass glass() => tester.widget<RainOnGlass>(find.byType(RainOnGlass));

    /// Whether the edge water steps over the next few ticks.
    Future<bool> stepping() async {
      final steps = debugWeatherSolverSteps;
      for (var i = 0; i < 4; i++) {
        await tester.pump(_tick);
      }
      return debugWeatherSolverSteps != steps;
    }

    await pump(gated: true);
    await _waitForShader(tester);
    expect(await stepping(), isTrue);
    expect(glass().intensity, 0.5);

    // Short of the gate's distance, nothing changes.
    scroll.jumpTo(40);
    await tester.pump();
    expect(await stepping(), isTrue);
    expect(glass().intensity, 0.5);

    // Past it, both halves stop: the edge water's ticker, and the face's
    // droplets by way of a zeroed intensity. The tree keeps its shape.
    scroll.jumpTo(120);
    await tester.pump();
    await tester.pump(_tick);
    await tester.pump(_tick);
    expect(await stepping(), isFalse);
    expect(glass().intensity, 0);
    expect(glass().active, isFalse);
    expect(tester.binding.transientCallbackCount, 0);

    // A scroll rebuilds the card on every pixel. While the gate is shut,
    // that must not restart anything.
    await pump(gated: true);
    await tester.pump();
    expect(await stepping(), isFalse);

    // Back where it rested, the next rebuild finds the gate open again.
    scroll.jumpTo(0);
    await tester.pump();
    await pump(gated: true);
    await tester.pump();
    expect(await stepping(), isTrue);
    expect(glass().intensity, 0.5);

    // An ungated card rains wherever it is.
    await pump(gated: false);
    await tester.pump();
    scroll.jumpTo(120);
    await tester.pump();
    expect(await stepping(), isTrue);
    expect(glass().intensity, 0.5);

    await _unmount(tester);
  });

  testWidgets('a silhouette throws beads off the outline it captured', (
    tester,
  ) async {
    final scene = GlobalKey();
    const headroom = 40;
    Future<void> pump() {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      return tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: scene,
              child: Padding(
                padding: const EdgeInsets.only(top: 40),
                child: SizedBox(
                  width: 280,
                  height: 120,
                  child: RainOnCard(
                    intensity: 0.85,
                    glass: false,
                    silhouette: true,
                    // The test font draws every glyph as a filled box, so
                    // this is four solid blocks along the top of the card.
                    child: const Text(
                      'rain',
                      style: TextStyle(
                        fontSize: 40,
                        height: 1,
                        color: Color(0xFFFFFFFF),
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    await pump();
    await _waitForShader(tester);
    // The capture is a readback: it finishes on the real clock.
    for (var i = 0; i < 6; i++) {
      await tester.pump(_tick);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
    }
    for (var i = 0; i < 40; i++) {
      await tester.pump(_tick);
    }

    // No film in this mode: everything above the card is beads, and they
    // can only have come off the glyphs.
    expect(await _inkAbove(tester, scene, headroom), greaterThan(0));
    expect(tester.takeException(), isNull);

    await _unmount(tester);
  });

  testWidgets('the outline is read again when its box changes size or its '
      'token does, and not otherwise', (tester) async {
    // Filling the card, the way the sheet's header fills its row: the card
    // hands its child loose constraints, and a child that only wrapped its
    // glyphs would be the same size at any card width.
    const glyphs = Align(
      alignment: Alignment.topLeft,
      child: Text(
        'rain',
        style: TextStyle(
          fontSize: 40,
          height: 1,
          color: Color(0xFFFFFFFF),
          decoration: TextDecoration.none,
        ),
      ),
    );
    Future<void> pump({double width = 280, Object? token}) => pumpCard(
      tester,
      intensity: 0.85,
      silhouette: true,
      silhouetteToken: token,
      width: width,
      child: glyphs,
    );
    // A capture is a readback: it finishes on the real clock, and it waits
    // for a frame the box held still on before it starts.
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(_tick);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
      }
    }

    final before = RainOnCard.debugSilhouetteCaptures;
    await pump();
    await _waitForShader(tester);
    await settle();
    // The one the rain starts with.
    expect(RainOnCard.debugSilhouetteCaptures, before + 1);

    // Frames go by, and the card is rebuilt with nothing new to say. The
    // outline on file is still the outline on screen.
    await settle();
    await pump();
    await settle();
    expect(RainOnCard.debugSilhouetteCaptures, before + 1);

    // The box is laid out at another size: a different outline, and nobody
    // told the card.
    await pump(width: 240);
    await settle();
    expect(RainOnCard.debugSilhouetteCaptures, before + 2);

    // The same box with something else drawn in it. Only the caller knows.
    await pump(width: 240, token: 'another reading');
    await settle();
    expect(RainOnCard.debugSilhouetteCaptures, before + 3);

    // The token holding still is not a reason.
    await pump(width: 240, token: 'another reading');
    await settle();
    expect(RainOnCard.debugSilhouetteCaptures, before + 3);
    expect(tester.takeException(), isNull);

    await _unmount(tester);
  });
}

/// Non-transparent pixels in the top [rows] rows of the boundary at [key].
Future<int> _inkAbove(WidgetTester tester, GlobalKey key, int rows) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late final Uint8List px;
  late final int width;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    width = image.width;
    px = bytes!.buffer.asUint8List();
    image.dispose();
  });
  var ink = 0;
  for (var i = 3; i < rows * width * 4; i += 4) {
    if (px[i] > 0) ink++;
  }
  return ink;
}

/// How much is drawn in the top [rows] rows of the boundary at [key], and how
/// bright: the count of non-transparent pixels and their mean luminance,
/// weighted by how opaque each is.
Future<({int coverage, double luminance})> _meanAbove(
  WidgetTester tester,
  GlobalKey key,
  int rows,
) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late final Uint8List px;
  late final int width;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    width = image.width;
    px = bytes!.buffer.asUint8List();
    image.dispose();
  });
  var coverage = 0;
  var weight = 0.0;
  var sum = 0.0;
  for (var i = 0; i < rows * width * 4; i += 4) {
    final alpha = px[i + 3];
    if (alpha == 0) continue;
    coverage++;
    weight += alpha;
    sum +=
        alpha *
        Color.fromARGB(255, px[i], px[i + 1], px[i + 2]).computeLuminance();
  }
  return (coverage: coverage, luminance: weight == 0 ? 0.0 : sum / weight);
}

/// The shader load is real async: give it the real clock, a frame at a time.
Future<void> _waitForShader(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
  }
}

/// Takes the card down, and with it the ticker a raining card leaves running.
Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

class _CountingPainter extends CustomPainter {
  _CountingPainter(this.onPaint);

  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) {
    onPaint();
    canvas.drawRect(Offset.zero & size, Paint()..color = _cardColor);
  }

  @override
  bool shouldRepaint(_CountingPainter oldDelegate) => false;
}

class _Clock implements Clock {
  _Clock(this.current);
  DateTime current;

  @override
  DateTime now() => current;
}

class _Elapsed implements Elapsed {
  const _Elapsed();

  @override
  Duration get elapsed => Duration.zero;
}

class _Source implements ServerTimeSource {
  const _Source();

  @override
  Future<Result<int>> serverTimeMs() async =>
      const Err(UnexpectedFailure('unused'));
}
