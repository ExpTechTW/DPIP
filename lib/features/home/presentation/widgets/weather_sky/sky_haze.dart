import 'dart:ui' as ui;

import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_clouds.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_keyframe.dart';
import 'package:dpip/shared/fragment_shader_floats.dart';

// Fog and blowing sand: the two weathers that are a medium standing in
// front of the sky rather than something falling through it.
//
// Each is one shader over the whole view, drawn into the cloud deck after
// the clouds. The deck is rasterized small and twelve times a second, and
// both drift slowly enough that neither shows — drawn in the per-frame pass
// instead, five sheets of noise at full size would be the most expensive
// thing the sky does.

/// Lowest fog or sand amount that draws a sheet.
///
/// The rain, snow and overcast looks carry a little fog of their own, which
/// only greys their clouds; a sheet that thin would cost a pass and show
/// nothing.
const double kSkyHazeThreshold = 0.2;

/// How far the sheet reaches past each side of the view, as a fraction of its
/// width.
///
/// The deck records a margin either side and slides the image under the view
/// between two bakes. A sheet that stopped at the view's edge would bare a
/// strip of clear sky as it slid. Has to stay above `kSkyDeckMargin`.
const double kSkyHazeOverscan = 0.04;

/// Where the haze colour is read: the sky a few degrees over the horizon,
/// which is where a bank of fog or dust is actually seen.
const double _hazePicker = 0.25;

/// The fog's colour for [sky].
///
/// The sky near the horizon, so the fog is lit by the hour it sits in, and
/// then lifted toward white by day: fog is brighter than the sky behind it
/// because it scatters the whole dome back, not one direction of it. At night
/// there is nothing to scatter and it stays the sky's own slate.
CloudRgb fogColor({
  required ResolvedSky sky,
  required CloudRgb Function(double u, double v) skyAt,
}) {
  final horizon = skyAt(
    sky.sunAngleY.clamp(0.0, 1.0),
    cloudProbeV(cloudFrustum, _hazePicker),
  );
  final lift = 0.38 * smoothstep(0.03, 0.25, sky.sunAngleY);
  return (
    r: horizon.r + (1.0 - horizon.r) * lift,
    g: horizon.g + (1.0 - horizon.g) * lift,
    b: horizon.b + (1.0 - horizon.b) * lift,
  );
}

/// The dust's colour for [sky].
///
/// The sandy keyframes already turn the horizon tan; the dust is that, pulled
/// further toward ochre at the horizon's own brightness, so it darkens with
/// the evening instead of glowing through it.
CloudRgb sandColor({
  required ResolvedSky sky,
  required CloudRgb Function(double u, double v) skyAt,
}) {
  final horizon = skyAt(
    sky.sunAngleY.clamp(0.0, 1.0),
    cloudProbeV(cloudFrustum, _hazePicker),
  );
  final luma = 0.2126 * horizon.r + 0.7152 * horizon.g + 0.0722 * horizon.b;
  // Ochre, normalised so that scaling it by a luma keeps that luma.
  const ochre = (r: 1.32, g: 0.98, b: 0.55);
  const pull = 0.55;
  return (
    r: horizon.r + (ochre.r * luma - horizon.r) * pull,
    g: horizon.g + (ochre.g * luma - horizon.g) * pull,
    b: horizon.b + (ochre.b * luma - horizon.b) * pull,
  );
}

ui.Rect _sheet(ui.Size size) => ui.Rect.fromLTRB(
  -size.width * kSkyHazeOverscan,
  0,
  size.width * (1.0 + kSkyHazeOverscan),
  size.height,
);

/// Draws `fog.frag` over [size].
///
/// [paint] is the caller's scratch paint; its shader is replaced.
void paintFog(
  ui.Canvas canvas,
  ui.Size size,
  ui.FragmentShader shader,
  ui.Paint paint, {
  required double time,
  required double density,
  required double wind,
  required double flash,
  required CloudRgb color,
}) {
  shader
    ..setFloatAt(0, size.width)
    ..setFloatAt(1, size.height)
    ..setFloatAt(2, time)
    ..setFloatAt(3, density)
    ..setFloatAt(4, wind)
    ..setFloatAt(5, flash)
    ..setFloatAt(6, color.r)
    ..setFloatAt(7, color.g)
    ..setFloatAt(8, color.b);
  paint.shader = shader;
  canvas.drawRect(_sheet(size), paint);
}

/// Draws `sand.frag` over [size].
///
/// [paint] is the caller's scratch paint; its shader is replaced.
void paintSand(
  ui.Canvas canvas,
  ui.Size size,
  ui.FragmentShader shader,
  ui.Paint paint, {
  required double time,
  required double density,
  required double wind,
  required CloudRgb color,
}) {
  shader
    ..setFloatAt(0, size.width)
    ..setFloatAt(1, size.height)
    ..setFloatAt(2, time)
    ..setFloatAt(3, density)
    ..setFloatAt(4, wind)
    ..setFloatAt(5, color.r)
    ..setFloatAt(6, color.g)
    ..setFloatAt(7, color.b);
  paint.shader = shader;
  canvas.drawRect(_sheet(size), paint);
}
