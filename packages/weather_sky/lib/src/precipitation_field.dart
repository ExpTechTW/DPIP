import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// A CPU particle field for rain and snow, drawn with `Canvas.drawAtlas`.
///
/// The reference does not draw its rain with a procedural shader. It runs a GPU compute
/// particle system and draws each drop as an **instanced textured quad** using
/// a motion-blurred streak sprite — which is why a fragment-shader curtain
/// never looks right no matter how it is tuned. Flutter has no compute stage,
/// but `drawAtlas` submits thousands of transformed sprites in a single call,
/// so the same design ports directly with the simulation moved to Dart.
///
/// The behaviour below is a translation of the reference's own shaders, not an
/// invention — see `particle_rain_line_emitter.comp` and `particle_rain.comp`:
///
/// * Particles spawn on a **line** across the top, at a uniformly random point.
/// * Depth comes from `rand³` (cubic ease-in) — strongly biased toward zero so
///   most drops stay distant while a steady stream of near streaks stays visible.
/// * Motion is **purely linear and perfectly vertical**: no gravity, no
///   acceleration and — for rain — no wind at all. Speed scales by
///   `mix(0.12, 1, depth)`, so near drops fall about eight times faster.
/// * Drops recycle cleanly when they either pass below the viewport bottom or
///   reach their lifetime (`3.0 s`), re-rolling a fresh depth at the top with
///   sub-frame overshoot preserved. Re-rolling depth keeps the steady-state field
///   calmly weighted toward distant mist while preventing fast near drops from
///   spending ~85% of their life dead off-screen (which left sparse rain waving
///   between empty pockets and brief bursts).
/// * Initial pre-warm samples the exact stationary `(depth, age, y)` equilibrium
///   of the recycling process, and viewport resizes (e.g. expanding the home
///   sheet from rest to full) rescale live coordinates proportionally so rain
///   never clumps into an opening wave followed by a drought.
/// * Intensity is expressed almost entirely through **particle count**, not
///   speed: the reference's presets run 576 / 1024 / 1472 / 1792 particles for light /
///   moderate / heavy / storm while `speed` moves only -4.5 → -5.2 (±7%).
/// * Drops composite **additively** at very low alpha — peak per-drop alpha is
///   0.24 and a typical far drop is 0.046. The reference's rain is a faint veil, not an
///   opaque curtain, and drawing it over-strong is the single thing that makes
///   a port look most unlike it.
/// * Opacity scales by `mix(0.3, 2, depth)`, so near drops are ~7x stronger,
///   and each particle fades over its life as `1 - progress²`.
/// * Width scales by `(3 - 2·depth)` — far drops are relatively wider, which
///   keeps them visible at a couple of pixels tall. `drawAtlas` cannot scale
///   non-uniformly, so the atlas carries four width variants (widest first,
///   baked by `tool/gen/particle_sprites.py`) and depth indexes them directly.
class PrecipitationField {
  /// High-tier rain pool, one rung under the authored storm count of 1792.
  ///
  /// 1472 is the reference's 大雨 preset. The phone still draws a downpour;
  /// it just does not allocate the storm's full set on every frame.
  static const int highRainCapacity = 1472;

  /// Low-tier rain pool — the reference's 大雨 count was already the cap here.
  static const int lowRainCapacity = 1024;

  /// High-tier snow pool, scaled by the same ratio as [highRainCapacity]
  /// against the old 1792-drop storm (900 × 1472 / 1792).
  static const int highSnowCapacity = 739;

  /// Low-tier snow pool. Unchanged: it was already the reduced budget.
  static const int lowSnowCapacity = 640;

  /// Sprite atlas: [variants] cells side by side.
  final ui.Image atlas;

  /// Number of cells packed across the atlas, indexed by depth: four widths
  /// for rain, three depths of focus for snow.
  final int variants;

  /// Cell size within the atlas, in texels.
  final Size cell;

  /// Maximum particles this field can draw.
  final int capacity;

  /// Whether particles tumble as they fall (snow) or stay upright (rain).
  final bool tumble;

  /// Extra size per atlas variant, or null for none. Snow uses it: the
  /// variants are three depths of focus, and a flake close enough to be out
  /// of focus is also close enough to be large.
  final List<double>? variantScale;

  final _Particle _p;
  final math.Random _random;

  PrecipitationField({
    required this.atlas,
    required this.capacity,
    this.variants = 1,
    required this.cell,
    this.tumble = false,
    this.variantScale,
    int seed = 1,
  }) : assert(variantScale == null || variantScale.length == variants),
       _p = _Particle(capacity),
       _random = math.Random(seed);

  /// Edge of one cell of [buildSnowAtlas], in texels.
  static const double snowCell = 48;

  /// The three flakes of [buildSnowAtlas], far to near.
  static const int snowVariants = 3;

  /// How much larger each of them is drawn. See [variantScale].
  static const List<double> snowVariantScale = [1.0, 1.4, 2.3];

  /// Builds the snow atlas from the shipped [flake]: the same flake at three
  /// depths of focus, far to near.
  ///
  /// Snow reads as depth through focus more than through size. A field of
  /// equally crisp dots is confetti on a pane; what a camera in snowfall
  /// records is a few large soft discs drifting past the lens, some smaller
  /// blurred ones behind them, and the fine sharp ones far off. Depth already
  /// picks an atlas cell, so the three are simply three cells: the flake as
  /// shipped, the flake blurred, and the flake blurred wide and faint.
  ///
  /// Each blurred flake is drawn smaller inside its cell so the blur has room
  /// to reach zero before the cell's edge; [snowVariantScale] gives the size
  /// back and then some. Does not take ownership of [flake].
  static ui.Image buildSnowAtlas(ui.Image flake) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final source = Rect.fromLTWH(
      0,
      0,
      flake.width.toDouble(),
      flake.height.toDouble(),
    );
    void cell(int index, double extent, double blur, double alpha) {
      final bounds = Rect.fromLTWH(index * snowCell, 0, snowCell, snowCell);
      final paint = Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, alpha);
      if (blur > 0) {
        paint.imageFilter = ui.ImageFilter.blur(
          sigmaX: blur,
          sigmaY: blur,
          tileMode: TileMode.decal,
        );
      }
      canvas
        ..save()
        ..clipRect(bounds)
        ..drawImageRect(
          flake,
          source,
          Rect.fromCenter(center: bounds.center, width: extent, height: extent),
          paint,
        )
        ..restore();
    }

    cell(0, snowCell, 0, 1);
    cell(1, snowCell * 0.80, 2.2, 0.85);
    cell(2, snowCell * 0.66, 4.0, 0.5);

    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      (snowCell * snowVariants).toInt(),
      snowCell.toInt(),
    );
    picture.dispose();
    return image;
  }

  bool _seeded = false;
  double _lastWidth = 0;
  double _lastHeight = 0;

  /// Slowly moving centre for the gust clustering.
  double _gustPhase = 0;

  /// Advances the simulation by [dt] seconds and returns the draw payload.
  ///
  /// [intensity] 0..1 scales how many particles are live; [fallSpeed] is in
  /// widget heights per second at full depth; [wind] tilts the fall (rain
  /// passes zero — the reference's rain is perfectly vertical).
  ({Float32List transforms, Float32List rects, Int32List colors, int count})
  step({
    required Size size,
    required double dt,
    required double intensity,
    required double fallSpeed,
    required double wind,
    required double opacity,
    required Color tint,
    required double sizeMin,
    required double sizeMax,
    required double life,
  }) {
    final live = (capacity * intensity.clamp(0.0, 1.0)).round();
    if (live <= 0 || size.width <= 0 || size.height <= 0) {
      return (
        transforms: Float32List.sublistView(_p.transforms, 0, 0),
        rects: Float32List.sublistView(_p.rects, 0, 0),
        colors: Int32List.sublistView(_p.colors, 0, 0),
        count: 0,
      );
    }

    // Drift the gust centre so the clustering moves across the sky.
    _gustPhase = (_gustPhase + dt * 0.06) % 1.0;

    final windX = wind * 0.6;
    if (!_seeded) {
      _seedStationary(
        size: size,
        fallSpeed: fallSpeed,
        windX: windX,
        sizeMin: sizeMin,
        sizeMax: sizeMax,
        life: life,
      );
      _lastWidth = size.width;
      _lastHeight = size.height;
      _seeded = true;
    } else if (size.width != _lastWidth || size.height != _lastHeight) {
      // Keep the field smoothly filling the viewport when the home sheet
      // expands from rest to full or the window resizes — otherwise drops
      // seeded at the collapsed height clump in the top half and fall as a
      // single wave with an empty gap beneath them.
      final sx = size.width / _lastWidth;
      final sy = size.height / _lastHeight;
      for (var i = 0; i < capacity; i++) {
        _p.x[i] *= sx;
        _p.y[i] *= sy;
      }
      _lastWidth = size.width;
      _lastHeight = size.height;
    }

    // Tilt the streak into the wind; the sprite's long axis follows the fall.
    final tilt = math.atan(windX);
    final cosT = math.cos(tilt);
    final sinT = math.sin(tilt);

    // Loop-invariant pieces of the per-particle math, hoisted out of the loop —
    // with up to 1472 particles a frame the redundant multiplies and the
    // `num`-typed `clamp` (which boxes `double`) add up. Each value below is
    // computed once and reads identically at every index.
    final baseFall = fallSpeed * size.height * dt;
    final heightRatio = size.height / cell.height;
    final cellH = cell.height;
    final ax = cell.width * 0.5;
    final ay = cellH * 0.5;
    // `tint` never varies per particle — only alpha does — so pack its RGB
    // once and OR in the 8-bit alpha instead of building a `Color` per drop.
    final rgb = tint.toARGB32() & 0x00FFFFFF;
    final baseOpacity = 0.4 * opacity;
    final cosScale = cosT * heightRatio;
    final sinScale = sinT * heightRatio;

    final px = _p.x;
    final py = _p.y;
    final pDepth = _p.depth;
    final pSize = _p.size;
    final pLife = _p.life;
    final pInvLife = _p.invLife;
    final pAge = _p.age;
    final pSpin = _p.spin;
    final pPhase = _p.phase;
    final atlasLeft = _p.atlasLeft;
    final atlasRight = _p.atlasRight;
    final transforms = _p.transforms;
    final rects = _p.rects;
    final colors = _p.colors;

    var n = 0;
    for (var i = 0; i < live; i++) {
      var age = pAge[i] + dt;
      final depth = pDepth[i];
      final speedScale = 0.12 + 0.88 * depth;
      final fall = baseFall * speedScale;
      final nextY = py[i] + fall;
      final nextX = px[i] + fall * windX;

      // Recycle drops as soon as they pass below the viewport OR run out of
      // life, re-rolling a fresh depth at the top with sub-frame overshoot
      // preserved. Leaving exited fast drops dead off-screen for ~2.5 s starved
      // the visible upper sky and caused noticeable droughts between bursts;
      // re-rolling depth keeps the calm distant-heavy mix intact while keeping
      // every active slot on screen.
      final bottomLimit = size.height + 0.5 * pSize[i] * size.height;
      final expired = age >= pLife[i];
      final exited = nextY > bottomLimit;
      if (expired || exited) {
        var remainFrac = 0.0;
        if (expired && dt > 0) {
          final over = (age - pLife[i]) / dt;
          remainFrac = over < 0.0 ? 0.0 : (over > 1.0 ? 1.0 : over);
        } else if (exited && fall > 0) {
          final over = (nextY - bottomLimit) / fall;
          remainFrac = over < 0.0 ? 0.0 : (over > 1.0 ? 1.0 : over);
        }
        _spawn(i, size, sizeMin, sizeMax, life);
        var newAge = remainFrac * dt;
        if (life > 0 && newAge >= life) {
          newAge = newAge % life;
        }
        final newFall =
            fallSpeed * size.height * newAge * (0.12 + 0.88 * pDepth[i]);
        pAge[i] = newAge;
        py[i] += newFall;
        px[i] += newFall * windX;
        age = newAge;
      } else {
        pAge[i] = age;
        py[i] = nextY;
        px[i] = nextX;
      }

      // `alpha = mix(1, 0, progress²)` from `updateRunState`. age/life is always
      // ≥ 0, so the lower clamp bound never fires — the branch below is exactly
      // `clamp(0, 1)` but stays `double` (no `num`-typed return to box).
      final ratio = age * pInvLife[i];
      final progress = ratio < 1.0 ? ratio : 1.0;
      final lifeAlpha = 1.0 - progress * progress;
      // `alphaScale = mix(0.3, 2, depth)` from `particle_rain_frag_shader`.
      final depthAlpha = 0.3 + 1.7 * pDepth[i];
      // Same lower-bound argument: every factor is ≥ 0.
      final rawAlpha = lifeAlpha * depthAlpha * baseOpacity;
      final a = rawAlpha < 1.0 ? rawAlpha : 1.0;
      if (a < 0.004) continue;

      final o = n * 4;
      final double c;
      final double s;
      if (tumble) {
        final scale = pSize[i] * heightRatio;
        final spin = pSpin[i] * (age + pPhase[i]);
        c = math.cos(spin) * scale;
        s = math.sin(spin) * scale;
      } else {
        // cosT/sinT and heightRatio are the same for every drop; only size changes.
        final sz = pSize[i];
        c = cosScale * sz;
        s = sinScale * sz;
      }
      transforms[o] = c;
      transforms[o + 1] = s;
      // Anchor at the cell centre so rotation pivots on the drop.
      transforms[o + 2] = px[i] - (c * ax - s * ay);
      transforms[o + 3] = py[i] - (s * ax + c * ay);

      // The atlas cell this drop samples, chosen at spawn (see [_spawn]). The
      // four floats still have to be written here rather than once per
      // particle: the alpha cull above (`continue`) compacts the draw list,
      // so output slot `n` is not particle `i`, and a rect written at spawn
      // to slot `i` would be read back for the wrong drop.
      rects[o] = atlasLeft[i];
      rects[o + 1] = 0;
      rects[o + 2] = atlasRight[i];
      rects[o + 3] = cellH;

      // Pack the drop's colour in place of `tint.withValues(alpha: a)`: the
      // packed ARGB32 is identical (`withValues` sets alpha verbatim and
      // `toARGB32` rounds it the same way) without allocating a `Color` per
      // particle every frame.
      colors[n] = rgb | ((a * 255.0).round() << 24);
      n++;
    }

    return (
      transforms: Float32List.sublistView(_p.transforms, 0, n * 4),
      rects: Float32List.sublistView(_p.rects, 0, n * 4),
      colors: Int32List.sublistView(_p.colors, 0, n),
      count: n,
    );
  }

  /// Pre-warms every slot from the exact stationary equilibrium of the
  /// exit-recycling process so frame 0 matches steady state — no opening burst
  /// of near drops followed by a half-second drought.
  ///
  /// Uses the unscaled base size (`sizeMin..sizeMax`) for the acceptance test
  /// so two fields differing only in [variantScale] consume identical random
  /// draws.
  void _seedStationary({
    required Size size,
    required double fallSpeed,
    required double windX,
    required double sizeMin,
    required double sizeMax,
    required double life,
  }) {
    double residenceFor(double depth, double baseSize) {
      if (fallSpeed <= 0) return life;
      final transit = (1.025 + baseSize) / (fallSpeed * (0.12 + 0.88 * depth));
      return transit < life ? transit : life;
    }

    final maxResidence = math.max(residenceFor(0.0, sizeMin), 1e-6);

    for (var i = 0; i < capacity; i++) {
      var depth = 0.0;
      var residence = life;
      // Rejection sample depth proportional to on-screen residence time.
      // Mean acceptance is ~74% (< 1.4 draws per particle).
      for (var attempt = 0; attempt < 12; attempt++) {
        final r = _random.nextDouble();
        depth = r * r * r;
        final baseSize = sizeMin + (sizeMax - sizeMin) * depth;
        residence = residenceFor(depth, baseSize);
        if (_random.nextDouble() <= residence / maxResidence) break;
      }
      _spawnWithDepth(i, depth, size, sizeMin, sizeMax, life);
      final age = _random.nextDouble() * residence;
      final travel = fallSpeed * size.height * age * (0.12 + 0.88 * depth);
      _p.age[i] = age;
      _p.y[i] += travel;
      if (!tumble) {
        _p.x[i] += travel * windX;
      }
    }
  }

  void _spawn(int i, Size size, double sizeMin, double sizeMax, double life) {
    final r = _random.nextDouble();
    _spawnWithDepth(i, r * r * r, size, sizeMin, sizeMax, life);
  }

  void _spawnWithDepth(
    int i,
    double depth,
    Size size,
    double sizeMin,
    double sizeMax,
    double life,
  ) {
    _p.depth[i] = depth;
    // Depth picks the width variant. `particle_rain.comp` makes the quad's
    // width `startSize * 0.4 * (3 - 2*depth)` against a length of
    // `startSize * 3.0`, so a *distant* drop is relatively the widest — and
    // the atlas is baked widest-first, so the index is depth itself. Depth is
    // fixed for the drop's life, so the cell edges are resolved here, once,
    // instead of a `round().clamp()` (which boxes through `num`) per drop per
    // frame.
    final v = variants == 1
        ? 0
        : ((depth * (variants - 1)).round()).clamp(0, variants - 1);
    _p.atlasLeft[i] = v * cell.width;
    _p.atlasRight[i] = (v + 1) * cell.width;
    _p.size[i] =
        (sizeMin + (sizeMax - sizeMin) * depth) * (variantScale?[v] ?? 1.0);
    // The reference sets `setLife(3.0f, 3.0f)` — a constant, not a range.
    _p.life[i] = life;
    _p.invLife[i] = 1.0 / life;
    _p.age[i] = 0;
    // `particle_rain_line_emitter.comp` spawns uniformly along a line exactly
    // one screen wide, just above the top edge — no gust clustering. The
    // clustering an earlier version added is visible as drifting bands that
    // The reference never shows. Snow keeps the wide, clustered line: it is the only
    // one with wind, so it does need to enter from off-screen.
    if (tumble) {
      final u = (_random.nextDouble() + _random.nextDouble()) * 0.5;
      final drift = (_gustPhase + _random.nextDouble() * 0.35) % 1.0;
      _p.x[i] = ((u + drift) % 1.0 * 1.6 - 0.3) * size.width;
    } else {
      _p.x[i] = _random.nextDouble() * size.width;
    }
    _p.y[i] = -0.025 * size.height - 0.5 * _p.size[i] * size.height;
    _p.spin[i] = (_random.nextDouble() - 0.5) * 1.6;
    _p.phase[i] = _random.nextDouble() * 6.28;
  }
}

/// Struct-of-arrays particle storage — one allocation, reused every frame.
class _Particle {
  final Float64List x;
  final Float64List y;
  final Float64List depth;
  final Float64List size;
  final Float64List life;
  final Float64List invLife;
  final Float64List age;
  final Float64List spin;
  final Float64List phase;

  /// The atlas cell's left and right edge, in texels — fixed at spawn.
  final Float64List atlasLeft;
  final Float64List atlasRight;

  final Float32List transforms;
  final Float32List rects;
  final Int32List colors;

  _Particle(int n)
    : x = Float64List(n),
      y = Float64List(n),
      depth = Float64List(n),
      size = Float64List(n),
      life = Float64List(n),
      invLife = Float64List(n),
      age = Float64List(n),
      spin = Float64List(n),
      phase = Float64List(n),
      atlasLeft = Float64List(n),
      atlasRight = Float64List(n),
      transforms = Float32List(n * 4),
      rects = Float32List(n * 4),
      colors = Int32List(n);
}
