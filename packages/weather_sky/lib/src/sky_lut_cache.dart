import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:weather_sky/src/fragment_shader_floats.dart';
import 'package:weather_sky/src/sky_keyframe.dart';

/// Bakes and caches the two atmospheric lookup tables the sky is drawn from.
///
/// This is what lets a physically-integrated sky run at 60 fps on a phone, and
/// it is the reference engine's own design: ray-marching scattering per pixel per
/// frame is far too expensive, so the integral is evaluated into small
/// textures and the per-frame shader becomes a lookup.
///
/// 1. [transmittance] (256×256) — how much sunlight survives to any altitude
///    and sun angle. Depends only on the medium.
/// 2. [skyView] (256×141) — the sky's radiance, with the sun's position along
///    its arc on the u axis. Both sizes are the engine's own.
///
/// The engine re-bakes only when the weather or time slot changes, gated on a
/// dirty flag; [update] does the same by comparing the resolved keyframe.
class SkyLutCache {
  final ui.FragmentShader _transmittanceShader;
  final ui.FragmentShader _skyLutShader;

  ui.Image? _transmittance;
  ui.Image? _skyView;
  ResolvedSky? _baked;

  /// The baked LUT's raw RGBA rows, read back once per bake so pixel-
  /// independent probes (the cloud shader's base/haze colours) can be sampled
  /// on the CPU instead of the GPU fetching them on every cloud pixel.
  Uint8List? _skyViewBytes;

  /// The LUT column at the keyframe's sun angle, CPU-extracted (1×141). The
  /// cloud shader samples this instead of the full 2D LUT — its u is the
  /// constant sun angle, so horizontal filtering happens once at bake time and
  /// every probe costs a 2-tap vertical fetch instead of a 4-tap bilinear.
  ui.Image? _skyColumn;

  /// The screen sky gradient (4×1024), rebuilt whenever the keyframe re-bakes.
  /// The sky pass is a pure vertical gradient of a fixed LUT column, so it is
  /// precomputed here and drawn as one stretched image per frame instead of
  /// running a full-screen shader.
  ui.Image? _skyGradient;

  /// Whether ink over a sky of this colour goes dark. The rule is the app's;
  /// [heroAmbientIsLight] is its answer for the sky behind the header.
  final bool Function(Color sky) takesDarkInk;

  /// Takes the stage-1 and stage-2 bake shaders, in pipeline order. They stay
  /// owned by the caller; [dispose] only releases the baked images.
  SkyLutCache(
    this._transmittanceShader,
    this._skyLutShader, {
    required this.takesDarkInk,
  });

  /// The current sky-view LUT, or `null` before the first bake.
  ui.Image? get skyView => _skyView;

  /// The LUT column at the keyframe's sun angle, for the cloud shader's
  /// probes — or `null` before the first bake's readback completes.
  ui.Image? get skyColumn => _skyColumn;

  /// The screen sky gradient the backdrop draws each frame, or `null` before
  /// the first readback completes.
  ui.Image? get skyGradient => _skyGradient;

  /// Size of [skyView] in texels, for the samplers' manual bilinear filter.
  static const Size skyViewSize = Size(256, 141);

  /// The sky colour the reference's panel water sees.
  ///
  /// The reference shader's `uBgLightTex` is the 256×141 sky-view LUT (the cloud
  /// shader indexes the same texture with the LUT's own `(y·256−115)/141`
  /// layout, and the city scene passes the LUT in directly); the water pass
  /// samples it at the panel's on-screen `vUv`, i.e. a lower-middle row.
  /// Published here as one colour — the LUT row the panel band covers — every
  /// time the LUT re-bakes, so the water is lit by the *same sky it falls
  /// out of*, experimental overrides included.
  ///
  /// It lights the water and nothing else. It is *not* the colour on screen
  /// behind anything: u 0.5 is a sun angle, not the keyframe's, and the row
  /// is above the band the frustum shows. Ink and card tint are decided from
  /// [heroAmbient] and [cardAmbient].
  static final ValueNotifier<Color?> panelAmbient = ValueNotifier(null);

  /// Where the panel water samples the LUT: `vUv` ≈ (0.5, 0.7) — the card
  /// sits in the lower third of the screen.
  static const Offset _ambientSample = Offset(0.5, 0.7);

  /// The share of the screen's height the header's text stands in once the
  /// sheet is full: from the area name down to the link under the readings.
  static const (double, double) heroBand = (0.16, 0.46);

  /// The share of the screen's height the hero's bottom card covers.
  static const (double, double) cardBand = (0.74, 0.97);

  /// The sky behind the header's text, as the backdrop draws it: the mean of
  /// the screen gradient over [heroBand], with the sheet of fog or dust the
  /// painter last drew ([hazeDrawn]) laid over it. `null` before the first
  /// readback.
  ///
  /// The gradient's rows are the colours on screen, so this is what the ink
  /// has to be read against — which [panelAmbient] never was: at clear noon
  /// that texel has a luminance of 0.04 where the screen behind the header
  /// measures 0.12, and in blowing sand it is 0.37 where the screen is 0.19.
  ///
  /// The clouds are not in it. They drift, and how much of a band a deck
  /// covers is not known without reading the picture back.
  static final ValueNotifier<Color?> heroAmbient = ValueNotifier(null);

  /// The sky behind the hero's bottom card: [heroAmbient]'s counterpart over
  /// [cardBand]. The card's film and the ink inside it are decided from this.
  static final ValueNotifier<Color?> cardAmbient = ValueNotifier(null);

  /// Notifies when either [heroAmbient] or [cardAmbient] changes, for a
  /// listener that reads both.
  static final Listenable ambients = Listenable.merge([
    heroAmbient,
    cardAmbient,
  ]);

  /// Whether ink over [heroAmbient] goes dark ([takesDarkInk]), for a
  /// listener that needs the verdict and not the colour: it changes when the
  /// ink flips, where [heroAmbient] changes every minute the sky re-bakes.
  /// `null` until the first readback, exactly when [heroAmbient] is.
  static final ValueNotifier<bool?> heroAmbientIsLight = ValueNotifier(null);

  /// The gradient's rows as RGB bytes, top row first — what
  /// [_bakeSkyGradient] last drew — kept so the two bands can be averaged
  /// again when only the sheet in front of the sky changes.
  Uint8List? _gradientRows;

  /// The sheet the painter last laid over the sky, if any.
  SkyHazeSheet? _haze;

  /// Readbacks started and not yet landed.
  int _readbacksInFlight = 0;

  /// Bumped every time [_skyViewBytes] is replaced — i.e. every time a
  /// readback lands. [skyAt] answers differently before and after that
  /// moment for the *same* keyframe (null → real colours), so anything
  /// caching a [skyAt]-derived value keys on this alongside the keyframe.
  int _readbackGeneration = 0;
  int get readbackGeneration => _readbackGeneration;

  /// Tells the cache which sheet of fog or dust the painter has just laid
  /// over the sky — `null` for none — so that [heroAmbient] and [cardAmbient]
  /// are the sky with that sheet in front of it.
  ///
  /// Called from paint, every time the deck is recorded; a sheet that has not
  /// changed returns at once. The ambients go out from a microtask: their
  /// listeners rebuild widgets, which a paint may not ask for.
  void hazeDrawn(SkyHazeSheet? haze) {
    if (haze == _haze) return;
    _haze = haze;
    // A readback in flight publishes with this sheet when it lands. Publishing
    // now would pair the new sheet with the previous sky for a frame or two —
    // on a change of weather, long enough to flip the ink and flip it back.
    if (_readbacksInFlight == 0) scheduleMicrotask(_publishAmbients);
  }

  /// Averages the two bands of the gradient under the current sheet and
  /// publishes them. Never from inside a build or a paint.
  void _publishAmbients() {
    final rows = _gradientRows;
    if (rows == null) return;
    final hero = skyBandAmbient(
      rows,
      from: heroBand.$1,
      to: heroBand.$2,
      haze: _haze,
    );
    final card = skyBandAmbient(
      rows,
      from: cardBand.$1,
      to: cardBand.$2,
      haze: _haze,
    );
    // The verdict goes out *before* the colour it is about, so a listener on
    // [heroAmbient] that reads [heroAmbientIsLight] in the same callback
    // never sees the two disagree.
    heroAmbientIsLight.value = takesDarkInk(hero);
    heroAmbient.value = hero;
    cardAmbient.value = card;
  }

  /// Re-bakes only the stages whose inputs differ from what is cached.
  /// Returns whether anything was updated.
  bool update(ResolvedSky sky) {
    final previous = _baked;
    if (previous != null && !previous.needsRebake(sky)) return false;

    final needTransmittance =
        previous == null ||
        _transmittance == null ||
        previous.needsTransmittanceRebake(sky);
    final needSkyView =
        needTransmittance ||
        _skyView == null ||
        previous.needsSkyViewRebake(sky);

    if (needTransmittance) {
      _transmittance?.dispose();
      _transmittance = _bakeTransmittance(sky);
    }

    _baked = sky;
    if (needSkyView) {
      _skyView?.dispose();
      _skyView = _bakeSkyView(sky, _transmittance!);
      _publishReadback(_skyView!, sky);
    } else if (_skyViewBytes != null) {
      // Only sunAngleY or cameraYaw changed; the 2D sky-view LUT and its CPU
      // readback bytes are unchanged, so only the 1D column and gradient need
      // rebuilding.
      _bakeSkyColumn(sky);
      _bakeSkyGradient(sky);
      // This runs inside the backdrop's build.
      scheduleMicrotask(_publishAmbients);
    }
    return true;
  }

  /// Reads the LUT rows back — async and once per bake, never per frame. The
  /// buffer is kept so [skyAt] can serve the pixel-independent cloud probes;
  /// the panel-water ambient row, the cloud shader's column, the screen
  /// gradient and the two ambient bands are all derived from the same read.
  void _publishReadback(ui.Image skyView, ResolvedSky sky) {
    _readbacksInFlight++;
    skyView
        .toByteData(format: ui.ImageByteFormat.rawRgba)
        .then((data) {
          if (data == null) return;
          _skyViewBytes = data.buffer.asUint8List();
          _readbackGeneration++;
          final bytes = _skyViewBytes!;
          final x = (_ambientSample.dx * (skyViewSize.width - 1)).round();
          final y = (_ambientSample.dy * (skyViewSize.height - 1)).round();
          final o = (y * skyViewSize.width.toInt() + x) * 4;
          panelAmbient.value = Color.fromARGB(
            255,
            bytes[o],
            bytes[o + 1],
            bytes[o + 2],
          );
          _bakeSkyColumn(sky);
          _bakeSkyGradient(sky);
          _publishAmbients();
        })
        .catchError((Object _) {})
        .whenComplete(() => _readbacksInFlight--);
  }

  /// Extracts the LUT column at the keyframe's sun angle into a 1×141 image.
  ///
  /// The horizontal tap pair and blend factor are the shaders' own — the same
  /// texel-centre convention as `sampleLut`, evaluated once on the CPU. A GPU
  /// 2D bilinear at the constant u then reduces to the identical 2-tap
  /// vertical fetch, so the cloud lighting is unchanged.
  void _bakeSkyColumn(ResolvedSky sky) {
    final bytes = _skyViewBytes;
    if (bytes == null) return;
    const width = SkyConstants.skyLutWidth;
    const height = SkyConstants.skyLutHeight;
    final sx = sky.sunAngleY.clamp(0.0, 1.0) * width - 0.5;
    final x0 = sx.floor();
    final fx = sx - x0;
    final xa = x0.clamp(0, width - 1);
    final xb = (x0 + 1).clamp(0, width - 1);

    final paint = Paint();
    final image = _rasterize(1, height, (canvas) {
      for (var r = 0; r < height; r++) {
        final o = r * width * 4;
        final ca = o + xa * 4;
        final cb = o + xb * 4;
        paint.color = Color.fromARGB(
          255,
          (bytes[ca] + (bytes[cb] - bytes[ca]) * fx).round().clamp(0, 255),
          (bytes[ca + 1] + (bytes[cb + 1] - bytes[ca + 1]) * fx).round().clamp(
            0,
            255,
          ),
          (bytes[ca + 2] + (bytes[cb + 2] - bytes[ca + 2]) * fx).round().clamp(
            0,
            255,
          ),
        );
        canvas.drawRect(Rect.fromLTWH(0, r.toDouble(), 1, 1), paint);
      }
    });
    _skyColumn?.dispose();
    _skyColumn = image;
  }

  /// Bakes the screen sky gradient — a 4×1024 image whose rows are the exact
  /// colour the old `sky_view.frag` screen pass produced at that screen
  /// position, evaluated on the CPU from the frustum and the LUT column.
  ///
  /// The shader's per-pixel `normalize → asin → sqrt` chain and its 4-tap
  /// bilinear are replaced by a piecewise-linear ramp of 1024 exact samples,
  /// drawn stretched once per frame. Near the horizon — where the mapping is
  /// steepest — a sample every ~2px keeps the error below one 8-bit level.
  /// The reference's sub-texel dither is dropped: it existed to hide LUT row
  /// seams, and this ramp is smooth by construction.
  void _bakeSkyGradient(ResolvedSky sky) {
    final bytes = _skyViewBytes;
    if (bytes == null) return;
    const width = 4;
    const rows = 1024;
    const lutWidth = SkyConstants.skyLutWidth;
    const lutHeight = SkyConstants.skyLutHeight;
    const invHalfPi = 2.0 / math.pi;
    const inv141 = 1.0 / 141.0;

    final fr = buildFrustum(sky.cameraYaw);
    final ax = fr.top[0];
    final ay = fr.top[1];
    final dx = fr.bottom[0] - ax;
    final dy = fr.bottom[1] - ay;

    // Horizontal interpolation is constant across all 1024 rows; pre-blend the
    // 141-row column at u once in double precision instead of 4-tap lerping per
    // row (eliminates 6k+ Color allocations per bake).
    final sx = sky.sunAngleY.clamp(0.0, 1.0) * lutWidth - 0.5;
    final x0 = sx.floor();
    final fx = sx - x0;
    final xa = x0.clamp(0, lutWidth - 1);
    final xb = (x0 + 1).clamp(0, lutWidth - 1);
    final colR = Float64List(lutHeight);
    final colG = Float64List(lutHeight);
    final colB = Float64List(lutHeight);
    for (var row = 0; row < lutHeight; row++) {
      final base = row * lutWidth * 4;
      final ca = base + xa * 4;
      final cb = base + xb * 4;
      colR[row] = bytes[ca] + (bytes[cb] - bytes[ca]) * fx;
      colG[row] = bytes[ca + 1] + (bytes[cb + 1] - bytes[ca + 1]) * fx;
      colB[row] = bytes[ca + 2] + (bytes[cb + 2] - bytes[ca + 2]) * fx;
    }

    final rgb = Uint8List(rows * 3);
    final paint = Paint();
    final image = _rasterize(width, rows, (canvas) {
      for (var r = 0; r < rows; r++) {
        final t = (r + 0.5) / rows;
        final x = ax + dx * t;
        final y = ay + dy * t;
        final len = math.sqrt(x * x + y * y);
        final theta = math.asin((y / len).clamp(-1.0, 1.0));
        final v = 0.5 + 0.5 * theta.sign * math.sqrt(theta.abs() * invHalfPi);
        final lutV = ((v * 256.0 - 115.0) * inv141).clamp(0.0, 1.0);

        final sy = lutV * lutHeight - 0.5;
        final y0 = sy.floor();
        final fy = sy - y0;
        final ya = y0.clamp(0, lutHeight - 1);
        final yb = (y0 + 1).clamp(0, lutHeight - 1);
        final red = (colR[ya] + (colR[yb] - colR[ya]) * fy).round().clamp(
          0,
          255,
        );
        final green = (colG[ya] + (colG[yb] - colG[ya]) * fy).round().clamp(
          0,
          255,
        );
        final blue = (colB[ya] + (colB[yb] - colB[ya]) * fy).round().clamp(
          0,
          255,
        );
        paint.color = Color.fromARGB(255, red, green, blue);
        canvas.drawRect(
          Rect.fromLTWH(0, r.toDouble(), width.toDouble(), 1),
          paint,
        );
        rgb[r * 3] = red;
        rgb[r * 3 + 1] = green;
        rgb[r * 3 + 2] = blue;
      }
    });
    _skyGradient?.dispose();
    _skyGradient = image;
    _gradientRows = rgb;
  }

  /// The baked sky's colour at LUT coordinate ([u], [v]), bilinear — the same
  /// manual filtering the shaders' `sampleLut` does (Flutter binds samplers
  /// NEAREST), and in the same texel-centre convention: `uv · size − 0.5`,
  /// so the first tap lands on a texel's centre and out-of-range indices
  /// clamp to the edge texel. `null` before the first readback completes.
  ///
  /// Lives here because [sky_view.frag]'s u axis *is* the keyframe's
  /// `sunAngleY`, so a probe's u is known on the CPU; probes whose picker is
  /// pixel-independent (the cloud shader's base and haze colours) are then
  /// baked once per keyframe rather than fetched on every cloud pixel.
  Color? skyAt(double u, double v) {
    final bytes = _skyViewBytes;
    if (bytes == null) return null;
    const width = SkyConstants.skyLutWidth;
    const height = SkyConstants.skyLutHeight;
    Color texel(int px, int py) {
      final o = (py * width + px) * 4;
      return Color.fromARGB(255, bytes[o], bytes[o + 1], bytes[o + 2]);
    }

    final sx = u.clamp(0.0, 1.0) * width - 0.5;
    final x0 = sx.floor();
    final fx = sx - x0;
    final sy = v.clamp(0.0, 1.0) * height - 0.5;
    final y0 = sy.floor();
    final fy = sy - y0;
    int px(int i) => i.clamp(0, width - 1);
    int py(int j) => j.clamp(0, height - 1);

    final c00 = texel(px(x0), py(y0));
    final c10 = texel(px(x0 + 1), py(y0));
    final c01 = texel(px(x0), py(y0 + 1));
    final c11 = texel(px(x0 + 1), py(y0 + 1));
    return Color.lerp(Color.lerp(c00, c10, fx), Color.lerp(c01, c11, fx), fy)!;
  }

  ui.Image _bakeTransmittance(ResolvedSky sky) {
    final shader = _transmittanceShader;
    var i = 0;
    void set(double v) => shader.setFloatAt(i++, v);

    set(SkyConstants.transmittanceWidth.toDouble());
    set(SkyConstants.transmittanceHeight.toDouble());
    set(SkyConstants.rayleighScatter.$1);
    set(SkyConstants.rayleighScatter.$2);
    set(SkyConstants.rayleighScatter.$3);
    set(SkyConstants.ozoneAbsorb.$1);
    set(SkyConstants.ozoneAbsorb.$2);
    set(SkyConstants.ozoneAbsorb.$3);
    set(sky.rayleighHeight);
    set(sky.mieScatter);
    set(sky.mieAbsorb);
    set(sky.mieHeight);
    set(SkyConstants.ozoneCentre);
    set(sky.ozoneThickness);
    set(SkyConstants.planetRadius);
    set(SkyConstants.atmosphereRadius);

    return _rasterise(
      shader,
      SkyConstants.transmittanceWidth,
      SkyConstants.transmittanceHeight,
    );
  }

  ui.Image _bakeSkyView(ResolvedSky sky, ui.Image transmittance) {
    final shader = _skyLutShader;
    var i = 0;
    void set(double v) => shader.setFloatAt(i++, v);

    set(SkyConstants.skyLutWidth.toDouble());
    set(SkyConstants.skyLutHeight.toDouble());
    set(SkyConstants.rayleighScatter.$1);
    set(SkyConstants.rayleighScatter.$2);
    set(SkyConstants.rayleighScatter.$3);
    set(SkyConstants.ozoneAbsorb.$1);
    set(SkyConstants.ozoneAbsorb.$2);
    set(SkyConstants.ozoneAbsorb.$3);
    set(sky.sunIntensity);
    set(sky.sunIntensity);
    set(sky.sunIntensity);
    set(sky.postColor.$1);
    set(sky.postColor.$2);
    set(sky.postColor.$3);
    set(sky.postColor.$4);
    set(sky.postColor.$5);
    set(sky.rayleighHeight);
    set(sky.mieScatter);
    set(sky.mieAbsorb);
    set(sky.mieHeight);
    set(sky.mieAsymmetry);
    set(SkyConstants.ozoneCentre);
    set(sky.ozoneThickness);
    set(SkyConstants.planetRadius);
    set(SkyConstants.atmosphereRadius);
    set(SkyConstants.eyeAltitude);
    set(SkyConstants.transmittanceWidth.toDouble());
    set(SkyConstants.transmittanceHeight.toDouble());
    shader.setImageSampler(0, transmittance);

    return _rasterise(
      shader,
      SkyConstants.skyLutWidth,
      SkyConstants.skyLutHeight,
    );
  }

  static ui.Image _rasterise(ui.FragmentShader shader, int width, int height) =>
      _rasterize(
        width,
        height,
        (canvas) => canvas.drawRect(
          Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
          Paint()..shader = shader,
        ),
      );

  /// Rasterises [draw] into a small GPU-resident image. Synchronous — no CPU
  /// round trip, which is what makes an in-frame bake affordable.
  static ui.Image _rasterize(
    int width,
    int height,
    void Function(ui.Canvas) draw,
  ) {
    final recorder = ui.PictureRecorder();
    draw(ui.Canvas(recorder));
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    return image;
  }

  /// Releases the baked images. The shaders are owned by the caller.
  void dispose() {
    _transmittance?.dispose();
    _skyView?.dispose();
    _skyGradient?.dispose();
    _skyColumn?.dispose();
    _transmittance = null;
    _skyView = null;
    _skyGradient = null;
    _skyColumn = null;
    _skyViewBytes = null;
    _gradientRows = null;
    _haze = null;
    // The bytes are gone, so a value derived from them is stale too.
    _readbackGeneration++;
    _baked = null;
  }
}

/// A sheet of fog or blowing sand as the painter drew it over the sky: which
/// of the two, how dense, and the colour its shader was handed.
typedef SkyHazeSheet = ({
  bool sand,
  double density,
  ({double r, double g, double b}) color,
});

/// The mean colour of the sky between two heights of the screen, with [haze]
/// laid over it.
///
/// [rows] is the screen gradient, three bytes (R, G, B) a row, top row first;
/// [from] and [to] are fractions of its height. The sheet is composited row
/// by row the way the GPU blends it — on the encoded values — and the rows
/// are then averaged in linear light, so the result's relative luminance is
/// the band's mean luminance, which is the number the ink is decided by.
Color skyBandAmbient(
  Uint8List rows, {
  required double from,
  required double to,
  SkyHazeSheet? haze,
}) {
  final count = rows.length ~/ 3;
  final first = (from * count).floor().clamp(0, count - 1);
  final last = (to * count).ceil().clamp(first + 1, count);

  // The colour the sheet draws, as bytes. Fog draws the one it was handed;
  // dust reshades it.
  var hazeR = 0.0, hazeG = 0.0, hazeB = 0.0;
  if (haze != null) {
    final (gainR, gainG, gainB) = haze.sand ? _sandGain : (1.0, 1.0, 1.0);
    hazeR = (haze.color.r * gainR).clamp(0.0, 1.0) * 255.0;
    hazeG = (haze.color.g * gainG).clamp(0.0, 1.0) * 255.0;
    hazeB = (haze.color.b * gainB).clamp(0.0, 1.0) * 255.0;
  }

  var r = 0.0, g = 0.0, b = 0.0;
  for (var row = first; row < last; row++) {
    final o = row * 3;
    var red = rows[o];
    var green = rows[o + 1];
    var blue = rows[o + 2];
    if (haze != null) {
      final y = (row + 0.5) / count;
      final a = haze.sand
          ? sandCoverage(y, haze.density)
          : fogCoverage(y, haze.density);
      red = (red + (hazeR - red) * a).round();
      green = (green + (hazeG - green) * a).round();
      blue = (blue + (hazeB - blue) * a).round();
    }
    r += _srgbToLinear[red];
    g += _srgbToLinear[green];
    b += _srgbToLinear[blue];
  }
  final n = last - first;
  return Color.fromARGB(
    255,
    _linearToSrgb(r / n),
    _linearToSrgb(g / n),
    _linearToSrgb(b / n),
  );
}

/// How opaque `fog.frag` is at height [y] of the screen (0 top … 1 bottom),
/// averaged over its noise.
///
/// The shader's own arithmetic with each sheet's noise mask replaced by the
/// mask's mean: the veil that thickens toward the ground, plus five banks
/// that each reach a little lower than the one behind. It follows the shader
/// to within 0.01 where the fog is thin and runs up to 0.04 over it where the
/// fog is thickest, because the shader clamps each pixel and this clamps the
/// mean. `sky_lut_cache_test.dart` holds both models to the shaders.
double fogCoverage(double y, double density) {
  final veil = 0.1 + 0.22 * _smoothstep(0.25, 1.0, y);
  var banks = 0.0;
  for (var k = 0; k < 5; k++) {
    final depth = k * 0.25;
    banks +=
        _smoothstep(_mix(0.05, 0.38, depth), _mix(0.7, 1.0, depth), y) *
        _mix(0.24, 0.42, depth);
  }
  return ((veil + _fogSheetMean * banks) * density.clamp(0.0, 1.0)).clamp(
    0.0,
    0.96,
  );
}

/// How opaque `sand.frag` is at height [y] of the screen, averaged over its
/// noise: the shader's arithmetic at the warped noise's mean.
double sandCoverage(double y, double density) =>
    ((0.5 + 0.4 * _smoothstep(0.2, 0.85, _sandNoiseMean + 0.25 * y)) *
            density.clamp(0.0, 1.0))
        .clamp(0.0, 0.96);

/// Mean of one fog sheet's mask, `smoothstep(0.34, 0.66, fbm)`.
const double _fogSheetMean = 0.42;

/// Mean of the dust's warped noise, `f` in `sand.frag`.
const double _sandNoiseMean = 0.47;

/// What `sand.frag` makes of the colour it is handed, averaged over the
/// sheet, as (R, G, B) factors: it darkens the colour in the folds, lightens
/// it on the crests and reddens the folds, which comes to this on the whole.
const (double, double, double) _sandGain = (0.96, 0.91, 0.85);

double _mix(double a, double b, double t) => a + (b - a) * t;

/// GLSL's `smoothstep`.
double _smoothstep(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}

/// sRGB bytes as linear light, by the transfer [Color.computeLuminance] uses.
final Float64List _srgbToLinear = Float64List.fromList([
  for (var i = 0; i < 256; i++)
    i / 255.0 <= 0.03928
        ? i / 255.0 / 12.92
        : math.pow((i / 255.0 + 0.055) / 1.055, 2.4).toDouble(),
]);

int _linearToSrgb(double linear) {
  final encoded = linear <= 0.0030399
      ? linear * 12.92
      : 1.055 * math.pow(linear, 1 / 2.4) - 0.055;
  return (encoded * 255.0).round().clamp(0, 255);
}

/// The view frustum's top and bottom rays, as the engine builds them.
///
/// Two properties here are load-bearing for the look and are kept deliberately:
///
///   • A fixed 20° vertical field of view. The visible sky is a narrow ~19°
///     band, not a dome — widening it is the quickest way to change the look.
///     There is nothing to aspect-correct: the sky has no azimuthal variation,
///     so only the vertical extent means anything.
///   • The camera's 0.017 height offset is baked into the corners and the
///     shader normalises them from the world origin rather than the camera, so
///     that offset acts as a permanent upward pitch bias of about 9.7°.
typedef Frustum = ({List<double> top, List<double> bottom});

/// Builds the frustum for a keyframe's `cameraYaw` (degrees).
Frustum buildFrustum(double cameraYawDeg) {
  const nearZ = 0.1;
  const eyeY = 0.017;
  const fovDeg = 20.0;

  final fTan = nearZ * math.tan((fovDeg / 2.0) * math.pi / 180.0);
  final p = cameraYawDeg * math.pi / 180.0;
  final cp = math.cos(p);
  final sp = math.sin(p);

  return (
    top: [nearZ * cp - fTan * sp, eyeY + nearZ * sp + fTan * cp, 0.0],
    bottom: [nearZ * cp + fTan * sp, eyeY + nearZ * sp - fTan * cp, 0.0],
  );
}
