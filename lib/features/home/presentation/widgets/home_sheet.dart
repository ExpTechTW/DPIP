import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show lerpDouble;

import 'package:dpip/app/theme/app_glass.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/features/home/presentation/home_chrome.dart';
import 'package:dpip/features/home/presentation/home_sheet_extent.dart';
import 'package:dpip/core/settings/sky_time_mode.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/home/presentation/widgets/home_content.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_lut_cache.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/weather_sky_background.dart';
import 'package:dpip/shared/widgets/frosted_surface.dart'
    show cachedBlurFilter, mapChromeBlursBackdrop;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:material_ui/material_ui.dart';

/// The draggable home sheet: a frosted panel over the map that reveals an
/// animated weather backdrop as it expands to full.
///
/// Owns the sheet's detent metrics ([restExtent] / [maxExtent]) and maps the
/// live [extent] onto surface opacity, backdrop blur, and the weather
/// backdrop's visibility. [restExtent] is also the sheet's floor — it can't be
/// dragged smaller. The scrollable content lives in [HomeContent]; the drag
/// mechanics live in the host `HomePage`.
///
/// The frosted chrome (blur, surface tint, shadow) genuinely has to redraw on
/// every pixel of the drag — it ramps across the sheet's *whole* travel, and
/// it is five small widgets. Nothing else is rebuilt with it. The two heavy
/// layers it frames are built once per build of this widget and handed to the
/// per-tick builder as they are:
///
///  * the sky ([_SheetSky]), which follows the extent and the list's scroll
///    itself, and changes an opacity, a blur step and whether it is playing
///    at the three leaves those belong to;
///  * the dashboard ([_HomeContentLayer] → [HomeContent]: forecast chart,
///    sparkline, active-events list), whose inputs only move within the top
///    ~15% of the sheet's travel ([HomeChrome.weatherReveal] / the flush
///    window / [HomeSheetExtent.isAtTop]).
///
/// This is what used to make dragging the sheet janky: every frame was
/// rebuilding and relaying out the forecast chart and event list for no
/// visible change.
class HomeSheet extends StatelessWidget {
  const HomeSheet({
    super.key,
    required this.scrollController,
    required this.extent,
    required this.weatherMode,
    required this.skyTimeMode,
    this.rainIntensity,
    this.snowIntensity,
    this.humidity,
  });

  /// The sheet's detents, sourced from [HomeSheetExtent] so the value notifier's
  /// seed and this widget's opacity/blur ramps share one definition. [restExtent]
  /// doubles as the floor (min = rest), so the sheet never shrinks below it.
  static const double restExtent = HomeSheetExtent.rest;
  static const double maxExtent = HomeSheetExtent.max;

  /// Surface opacity at rest — translucent so the map shows through.
  static const double _restAlpha = 0.85;

  /// Extent past which the sheet flattens against the region bar — its top
  /// corners square off and its shadow fades — so it meets the bar flush
  /// instead of butting a rounded, shadowed edge against it.
  static const double _flushFrom = 0.9;

  /// The region-bar overlay's height (matches `RegionBar`), added to the safe
  /// area for the content inset as the sheet reaches the top.
  static const double _regionBarHeight = 44;

  /// The draggable sheet's scroll controller.
  final ScrollController scrollController;

  /// The sheet's live extent, `0`–`1` of the screen height.
  final ValueListenable<double> extent;

  /// Which weather look the backdrop renders.
  final WeatherMode weatherMode;

  /// Forced time of day for the backdrop, from experimental settings.
  final SkyTimeMode skyTimeMode;

  /// Live rain intensity override for the backdrop, or null for the look's own
  /// default — from the station's CWB code ([weatherRainIntensity]).
  final double? rainIntensity;

  /// Live snow intensity override, or null for the look's default.
  final double? snowIntensity;

  /// Live relative humidity 0..1 for the atmosphere blend, or null for the
  /// backdrop's own default.
  final double? humidity;

  // The sheet floors at [restExtent], so surface opacity only ever ramps from
  // its resting translucency up to fully opaque as it climbs to full.
  double _surfaceAlpha(double e) {
    final t = ((e - restExtent) / (maxExtent - restExtent)).clamp(0.0, 1.0);
    return lerpDouble(_restAlpha, 1, t)!;
  }

  /// Quantises a 0..1 ramp into [levels] discrete steps — full-screen blur
  /// sigmas then only change on level crossings, so the filter isn't fed a
  /// fresh value on every drag tick.
  static double _step(double t, int levels) => (t * levels).round() / levels;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final regionBarInset = MediaQuery.paddingOf(context).top + _regionBarHeight;
    // Both built here, once, and not on every tick — see the class doc. The
    // builder below closes over them, so each tick hands the stack the very
    // widgets it already has and neither is visited.
    final content = _HomeContentLayer(
      scrollController: scrollController,
      extent: extent,
      weatherMode: weatherMode,
      regionBarInset: regionBarInset,
    );
    // Animated weather backdrop, revealed and played near full — it fills
    // behind the region-bar overlay so the bar blends in.
    final sky = IgnorePointer(
      child: _SheetSky(
        scrollController: scrollController,
        extent: extent,
        mode: weatherMode,
        timeMode: skyTimeMode,
        rainIntensity: rainIntensity,
        snowIntensity: snowIntensity,
        humidity: humidity ?? 0.65,
      ),
    );
    return ValueListenableBuilder<double>(
      valueListenable: extent,
      builder: (context, e, _) {
        // 0 until [_flushFrom], then 1 at full — drives the flatten.
        final flush = _flush(e);
        final surfaceAlpha = _surfaceAlpha(e);
        final weatherOpacity = HomeChrome.weatherReveal(e);
        // Quantised so the full-screen backdrop blur re-renders on a few level
        // changes through the drag instead of a fresh sigma every pixel —
        // same ladder trick as [_SheetSky]'s scroll blur.
        final blur =
            24.0 *
            _step(
              (surfaceAlpha / _restAlpha).clamp(0.0, 1.0) *
                  (1 - weatherOpacity),
              6,
            );
        final borderRadius = BorderRadius.vertical(
          top: Radius.circular(lerpDouble(AppRadius.lg, 0, flush)!),
        );
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15 * (1 - flush)),
                blurRadius: 16,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: borderRadius,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Frosted map-through backdrop, dominant while collapsed.
                _CachedBlur(
                  sigma: blur,
                  child: ColoredBox(
                    color: colors.surface.withValues(alpha: surfaceAlpha),
                  ),
                ),
                sky,
                content,
              ],
            ),
          ),
        );
      },
    );
  }

  /// 0 until [_flushFrom], then 1 at full — the one ramp behind both the
  /// flatten in [build] and the content inset in [_HomeContentLayer].
  static double _flush(double e) =>
      ((e - _flushFrom) / (maxExtent - _flushFrom)).clamp(0.0, 1.0);
}

/// A [BackdropFilter] backed by the process-wide [cachedBlurFilter] table so
/// identical quantised sigmas reuse the same [ImageFilter] instance.
class _CachedBlur extends StatelessWidget {
  const _CachedBlur({required this.sigma, required this.child});

  final double sigma;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // A sigma of 0 is not a cheap blur, it is a full-cost one that returns the
    // pixels it was given: the layer is still pushed, the backdrop still read
    // back and resampled. The sheet quantises to 6 steps, so the top step of
    // its travel (roughly extent 0.988 upward, where the surface has gone fully
    // opaque and the blur is no longer wanted) lands on exactly 0 — and that is
    // the *resting* posture at full extent, not a moment in a gesture. Directly
    // over the map platform view, this is the backdrop-filter path Flutter's own
    // docs single out as expensive on iOS.
    //
    // `enabled` short-circuits inside RenderBackdropFilter.paint before the
    // filter resolves or the layer is pushed, and leaves the widget, element and
    // render object in place — so it cannot cause the re-parent flash this file
    // warns about in [_SheetSky].
    //
    // Android never blurs here: the map under this sheet is a platform view,
    // and a backdrop filter over it is either blind (HCPP) or the reason every
    // map frame re-rasterises the whole sheet (virtual display) — see
    // [mapChromeBlursBackdrop]. The tint alone is what those phones showed
    // through the frost anyway; the tree keeps its shape either way.
    return BackdropFilter(
      filter: cachedBlurFilter(sigma),
      enabled: sigma > 0 && mapChromeBlursBackdrop,
      child: child,
    );
  }
}

/// The weather backdrop under the dashboard: the sky, the opacity it is
/// revealed at, and the depth of field it is put under once the list scrolls
/// — so the sky reads as out of focus behind the content once the hero's rain
/// trend card has gone up past the fold, and is left untouched for as long as
/// that card is still the last thing on screen.
///
/// **One answer to "scrolled".** [HomeScrollFocus] gives it, to this and to
/// the cards alike. The sky stops playing on the same step that first blurs
/// it, so it is never held still in plain view and never left playing under
/// a blur.
///
/// **What is under the blur is a picture, not the sky.** Nothing here is
/// cached between frames: whatever is in the tree is drawn again for every
/// frame, and while the list scrolls that used to be the whole sky — the
/// atmosphere, every cloud, the rain — rendered at full size and then put
/// through a full-screen blur, to arrive at an image that had not changed
/// since the frame before. So the first scrolled frame is drawn that way one
/// last time, and then the sky is photographed at a quarter of its size
/// ([_capture]), the photograph is blurred and dimmed once per step of the
/// ramp ([_bake]), and that small image is what each following frame draws.
/// The sky itself goes [Offstage]: still mounted, still holding everything it
/// has loaded and the instant its clock stopped at, and not drawn. Back at
/// the top it comes on stage and resumes in the same frame the picture goes.
///
/// The blur costs a sixteenth of what it did as well, because it now runs
/// over a sixteenth of the pixels. A blur is the one thing that loses nothing
/// by it — there is no detail finer than the blur left to lose.
///
/// The dim rides the same ramp as the blur: scrolling the list is what turns
/// `HomeContent`'s cards from panes of sky back into solid plates, and
/// darkening the backdrop in step keeps the space between them quiet.
///
/// **One shade over the sky.** The dim shares its box with the hero scrim,
/// the darkening a mid-tone sky gets behind the header at rest
/// ([heroScrimAlpha]). [heroShade] makes one gradient of the two — the
/// larger at every height — and that one decoration is painted over the live
/// sky and into the held picture alike, so the picture taking over changes
/// nothing on screen. It is inside the reveal's [Opacity] with the sky, and
/// comes and goes with it.
///
/// This is a *second*, independent blur from the one [HomeSheet.build] ramps
/// off the sheet's `extent` — that one plays only while the sheet itself is
/// being dragged open and is already at ~0 by the time the content becomes
/// scrollable (`extent` is pinned at [HomeSheet.maxExtent] for the list to
/// scroll at all).
///
/// Listens to [extent] and [scrollController] itself and moves three leaves:
/// an [Opacity], the backdrop stack, and the sky's `active` flag. A drag or a
/// scroll rebuilds one of those when its own value changes and nothing else —
/// not the sheet's frosted chrome, and not the sky's subtree, which each used
/// to be rebuilt on every tick to recompute values that had not moved. The
/// scrim follows `SkyLutCache.heroAmbient`, which moves when the sky
/// re-bakes: once a minute, and never on a tick.
class _SheetSky extends StatefulWidget {
  const _SheetSky({
    required this.scrollController,
    required this.extent,
    required this.mode,
    required this.timeMode,
    required this.rainIntensity,
    required this.snowIntensity,
    required this.humidity,
  });

  final ScrollController scrollController;
  final ValueListenable<double> extent;
  final WeatherMode mode;
  final SkyTimeMode timeMode;
  final double? rainIntensity;
  final double? snowIntensity;
  final double humidity;

  @override
  State<_SheetSky> createState() => _SheetSkyState();
}

class _SheetSkyState extends State<_SheetSky> {
  /// Peak blur sigma — soft enough to read as out-of-focus depth, not a
  /// frosted pane; well under the sheet's own drag blur (24, [HomeSheet.build]),
  /// since this sits behind readable card content rather than standing in for
  /// the sheet's surface.
  static const double _maxSigma = 16;

  /// How much smaller than the screen the held picture is, each way.
  ///
  /// Even the first step of the ramp blurs by a sigma of 4 logical pixels,
  /// which is two and a half pixels of a picture this size: wide enough that
  /// the blur is still sampled properly, so the small picture scaled back up
  /// is the same image the full-size blur made.
  static const double _snapshotDivisor = 4;

  /// The least the held picture is scaled by, in picture pixels per logical
  /// pixel. A screen of density 2 or less would otherwise be photographed at
  /// under half a pixel per logical pixel, where the first step's blur is
  /// too narrow to hide the enlargement.
  static const double _minSnapshotRatio = 0.5;

  /// How long the sky is shown live again after something it draws from has
  /// changed, before it is photographed anew.
  ///
  /// The sky answers a change over several frames — a new look bakes its
  /// colours and decodes its clouds in the background — and while it is
  /// offstage nothing here can see those frames arrive. So for this long it
  /// is put back under the real blur, where each of them shows as it lands,
  /// and only then is the picture taken.
  static const Duration _settle = Duration(seconds: 1);

  /// Below this reveal the sky is too faint to be worth holding, and may not
  /// have been drawn at all: an opacity that rounds to nothing paints nothing,
  /// and there is no picture to take of a layer that was never painted.
  static const double _minCaptureReveal = 0.02;

  final GlobalKey _skyKey = GlobalKey();

  /// How far the sheet's rise has revealed the sky, `0`–`1`. Not on a ladder:
  /// this is the cross-fade between the frosted sheet and the sky, and the
  /// only thing it moves is an [Opacity].
  late final ValueNotifier<double> _reveal;

  /// [HomeScrollFocus.step] of the list's scroll — the blur and dim ladder.
  late final ValueNotifier<double> _step;

  /// Whether the sky is playing: revealed, and the list not scrolled.
  late final ValueNotifier<bool> _live;

  /// [heroScrimAlpha] of the sky as it last baked: the black behind the
  /// header at rest.
  late final ValueNotifier<double> _scrim;

  /// Counts every time the held picture is taken or let go, which is the one
  /// change to the backdrop that [_step] does not announce.
  final ValueNotifier<int> _snapshot = ValueNotifier(0);

  late final Listenable _backdrop = Listenable.merge([
    _step,
    _snapshot,
    _scrim,
  ]);

  late final AppLifecycleListener _lifecycle;

  /// The sky is revealed and the list is scrolled: a held picture is wanted.
  bool _wantsFrozen = false;

  /// The sky as photographed, before any blur. Every step of the ramp is
  /// baked from this one.
  ui.Image? _raw;

  /// Pixels of [_raw] per logical pixel.
  double _rawRatio = 1;

  /// [_raw] blurred and shaded for [_bakedStep] under [_bakedScrim] — what
  /// is on screen.
  ui.Image? _baked;
  double _bakedStep = 0;
  double _bakedScrim = 0;

  bool _captureQueued = false;
  bool _changeQueued = false;

  /// A picture could not be taken. The sky stays live under the blur — what
  /// it always did — until the list is back at the top, rather than trying
  /// again on every frame of the scroll.
  bool _captureFailed = false;

  /// Running while the sky is being shown live to settle. See [_settle].
  Timer? _settleTimer;

  double? _devicePixelRatio;
  ThemeData? _theme;

  @override
  void initState() {
    super.initState();
    _reveal = ValueNotifier(0);
    _step = ValueNotifier(0);
    _live = ValueNotifier(false);
    _scrim = ValueNotifier(heroScrimAlpha(SkyLutCache.heroAmbient.value));
    SkyLutCache.heroAmbient.addListener(_syncScrim);
    widget.extent.addListener(_sync);
    widget.scrollController.addListener(_sync);
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ratio = MediaQuery.devicePixelRatioOf(context);
    // Read only to be told when it changes. The sky does not draw from the
    // theme today; a picture of it should not be the reason it cannot.
    final theme = Theme.of(context);
    // A new density is a picture of the wrong size, and either change is one
    // the held picture was not taken under.
    final changed =
        _devicePixelRatio != null &&
        (ratio != _devicePixelRatio || theme != _theme);
    _devicePixelRatio = ratio;
    _theme = theme;
    if (changed) _holdLive();
  }

  @override
  void didUpdateWidget(_SheetSky oldWidget) {
    super.didUpdateWidget(oldWidget);
    final rewired =
        !identical(oldWidget.extent, widget.extent) ||
        !identical(oldWidget.scrollController, widget.scrollController);
    if (rewired) {
      oldWidget.extent.removeListener(_sync);
      oldWidget.scrollController.removeListener(_sync);
      widget.extent.addListener(_sync);
      widget.scrollController.addListener(_sync);
      _sync();
    }
    if (oldWidget.mode != widget.mode ||
        oldWidget.timeMode != widget.timeMode ||
        oldWidget.rainIntensity != widget.rainIntensity ||
        oldWidget.snowIntensity != widget.snowIntensity ||
        oldWidget.humidity != widget.humidity) {
      // The sky is about to draw something else, and the picture is of what
      // it drew before.
      _holdLive();
    }
  }

  @override
  void dispose() {
    SkyLutCache.heroAmbient.removeListener(_syncScrim);
    widget.extent.removeListener(_sync);
    widget.scrollController.removeListener(_sync);
    _lifecycle.dispose();
    _settleTimer?.cancel();
    _dropSnapshot();
    _reveal.dispose();
    _step.dispose();
    _live.dispose();
    _scrim.dispose();
    _snapshot.dispose();
    super.dispose();
  }

  /// The sky re-baked, so what is behind the header is another colour. The
  /// sky publishes it from a microtask or a readback, never from inside a
  /// build or a paint, so the notifier may be written here directly.
  void _syncScrim() =>
      _scrim.value = heroScrimAlpha(SkyLutCache.heroAmbient.value);

  double get _offset {
    final controller = widget.scrollController;
    if (!controller.hasClients) return 0;
    final position = controller.position;
    return position.hasPixels ? position.pixels : 0;
  }

  /// Reads the sheet's extent and the list's scroll into the three values the
  /// leaves follow. Each is a notifier, so a tick that moves none of them —
  /// nearly every tick of a scroll — rebuilds nothing.
  void _sync() {
    final extent = widget.extent.value;
    final revealed = HomeChrome.weatherActive(extent);
    final step = HomeScrollFocus.step(_offset);
    _reveal.value = HomeChrome.weatherReveal(extent);
    _step.value = step;
    // The sky freezes on the step that first blurs it: the blur and dim it
    // is put under mask the hold. Its clock and ticker stop together, so
    // when the list returns to the top the animation resumes where it left
    // off — no jump.
    _live.value = revealed && step == 0;
    final wantsFrozen = revealed && step > 0;
    if (_wantsFrozen && !wantsFrozen) {
      // Back at the top, or the sheet has come down off the sky altogether.
      _settleTimer?.cancel();
      _settleTimer = null;
      _captureFailed = false;
      if (_dropSnapshot()) _snapshot.value++;
    }
    _wantsFrozen = wantsFrozen;
    if (wantsFrozen) _scheduleCapture();
  }

  /// Takes the picture after the frame being built has been painted.
  ///
  /// After, because the picture is read off the layer the sky was last
  /// painted into, and on the first scrolled frame that layer is the frame
  /// in progress. This waits for a frame and never asks for one: every caller
  /// is already owed one, and a picture nobody is about to see can wait.
  void _scheduleCapture() {
    if (_raw != null ||
        _captureQueued ||
        _captureFailed ||
        _settleTimer != null) {
      return;
    }
    _captureQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _captureQueued = false;
      if (mounted) _capture();
    });
  }

  void _capture() {
    if (!_wantsFrozen ||
        _raw != null ||
        _captureFailed ||
        _settleTimer != null) {
      return;
    }
    final boundary = _skyKey.currentContext?.findRenderObject();
    if (boundary is! _RenderSkyBoundary ||
        !boundary.hasSize ||
        boundary.size.isEmpty) {
      return;
    }
    if (_reveal.value < _minCaptureReveal || !boundary.isPainted) {
      _scheduleCapture();
      return;
    }
    final ratio = math.max(
      (_devicePixelRatio ?? 1) / _snapshotDivisor,
      _minSnapshotRatio,
    );
    try {
      _raw = boundary.toImageSync(pixelRatio: ratio);
      _rawRatio = ratio;
    } catch (error, stack) {
      _captureFailed = true;
      Log.handle(error, stack, 'home sheet: could not hold the sky');
      return;
    }
    _snapshot.value++;
  }

  /// [_raw] under the blur of [step] and the shade of [step] and [scrim], as
  /// one image of the same size.
  ///
  /// The blur spreads into nothing at the picture's edges
  /// ([TileMode.decal]), as the blur over the live sky does at the edges of
  /// the sheet. The shade is [heroShade], the very decoration the live path
  /// paints in its own box above the blur, painted over the whole picture
  /// here: its stops are shares of the height, so a picture a quarter the
  /// size takes the same gradient.
  ui.Image _bake(ui.Image raw, double step, double scrim) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final sigma = _maxSigma * step * _rawRatio;
    canvas.drawImage(
      raw,
      Offset.zero,
      Paint()
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: TileMode.decal,
        ),
    );
    final shade = heroShade(
      scrim: scrim,
      dim: HomeScrollFocus.maxDim * step,
    ).createBoxPainter();
    try {
      shade.paint(
        canvas,
        Offset.zero,
        ImageConfiguration(
          size: Size(raw.width.toDouble(), raw.height.toDouble()),
        ),
      );
    } finally {
      shade.dispose();
    }
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(raw.width, raw.height);
    } finally {
      picture.dispose();
    }
  }

  /// The held picture for [step] under [scrim], or null while the live sky
  /// is what shows.
  ///
  /// One baked image is kept. The ramp has four steps and a scroll crosses
  /// each of them once on the way down; keeping all four would hold four
  /// screens' worth for a second pass that costs a sixteenth of a blur.
  ui.Image? _frozenFor(double step, double scrim) {
    final raw = _raw;
    if (raw == null || step <= 0) return null;
    if (_baked != null && _bakedStep == step && _bakedScrim == scrim) {
      return _baked;
    }
    _baked?.dispose();
    _baked = null;
    try {
      _baked = _bake(raw, step, scrim);
      _bakedStep = step;
      _bakedScrim = scrim;
    } catch (error, stack) {
      _captureFailed = true;
      _dropSnapshot();
      Log.handle(error, stack, 'home sheet: could not blur the held sky');
    }
    return _baked;
  }

  /// Lets the held picture go. The widget showing it keeps its own handle
  /// until it is next built, so this is safe in the middle of a frame.
  bool _dropSnapshot() {
    if (_raw == null && _baked == null) return false;
    _raw?.dispose();
    _raw = null;
    _baked?.dispose();
    _baked = null;
    return true;
  }

  /// Puts the live sky back under the blur, and photographs it again once it
  /// has had [_settle] to finish changing.
  ///
  /// Does not announce the change: two of its callers are in the middle of a
  /// build that will show it, and the others say so themselves.
  void _holdLive() {
    _dropSnapshot();
    _captureFailed = false;
    _settleTimer?.cancel();
    _settleTimer = null;
    if (!_wantsFrozen) return;
    _settleTimer = Timer(_settle, () {
      _settleTimer = null;
      if (mounted) _capture();
    });
  }

  /// The sky changed under a picture of what it was, in one of the two ways
  /// that can be seen from outside it: its box is another size (a rotation,
  /// a window being resized), or it has swapped what it draws with — which is
  /// what it does when its shaders finish loading, having drawn a flat
  /// colour until then.
  ///
  /// Called from the middle of a build or a layout, where nothing may be
  /// marked for a rebuild, so the change is taken after the frame: for that
  /// one frame the old picture stands.
  void _onSkyChanged() {
    if ((_raw == null && _settleTimer == null) || _changeQueued) return;
    _changeQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _changeQueued = false;
      if (!mounted) return;
      _holdLive();
      _snapshot.value++;
    });
  }

  /// A picture taken this way lives only on the GPU, and what the GPU holds
  /// for an app in the background is not promised back. The sky itself keeps
  /// the commands that drew it, so it can always be drawn again; the picture
  /// is retaken from that.
  void _onResume() {
    if (_raw == null) return;
    _holdLive();
    _snapshot.value++;
  }

  @override
  Widget build(BuildContext context) {
    final sky = ValueListenableBuilder<bool>(
      valueListenable: _live,
      builder: (context, live, _) => WeatherSkyBackground(
        mode: widget.mode,
        rainIntensity: widget.rainIntensity,
        snowIntensity: widget.snowIntensity,
        humidity: widget.humidity,
        timeMode: widget.timeMode,
        active: live,
      ),
    );
    final backdrop = ListenableBuilder(
      listenable: _backdrop,
      child: sky,
      builder: (context, sky) {
        final step = _step.value;
        final scrim = _scrim.value;
        final frozen = _frozenFor(step, scrim);
        final live = frozen == null;
        // The tree's SHAPE never changes — a blur that toggles via `enabled`,
        // a sky that goes offstage where it stands, an image that is there
        // with nothing in it, and an always-present shade that may be empty.
        // Returning the bare child at rest (as an early version did)
        // re-parents the sky's element the moment the step crosses 0, which
        // disposes and recreates the whole `WeatherSkyBackground` state: its
        // LUT cache is null again, so the first blurred frame is the flat
        // fallback colour until every shader re-decodes. That is the flash.
        // RainOnGlass's doc warns about the same re-parenting for drags; here
        // it cost a visible blink.
        return Stack(
          fit: StackFit.expand,
          children: [
            ImageFiltered(
              imageFilter: cachedBlurFilter(_maxSigma * step),
              // No-op at rest, so no offscreen layer is composited — the sheet
              // spends most of its time here — and a no-op again once the
              // picture has taken over, or it would be an offscreen layer
              // with nothing in it.
              enabled: live && step > 0,
              child: Offstage(
                offstage: !live,
                child: _SkyBoundary(
                  key: _skyKey,
                  onChanged: _onSkyChanged,
                  child: sky,
                ),
              ),
            ),
            // The held picture, blur and dim already in it. Scaled back up to
            // the sky's box; nothing at all while the sky is live.
            RawImage(
              image: frozen,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.low,
            ),
            // The shade — the hero scrim, and the scroll dim where that is
            // more — sits *above* the blur, so it darkens the backdrop as
            // drawn; the content layer renders above this whole stack in
            // HomeSheet, so the cards are never shaded with it. One painted
            // rectangle: a gradient, with no layer under it. Empty over a
            // sky that needs no scrim at rest, and while the picture — which
            // carries its own — is showing.
            DecoratedBox(
              decoration: live
                  ? heroShade(scrim: scrim, dim: HomeScrollFocus.maxDim * step)
                  : const BoxDecoration(),
            ),
          ],
        );
      },
    );
    return ValueListenableBuilder<double>(
      valueListenable: _reveal,
      child: backdrop,
      builder: (context, reveal, child) =>
          Opacity(opacity: reveal, child: child),
    );
  }
}

/// The sky's own layer, which is what makes it something a picture can be
/// taken of — and the place that knows what the widget above cannot read off
/// a plain [RepaintBoundary]: whether that layer has been painted yet, and
/// when the sky under it has visibly become something else.
class _SkyBoundary extends SingleChildRenderObjectWidget {
  const _SkyBoundary({super.key, required this.onChanged, super.child});

  /// Called when the box is laid out at a different size from the last time,
  /// and when the render object directly under it is replaced by another.
  /// Either is in the middle of a frame: the callee may take note, and may
  /// not mark anything for a rebuild.
  final VoidCallback onChanged;

  @override
  _RenderSkyBoundary createRenderObject(BuildContext context) =>
      _RenderSkyBoundary(onChanged);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderSkyBoundary renderObject,
  ) {
    renderObject.onChanged = onChanged;
  }
}

class _RenderSkyBoundary extends RenderRepaintBoundary {
  _RenderSkyBoundary(this.onChanged);

  VoidCallback onChanged;
  Size? _laidOutSize;
  bool _hasHeldChild = false;

  /// Whether there is a painted layer to take a picture of.
  ///
  /// There is none until the first paint, and none worth having while an
  /// ancestor is skipping this subtree — fully transparent, or offstage.
  /// Only a debug build can tell the second case apart, which is why the
  /// caller also refuses to take a picture of a sky too faint to see.
  bool get isPainted {
    if (layer == null) return false;
    var stale = false;
    assert(() {
      stale = debugNeedsPaint;
      return true;
    }());
    return !stale;
  }

  @override
  void adoptChild(RenderObject child) {
    super.adoptChild(child);
    // The first child is the sky arriving. Any after it is the sky having
    // rebuilt itself around a different root, which it only does to draw
    // something else.
    if (_hasHeldChild) onChanged();
    _hasHeldChild = true;
  }

  @override
  void performLayout() {
    super.performLayout();
    final previous = _laidOutSize;
    _laidOutSize = size;
    if (previous != null && previous != size) onChanged();
  }
}

/// What the sheet's extent means to the dashboard, beyond the top inset.
typedef _Posture = ({double reveal, bool expanded});

/// The scrollable content ([HomeContent]) — forecast chart, sparkline,
/// active-events list — following the sheet's [extent] by itself instead of
/// being handed its inputs by the chrome's per-tick rebuild above.
///
/// Three inputs come from the extent, and they are kept apart by how often
/// they change:
///
///  * `expanded` flips once, at the top of the travel.
///  * the weather `reveal` ramps over the last 15% of it. It reaches every
///    card as a colour or an opacity, so each new value is a rebuild of the
///    dashboard, and the ramp is taken in [_revealLevels] steps instead of
///    one per pixel.
///  * the top inset ramps over the last 10%, a new value on every pixel. It
///    is the only one that moves no colour at all, so it goes down as a
///    listenable ([HomeContent.topInsetFactor]) and the dashboard is not
///    rebuilt for it.
class _HomeContentLayer extends StatefulWidget {
  const _HomeContentLayer({
    required this.scrollController,
    required this.extent,
    required this.weatherMode,
    required this.regionBarInset,
  });

  final ScrollController scrollController;
  final ValueListenable<double> extent;
  final WeatherMode weatherMode;

  final double regionBarInset;

  @override
  State<_HomeContentLayer> createState() => _HomeContentLayerState();
}

class _HomeContentLayerState extends State<_HomeContentLayer> {
  /// Steps the weather reveal takes from 0 to 1 on its way to the dashboard.
  ///
  /// Each is a sixty-fourth of the way from a solid card to a pane of sky,
  /// and from ink on the surface to ink on the sky: about four parts in 255
  /// on the widest of those, with the sky fading in underneath at the same
  /// moment. A slow drag crosses them one at a time and rebuilds the
  /// dashboard 64 times, where it used to be once per frame for as long as
  /// the finger stayed in the range.
  static const int _revealLevels = 64;

  late final ValueNotifier<_Posture> _posture;
  late final ValueNotifier<double> _flush;

  _Posture _readPosture() {
    final extent = widget.extent.value;
    return (
      reveal:
          (HomeChrome.weatherReveal(extent) * _revealLevels).round() /
          _revealLevels,
      expanded: HomeSheetExtent.isAtTop(extent),
    );
  }

  void _onExtent() {
    _posture.value = _readPosture();
    _flush.value = HomeSheet._flush(widget.extent.value);
  }

  @override
  void initState() {
    super.initState();
    _posture = ValueNotifier(_readPosture());
    _flush = ValueNotifier(HomeSheet._flush(widget.extent.value));
    widget.extent.addListener(_onExtent);
  }

  @override
  void didUpdateWidget(_HomeContentLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.extent, widget.extent)) {
      oldWidget.extent.removeListener(_onExtent);
      widget.extent.addListener(_onExtent);
      _onExtent();
    }
  }

  @override
  void dispose() {
    widget.extent.removeListener(_onExtent);
    _posture.dispose();
    _flush.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<_Posture>(
    valueListenable: _posture,
    builder: (context, posture, _) => HomeContent(
      scrollController: widget.scrollController,
      handleOpacity: 1 - posture.reveal,
      reveal: posture.reveal,
      topInset: widget.regionBarInset,
      topInsetFactor: _flush,
      expanded: posture.expanded,
      weatherMode: widget.weatherMode,
    ),
  );
}
