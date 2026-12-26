import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show immutable;

/// The splash half of the card rain: rain hitting a card's top edge — or the
/// outline of whatever the card holds — and throwing beads back up off it.
///
/// A hit lands somewhere solid, and two to four beads leave it along the
/// surface normal, spread through a cone, on plain ballistic arcs. A bead is
/// gone when it falls back to the height it left from or runs out its life,
/// fading over the last third so neither is a pop. That is the whole model:
/// the beads never touch each other and never touch the surface again, so
/// there is no solver, no grid and no sub-stepping — a step is a handful of
/// multiply-adds per bead, and there are a few dozen beads.
///
/// An earlier version ran two fluid solvers per card for this (four on Home),
/// up to eight hundred particles at three sub-steps, on the UI thread. It
/// spent a frame's budget to pile drops on the edge, and because they were
/// given no restitution they did not bounce at all: rain met the temperature
/// reading and stopped dead on it. The reference throws its drops back off
/// that text along the glyph's own normal, which is what [CardWaterSurface]'s
/// neighbouring columns are read for here.
///
/// Coordinates are card-local logical pixels, y down, with the flat edge at
/// `y = 0`. Speeds are logical pixels per second.
class CardSplashField {
  CardSplashField({int seed = 7}) : _random = math.Random(seed) {
    for (var i = 0; i < capacity; i++) {
      _rects[i * 4 + 2] = spriteSize;
      _rects[i * 4 + 3] = spriteSize;
    }
  }

  /// The most beads alive at once. A downpour on a full-width card holds
  /// about fifty; a hit that finds the field full simply throws fewer.
  static const int capacity = 128;

  /// How many recent hits [writeImpacts] reports — the film shader takes
  /// eight, two to a `vec4`.
  static const int impactSlots = 8;

  /// Pull on a bead. Far below real gravity at this scale on purpose: a bead
  /// thrown at true speed is up and down again inside one 60 Hz frame, and
  /// nothing would be seen of it.
  static const double gravity = 950;

  /// Longest a bead may live. A flat edge retires every bead sooner, when it
  /// falls back; this is what ends one thrown clear of a glyph, with nothing
  /// under it to fall back to.
  static const double maxLife = 0.75;

  /// Edge length of [buildSprite]'s image and the bead's radius inside it.
  static const double spriteSize = 32;
  static const double _spriteRadius = 13;

  final math.Random _random;

  final Float32List _x = Float32List(capacity);
  final Float32List _y = Float32List(capacity);
  final Float32List _vx = Float32List(capacity);
  final Float32List _vy = Float32List(capacity);
  final Float32List _age = Float32List(capacity);
  final Float32List _size = Float32List(capacity);
  final Float32List _floor = Float32List(capacity);
  int _count = 0;

  final Float32List _impactX = Float32List(impactSlots);
  final Float64List _impactAt = Float64List(impactSlots)
    ..fillRange(0, impactSlots, double.negativeInfinity);
  int _impactNext = 0;

  double _time = 0;
  double _due = 0;

  final Float32List _transforms = Float32List(capacity * 4);
  final Float32List _rects = Float32List(capacity * 4);
  final Int32List _colors = Int32List(capacity);
  static final ui.Paint _paint = ui.Paint()
    ..filterQuality = ui.FilterQuality.low;

  /// Beads in the air right now.
  int get liveCount => _count;

  /// Seconds this field has been stepped for — the clock the film shares.
  double get time => _time;

  /// Hits per second on every hundred logical pixels of surface.
  ///
  /// Quadratic in the grade, so the ladder is not evenly spaced: a drizzle
  /// taps the edge now and then, moderate rain keeps it busy, and a downpour
  /// hammers it — which is how the three read apart on a real windowsill.
  static double impactRate(double intensity) {
    final t = intensity.clamp(0.0, 1.0);
    return 0.8 + 8.2 * t * t;
  }

  /// Drops every bead and forgets every hit.
  void clear() {
    _count = 0;
    _due = 0;
    _impactAt.fillRange(0, impactSlots, double.negativeInfinity);
  }

  /// Advances the field by [dt] seconds.
  ///
  /// With no [surface] the hits land on the flat edge between [inset] and
  /// `width - inset` — the inset keeps them off the card's rounded corners.
  /// With one, they land on its solid columns only and [inset] is not used.
  /// An [intensity] of zero throws nothing new; beads already up still land.
  void update(
    double dt, {
    required double width,
    required double intensity,
    CardWaterSurface? surface,
    double inset = 0,
  }) {
    if (dt <= 0) return;
    _time += dt;

    var i = 0;
    while (i < _count) {
      final age = _age[i] + dt;
      final vy = _vy[i] + gravity * dt;
      final y = _y[i] + (_vy[i] + vy) * 0.5 * dt;
      if (age >= maxLife || (vy > 0 && y >= _floor[i])) {
        _remove(i);
        continue;
      }
      _age[i] = age;
      _vy[i] = vy;
      _y[i] = y;
      _x[i] += _vx[i] * dt;
      i++;
    }

    if (intensity <= 0.001) {
      _due = 0;
      return;
    }
    final span = surface == null ? width - inset * 2 : surface.solidWidth;
    if (span <= 0) return;
    _due += dt * impactRate(intensity) * span / 100;
    while (_due >= 1) {
      _due -= 1;
      _hit(width, intensity, surface, inset);
    }
  }

  void _hit(
    double width,
    double intensity,
    CardWaterSurface? surface,
    double inset,
  ) {
    double x;
    double y;
    // dS/dx of the surface under the hit, y down.
    var slope = 0.0;
    if (surface == null) {
      x = inset + _random.nextDouble() * (width - inset * 2);
      y = 0;
      _impactX[_impactNext] = x;
      _impactAt[_impactNext] = _time;
      _impactNext = (_impactNext + 1) % impactSlots;
    } else {
      final column = surface.randomSolidX(_random);
      if (column == null) return;
      final step = surface.columnWidth;
      x = column + (_random.nextDouble() - 0.5) * step;
      y = surface.heightAt(column);
      final left = surface.heightAt(column - step);
      final right = surface.heightAt(column + step);
      if (left.isFinite && right.isFinite) {
        slope = ((right - left) / (step * 2)).clamp(-1.5, 1.5);
      } else if (right.isFinite) {
        // Nothing to the left: this is the glyph's left shoulder, and the
        // drop glances off it that way.
        slope = -1.0;
      } else if (left.isFinite) {
        slope = 1.0;
      }
    }

    // The surface's upward normal is `(slope, -1)`.
    final inverse = 1 / math.sqrt(slope * slope + 1);
    final nx = slope * inverse;
    final ny = -inverse;

    final beads = 2 + _random.nextInt(intensity > 0.6 ? 3 : 2);
    for (var k = 0; k < beads && _count < capacity; k++) {
      // Within 54 degrees of the normal either way.
      final angle = (_random.nextDouble() - 0.5) * 1.9;
      final cos = math.cos(angle);
      final sin = math.sin(angle);
      final speed =
          (110 + 140 * _random.nextDouble()) * (0.85 + 0.3 * intensity);
      final small = _random.nextDouble();
      final i = _count++;
      _x[i] = x;
      _y[i] = y - 1;
      _vx[i] = (nx * cos - ny * sin) * speed * 0.8;
      _vy[i] = (nx * sin + ny * cos) * speed;
      _age[i] = 0;
      // Mostly fine spray, the odd fat bead.
      _size[i] = 0.9 + 1.2 * small * small;
      _floor[i] = y + 1;
    }
  }

  void _remove(int i) {
    final last = --_count;
    if (i == last) return;
    _x[i] = _x[last];
    _y[i] = _y[last];
    _vx[i] = _vx[last];
    _vy[i] = _vy[last];
    _age[i] = _age[last];
    _size[i] = _size[last];
    _floor[i] = _floor[last];
  }

  /// Feeds the last [impactSlots] flat-edge hits to [set] as `x, age` pairs —
  /// sixteen floats, in the order the film shader declares them. A slot that
  /// has never been hit reports an age of -1, which the shader reads as
  /// empty.
  void writeImpacts(void Function(double value) set) {
    for (var k = 0; k < impactSlots; k++) {
      final at = _impactAt[k];
      set(_impactX[k]);
      set(at.isFinite ? _time - at : -1);
    }
  }

  /// Draws every live bead in one atlas call, [tint] modulating the sprite.
  ///
  /// The canvas origin is the card's top-left corner.
  void paint(
    ui.Canvas canvas,
    ui.Image sprite, {
    required ui.Color tint,
    required double opacity,
  }) {
    final count = _count;
    if (count == 0 || opacity <= 0) return;
    final rgb = tint.toARGB32() & 0x00FFFFFF;
    for (var i = 0; i < count; i++) {
      final t = _age[i] / maxLife;
      // Shrinks as it flies, and fades over the last third of the longest
      // life rather than cutting out.
      final scale = _size[i] * (1 - 0.3 * t) / _spriteRadius;
      final fade = t < 0.65 ? 1.0 : (1 - t) / 0.35;
      final o = i * 4;
      _transforms[o] = scale;
      _transforms[o + 1] = 0;
      _transforms[o + 2] = _x[i] - scale * spriteSize / 2;
      _transforms[o + 3] = _y[i] - scale * spriteSize / 2;
      _colors[i] = ((opacity * fade * 255).round().clamp(0, 255) << 24) | rgb;
    }
    canvas.drawRawAtlas(
      sprite,
      Float32List.sublistView(_transforms, 0, count * 4),
      Float32List.sublistView(_rects, 0, count * 4),
      Int32List.sublistView(_colors, 0, count),
      ui.BlendMode.modulate,
      null,
      _paint,
    );
  }

  /// One bead, white, for [paint] to tint: a body that thickens toward its
  /// rim, and a glint toward the upper left. The body is filled on purpose —
  /// a clear middle inside a bright ring reads as a bubble, not a drop.
  ///
  /// Drawn once and shared — every card and every bead uses the same image.
  static ui.Image buildSprite() {
    const centre = ui.Offset(spriteSize / 2, spriteSize / 2);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawCircle(
      centre,
      _spriteRadius,
      ui.Paint()
        ..shader = ui.Gradient.radial(
          centre,
          _spriteRadius,
          const [
            ui.Color(0x66FFFFFF),
            ui.Color(0x80FFFFFF),
            ui.Color(0xB3FFFFFF),
            ui.Color(0x00FFFFFF),
          ],
          const [0.0, 0.55, 0.86, 1.0],
        ),
    );
    const glint = ui.Offset(spriteSize / 2 - 4, spriteSize / 2 - 4.5);
    canvas.drawCircle(
      glint,
      6,
      ui.Paint()
        ..shader = ui.Gradient.radial(glint, 6, const [
          ui.Color(0xF2FFFFFF),
          ui.Color(0x00FFFFFF),
        ]),
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(spriteSize.toInt(), spriteSize.toInt());
    picture.dispose();
    return image;
  }
}

/// A per-column collision surface: the topmost solid pixel's y in [heights],
/// one entry every [columnWidth] logical pixels starting at the field's own
/// x=0. In [CardSplashField.update], a hit at local x lands at
/// `heightAt(x)` instead of on the flat edge.
///
/// Columns are held flat between samples, not interpolated — a glyph's edge
/// is already jagged at the pixel level, and smoothing it into a slope no
/// letterform actually has would read as a rendering bug, not as water.
///
/// [heightAt] answers `double.infinity` for a column with nothing solid in
/// it (the gap between two letters, say) as well as for any x outside
/// [heights]' own span. That is not a missing case to patch — it is the
/// correct physical answer, and the field leans on it rather than
/// special-casing it: a hit is only ever placed on a solid column, and an
/// infinite neighbour is how it knows it has landed on a glyph's shoulder
/// and which way to glance off it.
@immutable
class CardWaterSurface {
  CardWaterSurface({required this.heights, required this.columnWidth})
    : _solidColumns = [
        for (var i = 0; i < heights.length; i++)
          if (heights[i].isFinite) i,
      ];

  /// Per-column height, card-local y. `double.infinity` — nothing solid.
  final List<double> heights;

  /// Sample spacing, logical pixels.
  final double columnWidth;

  /// Indices into [heights] that are actually solid — precomputed once so
  /// [randomSolidX] does not rescan the whole field on every emission.
  final List<int> _solidColumns;

  /// Total width of the solid columns, logical pixels — how much surface
  /// there is to hit, which is what the hit rate scales with.
  double get solidWidth => _solidColumns.length * columnWidth;

  /// The surface height at local x.
  double heightAt(double x) {
    if (columnWidth <= 0 || heights.isEmpty) return double.infinity;
    final i = (x / columnWidth).floor();
    if (i < 0 || i >= heights.length) return double.infinity;
    return heights[i];
  }

  /// A uniformly random x with something solid under it, or null if
  /// [heights] has no solid column at all — nothing was rasterised, or
  /// everything sampled came back empty.
  ///
  /// A hit needs this rather than a plain `random() * width`: its beads
  /// leave from the height of the column it lands on, and a column with
  /// nothing in it has no height to leave from.
  double? randomSolidX(math.Random random) {
    if (_solidColumns.isEmpty) return null;
    final i = _solidColumns[random.nextInt(_solidColumns.length)];
    return (i + 0.5) * columnWidth;
  }
}

/// Builds a [CardWaterSurface] from a rendered image's own alpha channel —
/// what turns "drops fall from above, caught by whatever they hit first"
/// into a surface that follows real text and icons instead of a hand-placed
/// shape. For each sampled column, the topmost pixel whose alpha crosses
/// [threshold] is that column's height; a column with nothing above
/// [threshold] anywhere in it is left at `double.infinity` — an empty gap
/// between two letters, honestly reported as nothing to land on, the same
/// answer [CardWaterSurface.heightAt] already gives past the edge of a
/// narrower field.
///
/// [image] must be captured **1:1 with the widget's own logical pixels**
/// (`RenderRepaintBoundary.toImage(pixelRatio: 1.0)`) — a returned height is
/// used directly as a card-local y, with no separate scale factor carried
/// through the physics, and a mismatched capture scale would silently shift
/// the whole surface.
///
/// Synchronous despite taking an already-decoded [ui.Image]: the one actually
/// async step, capturing the image itself, is the caller's concern — this
/// only reads pixels already sitting in memory, which is squarely a
/// same-frame operation and does not need `async` to say so.
CardWaterSurface silhouetteSurface(
  ByteData pixels,
  int width,
  int height, {
  double columnWidth = 3,
  double threshold = 0.35,
}) {
  final px = pixels.buffer.asUint8List();
  final columns = (width / columnWidth).ceil();
  final heights = List<double>.filled(columns, double.infinity);
  final cut = (threshold.clamp(0.0, 1.0) * 255).round();
  for (var col = 0; col < columns; col++) {
    final xStart = (col * columnWidth).floor().clamp(0, width - 1);
    final xEnd = ((col + 1) * columnWidth).ceil().clamp(xStart + 1, width);
    for (var y = 0; y < height; y++) {
      final row = y * width;
      var hit = false;
      for (var x = xStart; x < xEnd; x++) {
        if (px[(row + x) * 4 + 3] >= cut) {
          hit = true;
          break;
        }
      }
      if (hit) {
        heights[col] = y.toDouble();
        break;
      }
    }
  }
  return CardWaterSurface(heights: heights, columnWidth: columnWidth);
}
