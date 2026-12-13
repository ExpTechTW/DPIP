import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_clouds.dart';
import 'package:dpip/shared/fragment_shader_floats.dart';

/// The rainbow layer's own vertical field of view, in radians.
///
/// A bow is a 42° circle. Through the sky's twenty-degree frustum it is a
/// straight band; at seventy it is an arc. See `rainbow.frag`.
const double kSkyRainbowFov = 70.0 * math.pi / 180.0;

/// How long the bow takes to come up once the rain gives way, how long it
/// stays, and how long it takes to go, in seconds.
const double kSkyRainbowRise = 5.0;
const double kSkyRainbowHold = 50.0;
const double kSkyRainbowFall = 25.0;

/// The bow's strength [age] seconds after the rain cleared, 0 … 1.
double skyRainbowEnvelope(double age) {
  if (age <= 0) return 0.0;
  const gone = kSkyRainbowRise + kSkyRainbowHold + kSkyRainbowFall;
  if (age >= gone) return 0.0;
  return smoothstep(0.0, kSkyRainbowRise, age) *
      (1.0 - smoothstep(kSkyRainbowRise + kSkyRainbowHold, gone, age));
}

/// Whether the sun is where a bow can be seen at all, 0 … 1, from the LUT u.
///
/// A bow stands 42° from the point opposite the sun, so a sun above 42° puts
/// all of it under the horizon, and a sun barely up has no light to make one.
/// The midday keyframes sit around u 0.5 and the first light around 0.05.
double skyRainbowSun(double sunAngleY) =>
    smoothstep(0.05, 0.12, sunAngleY) *
    (1.0 - smoothstep(0.34, 0.46, sunAngleY));

/// The antisolar direction the bow is drawn around: x right, y up, z into the
/// screen.
///
/// [day] is the painter's day amount, 0 … 1. The higher the sun, the lower
/// the point opposite it and the lower the bow; here that swings the arc's
/// crown between about a quarter and two fifths of the way down the screen.
/// [sunX] is the sun light's x: the bow stands on the other side of the sky
/// from it, and the centre is set just past that edge of the screen, so what
/// shows is one leg rising into the crown rather than a symmetric hoop.
({double x, double y, double z}) skyRainbowAxis({
  required double day,
  required double sunX,
}) {
  const rad = math.pi / 180.0;
  final pitch = -(20.0 + 16.0 * day.clamp(0.0, 1.0)) * rad;
  final yaw = (sunX > 0 ? -20.0 : 20.0) * rad;
  final cp = math.cos(pitch);
  return (x: math.sin(yaw) * cp, y: math.sin(pitch), z: math.cos(yaw) * cp);
}

/// Draws `rainbow.frag` over [size] at [opacity].
///
/// [paint] is the caller's scratch paint; its shader and blend are replaced.
void paintRainbow(
  ui.Canvas canvas,
  ui.Size size,
  ui.FragmentShader shader,
  ui.Paint paint, {
  required double opacity,
  required double day,
  required double sunX,
}) {
  final axis = skyRainbowAxis(day: day, sunX: sunX);
  shader
    ..setFloatAt(0, size.width)
    ..setFloatAt(1, size.height)
    ..setFloatAt(2, axis.x)
    ..setFloatAt(3, axis.y)
    ..setFloatAt(4, axis.z)
    ..setFloatAt(5, opacity)
    ..setFloatAt(6, 0.32) // primary
    ..setFloatAt(7, 0.09) // secondary
    ..setFloatAt(8, kSkyRainbowFov)
    // The bow dissolves into the haze well above where it would meet the
    // ground; the sheet covers what is below that anyway.
    ..setFloatAt(9, 0.42)
    ..setFloatAt(10, 0.74);
  paint
    ..shader = shader
    // The bow is light added to the sky. Screen keeps a bright noon sky from
    // clipping to white under it, which a plain add would do.
    ..blendMode = ui.BlendMode.screen;
  canvas.drawRect(ui.Offset.zero & size, paint);
}
