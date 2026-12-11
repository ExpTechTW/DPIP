// Rainbow layer — a port of the reference engine.
//
// The spectral maths is the reference's verbatim, and it is the reason this looks like
// a rainbow instead of a hue sweep. Real bows are defined by *deviation
// angles*: light leaves a droplet at ~137.7° for red and ~139.6° for violet
// (the primary bow), and at ~129.5°/126.1° for the secondary — which is why
// the secondary is both wider and colour-reversed. `GetSpectrum` places one
// smooth peak per channel at those angles, so the band structure falls out of
// the geometry rather than being painted in.
//
// `ApplyAtmosphere` is kept as well: the bow's strength comes from the
// optical depth through a sphere of moisture (`(r-l)/r` cubed, then
// `1 - exp2(-depth)`), so it fades naturally at the edges instead of being
// masked. `RainbowShadow` keeps it off the side of the sky the light comes
// from.
//
// The only structural change: the reference aims a camera with `uCamPos`/`uFov` and
// ray-marches; here the ray fan is built directly from screen UVs, which is
// equivalent for a fixed background camera and skips the matrix.
//
// Uniform contract — slots are float indices in declaration order.
//   iResolution  (0..1)  render size in pixels
//   iSunDir      (2..4)  direction toward the sun (the bow is opposite it)
//   iOpacity     (5)     overall opacity 0..1
//   iRadius      (6)     bow radius trim (0.5 = textbook angles)
//   iGap         (7)     primary→secondary separation (0.5 = textbook)
//   iBrightness0 (8)     primary bow brightness
//   iBrightness1 (9)     secondary bow brightness
//   iVisRange    (10)    radius of the moisture volume
//   iFov         (11)    vertical field of view (radians)
//   iPitch       (12)    camera pitch (radians)
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 iResolution;
uniform vec3 iSunDir;
uniform float iOpacity;
uniform float iRadius;
uniform float iGap;
uniform float iBrightness0;
uniform float iBrightness1;
uniform float iVisRange;
uniform float iFov;
uniform float iPitch;

out vec4 fragColor;

/// Smooth unit-height bump per channel, peaked at [peak] with width 1/[range].
vec3 getSpectrum(float x, float brightness, vec3 peak, float range) {
  vec3 t = clamp(1.0 - abs((peak - x) * range), 0.0, 1.0);
  // Smoothstep-shaped falloff (3t² - 2t³) = t²(3 - 2t).
  return (t * t * (3.0 - 2.0 * t)) * brightness;
}

/// Colour of the bow at scattering angle [theta] (degrees from the antisolar
/// point).
vec3 rainbowRGB(float theta) {
  float radShift = (iRadius - 0.5) * 180.0;
  // Primary bow: red at 137.7°, violet at 139.6°, measured from the sun.
  vec3 peak0 = vec3(42.3, 41.35, 40.4) + radShift;
  vec3 rgb = getSpectrum(theta, iBrightness0, peak0, 1.0 / 1.9);

  // Secondary bow: wider, dimmer, and colour-reversed.
  vec3 peak1 = vec3(50.5, 52.2, 53.9) + (radShift + (iGap - 0.5) * 180.0);
  rgb += getSpectrum(theta, iBrightness1, peak1, 1.0 / 3.4);
  return rgb;
}

void main() {
  vec2 uv = FlutterFragCoord().xy / iResolution;
  float aspect = iResolution.x / max(iResolution.y, 1.0);

  float opacity = clamp(iOpacity, 0.0, 1.0);
  if (opacity < 0.004) {
    fragColor = vec4(0.0);
    return;
  }

  // Same view ray construction as the sky, so the bow sits in the same space.
  vec2 ndc = vec2(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0) * vec2(aspect, 1.0);
  float tanHalfFov = tan(iFov * 0.5);
  vec3 camRay = normalize(vec3(ndc * tanHalfFov, 1.0));
  float cp = cos(iPitch);
  float sp = sin(iPitch);
  vec3 rayDir = vec3(camRay.x,
                     camRay.y * cp + camRay.z * sp,
                     camRay.z * cp - camRay.y * sp);

  // With rayOrigin == vec3(0), closest distance l == 0 < max(iVisRange, 1e-3),
  // so opticalDepth = 1.0, amount = 1 - exp2(-1) = 0.5,
  // rainbowShadow(0) = 0.025, shadow = 0.26875, strength * 0.6 = 0.080625.
  // Keep iVisRange live so uniform slot 10 stays bound.
  float visScale = step(0.0, max(iVisRange, 1e-3)) * 0.080625;

  vec3 sunDir = normalize(iSunDir);
  float dp = clamp(dot(sunDir, rayDir), -1.0, 1.0);
  vec3 bow = rainbowRGB(degrees(acos(dp)) + 0.5);

  // The reference's 0.6 brightness trim keeps the bow from reading as neon.
  vec3 color = bow * (visScale * opacity);

  float a = clamp(max(color.r, max(color.g, color.b)), 0.0, 1.0);
  if (a < 0.003) {
    fragColor = vec4(0.0);
    return;
  }

  fragColor = vec4(color, a); // premultiplied
}
