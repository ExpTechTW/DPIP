import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_clouds.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_deck.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_haze.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_keyframe.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/precipitation_field.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_lut_cache.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_meteor.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_rainbow.dart';
import 'package:dpip/shared/fragment_shader_floats.dart';
import 'package:material_ui/material_ui.dart';

/// The per-frame scene state the painter renders.
///
/// [sky] is the resolved keyframe — the reference engine drives everything from a
/// keyframe ring rather than a sun position, so `sky.sunAngleY` (the sky LUT's
/// u coordinate) is what every layer derives its time of day from.
class SkyFrame {
  /// Seconds since the animation started.
  final double time;

  /// The interpolated atmosphere and colours for this moment.
  final ResolvedSky sky;

  /// Cloud arrangement and how much of it is shown.
  final CloudLayout cloudLayout;
  final double cloudCoverage;

  /// Rain intensity 0..1.
  final double rain;

  /// Snow heaviness 0..1.
  final double snow;

  /// Fog density 0..1.
  final double fog;

  /// Blowing sand 0..1.
  final double sand;

  /// The shooting star crossing the sky this frame, if any.
  final MeteorFrame meteor;

  /// Rainbow opacity 0..1.
  final double rainbow;

  /// Wind, signed; slants precipitation and speeds cloud drift.
  final double wind;

  /// Lightning state for this frame.
  final LightningFrame lightning;

  /// Where the scene sits on its keyframe ring — the sun's arc is a function
  /// of this, not of wall-clock time.
  final double keyframePosition;

  const SkyFrame({
    required this.time,
    required this.sky,
    required this.cloudLayout,
    required this.cloudCoverage,
    required this.rain,
    required this.snow,
    required this.fog,
    required this.rainbow,
    required this.wind,
    required this.lightning,
    required this.keyframePosition,
    this.sand = 0.0,
    this.meteor = MeteorFrame.none,
  });

  /// How high the sun sits, 0 (night) … 1 (midday), from the keyframe's
  /// authored `sunAngleY` rather than any elevation angle.
  double get dayAmount => ((sky.sunAngleY - 0.02) / 0.42).clamp(0.0, 1.0);

  /// Night weight — drives the star field and the grade's cool cast.
  double get nightAmount => nightAmountFor(sky.sunAngleY);

  /// [nightAmount] for a LUT u, for a caller that has the keyframe and not
  /// yet the frame.
  static double nightAmountFor(double sunAngleY) {
    final day = ((sunAngleY - 0.02) / 0.42).clamp(0.0, 1.0);
    return (1.0 - day / 0.25).clamp(0.0, 1.0);
  }

  /// Golden-hour weight, peaking when the sun is low but present.
  double get goldenAmount {
    final d = dayAmount;
    if (d <= 0.02 || d >= 0.55) return 0.0;
    return (1.0 - ((d - 0.18).abs() / 0.30)).clamp(0.0, 1.0);
  }

  /// Direct-sun strength reaching the scene, cut by cloud cover.
  double get sunIntensity => dayAmount * (1.0 - 0.8 * cloudCoverage);
}

/// A single lightning strike's state within its own timeline.
class LightningFrame {
  final double age;
  final double flash;
  final double bolt;
  final double seed;

  const LightningFrame({
    required this.age,
    required this.flash,
    required this.bolt,
    required this.seed,
  });

  static const LightningFrame none = LightningFrame(
    age: 0,
    flash: 0,
    bolt: 0,
    seed: 0,
  );

  bool get isActive => flash > 0.002 || bolt > 0.002;

  @override
  bool operator ==(Object other) =>
      other is LightningFrame &&
      other.age == age &&
      other.flash == flash &&
      other.bolt == bolt &&
      other.seed == seed;

  @override
  int get hashCode => Object.hash(age, flash, bolt, seed);
}

/// Lowest rain or snow intensity the sky draws.
///
/// Both particle layers return before stepping when the amount is under
/// this. [skyPrecipitationOn] is that test; the frame pacer calls it so a
/// scene this painter treats as dry is not scheduled as precipitation.
const double kSkyPrecipitationThreshold = 0.002;

/// Whether rain or snow at [intensity] is actually drawn.
///
/// The early-out is `intensity < [kSkyPrecipitationThreshold]`, so the
/// boundary itself counts as on. Live amounts and the authored looks never
/// land on it, but a second copy of the cutoff would be free to disagree.
bool skyPrecipitationOn(double intensity) =>
    intensity >= kSkyPrecipitationThreshold;

/// Draws the layer stack in the reference scene order.
///
/// Order mirrors the original engine: sky → night → clouds and haze →
/// precipitation → lightning → sun flare → rainbow. Each layer gates itself on
/// its own control value, so drawing all of them costs almost nothing when
/// the weather is calm.
class WeatherSkyPainter extends CustomPainter {
  final Map<String, ui.FragmentShader> shaders;

  /// The cloud sprites by index. A null slot is a sprite still decoding; its
  /// clouds are left out until it lands.
  final List<ui.Image?> cloudSprites;

  /// The LUT owner — its CPU-side [SkyLutCache.skyAt] readback supplies the
  /// cloud shader's pixel-independent probe colours, and
  /// [SkyLutCache.skyGradient] is the backdrop's sky pass.
  final SkyLutCache lutCache;

  /// Sun disc ramp, static ray pattern and ring ramp, in that order.
  final List<ui.Image> sunTextures;
  final SkyFrame frame;

  /// Rain and snow particle fields, or `null` before their sprites load.
  final PrecipitationField? rainField;
  final PrecipitationField? snowField;

  /// Seconds since the previous frame, for the particle integration.
  final double dt;

  /// The slow cloud target. Null draws the deck live, which the layer tests
  /// use; the backdrop always passes one.
  final SkyDeck? deck;

  /// The canvas's fraction of the widget. The deck combines it with
  /// [kSkyDeckScale] so the clouds land at the same fraction of the screen
  /// on both tiers.
  final double renderScale;

  /// Physical pixels per logical pixel. The deck image is recorded at this
  /// ratio; the picture around it is rasterized at it already.
  final double devicePixelRatio;

  const WeatherSkyPainter({
    required this.shaders,
    required this.lutCache,
    required this.cloudSprites,
    required this.sunTextures,
    required this.frame,
    required this.rainField,
    required this.snowField,
    required this.dt,
    this.deck,
    this.renderScale = 0.75,
    this.devicePixelRatio = 1,
  });

  // Asset keys, matching `pubspec.yaml`.
  static const String cloudsAsset = 'shaders/cloud/clouds.frag';
  static const String nightAsset = 'shaders/weather/night.frag';
  static const String nightFieldAsset = 'shaders/weather/night_field.frag';
  static const String lightningAsset = 'shaders/weather/lightning.frag';
  static const String sunFlareAsset = 'shaders/weather/sun_flare.frag';
  static const String rainbowAsset = 'shaders/weather/rainbow.frag';
  static const String fogAsset = 'shaders/weather/fog.frag';
  static const String sandAsset = 'shaders/weather/sand.frag';

  @override
  void paint(Canvas canvas, Size size) {
    // Night stays in this pass. Its shimmer is `iTime * 2` radians per
    // second, about a third of a hertz, so the 12 fps cloud deck would step
    // the bright stars. It is one full-screen sample, not the overlapping
    // cloud rects. Copying the sky into its own image at 30 fps was measured
    // on the low tier and cost more than drawing this pass, so it stays live
    // on both tiers — see the scale note on WeatherSkyBackground.
    _paintSky(canvas, size);
    _paintNight(canvas, size);
    // Under the clouds, where a meteor is: a deck passing in front hides it.
    if (frame.meteor.isActive) {
      paintMeteor(
        canvas,
        size,
        frame.meteor,
        _meteorPaint,
        opacity: frame.nightAmount,
      );
    }
    final deck = this.deck;
    // The deck skips a sky with no cloud in it, and fog over a clear sky still
    // has to be drawn.
    if (deck == null || frame.cloudCoverage < 0.02) {
      _paintDeckLayers(canvas, size);
    } else {
      deck.present(
        canvas: canvas,
        view: size,
        renderScale: renderScale,
        devicePixelRatio: devicePixelRatio,
        time: frame.time,
        layout: frame.cloudLayout,
        wind: frame.wind,
        coverage: frame.cloudCoverage,
        flash: frame.lightning.flash,
        paintClouds: _paintDeckLayers,
      );
    }
    _paintRain(canvas, size);
    _paintSnow(canvas, size);
    _paintLightning(canvas, size);
    _paintSunFlare(canvas, size);
    _paintRainbow(canvas, size);
  }

  // A frame is built fresh per tick, so identity alone already implies "a new
  // tick" — the old `time` comparison was subsumed by it.
  @override
  bool shouldRepaint(WeatherSkyPainter old) => !identical(old.frame, frame);

  // The sky has no semantics. The default follows [shouldRepaint], which would
  // rebuild the page's semantics on every painted frame whenever an
  // accessibility service is on.
  @override
  bool shouldRebuildSemantics(WeatherSkyPainter oldDelegate) => false;

  void _fill(
    Canvas canvas,
    Size size,
    ui.FragmentShader shader, [
    BlendMode blend = BlendMode.srcOver,
  ]) {
    // `drawRect` copies the paint into the display list, so one paint can
    // serve every full-screen pass. A fresh one per layer was a short-lived
    // object on every animated frame.
    _layerPaint
      ..shader = shader
      ..blendMode = blend;
    canvas.drawRect(Offset.zero & size, _layerPaint);
  }

  static final Paint _layerPaint = Paint();
  static final Paint _meteorPaint = Paint();
  static final Paint _flatSky = Paint()..color = const Color(0xFF3F6DAE);
  static final Paint _gradientSky = Paint()..filterQuality = FilterQuality.low;
  static final Paint _rainPaint = Paint()..blendMode = BlendMode.plus;
  static final Paint _snowPaint = Paint();

  /// Bilinear on the way up is what softens the quarter-res sun.
  static final Paint _sunBlit = Paint()
    ..filterQuality = FilterQuality.low
    ..blendMode = BlendMode.plus;

  // --- sky ----------------------------------------------------------------
  // A pure vertical gradient of the fixed LUT column, so it is precomputed on
  // the CPU at each re-bake (`SkyLutCache._bakeSkyGradient`) and drawn as one
  // stretched image — no full-screen shader, no per-pixel `asin`/`sqrt`/hash.
  void _paintSky(Canvas canvas, Size size) {
    final gradient = lutCache.skyGradient;
    if (gradient == null) {
      // The very first frame lands before the readback — a flat sky instead of
      // a flash of whatever sits behind the backdrop.
      canvas.drawRect(Offset.zero & size, _flatSky);
      return;
    }
    canvas.drawImageRect(
      gradient,
      Rect.fromLTWH(
        0,
        0,
        gradient.width.toDouble(),
        gradient.height.toDouble(),
      ),
      Offset.zero & size,
      _gradientSky,
    );
  }

  // --- night --------------------------------------------------------------
  void _paintNight(Canvas canvas, Size size) {
    final shader = shaders[nightAsset];
    final night = frame.nightAmount;
    if (shader == null || night < 0.01) return;

    var i = 0;
    void set(double v) => shader.setFloatAt(i++, v);
    set(size.width);
    set(size.height);
    set(frame.time);
    set(night);
    set(frame.cloudCoverage);

    // The star field is static apart from the per-star shimmer/twinkle the
    // display shader animates itself — bake it once (the field tiles, so one
    // texture serves any view size) and hand it to the shader. The bake is a
    // synchronous GPU rasterisation, but it happens once, not per frame.
    if (_nightField == null) {
      final bake = shaders[nightFieldAsset];
      if (bake != null) {
        bake.setFloatAt(0, _nightFieldSize.toDouble());
        bake.setFloatAt(1, _nightFieldSize.toDouble());
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawRect(
          Offset.zero & Size.square(_nightFieldSize.toDouble()),
          Paint()..shader = bake,
        );
        final picture = recorder.endRecording();
        final image = picture.toImageSync(_nightFieldSize, _nightFieldSize);
        picture.dispose();
        _nightField?.dispose();
        _nightField = image;
      }
    }
    if (_nightField == null) {
      // Bake failed (shader not loaded yet) — nothing to sample; skip the
      // frame rather than render a black sky.
      return;
    }
    shader.setImageSampler(0, _nightField!);
    _fill(canvas, size, shader);
  }

  /// Baked star-field texture (RGBA = the four star layers), produced once by
  /// [night_field.frag]. Shared across painters: the field is view-size
  /// independent (it tiles), so one bake serves every sky.
  static ui.Image? _nightField;

  /// Bake texture edge, in pixels — 4 bright cells at 128 px each. The 16-cell
  /// faint layer's stars stay ~4 px wide at this resolution.
  static const int _nightFieldSize = 512;

  // --- clouds -------------------------------------------------------------
  void _paintClouds(Canvas canvas, Size size) {
    final shader = shaders[cloudsAsset];
    // The gradient lands with the LUT readback the probes below are read from.
    if (shader == null ||
        lutCache.skyGradient == null ||
        cloudSprites.isEmpty) {
      return;
    }
    if (frame.cloudCoverage < 0.02) return;
    ui.Image? loaded;
    for (final sprite in cloudSprites) {
      if (sprite != null) {
        loaded = sprite;
        break;
      }
    }
    if (loaded == null) return;

    final lights = _cloudProbes();
    final rig = frame.sky.cloud;
    final placed = placeClouds(
      frame.cloudLayout,
      width: size.width,
      height: size.height,
      time: frame.time,
      coverage: frame.cloudCoverage,
      wind: frame.wind,
    );

    // Only a handful of the uniform slots differ between instances — the
    // sprite's size and texel, its opacity, how much sun reaches it and the
    // phase of its edge noise. The rest describe the frame, so they are
    // written once here instead of forty times a frame through a closure
    // allocated per sprite. A draw call snapshots the shader's uniforms, so a
    // slot left from the previous instance is the value that instance drew
    // with.
    shader
      ..setFloatAt(2, rig.sunDir.$1)
      ..setFloatAt(3, rig.sunDir.$2)
      ..setFloatAt(4, rig.sunDir.$3)
      ..setFloatAt(5, rig.groundDir.$1)
      ..setFloatAt(6, rig.groundDir.$2)
      ..setFloatAt(7, rig.groundDir.$3)
      ..setFloatAt(8, rig.ambientDir.$1)
      ..setFloatAt(9, rig.ambientDir.$2)
      ..setFloatAt(10, rig.ambientDir.$3)
      ..setFloatAt(11, rig.sun)
      ..setFloatAt(12, rig.ground)
      ..setFloatAt(13, rig.ambient)
      ..setFloatAt(14, rig.baseGain)
      ..setFloatAt(15, lights.warmth)
      ..setFloatAt(18, 0.05) // start edge
      ..setFloatAt(19, 0.23) // end edge
      ..setFloatAt(20, 1.0) // progress — deck fully revealed
      ..setFloatAt(21, 0.35) // smooth
      ..setFloatAt(22, kCloudDepth)
      ..setFloatAt(23, frame.fog * 0.5)
      ..setFloatAt(24, frame.lightning.flash * 0.8)
      ..setFloatAt(26, kCloudErosion)
      ..setFloatAt(28, lights.base.r)
      ..setFloatAt(29, lights.base.g)
      ..setFloatAt(30, lights.base.b)
      ..setFloatAt(31, lights.haze.r)
      ..setFloatAt(32, lights.haze.g)
      ..setFloatAt(33, lights.haze.b)
      ..setFloatAt(34, lights.sun.r)
      ..setFloatAt(35, lights.sun.g)
      ..setFloatAt(36, lights.sun.b)
      ..setFloatAt(37, lights.ground.r)
      ..setFloatAt(38, lights.ground.g)
      ..setFloatAt(39, lights.ground.b)
      ..setFloatAt(40, lights.ambient.r)
      ..setFloatAt(41, lights.ambient.g)
      ..setFloatAt(42, lights.ambient.b)
      ..setFloatAt(43, lights.back.r)
      ..setFloatAt(44, lights.back.g)
      ..setFloatAt(45, lights.back.b)
      // Slot 0 is per-sprite and the loop below overwrites it — but
      // `Paint.shader=` refuses a shader with any sampler still unassigned,
      // and on the first frame after `fragmentShader()` slot 0 has never been
      // written. Seeding it here is what makes that frame draw at all: the
      // throw propagates out of `paint()`, so it took the whole sky down with
      // it, not just the clouds.
      ..setImageSampler(0, loaded);

    _cloudPaint.shader = shader;
    final phase = frame.time * kCloudErosionRate;
    for (final p in placed) {
      final sprite = cloudSprites[p.sprite % cloudSprites.length];
      if (sprite == null) continue;
      shader
        ..setFloatAt(0, p.width)
        ..setFloatAt(1, p.height)
        ..setFloatAt(16, p.opacity)
        ..setFloatAt(17, cloudSunReach(p.depth))
        // Each sprite index starts its noise somewhere else, so two instances
        // of one sprite do not fray identically.
        ..setFloatAt(25, phase + p.sprite * 7.31)
        ..setFloatAt(27, 1.0 / sprite.height)
        // Sprites are magnified two to three times on screen. Linear
        // filtering is the sampler's job; it used to be four fetches and
        // three mixes per read in the shader.
        ..setImageSampler(0, sprite, filterQuality: FilterQuality.low);

      canvas.save();
      canvas.translate(p.left, p.top);
      canvas.drawRect(Rect.fromLTWH(0, 0, p.width, p.height), _cloudPaint);
      canvas.restore();
    }
  }

  static final Paint _cloudPaint = Paint();

  /// The cloud deck's keyframe-derived light colours.
  ///
  /// None of the probes depends on the pixel, so their colours are read from
  /// the CPU LUT readback once per keyframe/fog change rather than fetched on
  /// every cloud pixel or recomputed every frame.
  CloudLights _cloudProbes() {
    final sky = frame.sky;
    final generation = lutCache.readbackGeneration;
    final fallback = SkyLutCache.panelAmbient.value ?? const Color(0xFF5C6B7E);
    final fog = frame.fog;
    final cached = _probes;
    if (cached != null &&
        identical(sky, _probeSky) &&
        identical(lutCache, _probeCache) &&
        generation == _probeGeneration &&
        fallback == _probeFallback &&
        fog == _probeFog) {
      return cached;
    }

    final lights = resolveCloudLights(
      sky: sky,
      fog: fog * 0.5,
      cloudDepth: kCloudDepth,
      skyAt: (u, v) {
        final color = lutCache.skyAt(u, v) ?? fallback;
        return (r: color.r, g: color.g, b: color.b);
      },
    );

    _probeSky = sky;
    _probeCache = lutCache;
    _probeGeneration = generation;
    _probeFallback = fallback;
    _probeFog = fog;
    return _probes = lights;
  }

  /// [_cloudProbes]'s memo. Static because the painter is rebuilt every
  /// frame; one entry suffices — only the home sky draws clouds.
  static ResolvedSky? _probeSky;
  static SkyLutCache? _probeCache;
  static int _probeGeneration = -1;
  static Color? _probeFallback;
  static double _probeFog = -1;
  static CloudLights? _probes;

  // --- haze ---------------------------------------------------------------
  /// Everything that goes into the slow deck: the clouds, then the fog or
  /// dust in front of them.
  void _paintDeckLayers(Canvas canvas, Size size) {
    _paintClouds(canvas, size);
    _paintHaze(canvas, size);
  }

  /// Fog, or blowing sand. Sand wins when a look carries both: a dust storm
  /// has haze in it, and two sheets would only be one grey.
  void _paintHaze(Canvas canvas, Size size) {
    final sandy = frame.sand > kSkyHazeThreshold;
    final shader = sandy || frame.fog > kSkyHazeThreshold
        ? shaders[sandy ? sandAsset : fogAsset]
        : null;
    if (shader == null) {
      // No sheet, or none that can be drawn: the sky is bare, and the ink over
      // it is chosen against that.
      lutCache.hazeDrawn(null);
      return;
    }

    final fallback = SkyLutCache.panelAmbient.value ?? const Color(0xFF5C6B7E);
    CloudRgb skyAt(double u, double v) {
      final color = lutCache.skyAt(u, v) ?? fallback;
      return (r: color.r, g: color.g, b: color.b);
    }

    // The ink and the cards over the sky are chosen against the sky with this
    // sheet in front of it, so the cache is told what was laid over it.
    final color = sandy
        ? sandColor(sky: frame.sky, skyAt: skyAt)
        : fogColor(sky: frame.sky, skyAt: skyAt);
    lutCache.hazeDrawn((
      sand: sandy,
      density: sandy ? frame.sand : frame.fog,
      color: color,
    ));

    if (sandy) {
      paintSand(
        canvas,
        size,
        shader,
        _hazePaint,
        time: frame.time,
        density: frame.sand,
        wind: frame.wind,
        color: color,
      );
    } else {
      paintFog(
        canvas,
        size,
        shader,
        _hazePaint,
        time: frame.time,
        density: frame.fog,
        wind: frame.wind,
        flash: frame.lightning.flash,
        color: color,
      );
    }
  }

  static final Paint _hazePaint = Paint();

  // --- rain ---------------------------------------------------------------
  //
  // Drawn as sprites rather than a fragment shader, because that is what the reference
  // does: instanced textured quads of a motion-blurred streak. A procedural
  // curtain cannot reproduce the sprite's taper and head, which is most of
  // what makes rain read as rain.
  void _paintRain(Canvas canvas, Size size) {
    final field = rainField;
    if (field == null || !skyPrecipitationOn(frame.rain)) return;

    // The reference's streak sprite is WHITE (its texture's RGB is 248/255 wherever
    // alpha > 0) and composites additively — night rain dims because the
    // *alpha* is tiny over a dark sky, not because the drops are tinted. An
    // earlier version tinted them with the sky *and* ran them at 2.5x the reference's
    // alpha, which is two compensating errors that never cancel.
    final lift = frame.lightning.flash * 0.8;
    final white = (248 + lift * 7).clamp(0.0, 255.0).round();
    final tint = Color.fromARGB(255, white, white, white);

    // Where this rain sits on the reference's four-preset ladder (0 = 小雨, 1 = 暴雨).
    // `frame.rain` is the particle-count fraction, and 小雨 is 576/1792.
    const lightRung = 0.321;
    final tier = ((frame.rain - lightRung) / (1 - lightRung)).clamp(0.0, 1.0);

    final batch = field.step(
      size: size,
      dt: dt,
      intensity: frame.rain,
      // The reference's speed uniform is -4.5 (小雨) to -5.2 (暴雨) in NDC units per
      // second, and the screen spans 2.0 NDC — so 2.25 to 2.60 screen heights
      // per second. This is the *near* drop's speed; `speedScale` scales the
      // rest of the field down from it.
      fallSpeed: 2.25 + 0.35 * tier,
      // The reference's rain falls perfectly vertically — the compute shader has no
      // wind term at all.
      wind: 0.0,
      // A flat 0.30, not a ramp: `particle_rain_frag_shader` multiplies this by
      // `mix(0.3, 2, depth)` and the life curve, which is where the variation
      // comes from. Peak per-drop alpha lands at 0.229 and a median drop at
      // 0.047 — a faint veil.
      opacity: 0.30,
      tint: tint,
      // `particle_rain.comp` sets the quad's `scale.y` to `startSize * 3.0`,
      // and this field's `size` *is* the drawn length as a fraction of the
      // widget height — so the reference's startSize range carries that x3. Light rain
      // spans 0.018..0.036 of the height; the storm preset reaches 0.060.
      sizeMin: 0.018,
      sizeMax: 0.036 + 0.024 * tier,
      life: 3.0,
    );
    if (batch.count == 0) return;

    // Additive, as the reference sets `setBlendFunc(SRC_ALPHA, ONE)`.
    canvas.drawRawAtlas(
      field.atlas,
      batch.transforms,
      batch.rects,
      batch.colors,
      BlendMode.modulate,
      null,
      _rainPaint,
    );
  }

  // --- snow ---------------------------------------------------------------
  void _paintSnow(Canvas canvas, Size size) {
    final field = snowField;
    if (field == null || !skyPrecipitationOn(frame.snow)) return;

    // Flakes are lit by the sky, so they grey down at night.
    final lit = ((1.0 - 0.5 * frame.nightAmount) * 255).round();
    final tint = Color.fromARGB(
      255,
      lit,
      lit,
      (lit * 1.02).clamp(0, 255).round(),
    );

    final batch = field.step(
      size: size,
      dt: dt,
      intensity: frame.snow,
      fallSpeed: 0.10 + 0.10 * frame.snow,
      wind: frame.wind * 1.6,
      opacity: 0.7 + 0.3 * frame.snow,
      tint: tint,
      sizeMin: 0.004,
      sizeMax: 0.016,
      life: 8.0,
    );
    if (batch.count == 0) return;

    canvas.drawRawAtlas(
      field.atlas,
      batch.transforms,
      batch.rects,
      batch.colors,
      BlendMode.modulate,
      null,
      _snowPaint,
    );
  }

  // --- lightning ----------------------------------------------------------
  /// How long a bolt takes to grow, holds, and takes to fade: the reference's
  /// frame-count envelope, converted to seconds at 60 fps.
  static const double _boltExpand = 10.0 / 60.0;
  static const double _boltShow = 10.0 / 60.0;
  static const double _boltFade = 30.0 / 60.0;

  void _paintLightning(Canvas canvas, Size size) {
    final shader = shaders[lightningAsset];
    if (shader == null || !frame.lightning.isActive) return;

    final l = frame.lightning;
    // The strike's own window outlasts what the shader draws of it: the flash
    // is the first to go, and once the bolt has faded every pixel is clear.
    if (l.age >= _boltExpand + _boltShow + _boltFade) return;
    var i = 0;
    void set(double v) => shader.setFloatAt(i++, v);
    set(size.width);
    set(size.height);
    set(0.70);
    set(0.80);
    set(1.00);
    set(0.25);
    set(0.32);
    set(0.55);
    set(1.0);
    set(1.0);
    set(1.0);
    set(l.age);
    set(l.flash);
    set(l.bolt);
    set(l.seed);
    set(_boltExpand);
    set(_boltShow);
    set(_boltFade);
    set(25.0 / 60.0);

    _fill(canvas, size, shader);
  }

  // --- sun ------------------------------------------------------------------
  void _paintSunFlare(Canvas canvas, Size size) {
    final shader = shaders[sunFlareAsset];
    if (shader == null || sunTextures.length < 3) return;

    final intensity = frame.sunIntensity;
    if (intensity < 0.02) return;

    // The reference's sun rides a shallow parametric arc driven by the keyframe ring
    // (`SunUniform`'s transition listener), not a linear sweep:
    //
    //   t = (clamp((p - 6) / 4, -0.5, 1.5) - 0.5) * pi/2
    //   x = sin(t) * 0.5
    //   y = 0.5 - (1 - cos(t)) * 0.15
    //
    // Keyframe 4 puts it at the left, 8 at the top, 12 at the right.
    final t = (frame.keyframePosition.clamp(6.0 - 2.0, 6.0 + 6.0) - 6.0) / 4.0;
    final theta = (t.clamp(-0.5, 1.5) - 0.5) * math.pi / 2.0;
    final offsetY = -0.06 + 0.08 * frame.dayAmount;
    final sunX = 0.5 + math.sin(theta) * 0.5;
    final arcY = 0.5 - (1.0 - math.cos(theta)) * 0.15 + offsetY;
    final sunY = 0.5 - arcY;
    final golden = frame.goldenAmount;

    // The reference renders the sun into a **quarter-resolution** buffer
    // (`new C1502b(ctx, w / 4, h / 4, true)`) and blits it back up with
    // The reference shader, which is just `texture(uTex, vUv) * uOpacity`. All of the
    // softness in its rays and glow comes from that 4x upscale — drawing the
    // shader straight to the screen gives a much harsher, more aliased sun.
    //
    // (the reference shader is the sun's upsample pass, despite the reference notes
    // filing it as an aurora effect.)
    final quarter = Size(
      (size.width / 4).ceilToDouble().clamp(1, double.infinity),
      (size.height / 4).ceilToDouble().clamp(1, double.infinity),
    );

    // The bake is a synchronous GPU rasterisation on the UI thread, and the
    // sun's motion is slow (a keyframed arc + ~2 rad/s rays) — re-bake only
    // when a ~150 ms time bucket (or any other uniform) actually crosses, and
    // blit the cached image in between. The key covers every shader input, so
    // the cache can never serve a stale frame.
    final bakeKey = (
      quarter.width,
      quarter.height,
      (frame.time / 0.15).floorToDouble(),
      sunX,
      sunY,
      intensity,
      golden,
      frame.cloudCoverage,
    );
    if (_sunFlare == null || bakeKey != _sunFlareKey) {
      // The uniforms are written only on the frames that bake. Nothing reads
      // them outside this branch — the blit below samples the baked image,
      // not the shader — so writing all nineteen slots on every frame (as an
      // earlier version did) was 19 engine calls to feed a draw that then did
      // not happen.
      var i = 0;
      void set(double v) => shader.setFloatAt(i++, v);
      // The shader's own resolution must match the buffer it draws into —
      // the quarter buffer, not the screen.
      set(quarter.width);
      set(quarter.height);
      set(sunX);
      set(sunY);
      set(1.0);
      set(0.80 - 0.14 * golden);
      set(0.45 - 0.22 * golden); // ray tint
      set(frame.time);
      set(intensity);
      // The disc survives cloud better than the rays do — it is far brighter.
      set((1.0 - 0.55 * frame.cloudCoverage).clamp(0.0, 1.0));
      set((0.35 + 0.5 * golden) * (1.0 - 0.7 * frame.cloudCoverage));
      // `uAnnulusAlpha` is 0.13 while the sun is up.
      set(0.13 * (1.0 - frame.cloudCoverage));
      // `uCircleAlpha` 1.03, and `uCircleOffset` -0.5.
      set(1.03 * (1.0 - 0.8 * frame.cloudCoverage));
      set(-0.5);
      set((frame.time / 9.0).floorToDouble());
      set((0.7 + 0.3 * golden) * (1.0 - 0.5 * frame.cloudCoverage));
      shader.setImageSampler(0, sunTextures[0]);
      shader.setImageSampler(1, sunTextures[1]);
      shader.setImageSampler(2, sunTextures[2]);

      _sunFlareKey = bakeKey;
      _sunFlare?.dispose();
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder)
          .drawRect(Offset.zero & quarter, Paint()..shader = shader);
      final picture = recorder.endRecording();
      _sunFlare = picture.toImageSync(
        quarter.width.toInt(),
        quarter.height.toInt(),
      );
      picture.dispose();
    }

    canvas.drawImageRect(
      _sunFlare!,
      Offset.zero & quarter,
      Offset.zero & size,
      _sunBlit,
    );
  }

  /// Quarter-res sun flare, re-baked only on input change — see
  /// [_paintSunFlare]. One shared image: only the home sky draws the sun.
  static ui.Image? _sunFlare;
  static (double, double, double, double, double, double, double, double)
  _sunFlareKey = (0, 0, 0, 0, 0, 0, 0, 0);

  // --- rainbow ------------------------------------------------------------
  void _paintRainbow(Canvas canvas, Size size) {
    final shader = shaders[rainbowAsset];
    if (shader == null || frame.rainbow < 0.002) return;
    paintRainbow(
      canvas,
      size,
      shader,
      _rainbowPaint,
      opacity: frame.rainbow,
      day: frame.dayAmount,
      sunX: frame.sky.cloud.sunDir.$1,
    );
  }

  static final Paint _rainbowPaint = Paint();
}
