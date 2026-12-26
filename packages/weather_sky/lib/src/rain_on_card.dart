import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:material_ui/material_ui.dart';
import 'package:weather_sky/src/card_splash_field.dart';
import 'package:weather_sky/src/fragment_shader_floats.dart';
import 'package:weather_sky/src/rain_on_glass.dart';
import 'package:weather_sky/src/sky_frame_pace.dart';
import 'package:weather_sky/src/sky_host.dart';
import 'package:weather_sky/src/sky_keyframe.dart';
import 'package:weather_sky/src/sky_lut_cache.dart';
import 'package:weather_sky/src/taipei_time.dart';
import 'package:weather_sky/src/weather_raster.dart';

/// Puts rain on one card: water standing along its top edge with beads thrown
/// back up off it, and — while [RainOnCard.glass] is on — droplets clinging to
/// its face.
///
/// Both halves are separate from the falling rain in the backdrop. The face
/// gets a droplet shader as a `RenderEffect` (that is [RainOnGlass]). The edge
/// runs regardless of [RainOnCard.glass] and is two things, both drawn
/// straight to the screen:
///
///   * a **film** — `shaders/weather/card_film.frag`, one thin band along the
///     edge whose height is worked out at the fragment;
///   * **beads** — [CardSplashField], a few dozen ballistic sprites thrown off
///     the edge by each hit, in one atlas call.
///
/// The two share the hits: a bead leaves from the swell the film raises where
/// the drop landed.
///
/// Nothing is rasterised offscreen on the way. An earlier version stepped two
/// fluid solvers per card, baked their drops into an atlas on every step and
/// cut that atlas at a threshold; a tick here is a handful of multiply-adds
/// per bead, and a frame is that one band of shader.
///
/// Applied per card rather than to the whole sheet: the reference wets the
/// card, not the page, and a refraction filter over an entire scrolling list
/// costs a full-surface pass every frame and warps text nowhere near the rain.
class RainOnCard extends StatefulWidget {
  const RainOnCard({
    super.key,
    required this.host,
    required this.child,
    this.intensity = 0.0,
    this.opacity = 1.0,
    this.active = true,
    this.glass = true,
    this.silhouette = false,
    this.silhouetteToken,
    this.gated = true,
    this.cornerRadius = 16,
    this.surface,
  });

  /// The clock the water is lit by, and where an error is reported.
  final SkyHost host;

  /// The card. Water is drawn over it, and — when [glass] is on — it is
  /// refracted through the droplets on its face.
  final Widget child;

  /// 0 disables both effects; 1 is a downpour on the card. Picks the grade —
  /// how often the edge is hit and how much water stands on it.
  final double intensity;

  /// Whether the face gets [RainOnGlass]'s refracting droplets, on top of the
  /// edge water every card gets regardless. `false` skips [RainOnGlass]
  /// entirely — [child] renders untouched, only the splash along the top edge
  /// runs. `true` (the default) still only runs it while the card's own
  /// position gate is open — see the position-gate doc below.
  final bool glass;

  /// Whether the splash collides with [child]'s own rendered outline instead
  /// of a flat line across the top of its bounding box.
  ///
  /// For [child] shapes that do not fill their own box — text, an icon,
  /// anything with real gaps in it — a flat edge throws water off mid-air
  /// over every gap. `true` rasterises [child] each time it actually changes
  /// (see `_RainOnCardState._scheduleCapture`) and builds a
  /// [CardWaterSurface] from its alpha channel, so a drop lands on the glyph
  /// or icon beneath it and is thrown back off that shape's own slope.
  ///
  /// The film is not drawn in this mode. It is a strip standing on a straight
  /// edge, and an outline has none.
  final bool silhouette;

  /// Changes when [child]'s outline does without its box changing size, so
  /// the [silhouette] is read back again.
  ///
  /// A box that changes size is caught without help — a type scale stepping
  /// up, a row appearing. What that cannot see is ink that moves inside the
  /// same box: a reading whose digits changed, one glyph swapped for another.
  /// Pass anything with value equality that follows what [child] draws.
  /// Ignored unless [silhouette] is on.
  final Object? silhouetteToken;

  /// Whether [_RainOnCardState._syncPositionGate]'s scroll-position cut-off
  /// applies to this card at all.
  ///
  /// The gate's fixed threshold (~21 % down the screen) is calibrated for a
  /// card that starts *below* it and rises past it mid-scroll — true of the
  /// rain-trend card, which sits at the bottom of the hero block. The header
  /// sits at the *top* of the same block and is already above that threshold
  /// at rest, so the same check would hold it permanently closed instead of
  /// ever opening. `false` skips the cut-off — the card relies on the
  /// surrounding scroll view culling its paint once it actually scrolls out
  /// of view, same as it would for any other off-screen widget.
  final bool gated;

  /// The radius of [child]'s top corners, in logical pixels.
  ///
  /// The film tapers to nothing over it and no hit lands on it, so water does
  /// not stand on the part of the edge that curves away underneath. Not used
  /// with [silhouette], where the outline already says what is solid.
  final double cornerRadius;

  /// The fill of the card the water stands on, or null where there is no
  /// card face under it (the header's silhouette, which draws no film).
  ///
  /// The film is a thin strip of water, and water shows what it lies on.
  /// Lit by the sky alone it came out about half as bright as that sky —
  /// 0.04 to 0.05 against 0.08 — which on the light theme's opaque card
  /// (0.90) is not water at all but a dark-blue line drawn along its top
  /// edge. See [filmAmbient].
  final Color? surface;

  /// What the film is tinted by: the sky behind the card ([sky],
  /// `SkyLutCache.cardAmbient`), moved toward the card's own fill
  /// ([surface]) by 0.6 of that fill's opacity.
  ///
  /// By its opacity, because that is how much of the card there is to show
  /// through the water. The light theme's card is an opaque plate and the
  /// film takes most of its colour from it; the dark theme's is a film of
  /// the sky at 20 to 50 %, and its water stays the sky's — a tenth to a
  /// third of the way toward a tint that was cut from that same sky.
  ///
  /// The sky here is the one on screen behind the card. The film used to be
  /// handed `SkyLutCache.panelAmbient`, the single texel the reference lights
  /// its water by, which is darker than anything the backdrop shows at the
  /// card's height.
  @visibleForTesting
  static Color filmAmbient({required Color sky, Color? surface}) =>
      surface == null
      ? sky
      : Color.lerp(sky, surface, surface.a * _filmSurfaceShare)!;

  /// How far the film's tint goes toward an opaque card's fill.
  static const double _filmSurfaceShare = 0.6;

  /// The scene alpha — how visible the whole effect is.
  ///
  /// Separate from [intensity] on purpose: the engine passes its global scene
  /// fade here, full strength whenever the scene shows. Folding the rain grade
  /// into it — as an earlier version did — ran the water at 0.6 × 0.55 ≈ 33%
  /// opacity and washed the whole effect out.
  final double opacity;

  /// Whether the water animates. False holds the last frame.
  final bool active;

  @override
  State<RainOnCard> createState() => _RainOnCardState();

  /// How many [silhouette] outlines have been read back and put to use, over
  /// every card. A test watches it to see a capture happen; nothing reads it
  /// in the app.
  @visibleForTesting
  static int debugSilhouetteCaptures = 0;
}

class _RainOnCardState extends State<RainOnCard>
    with SingleTickerProviderStateMixin {
  static const String _asset =
      'packages/weather_sky/shaders/weather/card_film.frag';

  /// Below this the card is not being rained on — the floor [RainOnGlass]
  /// switches its droplets off at, so the two halves stop together.
  static const double _rainFloor = 0.01;

  /// Below this the film has dried: the shader is already drawing it at a
  /// twentieth of the scene's alpha, on its way to none.
  static const double _dryFloor = 0.01;

  /// How quickly the edge wets and how slowly it dries, as time constants in
  /// seconds. A dry edge is visibly wet within a second of the rain starting;
  /// the water left when it stops lingers, the way it does on a sill.
  static const double _wetRise = 1.6;
  static const double _wetFall = 2.5;

  /// The longest step one tick may integrate. A frame that arrives late — the
  /// app coming back to the foreground, a long build — would otherwise land
  /// its whole gap's worth of hits at once.
  static const double _maxStep = 0.05;

  /// The one bead image, app-lifetime: built the first time a bead is drawn,
  /// shared by every card, and never disposed.
  static final ui.Image _beadSprite = CardSplashField.buildSprite();

  late final SkyPacedTicker _ticker = SkyPacedTicker(this, _onTick);

  /// The beads and the film's wetness — what [_onTick] steps and the painter
  /// reads. Seeded per card, so the two cards on Home do not rain in step.
  late final _EdgeWater _water = _EdgeWater(identityHashCode(this));

  /// The painter's repaint trigger: a step of [_water], plus the sky re-bake
  /// so the water's ambient follows the backdrop it falls out of — the texel
  /// the beads are lit by and the band the film is. Built once — the merge is
  /// the same set for the State's whole life, and building it in `build`
  /// allocated a fresh listenable (and re-subscribed the painter) on every
  /// scroll tick.
  late final Listenable _repaint = Listenable.merge([
    _water,
    SkyLutCache.panelAmbient,
    SkyLutCache.cardAmbient,
  ]);

  ui.FragmentShader? _shader;
  Duration _last = Duration.zero;

  /// Local minute of the cached [_night] and [_hour], so the wall-clock read
  /// and keyframe-ring lookup run once a minute rather than once per build.
  int _clockMinuteKey = -1;
  bool _night = false;
  double _hour = 0;

  /// Wraps [RainOnCard.child] so [_capture] has something to rasterise —
  /// only meaningful while [RainOnCard.silhouette] is on, but cheap enough to
  /// hold unconditionally rather than juggling a nullable key.
  final GlobalKey _captureKey = GlobalKey();

  /// The most recently captured outline, or null before the first capture
  /// completes — [_onTick] holds the hits off until then rather than falling
  /// back to a flat edge for a frame or two, which [CardSplashField.update]
  /// would otherwise do on its own with a null surface.
  CardWaterSurface? _surface;
  bool _captureScheduled = false;

  /// Whether [RainOnCard.child]'s box changed size on the frame being drawn.
  /// [_capture] waits such a frame out — see there.
  bool _contentResized = false;

  /// Counts captures as they start. A readback is two awaits long, so one
  /// begun before a layout change can land after the one begun for it; the
  /// count is how the earlier one knows its outline is already out of date.
  int _captureGeneration = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [RainOnCard.child] was laid out at a new size, so the outline last read
  /// back no longer matches what is on screen. Called from layout.
  void _onContentResized() {
    if (!widget.silhouette) return;
    _contentResized = true;
    _scheduleCapture();
  }

  /// Queues a rasterise-and-rebuild-the-surface pass for the end of the
  /// current frame, unless one is already queued or [RainOnCard.silhouette]
  /// is off. Coalescing through [_captureScheduled] matters because a layout
  /// that is animating asks for this on every frame of the animation —
  /// without it, each of those frames would queue a GPU readback of its own.
  void _scheduleCapture() {
    if (!widget.silhouette ||
        widget.intensity <= _rainFloor ||
        _shader == null ||
        _captureScheduled) {
      return;
    }
    _captureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _capture());
  }

  /// Rasterises [_captureKey]'s subtree — [RainOnCard.child], not whatever
  /// [RainOnGlass] does to it, since the boundary sits *inside* that filter
  /// and captures only its own descendants — and rebuilds [_surface] from
  /// the result.
  Future<void> _capture() async {
    _captureScheduled = false;
    if (!mounted || !widget.silhouette) return;
    if (_contentResized) {
      // The layout moved on the frame just drawn: a type scale animating to
      // its new size, a sheet still opening. Reading it back now would be one
      // readback per frame of that motion, each out of date by the next.
      // Wait for a frame the box held still on. Nothing is asked of the
      // engine for it — the water only steps on frames that exist anyway.
      _contentResized = false;
      _scheduleCapture();
      return;
    }
    final boundary = _captureKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary || boundary.debugNeedsPaint) {
      // Laid out but not yet painted (common on the very first frame) — try
      // again next frame instead of reading a boundary with nothing in it.
      _scheduleCapture();
      return;
    }
    final generation = ++_captureGeneration;
    ui.Image? image;
    try {
      // 1:1 with the widget's own logical pixels, matching the card-local
      // coordinates CardSplashField already works in — capturing at the
      // device's own pixel ratio would need every returned height rescaled
      // before it meant anything to the field.
      image = await boundary.toImage(pixelRatio: 1.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (!mounted || data == null) return;
      // A later capture has started since. Its outline is the newer one,
      // whichever of the two readbacks comes back first.
      if (generation != _captureGeneration) return;
      _surface = silhouetteSurface(data, image.width, image.height);
      RainOnCard.debugSilhouetteCaptures++;
    } catch (error, stackTrace) {
      widget.host.reportError(
        error,
        stackTrace,
        'Failed to capture the splash outline',
      );
    } finally {
      image?.dispose();
    }
  }

  /// A failed load leaves [_shader] null for good, and with it the whole
  /// effect: the ticker never starts and the painter draws nothing, beads
  /// included. Beads thrown off an edge with no water on it are not worth
  /// keeping, and the card under them is untouched either way.
  Future<void> _load() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(_asset);
      if (!mounted) return;
      setState(() => _shader = program.fragmentShader());
      _syncRunning();
      _scheduleCapture();
    } catch (error, stackTrace) {
      widget.host.reportError(
        error,
        stackTrace,
        'Failed to load shader $_asset',
      );
    }
  }

  /// Set while a gate-resume check is queued, so scroll ticks (which rebuild
  /// this card on every pixel) coalesce into one check rather than one
  /// post-frame callback each.
  bool _resumeScheduled = false;

  bool get _raining => widget.intensity > _rainFloor;

  @override
  void didUpdateWidget(RainOnCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasRaining = oldWidget.intensity > _rainFloor;
    if (oldWidget.active != widget.active ||
        wasRaining != _raining ||
        (oldWidget.opacity > 0.004) != (widget.opacity > 0.004)) {
      _syncRunning();
    }
    // Rain about to start is exactly when a fresh outline matters most — the
    // capture from last time rain ran could be reading a since-changed
    // reading (a new temperature, a switched area). Re-running this on every
    // rebuild instead, not just this one transition, would queue a GPU
    // readback on every frame of a sheet-drag animation for no benefit.
    //
    // While it rains, the outline is read again only for a reason: the box
    // was laid out at another size ([_onContentResized]), or the caller says
    // what it draws has changed ([RainOnCard.silhouetteToken]).
    if ((!wasRaining && _raining) ||
        oldWidget.silhouetteToken != widget.silhouetteToken) {
      _scheduleCapture();
    }
    // A scroll tick rebuilding this card may have reopened the position gate
    // since the ticker was stopped (a closed gate cuts the water outright).
    // If rain should be running but the ticker is idle, re-check the gate
    // once this frame settles and restart if it is open.
    //
    // The opacity term is not optional. Without it this block undoes the
    // [_syncRunning] call directly above it: fading out stops the ticker, which
    // makes `!_ticker.isActive` true, which schedules a resume that restarts it
    // — so the header card, whose opacity reaches exactly 0 once the hero
    // scrolls past the fold, kept stepping its water and repainting that layer
    // on every tick while the painter returned without drawing a pixel.
    // Nothing else stopped it: this card is mounted with `gated: false`, so
    // the position gate is a constant `true`, and rain never drains below the
    // intensity floor.
    if (widget.active &&
        _raining &&
        widget.opacity > 0.004 &&
        !_ticker.isActive &&
        !_resumeScheduled) {
      _resumeScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _resumeScheduled = false;
        _resumeIfGateOpen();
      });
    }
  }

  void _resumeIfGateOpen() {
    if (!mounted) return;
    _syncPositionGate();
    // Same gate set as [_syncRunning], opacity included — a resume that used a
    // weaker test than the stop it is undoing is how the ticker came back to
    // life on an invisible card.
    if (_gateOpen &&
        _shader != null &&
        widget.active &&
        _raining &&
        widget.opacity > 0.004) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _syncRunning() {
    final water = _water;
    // Rain stopping does not stop the ticker by itself: the beads already up
    // have to land and the film has to dry, and [_onTick] ends the run once
    // both have.
    final settling = water.wet > _dryFloor || water.field.liveCount > 0;
    final visible = widget.opacity > 0.004;
    if (_shader != null &&
        widget.active &&
        visible &&
        _gateOpen &&
        (_raining || settling)) {
      if (!_ticker.isActive) {
        _last = Duration.zero;
        _ticker.start();
      }
    } else {
      _ticker.stop();
      // A card that is no longer rained on and no longer stepped has no way
      // to finish drying, so the water goes at once.
      if (!_raining) _dry();
    }
  }

  /// Takes the water away at once: no beads, no film.
  void _dry() {
    final water = _water;
    if (water.wet == 0 && water.field.liveCount == 0) return;
    water.field.clear();
    water.wet = 0;
    water.stepped();
  }

  /// The position gate: the edge water switches off entirely once the card
  /// has travelled [_gateCloseDistance] upward from the lowest point it has
  /// been at since appearing — and, alongside `widget.glass`, so does the
  /// face's refracting droplets, for the same reason: neither has any
  /// business still running on a card that is on its way off the top of the
  /// visible sheet.
  ///
  /// The reference gates on an *absolute* screen fraction instead — the water
  /// stops once the card's y drops below 30 % of a 1714/2400 reference
  /// height. That fits the reference's own layout, a list of many cards each
  /// scrolling past one fixed line, but not this card's: it starts most of a
  /// screen's height below that line, so the same check needed almost this
  /// card's entire travel before it closed — the problem this constant
  /// replaces. Gating on displacement from where the card actually settled
  /// closes it after a small, consistent swipe regardless of where that is.
  ///
  /// Tracking a running *low-water mark* — [_restTopY], the largest
  /// [_cardTopY] seen, i.e. the furthest down the screen — rather than the
  /// first sample matters for one reason: the sheet's own open animation
  /// moves the card by far more than this on its own, before the list is
  /// ever scrolled. Pinning the reference to wherever the card has actually
  /// settled, and letting it keep tracking that low point for as long as the
  /// card is still travelling toward (or resting at) it, keeps that
  /// animation from closing the gate on its own; displacement only grows
  /// once the card actually rises away from its settled point, which is
  /// what a real scroll does.
  ///
  /// The gate guards the step *and* the draw, so nothing runs at all — water
  /// has no business standing on a card that is about to slide under the
  /// toolbar.
  static const double _gateCloseDistance = 64;

  /// Where the card's top edge currently sits, in logical pixels from the top
  /// of the window. Null before the first layout.
  double? _cardTopY;

  /// Running low-water mark for the gate — see [_gateCloseDistance]. Null
  /// before the first layout.
  double? _restTopY;
  bool _gateOpen = true;

  /// Re-reads the card's position and applies the gate. Cheap enough to run
  /// per tick: the reference re-evaluates it on every scroll callback.
  void _syncPositionGate([RenderBox? resolvedBox]) {
    final box = resolvedBox ?? (context.findRenderObject() as RenderBox?);
    if (box == null || !box.hasSize) return;
    _cardTopY = box.localToGlobal(Offset.zero).dy;
    final restTopY = _restTopY;
    _restTopY = restTopY == null || _cardTopY! > restTopY
        ? _cardTopY
        : restTopY;
    final open = !widget.gated || _restTopY! - _cardTopY! < _gateCloseDistance;
    if (open == _gateOpen) return;
    setState(() => _gateOpen = open);
  }

  void _onTick(Duration elapsed) {
    final sinceLast = _last == Duration.zero
        ? 0.0
        : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (sinceLast <= 0) return;

    // A ticker goes on firing between `deactivate()` and `dispose()`, and that
    // window is exactly where this card sits when the list scrolls it away or a
    // tab teardown removes the page. [_syncPositionGate] reads
    // `context.findRenderObject()`, which throws on an inactive element, and
    // then calls `setState`, which throws on an unmounted one. Neither is worth
    // a frame of water nobody can see.
    if (!mounted) return;

    // Width only: the card's height is the content's, and the field does not
    // use it. Read from the laid-out box rather than through a LayoutBuilder,
    // because a builder's scope would re-lay out the card list every time the
    // glass filter below it publishes a frame.
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.width <= 0) return;

    _syncPositionGate(box);

    // Gate closed means the card is leaving the top of the sheet — cut the
    // water outright instead of letting it dry invisibly. The painter skips
    // it anyway, and every step on a card that is about to slide under the
    // toolbar (or already off past the fold) is wasted; the ticker stays
    // stopped until a scroll tick rebuilds this card and reopens the gate
    // (see [didUpdateWidget]).
    if (!_gateOpen) {
      _dry();
      _ticker.stop();
      return;
    }

    final dt = sinceLast > _maxStep ? _maxStep : sinceLast;
    final water = _water;
    final silhouette = widget.silhouette;
    final raining = _raining;
    final intensity = raining ? widget.intensity.clamp(0.0, 1.0) : 0.0;

    // The film follows the rain with a lag in both directions. An outline has
    // no film to wet, and a wetness left to decay there would only keep this
    // ticker alive for ten seconds after the rain with nothing to draw.
    if (silhouette) {
      water.wet = 0;
    } else {
      final tau = intensity > water.wet ? _wetRise : _wetFall;
      water.wet += (intensity - water.wet) * (1 - math.exp(-dt / tau));
    }

    // While silhouette mode is waiting on its first capture there is no
    // surface to land a drop on, so hold the hits off rather than fall back
    // to a flat edge for a frame or two.
    final awaitingSurface = silhouette && _surface == null;
    water.field.update(
      dt,
      width: box.size.width,
      intensity: awaitingSurface ? 0.0 : intensity,
      surface: silhouette ? _surface : null,
      inset: silhouette ? 0 : widget.cornerRadius,
    );
    noteWeatherSolverSteps(1);

    if (!raining && water.wet <= _dryFloor && water.field.liveCount == 0) {
      // Dried, and nothing left in the air. Zeroed rather than left on the
      // floor, so the frame this run ends on is an empty one.
      water.wet = 0;
      _ticker.stop();
    }
    water.stepped();
  }

  /// `specularIntensity` on the panel branch: 1.2 at night, 1.0 by day.
  static const double _specularDay = 1.0;
  static const double _specularNight = 1.2;

  /// The reference's night flag is `hour >= 15 || hour <= 4` — and that hour
  /// is the scene's position on its 24-keyframe day ring, where ~15 is dusk
  /// and ~4 is dawn. DPIP has the same mapping; the theme's brightness (used
  /// here before) is unrelated to the sun.
  ///
  /// Memoised to the local minute: both [_night] and [_hour] depend only on
  /// wall-clock hour and minute, so within one minute neither can change, and
  /// scroll builds do not allocate a [DateTime] each.
  void _syncClock() {
    final utc = widget.host.utcNow();
    final minuteKey = utc.millisecondsSinceEpoch ~/ 60000;
    if (minuteKey != _clockMinuteKey) {
      _clockMinuteKey = minuteKey;
      final wall = taipeiTime(utc);
      _hour = wall.hour.toDouble();
      final key = keyframePosition(
        wall.hour + wall.minute / 60.0,
        frameCount: 24,
      );
      _night = key >= 15.0 || key <= 4.0;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _water.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _syncClock();
    // Boundary sits below RainOnGlass so a capture reads widget.child's
    // own pixels, not the glass filter's distortion of them — see
    // [_capture]'s doc. It is also what notices the child being laid out at
    // a new size, which is when the outline it was read at stops being true.
    final content = _SilhouetteBoundary(
      key: _captureKey,
      onResize: _onContentResized,
      child: widget.child,
    );
    return Stack(
      // Water sits above the card's top edge and must not be cut off.
      clipBehavior: Clip.none,
      children: [
        // **The gate rides the effect, never the tree's shape.**
        //
        // [RainOnGlass] documents this rule for its own subtree and this
        // is the same rule one level up: [content] carries [_captureKey],
        // and the gate is re-evaluated on scroll, so branching the tree on
        // it re-parented a GlobalKey subtree mid-drag. That was not a
        // cosmetic problem — it threw
        // `'!child.attached': is not true` out of `flushSemantics` on
        // every frame of the drag that flipped it, and killed the in-flight
        // gesture the same way the note inside `RainOnGlass` describes.
        //
        // So the wrapper stays mounted and the gate only zeroes what it
        // feeds: an intensity below `RainOnGlass`'s own threshold makes it
        // an `ImageFiltered(enabled: false)` and stops its ticker, which is
        // the same nothing the unwrapped branch used to render.
        //
        // [widget.glass] may still branch — it is a fixed property of each
        // call site, decided at construction and never toggled while the
        // card is alive.
        widget.glass
            ? RainOnGlass(
                host: widget.host,
                // A card sliding up toward the toolbar is about to scroll
                // away, and refracting droplets over content that is
                // mid-scroll has nothing left to sensibly distort. Running
                // the shader filter every frame just to skip it wastes the
                // GPU too. Reopening is free — the droplets resume from
                // their own clock.
                intensity: _gateOpen ? widget.intensity : 0,
                opacity: widget.opacity,
                active: widget.active && _gateOpen,
                child: content,
              )
            : content,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _CardRainPainter(
                  water: _water,
                  shader: _shader,
                  repaint: _repaint,
                  opacity: widget.opacity.clamp(0.0, 1.0),
                  night: _night,
                  hour: _hour,
                  gateOpen: _gateOpen,
                  film: !widget.silhouette,
                  surface: widget.surface,
                  cornerRadius: widget.cornerRadius,
                  pixel: 1 / MediaQuery.devicePixelRatioOf(context),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The repaint boundary around [RainOnCard.child]: what
/// [_RainOnCardState._capture] reads the outline from, and what reports the
/// child being laid out at a new size.
///
/// One render object doing both, in the place the plain [RepaintBoundary]
/// used to be, so the card's subtree keeps the depth it had.
class _SilhouetteBoundary extends SingleChildRenderObjectWidget {
  const _SilhouetteBoundary({super.key, required this.onResize, super.child});

  /// Called during layout when the box comes out a different size from the
  /// last time it was laid out. Not called for the first layout.
  final VoidCallback onResize;

  @override
  _RenderSilhouetteBoundary createRenderObject(BuildContext context) =>
      _RenderSilhouetteBoundary(onResize);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderSilhouetteBoundary renderObject,
  ) {
    renderObject.onResize = onResize;
  }
}

class _RenderSilhouetteBoundary extends RenderRepaintBoundary {
  _RenderSilhouetteBoundary(this.onResize);

  VoidCallback onResize;
  Size? _laidOutSize;

  @override
  void performLayout() {
    super.performLayout();
    final previous = _laidOutSize;
    _laidOutSize = size;
    if (previous != null && previous != size) onResize();
  }
}

/// The live half of the effect: what the ticker steps and the painter reads
/// at paint time.
///
/// Notifying is the whole repaint path. The painter listens, so a step
/// repaints the water's own layer and the card under it is not rebuilt.
class _EdgeWater extends ChangeNotifier {
  _EdgeWater(int seed)
    : field = CardSplashField(seed: seed),
      // A few dozen noise cells either way: enough that two cards never show
      // the same puddles, small enough to leave the shader's hash its
      // precision.
      seed = (seed & 0xFFF) / 64;

  /// The beads in the air, and the hits the film swells under.
  final CardSplashField field;

  /// The film's per-card noise offset.
  final double seed;

  /// 0..1, how much water stands on the edge. Follows the rain with a lag.
  double wet = 0;

  /// Tells the painter the water moved.
  void stepped() => notifyListeners();
}

class _CardRainPainter extends CustomPainter {
  _CardRainPainter({
    required this.water,
    required this.shader,
    required Listenable repaint,
    required this.opacity,
    required this.night,
    required this.hour,
    required this.gateOpen,
    required this.film,
    required this.surface,
    required this.cornerRadius,
    required this.pixel,
  }) : super(repaint: repaint);

  /// The state the ticker steps. This painter only reads whatever is there
  /// at paint time.
  final _EdgeWater water;
  final ui.FragmentShader? shader;
  final double opacity;
  final bool night;
  final double hour;

  /// The position gate — false once the card is too high on screen.
  final bool gateOpen;

  /// Whether the film is drawn. Off for a silhouette, which has beads only.
  final bool film;

  /// The card's fill — see [RainOnCard.surface].
  final Color? surface;
  final double cornerRadius;

  /// One device pixel, in logical pixels — the film's feather.
  final double pixel;

  /// How far above the card's top edge the film's band reaches: the shader's
  /// `kMaxHeight`, the tallest the water can stand.
  static const double _bandRise = 16;

  /// How far the band comes down over the card: the shader's `kLap`.
  static const double _bandLap = 1.5;

  /// Extra depth below the flat edge so the film's bottom lap never clips as it
  /// follows the top corner curve down to `kCornerWrap` (0.35 → drop ≈ 0.063r).
  static const double _cornerDropScale = 0.08;

  /// The wetness at which the film is at the scene's full alpha. Under it
  /// the film fades with the wetness, so an edge wets and dries rather than
  /// switching.
  static const double _fullAlphaWet = 0.2;

  static final Paint _shaderPaint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final shader = this.shader;
    if (shader == null) return;
    if (opacity <= 0.004 || !gateOpen) return;
    if (size.isEmpty) return;

    final field = water.field;
    // The sky at the panel band. Until the first bake lands, a rainy
    // overcast grey-blue stands in.
    final ambient = SkyLutCache.panelAmbient.value ?? _unbakedAmbient;

    final wet = water.wet;
    final alpha = opacity * (wet / _fullAlphaWet).clamp(0.0, 1.0);
    if (film && alpha > 0.004) {
      // The film lies on the card, so it is tinted by the sky behind the
      // card and by the card. The beads below are in the air and keep the
      // sky's own light.
      final filmAmbient = RainOnCard.filmAmbient(
        sky: SkyLutCache.cardAmbient.value ?? _unbakedAmbient,
        surface: surface,
      );
      // The band is the only thing the shader is run over. The canvas is not
      // clipped to the card, so it stands above the edge as drawn, and reaches
      // far enough below the flat line to hold the lap on the curved corners.
      final band = _bandRise + _bandLap + cornerRadius * _cornerDropScale;
      var i = 0;
      void set(double v) => shader.setFloatAt(i++, v);
      set(size.width);
      set(band);
      set(_bandRise);
      set(cornerRadius);
      set(pixel);
      set(field.time);
      set(wet);
      set(water.seed);
      set(filmAmbient.r);
      set(filmAmbient.g);
      set(filmAmbient.b);
      set(night ? _specularNight : _specularDay);
      set(alpha);
      set(hour);
      field.writeImpacts(set);

      canvas.save();
      canvas.translate(0, -_bandRise);
      _shaderPaint.shader = shader;
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, band), _shaderPaint);
      canvas.restore();
    }

    if (field.liveCount > 0) {
      field.paint(
        canvas,
        _RainOnCardState._beadSprite,
        // Lighter than the film they leave: a bead in the air has the whole
        // sky behind it, not the card.
        tint: Color.lerp(ambient, const Color(0xFFFFFFFF), 0.55)!,
        opacity: opacity,
      );
    }
  }

  static const double _specularDay = _RainOnCardState._specularDay;
  static const double _specularNight = _RainOnCardState._specularNight;

  /// What stands in for the sky until its first bake lands.
  static const Color _unbakedAmbient = Color(0xFF5C6B7E);

  // The water has no semantics, so a repaint must not rebuild the page's.
  @override
  bool shouldRebuildSemantics(covariant _CardRainPainter oldDelegate) => false;

  @override
  bool shouldRepaint(covariant _CardRainPainter oldDelegate) =>
      oldDelegate.opacity != opacity ||
      oldDelegate.night != night ||
      oldDelegate.hour != hour ||
      oldDelegate.shader != shader ||
      oldDelegate.water != water ||
      oldDelegate.gateOpen != gateOpen ||
      oldDelegate.film != film ||
      oldDelegate.surface != surface ||
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.pixel != pixel;
}
