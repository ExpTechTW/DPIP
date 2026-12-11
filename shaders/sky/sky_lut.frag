// Sky-view LUT — stage 2 of the atmospheric sky (baked at 256x141 RGB8).
//
// Single-scattering ray march in the arrangement of Hillaire 2020 (see
// `transmittance.frag`): step along the view ray, carry the eye-to-step
// transmittance, and at each step add the sunlight that survives to it —
// `sunTransmittance` read from stage 1 — times the phase function.
//
// Each texel ray-marches one view ray through the atmosphere and accumulates
// single scattering, giving the sky's radiance in that direction. The whole
// sky lands in one small texture that `sky_view.frag` samples per frame, so
// the integral runs on a bake rather than per pixel per frame.
//
// LUT axes, exactly the reference's:
//   u → the sun's position along its arc, `mix(0°, 180°)`. This is indexed by
//       the authored `sunAngleY` keyframe value — the engine has no solar
//       ephemeris, and the sun never goes below the horizon here. Night comes
//       from the keyframe's low `sunAngleY` plus its atmosphere, not from a
//       negative elevation.
//   v → view elevation, `sign(m) * (π/2) * m²` over `m ∈ [-0.102, 1]`. The
//       square packs texels near the horizon where the gradient is steepest.
//
// The view ray is coplanar with the sun (the reference forces `texCoord.x = 0.5`), so
// the sky has no azimuthal variation — correct, because the screen pass is a
// pure vertical gradient.
//
// Distances are metres and coefficients 1/m, matching the engine's uploads.
//
// Uniform contract — slots are float indices in declaration order.
//   uResolution       (0..1)   LUT size in pixels
//   uRayleighScatter  (2..4)   Rayleigh scattering coefficient (1/m)
//   uOzoneAbsorb      (5..7)   ozone absorption coefficient (1/m)
//   uSunRadiance      (8..10)  sun radiance (config `sunIntensity`)
//   uPostA..uPostE    (11..15) tonemap coefficients (config `postColor`)
//   uRayleighHeight   (16)     Rayleigh scale height (m)
//   uMieScatter       (17)     Mie scattering coefficient (1/m)
//   uMieAbsorb        (18)     Mie absorption coefficient (1/m)
//   uMieHeight        (19)     Mie scale height (m)
//   uMieAsymmetry     (20)     Mie phase asymmetry g
//   uOzoneCentre      (21)     ozone layer centre altitude (m)
//   uOzoneThickness   (22)     ozone layer half-thickness (m)
//   uPlanetRadius     (23)     planet radius (m)
//   uAtmosphereRadius (24)     atmosphere outer radius (m)
//   uEyeAltitude      (25)     viewer altitude (m)
//   uTransSize        (26..27) stage-1 LUT size in texels
//   sampler 0: uTransmittance  stage-1 LUT
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uResolution;
uniform vec3 uRayleighScatter;
uniform vec3 uOzoneAbsorb;
uniform vec3 uSunRadiance;
uniform float uPostA;
uniform float uPostB;
uniform float uPostC;
uniform float uPostD;
uniform float uPostE;
uniform float uRayleighHeight;
uniform float uMieScatter;
uniform float uMieAbsorb;
uniform float uMieHeight;
uniform float uMieAsymmetry;
uniform float uOzoneCentre;
uniform float uOzoneThickness;
uniform float uPlanetRadius;
uniform float uAtmosphereRadius;
uniform float uEyeAltitude;
uniform vec2 uTransSize;
uniform sampler2D uTransmittance;

out vec4 fragColor;

#define PI 3.14159265359

/// The reference's `MarchStepCount`. Constant so the loop unrolls on every backend.
const int kStepCount = 30;

/// Bilinear transmittance fetch.
///
/// Flutter binds fragment-shader samplers as NEAREST with no way to request
/// linear, and the engine's own LUTs are LINEAR — so the interpolation has to
/// be done by hand or the sunset reddening quantises into bands.
vec3 sunTransmittance(float h, float cosZenith, float invAtmThick, vec2 texel) {
  float u = clamp(h * invAtmThick, 0.0, 1.0);
  float v = clamp(0.5 + 0.5 * cosZenith, 0.0, 1.0);

  vec2 st = vec2(u, v) * uTransSize - 0.5;
  vec2 base = floor(st);
  vec2 f = st - base;
  vec2 uv0 = (base + 0.5) * texel;

  vec3 c00 = texture(uTransmittance, uv0).rgb;
  vec3 c10 = texture(uTransmittance, uv0 + vec2(texel.x, 0.0)).rgb;
  vec3 c01 = texture(uTransmittance, uv0 + vec2(0.0, texel.y)).rgb;
  vec3 c11 = texture(uTransmittance, uv0 + texel).rgb;
  return mix(mix(c00, c10, f.x), mix(c01, c11, f.x), f.y);
}

/// The reference's `tonemap`: the generic filmic curve with authored coefficients.
vec3 tonemap(vec3 x) {
  return (x * (vec3(uPostA) * x + vec3(uPostB))) /
         (x * (vec3(uPostC) * x + vec3(uPostD)) + vec3(uPostE));
}

/// The reference's `postProcessColor` dither: the LUT is 8-bit, so each channel is
/// nudged to a neighbouring level with probability equal to its fraction.
vec3 dither8Bit(vec2 seed, vec3 color) {
  float rand =
      fract(sin(dot(seed, vec2(25.9796, 156.466))) * 43758.5453);
  vec3 scaled = 255.0 * clamp(pow(color, vec3(1.0 / 2.2)), 0.0, 1.0);
  vec3 fl = floor(scaled);
  return mix(fl, ceil(scaled), step(vec3(rand), scaled - fl)) * (1.0 / 255.0);
}

/// Nearest forward intersection distance with a circle of radius [r].
bool circleHit(vec2 o, vec2 d, float r, out float t) {
  float b = dot(o, d);
  float c = dot(o, o) - r * r;
  float disc = b * b - c;
  if (disc < 0.0) return false;
  t = -b + (c <= 0.0 ? sqrt(disc) : -sqrt(disc));
  return (c <= 0.0) || (b <= 0.0);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uResolution;

  // --- view elevation (v axis) -------------------------------------------
  float m = uv.y * 1.1015625 - 0.1015625;
  float theta = (PI * 0.5) * m * abs(m);
  float sinT = sin(theta);
  float cosT = cos(theta);
  vec2 dir2 = vec2(-cosT, sinT);

  // --- sun position along its arc (u axis) --------------------------------
  // The reference's `calSunDir` negates elevation, and every use is of `-sunDir`; the
  // direction *toward* the sun is therefore (-cos e, sin e, 0).
  float e = PI * uv.x;
  vec2 toSun2 = vec2(-cos(e), sin(e));

  // Phase functions depend only on the constant scattering angle along the ray,
  // and `scatter * (weighted / total)` collapses identically to
  // `pRayleigh * rayleigh + vec3(pMie * mieScatter)` — eliminating redundant
  // exp(), sqrt(), and per-channel divisions inside the 30-step march.
  float cosPhase = dot(dir2, toSun2);
  float cos2 = cosPhase * cosPhase;
  float pRayleigh = (3.0 / (16.0 * PI)) * (1.0 + cos2);
  float g = uMieAsymmetry;
  float g2 = g * g;
  float pm = max(1.0 + g2 - 2.0 * g * cosPhase, 1e-4);
  float pMie = (3.0 / (8.0 * PI)) * (1.0 - g2) * (1.0 + cos2) /
               ((2.0 + g2) * pm * sqrt(pm));
  vec3 rayleighPhase = pRayleigh * uRayleighScatter;
  float miePhase = pMie * uMieScatter;

  // --- ray extent ---------------------------------------------------------
  float eyeR = uEyeAltitude + uPlanetRadius;
  vec2 planetOri = vec2(0.0, eyeR);
  vec2 planetDir = vec2(cosT, sinT);
  float endT = 0.0;
  if (!circleHit(planetOri, planetDir, uPlanetRadius, endT)) {
    circleHit(planetOri, planetDir, uAtmosphereRadius, endT);
  }

  // --- march --------------------------------------------------------------
  float negInvRH = -1.0 / uRayleighHeight;
  float negInvMH = -1.0 / uMieHeight;
  float mieExtCoeff = uMieScatter + uMieAbsorb;
  float invOzone = 0.5 / uOzoneThickness;
  float invAtmThick = 1.0 / (uAtmosphereRadius - uPlanetRadius);
  vec2 transTexel = 1.0 / uTransSize;
  float planetR2 = uPlanetRadius * uPlanetRadius;

  vec3 inScatter = vec3(0.0);
  vec3 sumSigmaT = vec3(0.0);
  float dt = endT * (1.0 / float(kStepCount));
  vec2 step2 = dir2 * dt;
  vec2 pos2 = vec2(0.0, eyeR) + 0.5 * step2;

  for (int i = 0; i < kStepCount; i++) {
    float r2 = dot(pos2, pos2);
    float invR = inversesqrt(r2);
    float h = r2 * invR - uPlanetRadius;

    float rDens = exp(h * negInvRH);
    float mDens = exp(h * negInvMH);
    float ozone = max(0.0, 1.0 - abs(h - uOzoneCentre) * invOzone);

    vec3 extinction = uRayleighScatter * rDens + vec3(mieExtCoeff * mDens) +
                      uOzoneAbsorb * ozone;
    vec3 deltaSigmaT = extinction * dt;
    // Transmittance from the eye to the middle of this step.
    vec3 eyeTrans = exp(-sumSigmaT - 0.5 * deltaSigmaT);

    float b = dot(pos2, toSun2);
    float c = r2 - planetR2;
    bool shadowed = (b * b - c >= 0.0) && (c <= 0.0 || b <= 0.0);
    if (!shadowed) {
      float cosZenith = b * invR;
      vec3 sunTrans = sunTransmittance(h, cosZenith, invAtmThick, transTexel);
      vec3 phaseScatter = rayleighPhase * rDens + vec3(miePhase * mDens);
      inScatter += eyeTrans * phaseScatter * sunTrans;
    }

    sumSigmaT += deltaSigmaT;
    pos2 += step2;
  }

  // The LUT is 8-bit, so it stores display-ready values: the reference tonemaps,
  // gamma-encodes and dithers here rather than at display time.
  vec3 color = inScatter * (dt * uSunRadiance);
  color = dither8Bit(vec2(0.5, uv.y), tonemap(color));

  fragColor = vec4(color, 1.0);
}
