import 'dart:math' as math;

import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_keyframe.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_lut_cache.dart';

/// Hermite interpolation between [a] and [b] — GLSL's `smoothstep`.
double smoothstep(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}

/// One cloud sprite placed in the scene.
///
/// The reference positions clouds in true 3D — each carries a world x/y/z and
/// a scale, with the camera advancing along -z. A Flutter fragment shader has
/// no geometry stage, so instances are placed in screen-relative terms instead
/// and [depth] stands in for z: it scales the
/// sprite, dims it, and sets how fast it drifts. That reproduces the parallax
/// the 3D layout exists to create without needing the projection.
class CloudInstance {
  /// Index into the loaded sprite set.
  final int sprite;

  /// Horizontal position, in screen widths. Wraps, so the deck is endless.
  final double x;

  /// Vertical position, 0 at the top of the widget to 1 at the bottom.
  final double y;

  /// Width as a fraction of the widget's width, before [depth] scaling.
  final double scale;

  /// 0 near … 1 far. Near clouds are larger, brighter and drift faster.
  final double depth;

  /// Per-instance opacity.
  final double opacity;

  const CloudInstance({
    required this.sprite,
    required this.x,
    required this.y,
    required this.scale,
    required this.depth,
    this.opacity = 1.0,
  });
}

/// A named arrangement of clouds, mirroring the reference's `skies[]` entries.
class CloudLayout {
  final List<CloudInstance> clouds;

  /// Horizontal drift, in screen widths per second at [CloudInstance.depth]
  /// zero. The reference's `cloudSpeed` values are 30 (snow) … 100 (rain); these are
  /// the same ordering scaled to screen units.
  final double speed;

  const CloudLayout({required this.clouds, required this.speed});

  /// Scattered fair-weather cumulus — a few small puffs high up.
  static const CloudLayout fair = CloudLayout(
    speed: 0.010,
    clouds: [
      CloudInstance(
        sprite: 0,
        x: 0.10,
        y: 0.30,
        scale: 0.52,
        depth: 0.75,
        opacity: 0.85,
      ),
      CloudInstance(
        sprite: 2,
        x: 0.62,
        y: 0.22,
        scale: 0.44,
        depth: 0.85,
        opacity: 0.70,
      ),
      CloudInstance(
        sprite: 4,
        x: 1.15,
        y: 0.36,
        scale: 0.60,
        depth: 0.65,
        opacity: 0.80,
      ),
    ],
  );

  /// Broken cumulus — the default "some cloud about" sky.
  static const CloudLayout scattered = CloudLayout(
    speed: 0.012,
    clouds: [
      CloudInstance(sprite: 0, x: 0.05, y: 0.34, scale: 0.72, depth: 0.45),
      CloudInstance(
        sprite: 1,
        x: 0.55,
        y: 0.22,
        scale: 0.58,
        depth: 0.70,
        opacity: 0.85,
      ),
      CloudInstance(sprite: 3, x: 1.00, y: 0.40, scale: 0.86, depth: 0.30),
      CloudInstance(
        sprite: 2,
        x: 1.55,
        y: 0.26,
        scale: 0.50,
        depth: 0.80,
        opacity: 0.75,
      ),
      CloudInstance(
        sprite: 4,
        x: 0.85,
        y: 0.52,
        scale: 0.64,
        depth: 0.55,
        opacity: 0.9,
      ),
    ],
  );

  /// Overcast — a stacked, overlapping deck that fills the frame.
  static const CloudLayout overcast = CloudLayout(
    speed: 0.008,
    clouds: [
      CloudInstance(sprite: 8, x: 0.00, y: 0.30, scale: 1.30, depth: 0.55),
      CloudInstance(sprite: 9, x: 0.75, y: 0.20, scale: 1.25, depth: 0.65),
      CloudInstance(sprite: 10, x: 1.45, y: 0.34, scale: 1.35, depth: 0.45),
      CloudInstance(sprite: 3, x: 0.35, y: 0.46, scale: 1.00, depth: 0.30),
      CloudInstance(sprite: 0, x: 1.10, y: 0.50, scale: 0.95, depth: 0.25),
    ],
  );

  /// Rain deck — heavy nimbostratus, low and fast.
  static const CloudLayout rain = CloudLayout(
    speed: 0.030,
    clouds: [
      CloudInstance(sprite: 8, x: 0.00, y: 0.26, scale: 1.45, depth: 0.60),
      CloudInstance(sprite: 10, x: 0.70, y: 0.16, scale: 1.40, depth: 0.70),
      CloudInstance(sprite: 9, x: 1.40, y: 0.30, scale: 1.50, depth: 0.50),
      CloudInstance(sprite: 11, x: 0.40, y: 0.44, scale: 1.20, depth: 0.28),
      CloudInstance(sprite: 3, x: 1.15, y: 0.48, scale: 1.10, depth: 0.20),
    ],
  );
}

/// Where and how big a cloud instance lands on screen this frame.
typedef PlacedCloud = ({
  double left,
  double top,
  double width,
  double height,
  double opacity,
  double depth,
  int sprite,
});

/// Lays out [layout] for a widget of [size], drifted by [time] seconds.
///
/// Instances are returned far-to-near so a painter can draw them in order and
/// get correct overlap without a depth buffer. Horizontal positions wrap over
/// a span wider than the screen, so clouds enter and leave continuously.
List<PlacedCloud> placeClouds(
  CloudLayout layout, {
  required double width,
  required double height,
  required double time,
  required double coverage,
  double wind = 0.0,
  double spriteAspect = 512 / 288,
}) {
  final placed = <PlacedCloud>[];
  // How many instances the current coverage justifies. Below ~0.08 the sky is
  // clear and nothing is drawn at all.
  final visible = (layout.clouds.length * coverage.clamp(0.0, 1.0)).ceil();
  // Loop-invariant pieces of the per-cloud math: the wind-scaled deck speed
  // and the depth-dependent size/opacity factors are hoisted out of the loop.
  final windSpeed = layout.speed * (1.0 + wind * 2.0);
  // Wrap over two screen widths so a sprite is never popped into view.
  const span = 2.4;

  for (var i = 0; i < layout.clouds.length && i < visible; i++) {
    final c = layout.clouds[i];

    // Near clouds drift faster — the parallax the reference gets from its 3D layout.
    final speed = windSpeed * (1.6 - c.depth);
    var x = (c.x + time * speed) % span;
    if (x < 0) x += span;
    x -= 0.7; // start off the left edge

    // Distant clouds are smaller and hazier.
    final w = width * c.scale * (1.25 - 0.45 * c.depth);
    final h = w / spriteAspect;

    placed.add((
      left: x * width,
      top: c.y * height - h * 0.5,
      width: w,
      height: h,
      opacity: c.opacity * (1.0 - 0.35 * c.depth),
      depth: c.depth,
      sprite: c.sprite,
    ));
  }

  // Far first, so nearer clouds overlap them.
  placed.sort((a, b) => b.depth.compareTo(a.depth));
  return placed;
}

/// One colour in the shader's 0..1 RGB.
typedef CloudRgb = ({double r, double g, double b});

/// What the cloud shader is handed for one keyframe.
///
/// Every colour here is the sky LUT read at a probe, so none of it is
/// authored. [sun], [ground] and [ambient] are already mixed toward their
/// warm tint and scaled by fog; their strength is not folded in, because how
/// far the sun reaches a cloud differs per instance. [base] and [back] are
/// the raw probes — their gain depends on how thin the cloud is at a pixel.
typedef CloudLights = ({
  CloudRgb base,
  CloudRgb haze,
  CloudRgb sun,
  CloudRgb ground,
  CloudRgb ambient,
  CloudRgb back,
  double warmth,
});

const CloudRgb _sunWarm = (r: 1.0, g: 0.74, b: 0.53);
const CloudRgb _groundWarm = (r: 0.85, g: 0.54, b: 0.37);
const CloudRgb _ambientWarm = (r: 0.96, g: 0.63, b: 0.42);

/// Where in the visible sky each light's probe sits: 0 is the bottom edge of
/// the view, 1 the top. The reference holds these fixed on every keyframe.
const double _basePicker = 0.05;
const double _sunPicker = 0.0;
const double _groundPicker = 0.2;
const double _ambientPicker = 0.7;
const double _hazePicker = 0.95;

/// The Lambert weight the probes are evaluated at.
///
/// The reference slides each probe with the light's strength at the pixel —
/// a face square to the sun reads a little lower in the sky than a grazing
/// one. That is a LUT fetch per light per pixel for a shift of a few rows, so
/// the probes are read once, at the strength of a well-lit face (the weight
/// tops out at 1/π): it is those faces the light's colour shows on.
const double _probeStrength = 0.2;

double _mix(double a, double b, double t) => a + (b - a) * t;

/// How far the lights are pulled toward warm sunlight, 0 … 0.8.
///
/// This is the half of the look the sky cannot supply. A cloud lit only by
/// sky probes is sky-coloured — blue at noon — and the reference's clouds are
/// white because the lights are mixed toward `vec3(1, 0.74, 0.53)` as the sun
/// climbs: blue body plus warm light sums to white on the lit face and leaves
/// the shadowed side blue-grey. It peaks at LUT u 0.5, the midday keyframes,
/// and is gone by night, when the probes alone tint the deck.
double cloudWarmth(double sunAngleY) {
  final s = sunAngleY.clamp(0.0, 1.0);
  return 0.8 *
      (s <= 0.5 ? smoothstep(0.0, 0.5, s) : 1.0 - smoothstep(0.5, 1.0, s));
}

/// The view the cloud probes are laid out along: the camera at rest.
///
/// The reference gives its cloud material this frustum once and never moves
/// it, while the sky behind is drawn through each keyframe's own yaw. So the
/// probes always span the same band — from just under the horizon to some
/// nineteen degrees up — however far a rain or snow keyframe tilts the view
/// above it. Following the keyframe's yaw instead pushes every probe up into
/// sky that is darker than anything on screen, and the deck goes dark with it.
final Frustum cloudFrustum = buildFrustum(0);

/// The sky-LUT v a cloud probe reads.
///
/// [picker] is a position along [frustum], not an elevation: 0 is the ray
/// along its bottom edge and 1 the ray along its top, and the whole of it is
/// only some twenty degrees tall. So every probe lands in the pale sky near
/// the horizon and none of them ever reads the deep blue overhead. Reading
/// `picker` as a fraction of the way to the zenith is what turned the deck
/// blue at noon.
///
/// [lift] is added to v after the mapping, before the LUT's own row offset.
double cloudProbeV(Frustum frustum, double picker, [double lift = 0]) {
  final t = 1.0 - picker.clamp(0.0, 1.0);
  final x = _mix(frustum.top[0], frustum.bottom[0], t);
  final y = _mix(frustum.top[1], frustum.bottom[1], t);
  final theta = math.asin((y / math.sqrt(x * x + y * y)).clamp(-1.0, 1.0));
  final v =
      0.5 + 0.5 * theta.sign * math.sqrt(theta.abs() * 2.0 / math.pi) + lift;
  return ((v * 256.0 - 115.0) / 141.0).clamp(0.0, 1.0);
}

/// Reads the keyframe's light probes out of the sky and mixes each light.
///
/// [skyAt] is a bilinear read of the sky-view LUT at `(u, v)`. [fog] is the
/// shader's `iFogDensity` and [cloudDepth] its `iCloudDepth`, which also
/// scales how far the base probe is lifted.
CloudLights resolveCloudLights({
  required ResolvedSky sky,
  required double fog,
  required double cloudDepth,
  required CloudRgb Function(double u, double v) skyAt,
}) {
  final rig = sky.cloud;
  final frustum = cloudFrustum;
  final u = sky.sunAngleY.clamp(0.0, 1.0);
  final warmth = cloudWarmth(sky.sunAngleY);
  final fogMulti = 1.0 - fog * fog;
  // Lit faces read lower in the sky and shadowed ones higher.
  final nudge = _mix(0.05, -0.15, _probeStrength);

  CloudRgb probe(double from, double to, double lift) => skyAt(
    u,
    cloudProbeV(frustum, _mix(from, to, _probeStrength), lift + nudge),
  );
  CloudRgb lit(CloudRgb sky, CloudRgb warm) => (
    r: _mix(sky.r, warm.r, warmth) * fogMulti,
    g: _mix(sky.g, warm.g, warmth) * fogMulti,
    b: _mix(sky.b, warm.b, warmth) * fogMulti,
  );

  final sunSky = probe(_sunPicker, _groundPicker, rig.sunLift);
  return (
    base: skyAt(
      u,
      cloudProbeV(frustum, _basePicker, rig.baseLift * cloudDepth),
    ),
    haze: skyAt(u, cloudProbeV(frustum, _hazePicker)),
    sun: lit(sunSky, _sunWarm),
    ground: lit(
      probe(_groundPicker, _ambientPicker, rig.groundLift),
      _groundWarm,
    ),
    ambient: lit(probe(_ambientPicker, 1.0, 0), _ambientWarm),
    // The back light is the sun's own probe; its thin-edge gain and its warm
    // mix happen per pixel.
    back: sunSky,
    warmth: warmth,
  );
}

/// How much of the sun's authored strength reaches a cloud at [depth]
/// (0 near … 1 far).
///
/// The reference fades its lights to a flat 0.3 over the far end of the deck,
/// so distant clouds sink toward the sky colour and the near ones stand out
/// in front of them. The far end here keeps a little more, because this
/// deck's furthest sprites are still most of the cloud on screen.
double cloudSunReach(double depth) => 1.0 - 0.6 * smoothstep(0.6, 1.0, depth);

/// The cloud shader's `iCloudDepth`: how much of the thin-edge treatment a
/// sprite takes. One value for the whole deck.
const double kCloudDepth = 0.85;

/// How much of the rim erosion is noise rather than an even fade, 0 … 1.
const double kCloudErosion = 1.0;

/// How fast the rim noise turns over, in noise cells per second. Slow enough
/// that a wisp is seen to change only when it is watched.
const double kCloudErosionRate = 0.06;
