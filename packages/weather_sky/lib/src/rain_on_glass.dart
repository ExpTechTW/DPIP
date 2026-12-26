import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:weather_sky/src/fragment_shader_floats.dart';
import 'package:weather_sky/src/sky_frame_pace.dart';
import 'package:weather_sky/src/sky_host.dart';
import 'package:weather_sky/src/weather_raster.dart';

/// The clock the droplets step on, in seconds.
///
/// The droplet field is a pure function of time, so holding `uTime` on this
/// quantum is what lets one [ui.ImageFilter] survive the frames in between: a
/// frame that lands inside a step is handed the filter it already has, and
/// the card under it is not composited again. 30 Hz is the reference's own
/// cap — it throttles this effect to one frame per 30 ms — and the beads move
/// slowly enough that nothing is gained above it.
const double kRainOnGlassStep = 1 / 30;

/// Puts rain on the *content*: droplets cling to [child] and bend its pixels
/// through each bead.
///
/// This is a distinct system from the falling rain behind it. The reference
/// applies its shader as an Android `RenderEffect` on the card View, so the
/// card's own pixels refract — which is why text visibly warps behind the
/// beads rather than having droplets drawn flat on top.
///
/// Flutter's equivalent is `ui.ImageFilter.shader`, whose contract matches
/// Android's: the first uniform is a `vec2` the engine fills with the input
/// texture size, and the first sampler receives the filtered content.
///
/// **One pass, nothing offscreen.** The shader works every bead out per
/// fragment from the time alone, so all this widget owns is a clock. Each
/// [kRainOnGlassStep] it writes the new time into a fresh filter and hands
/// that to the layer already in the tree; no image is baked on the way, and
/// a frame between two steps changes nothing at all.
///
/// **Impeller only.** `ImageFilter.shader` throws on the Skia backend, so the
/// filter is dropped and [child] renders untouched — the effect is decoration,
/// and losing it must never cost the content.
class RainOnGlass extends StatefulWidget {
  /// Where a shader that fails is reported.
  final SkyHost host;

  /// The content the droplets sit on.
  final Widget child;

  /// 0 disables the effect entirely; 1 is a full downpour on the glass —
  /// selects among the reference's three uniform grades.
  final double intensity;

  /// The shader's `uAlpha` — how strongly the refraction shows. The reference's
  /// controller passes its animation alpha here, 1 once the scene is up.
  final double opacity;

  /// Whether the droplets animate. When false the last frame holds.
  final bool active;

  const RainOnGlass({
    super.key,
    required this.host,
    required this.child,
    this.intensity = 0.0,
    this.opacity = 1.0,
    this.active = true,
  });

  @override
  State<RainOnGlass> createState() => _RainOnGlassState();

  /// When true, the ticker starts even though shader image filters are
  /// unsupported.
  ///
  /// A widget-test backend reports them unsupported, which would otherwise
  /// leave the ticker stopped. No filter is built on such a backend — the
  /// attempt throws, and that would stop the ticker on its first tick — so
  /// the run draws nothing. It is there for a test to watch the clock: how
  /// it is paced and how it steps.
  @visibleForTesting
  static bool debugRunTickerWithoutShaderFilter = false;
}

class _RainOnGlassState extends State<RainOnGlass>
    with SingleTickerProviderStateMixin {
  static const String _asset =
      'packages/weather_sky/shaders/weather/rain_on_glass.frag';

  /// The quantum `uTime` is held on. See [kRainOnGlassStep].
  static const double _step = kRainOnGlassStep;

  /// How far short of a whole quantum the carried time may be and still take
  /// the step, in seconds.
  ///
  /// The ticker is paced to one tick per quantum, so the carry sits on the
  /// boundary by construction, and which side it lands on is down to the
  /// frame clock's last digit. Two 60 Hz vsyncs are 33 333 or 33 334 µs
  /// against a quantum of 33 333.3: a bare floor read those as 0, 2, 1, 0,
  /// 2, 1 … steps, and the beads juddered at a steady frame rate. Four
  /// 120 Hz vsyncs and three 90 Hz ones are the same sum.
  ///
  /// The carry still holds the exact time, so the rate is unchanged. Only the
  /// phase moves: the clock may read up to this much ahead of the frame that
  /// carried it. It is well under the shortest refresh period, so a tick one
  /// whole vsync early is still early.
  static const double _stepSlack = 0.002;

  /// The frame and the screen the reference fixes its droplets to: 1080
  /// device pixels across a 411 dp-wide, 2.625x display. See [_frame].
  static const double _referenceFrame = 1080;
  static const double _referenceRatio = 2.625;

  /// Paced to the clock, one frame per step. A shorter interval would only
  /// wake frames in which the time had not moved, and those have nothing new
  /// to draw.
  late final SkyPacedTicker _ticker = SkyPacedTicker(
    this,
    _onTick,
    interval: const Duration(milliseconds: 33),
  );
  Duration _last = Duration.zero;
  double _carry = 0;
  double _simTime = 0;

  ui.FragmentShader? _shader;

  ui.ImageFilter? _cachedFilter;
  double _cachedOpacity = -1;
  _GlassGrade? _cachedGrade;

  /// The `uTime` of the filter on screen: [_simTime] as of the last publish.
  double _displayedTime = 0;

  /// The shader's `uResolution`, both components: the square frame the
  /// droplet lattices are laid out in, in device pixels.
  ///
  /// The reference holds it at 1080, which is its own screen. Scaling that by
  /// the device pixel ratio keeps a bead the same size in *logical* pixels on
  /// every device; left at 1080, the beads would come out a third larger on a
  /// 2x screen and a quarter smaller on a 3.5x one.
  double _frame = _referenceFrame;

  bool _closed = false;

  /// Set once `ImageFilter.shader` has been seen to fail, so the throw is not
  /// repeated every frame on a Skia device.
  bool _filterUnsupported = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(_asset);
      if (!mounted) return;
      setState(() {
        _shader = program.fragmentShader();
      });
      _syncRunning();
    } catch (error, stackTrace) {
      widget.host.reportError(
        error,
        stackTrace,
        'Failed to load shader $_asset',
      );
    }
  }

  void _syncRunning() {
    // No shader means there can be no visible frame. This also permanently
    // stops the vsync loop on Skia, where a shader image filter cannot exist.
    // [RainOnGlass.debugRunTickerWithoutShaderFilter] lets a test run the
    // ticker on that backend anyway.
    //
    // The opacity term mirrors [build]'s own short-circuit: below 0.004 the
    // filter is never built, so a ticker kept alive there only wakes a frame
    // sixty times a second. The header card's opacity reaches exactly 0 once
    // the hero scrolls past the fold, and that is the state this used to spin
    // in (`RainOnCard` gates its own ticker the same way).
    if (!ui.ImageFilter.isShaderFilterSupported &&
        !RainOnGlass.debugRunTickerWithoutShaderFilter) {
      _filterUnsupported = true;
    }
    if (widget.active &&
        widget.intensity > 0.01 &&
        widget.opacity > 0.004 &&
        _shader != null &&
        !_filterUnsupported) {
      if (!_ticker.isActive) {
        _last = Duration.zero;
        _ticker.start();
      }
    } else {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    if (_closed || _filterUnsupported) {
      _ticker.stop();
      return;
    }
    final dt = _last == Duration.zero
        ? 0.0
        : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    // The first callback has no dt. Publish the time the clock already holds
    // so the glass is not blank until the first step; it is not itself a
    // step. A filter that is still cached is already that time on screen.
    if (dt <= 0) {
      if (_cachedFilter == null) _publish();
      return;
    }
    final elapsedDt = dt > 0.1 ? 0.1 : dt;
    _carry += elapsedDt;
    // The slack leaves the carry slightly negative after a step that was
    // taken early, which is the time it is owed. See [_stepSlack].
    final steps = (_carry + _stepSlack) ~/ _step;
    if (steps <= 0) return;
    _carry -= steps * _step;
    _simTime += steps * _step;
    noteWeatherSolverSteps(steps);
    _publish();
  }

  /// Puts [_simTime] on screen.
  void _publish() {
    if (!mounted) return;
    _displayedTime = _simTime;
    _cachedFilter = null;
    // The new time is published by writing the filter onto the render
    // object already in the tree. The widget is not rebuilt, so an ancestor
    // [LayoutBuilder] is not laid out again for this frame.
    final render = context.findRenderObject();
    if (render is RenderRainGlassFiltered) render.filter = _activeFilter();
  }

  /// The droplet filter for [_displayedTime]. The same instance is handed
  /// back while time, frame, grade and opacity are unchanged, so the card
  /// snapshot under [RainGlassFiltered] is not recomposited on a frame that
  /// lands between two steps.
  ui.ImageFilter? _filterFor(double intensity, double opacity) {
    final shader = _shader;
    if (shader == null || _filterUnsupported) {
      return null;
    }
    // A backend with no shader image filter gets this far only when a test
    // has asked for the ticker anyway. Composing there throws, which would
    // end the run on its first tick, before the clock it is there to show
    // had stepped once — so that run goes on with no filter.
    if (RainOnGlass.debugRunTickerWithoutShaderFilter &&
        !ui.ImageFilter.isShaderFilterSupported) {
      return null;
    }
    final grade = _GlassGrade.forIntensity(intensity);
    // [_cachedFilter] is cleared whenever the time or the frame changes, so a
    // non-null cache is already the filter for [_displayedTime] and [_frame].
    if (_cachedFilter != null &&
        _cachedOpacity == opacity &&
        _cachedGrade == grade) {
      return _cachedFilter;
    }
    final filter = _compose(shader, grade, opacity);
    if (filter == null) return null;
    _cachedFilter = filter;
    _cachedOpacity = opacity;
    _cachedGrade = grade;
    return filter;
  }

  ui.ImageFilter? _compose(
    ui.FragmentShader shader,
    _GlassGrade grade,
    double opacity,
  ) {
    var i = 0;
    void set(double v) => shader.setFloatAt(i++, v);
    // Slots 0..1 are the input size; the engine overwrites them, but they must
    // exist for `ImageFilter.shader` to accept the shader.
    set(0);
    set(0);
    // One square frame for every card, never the filtered view's own size, so
    // bead size is absolute, not card-relative.
    set(_frame);
    set(_frame);
    set(_displayedTime);
    set(grade.staticSize);
    set(grade.staticAmount);
    set(grade.staticSpeed);
    set(grade.runningSize);
    set(grade.runningAmount);
    set(grade.runningSpeed);
    // `uAlpha` is the effect's own strength, not the rain amount.
    set(opacity);
    // The one sampler is the filtered content, and the engine binds it.
    try {
      return ui.ImageFilter.shader(shader);
    } catch (error, stackTrace) {
      // Skia backend: no shader image filters. Drop the effect for good.
      widget.host.reportError(
        error,
        stackTrace,
        'ImageFilter.shader unavailable; rain-on-glass disabled',
      );
      _filterUnsupported = true;
      _ticker.stop();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _closed) return;
        setState(() {});
        _syncRunning();
      });
      return null;
    }
  }

  @override
  void didUpdateWidget(RainOnGlass oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active ||
        (oldWidget.intensity > 0.01) != (widget.intensity > 0.01) ||
        (oldWidget.opacity > 0.004) != (widget.opacity > 0.004)) {
      _syncRunning();
    }
    // A new grade is a new set of uniforms at the same time. The build that
    // follows composes it; nothing waits for the next step.
    if (_GlassGrade.forIntensity(oldWidget.intensity) !=
        _GlassGrade.forIntensity(widget.intensity)) {
      _cachedFilter = null;
    }
  }

  @override
  void dispose() {
    _closed = true;
    _ticker.dispose();
    _shader?.dispose();
    super.dispose();
  }

  /// Filter applied to the child right now. Null leaves the child unfiltered.
  ui.ImageFilter? _activeFilter() {
    final intensity = widget.intensity.clamp(0.0, 1.0);
    final opacity = widget.opacity.clamp(0.0, 1.0);
    return intensity < 0.01 || opacity <= 0.004 || _filterUnsupported
        ? null
        : _filterFor(intensity, opacity);
  }

  @override
  Widget build(BuildContext context) {
    // A window moved to a screen of another density changes the frame the
    // beads are laid out in, and with it every filter composed so far.
    final frame =
        _referenceFrame *
        MediaQuery.devicePixelRatioOf(context) /
        _referenceRatio;
    if (frame != _frame) {
      _frame = frame;
      _cachedFilter = null;
    }
    // The widget tree's SHAPE must not depend on the intensity. `intensity`
    // is scaled by the sheet's expansion, so it crosses the on/off threshold
    // *while the user is dragging* — and swapping between a wrapped and an
    // unwrapped child re-parents the content's element, which silently kills
    // the in-flight drag. Taps survive it because they complete within a
    // frame; a drag does not.
    //
    // So the structure is fixed: [RainGlassFiltered] is always there, and
    // only its filter changes. A null filter leaves the child unfiltered.
    // The filter object itself is reused until the clock steps or the
    // opacity / grade / frame actually change.
    return RainGlassFiltered(filter: _activeFilter(), child: widget.child);
  }
}

/// Applies [filter] to [child]. A null [filter] draws [child] unchanged.
///
/// The element stays either way, so the effect turning on or off does not
/// reparent [child]. The render object keeps one [ImageFilterLayer] and
/// replaces the filter on it.
@visibleForTesting
class RainGlassFiltered extends SingleChildRenderObjectWidget {
  const RainGlassFiltered({super.key, required this.filter, super.child});

  /// The filter to apply, or null to leave [child] unfiltered.
  final ui.ImageFilter? filter;

  @override
  RenderRainGlassFiltered createRenderObject(BuildContext context) {
    return RenderRainGlassFiltered(filter);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderRainGlassFiltered renderObject,
  ) {
    renderObject.filter = filter;
  }
}

/// Render object for [RainGlassFiltered].
///
/// A null [filter] is the off state: this is a repaint boundary only while a
/// filter is set, and [updateCompositedLayer] writes that filter onto the
/// [ImageFilterLayer] it already owns.
@visibleForTesting
class RenderRainGlassFiltered extends RenderProxyBox {
  RenderRainGlassFiltered(ui.ImageFilter? filter) : _filter = filter;

  ui.ImageFilter? get filter => _filter;
  ui.ImageFilter? _filter;
  set filter(ui.ImageFilter? value) {
    if (identical(value, _filter)) return;
    final toggled = (value == null) != (_filter == null);
    _filter = value;
    if (toggled) {
      markNeedsCompositingBitsUpdate();
      markNeedsPaint();
    } else {
      // A new filter on the layer that is already there. The child's pixels
      // have not changed, so nothing under this layer is repainted.
      markNeedsCompositedLayerUpdate();
    }
  }

  @override
  bool get alwaysNeedsCompositing => child != null && filter != null;

  @override
  bool get isRepaintBoundary => alwaysNeedsCompositing;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant ImageFilterLayer? oldLayer,
  }) {
    final layer = oldLayer ?? ImageFilterLayer();
    layer.imageFilter = filter;
    return layer;
  }
}

/// One of the three droplet uniform sets for the card effect.
///
/// The branch key is the weather *type*, not a rain "level". Light rain and
/// sleet take [drizzle]; moderate rain takes [steady]; everything from heavy
/// rain up through storm takes [downpour].
///
/// The ladder runs the way intuition does **not**: the lighter the rain, the
/// *smaller and denser* the beads. `uStaticDropSize` is a divisor —
/// `uv *= 40 / uStaticDropSize` — so 0.5 gives a 13.5 device-px lattice against
/// 1.0's 27 px, i.e. four times the beads at half the size. Pinning every rain
/// mode to the downpour set, as an earlier version did, is exactly the "too
/// big, too sparse" that a light-rain capture shows it should not be.
class _GlassGrade {
  const _GlassGrade({
    required this.staticSize,
    required this.staticAmount,
    required this.staticSpeed,
    required this.runningSize,
    required this.runningAmount,
    required this.runningSpeed,
  });

  final double staticSize;
  final double staticAmount;
  final double staticSpeed;
  final double runningSize;
  final double runningAmount;
  final double runningSpeed;

  /// Light rain and sleet — fine, dense beads.
  static const _GlassGrade drizzle = _GlassGrade(
    staticSize: 0.5,
    staticAmount: 0.5,
    staticSpeed: 1.0,
    runningSize: 0.85,
    runningAmount: 0.6,
    runningSpeed: 0.4,
  );

  /// Moderate rain — what a card shows under plain rain. A thunderstorm goes
  /// on to [downpour]; [drizzle] is left for a caller that asks for less.
  static const _GlassGrade steady = _GlassGrade(
    staticSize: 0.8,
    staticAmount: 0.8,
    staticSpeed: 1.5,
    runningSize: 1.0,
    runningAmount: 0.7,
    runningSpeed: 1.0,
  );

  /// Heavy rain through storm. Big, fast, sparse beads.
  static const _GlassGrade downpour = _GlassGrade(
    staticSize: 1.0,
    staticAmount: 1.0,
    staticSpeed: 2.0,
    runningSize: 1.4,
    runningAmount: 1.0,
    runningSpeed: 1.3,
  );

  /// Maps our 0→1 intensity onto the ladder. Whole sets are switched by
  /// weather type rather than interpolated, so this does the same.
  static _GlassGrade forIntensity(double intensity) {
    if (intensity >= 0.7) return downpour;
    if (intensity >= 0.35) return steady;
    return drizzle;
  }
}
