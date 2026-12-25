import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dpip/shared/fragment_shader_floats.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Compile-and-paint check for every layer shader in `shaders/`.
///
/// `ui.FragmentProgram.fromAsset` is the only true syntax check for these
/// files — `flutter analyze` never looks at them — so each one is loaded and
/// painted with a full set of uniforms mirroring its slot contract (see
/// `shaders/README.md`). A shader that fails to compile, or whose declared
/// uniform count no longer matches the painter's, fails here.
///
/// Layers that take the sky LUT as a sampler are fed a stand-in image, so
/// this also pins the sampler bindings.
void main() {
  late ui.Image lut;

  setUpAll(() {
    lut = _solidImage(const Color(0xFF6E9BD1), 16, 16);
  });

  final cases = <({String asset, List<double> floats, int samplers})>[
    (
      asset: 'shaders/sky/transmittance.frag',
      floats: [
        64, 64, // uResolution
        5.802, 13.558, 33.1, // uRayleighScatter
        0.650, 1.881, 0.085, // uOzoneAbsorb
        0.008, // uRayleighHeight
        3.996, 4.400, 0.0012, // uMie{Scatter,Absorb,Height}
        0.025, 0.015, // uOzone{Centre,Thickness}
        6.360, 6.460, // radii
      ],
      samplers: 0,
    ),
    (
      asset: 'shaders/sky/sky_lut.frag',
      floats: [
        256, 141, // uResolution
        5.802e-6, 1.3558e-5, 3.31e-5, // uRayleighScatter (1/m)
        6.5e-7, 1.881e-6, 8.5e-8, // uOzoneAbsorb (1/m)
        12, 12, 12, // uSunRadiance
        1, 0, 0, 0, 1, // uPostA..E
        3000, // uRayleighHeight (m)
        5e-6, 0, 3000, 0.05, // uMie{Scatter,Absorb,Height,Asymmetry}
        25000, 8000, // uOzone{Centre,Thickness} (m)
        6360000, 6460000, // radii (m)
        739.98, // uEyeAltitude
        256, 256, // uTransSize
      ],
      samplers: 1,
    ),
    (
      asset: 'shaders/sky/sky_view.frag',
      floats: [
        200, 300, // uResolution
        0.0985, 0.0416, 0.0, // uFrustumA
        0.1010, 0.0064, 0.0, // uFrustumC
        0.5, // uSunAngleY
        7.0, // uTime
        16, 16, // uLutSize
      ],
      samplers: 1,
    ),
    (
      asset: 'shaders/cloud/clouds.frag',
      floats: [
        256, 288, // iSpriteSize
        0.3, 0.7, 0.45, // iLightDir0 (sun)
        0.0, -1.0, 0.2, // iLightDir1 (ground bounce)
        0.0, 1.0, 0.1, // iLightDir2 (ambient)
        1.5, 0.5, 1.5, // iIntensity (sun, ground, ambient)
        0.8, // iBaseGain
        0.6, // iWarmth
        1.0, // iOpacity
        0.8, // iSunReach
        0.05, 0.23, // iEdge
        1.0, 0.35, 0.85, // progress, smooth, cloudDepth
        0.0, 0.0, // fog, inner
        3.0, 1.0, // iErosion (phase, strength)
        1 / 288, // iSeam
        0.44, 0.50, 0.56, // iBaseSky — CPU-baked base probe
        0.46, 0.52, 0.58, // iHazeSky — CPU-baked haze probe
        0.40, 0.45, 0.50, // iSunLit
        0.30, 0.32, 0.34, // iGroundLit
        0.35, 0.38, 0.42, // iAmbientLit
        0.50, 0.55, 0.60, // iBackSky
      ],
      samplers: 1,
    ),
    (
      asset: 'shaders/weather/sun_flare.frag',
      floats: [
        200, 300, // iResolution
        0.7, 0.35, // iSunPos
        1.0, 0.80, 0.45, // iRayColor
        7.0, // iTime
        0.9, // iOpacity
        1.0, // iDiscAlpha
        0.6, // iRayAlpha
        0.13, // iAnnulusAlpha
        1.03, // iGhostAlpha
        -0.5, // iGhostOffset
        3.0, // iSeed
        0.8, // iGlowAlpha
      ],
      samplers: 3,
    ),
    (
      asset: 'shaders/weather/galaxy.frag',
      floats: [
        200, 300, // iResolution
        0.38, 0.64, 0.16, // iRotation (alpha/theta/phi, in turns)
        0.27, // iFov
        20.0, // iStaticTime
        0.9, // iOpacity
        1.0, // iAlpha
      ],
      samplers: 1,
    ),
    (
      asset: 'shaders/weather/night.frag',
      floats: [
        200, 300, // iResolution
        7.0, // iTime
        1.0, // iAlpha
        0.1, // iCloudCover
      ],
      samplers: 1,
    ),
    (
      asset: 'shaders/weather/night_field.frag',
      floats: [
        512, 512, // iResolution
      ],
      samplers: 0,
    ),
    (
      asset: 'shaders/weather/lightning.frag',
      floats: [
        200, 300, // iResolution
        0.70, 0.80, 1.00, // iTopCol
        0.25, 0.32, 0.55, // iBottomCol
        1.0, 1.0, 1.0, // iBoltCol
        0.2, // iTime
        0.8, // iFlash
        1.0, // iBoltAlpha
        3.0, // iSeed
        0.16, // iExpandPath
        0.16, // iBranchShow
        0.50, // iBranchFade
        0.42, // iSubFade
      ],
      samplers: 0,
    ),
    (
      asset: 'shaders/weather/rainbow.frag',
      floats: [
        200, 300, // iResolution
        0.3, -0.45, 0.84, // iAxis (the antisolar point)
        0.8, // iOpacity
        0.40, // iBrightness0
        0.11, // iBrightness1
        1.22, // iFov
        0.42, 0.74, // iFade
      ],
      samplers: 0,
    ),
    (
      asset: 'shaders/weather/rain_on_glass.frag',
      floats: [
        200, 160, // uSize (engine-set at runtime)
        1080, 1080, // uResolution — the reference's fixed frame
        3.0, // uTime
        1.0, 1.0, 2.0, // static size / amount / speed  (the rain set, 5..10)
        1.4, 1.0, 1.3, // running size / amount / speed
        0.6, // uAlpha
      ],
      // uTex, the filtered content. The engine binds it for an image filter;
      // painted directly, as here, it needs an image like any other sampler.
      samplers: 1,
    ),
    (
      asset: 'shaders/weather/card_film.frag',
      floats: [
        200, 17.5, // iSize — the band along the edge
        16.0, // iEdge
        16.0, // iCorner
        1 / 3, // iPixel
        3.0, // iTime
        0.85, // iWet
        3.7, // iSeed
        0.36, 0.42, 0.49, // iAmbient — a rainy sky sample
        1.0, // iSpecular
        1.0, // iAlpha
        14.0, // iHour
        100, 0.1, 60, 0.4, // iImpact0 — two hits, as x and age
        140, 0.9, 0, -1, // iImpact1 — one hit and an empty slot
        0, -1, 0, -1, // iImpact2
        0, -1, 0, -1, // iImpact3
      ],
      samplers: 0,
    ),
    (
      asset: 'shaders/weather/fog.frag',
      floats: [
        200, 300, // iResolution
        7.0, // iTime
        0.85, // iDensity
        0.1, // iWind
        0.0, // iFlash
        0.80, 0.83, 0.86, // iColor
      ],
      samplers: 0,
    ),
    (
      asset: 'shaders/weather/sand.frag',
      floats: [
        200, 300, // iResolution
        7.0, // iTime
        0.9, // iDensity
        0.55, // iWind
        0.78, 0.66, 0.44, // iColor
      ],
      samplers: 0,
    ),
  ];

  for (final c in cases) {
    test('${c.asset} compiles and paints', () async {
      final program = await ui.FragmentProgram.fromAsset(c.asset);
      final shader = program.fragmentShader();
      for (var i = 0; i < c.floats.length; i++) {
        shader.setFloatAt(i, c.floats[i]);
      }
      for (var i = 0; i < c.samplers; i++) {
        shader.setImageSampler(i, lut);
      }

      final recorder = ui.PictureRecorder();
      ui.Canvas(
        recorder,
      ).drawRect(const Rect.fromLTWH(0, 0, 200, 300), Paint()..shader = shader);
      final image = recorder.endRecording().toImageSync(200, 300);
      expect(image.width, 200);

      // A layer that renders nothing at all usually means a uniform slot
      // shifted; require at least one non-transparent pixel.
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final px = bytes!.buffer.asUint8List();
      var opaque = 0;
      for (var i = 3; i < px.length; i += 4) {
        if (px[i] > 0) opaque++;
      }
      expect(opaque, greaterThan(0), reason: '${c.asset} painted nothing');
    });
  }

  test('lightning is clear once the bolt has faded', () async {
    // The painter stops drawing the layer at that point, so anything the
    // shader still showed there would be cut off.
    final program = await ui.FragmentProgram.fromAsset(
      'shaders/weather/lightning.frag',
    );
    final shader = program.fragmentShader();
    Future<int> litAt(double age) async {
      final floats = <double>[
        200, 300, // iResolution
        0.70, 0.80, 1.00, // iTopCol
        0.25, 0.32, 0.55, // iBottomCol
        1.0, 1.0, 1.0, // iBoltCol
        age, // iTime
        1.0, // iFlash
        1.0, // iBoltAlpha
        3.0, // iSeed
        10 / 60, 10 / 60, 30 / 60, 25 / 60, // grow, hold, fade, sub-branch fade
      ];
      for (var i = 0; i < floats.length; i++) {
        shader.setFloatAt(i, floats[i]);
      }
      final recorder = ui.PictureRecorder();
      ui.Canvas(
        recorder,
      ).drawRect(const Rect.fromLTWH(0, 0, 200, 300), Paint()..shader = shader);
      final image = recorder.endRecording().toImageSync(200, 300);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      return bytes!.buffer.asUint8List().where((v) => v > 0).length;
    }

    expect(await litAt(0.7), greaterThan(0));
    expect(await litAt(50 / 60 + 1e-4), 0);
  });

  test('night_field bakes a star in every layer', () async {
    // Each of the four RGBA channels carries its own star layer; a layer that
    // is uniformly dark means its grid formula broke (e.g. a hash or scale
    // regression) and the night sky would silently lose that tier.
    const size = 256;
    final program = await ui.FragmentProgram.fromAsset(
      'shaders/weather/night_field.frag',
    );
    final shader = program.fragmentShader();
    shader.setFloatAt(0, size.toDouble());
    shader.setFloatAt(1, size.toDouble());
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
      Paint()..shader = shader,
    );
    final image = recorder.endRecording().toImageSync(size, size);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final px = bytes!.buffer.asUint8List();

    final bright = [0, 0, 0, 0];
    for (var i = 0; i < px.length; i += 4) {
      for (var c = 0; c < 4; c++) {
        // A star core reaches ~2.0·smoothstep → clamps to 255; count pixels
        // that are clearly lit, not just noise.
        if (px[i + c] > 90) bright[c]++;
      }
    }
    expect(bright[0], greaterThan(0), reason: 'bright-pass core layer dark');
    expect(bright[1], greaterThan(0), reason: 'bright-pass glow layer dark');
    expect(bright[2], greaterThan(0), reason: 'medium-pass layer dark');
    expect(bright[3], greaterThan(0), reason: 'faint-pass layer dark');
  });

  test('card_film hugs the rounded corner arc instead of floating above it', () async {
    // Previously `card_film.frag` measured `h = iEdge - p.y` on a flat line
    // while tapering over `smoothstep(0, iCorner, x)`, leaving a flat-bottomed
    // wedge of standing water hovering in mid-air above the curved corner.
    const width = 200;
    const height = 24;
    const edge = 16.0;
    const corner = 24.0;
    final program = await ui.FragmentProgram.fromAsset(
      'shaders/weather/card_film.frag',
    );
    final shader = program.fragmentShader();
    final floats = <double>[
      width.toDouble(), height.toDouble(), // iSize
      edge, // iEdge
      corner, // iCorner
      1.0, // iPixel
      3.0, // iTime
      1.0, // iWet — full standing film
      3.7, // iSeed
      0.36, 0.42, 0.49, // iAmbient
      1.0, // iSpecular
      1.0, // iAlpha
      14.0, // iHour
      corner, 0.05, width - corner, 0.05, // iImpact0 — hits right at corners
      0, -1, 0, -1, // iImpact1
      0, -1, 0, -1, // iImpact2
      0, -1, 0, -1, // iImpact3
    ];
    for (var i = 0; i < floats.length; i++) {
      shader.setFloatAt(i, floats[i]);
    }

    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..shader = shader,
    );
    final image = recorder.endRecording().toImageSync(width, height);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    final px = bytes!.buffer.asUint8List();

    int alphaAt(int x, int y) => px[(y * width + x) * 4 + 3];

    // 1. Nothing is painted past the corner shoulder (`0.65 * corner`) on
    // either side, where the rounded edge drops away steeply.
    final clearMargin = (corner * 0.65).floor();
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < clearMargin; x++) {
        expect(alphaAt(x, y), 0, reason: 'floating water at left ($x, $y)');
        final rx = width - 1 - x;
        expect(alphaAt(rx, y), 0, reason: 'floating water at right ($rx, $y)');
      }
    }

    // 2. Every column that paints water stays anchored to the card's actual
    // rounded outline (no air gap between the film's bottom and the curve),
    // and at least one curved-shoulder column paints onto the arc below `edge`.
    var paintedShoulder = 0;
    for (var x = 0; x < width; x++) {
      var hasInk = false;
      for (var y = 0; y < height; y++) {
        if (alphaAt(x, y) > 0) {
          hasInk = true;
          break;
        }
      }
      if (!hasInk) continue;

      final fx = x + 0.5;
      final dx = math.max(0.0, math.max(corner - fx, fx - (width - corner)));
      final drop = corner - math.sqrt(math.max(0.0, corner * corner - dx * dx));
      final outlineY = edge + drop;
      final contactAlpha = math.max(
        alphaAt(x, outlineY.floor()),
        alphaAt(x, outlineY.ceil().clamp(0, height - 1)),
      );
      expect(
        contactAlpha,
        greaterThan(0),
        reason: 'water at x=$x floats above outline y=$outlineY',
      );
      if (dx > 2.0 && drop > 0.5) paintedShoulder++;
    }
    expect(
      paintedShoulder,
      greaterThan(0),
      reason: 'expected film to hug the gentle upper shoulder of the corner',
    );
  });
}

ui.Image _solidImage(Color color, int width, int height) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = color,
  );
  return recorder.endRecording().toImageSync(width, height);
}
