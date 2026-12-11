// Transmittance LUT — stage 1 of the atmospheric sky pipeline.
//
// The pipeline is the standard precomputed-scattering one: Bruneton & Neyret,
// "Precomputed Atmospheric Scattering" (EGSR 2008), in the LUT arrangement of
// Hillaire, "A Scalable and Production Ready Sky and Atmosphere Rendering
// Technique" (EGSR 2020). The medium's coefficients in `SkyConstants` are that
// paper's standard Earth atmosphere.
//
// For every (altitude, sun-zenith) pair it integrates the optical depth of
// the atmosphere along the ray leaving that point, and stores
// `exp(-opticalDepth)` — the fraction of sunlight that survives the trip.
// Stage 2 (`sky_lut.frag`) samples this to know how much sun reaches each
// point it marches through, which is what makes sunsets redden correctly
// instead of being tinted by hand.
//
// The medium is the standard three-component model: Rayleigh (air molecules,
// exponential falloff, the blue), Mie (aerosols/haze, sharper falloff, the
// white glare), and an ozone absorption band (a tent centred in the
// stratosphere) which is what keeps a clear zenith from going muddy.
// Distances are metres and coefficients 1/m.
//
// LUT layout:
//   u = altitude / atmosphereThickness
//   v = 0.5 + 0.5 * cos(zenith)
//
// This is baked once per atmosphere change (never per frame) — see
// `sky_lut.dart`.
//
// Uniform contract — slots are float indices in declaration order
// (vec3 = 3 slots, vec2 = 2, float = 1). See shaders/README.md.
//   uResolution       (0..1)  LUT size in pixels
//   uRayleighScatter  (2..4)  Rayleigh scattering coefficient (1/m)
//   uOzoneAbsorb      (5..7)  ozone absorption coefficient (1/m)
//   uRayleighHeight   (8)     Rayleigh scale height (m)
//   uMieScatter       (9)     Mie scattering coefficient (1/m)
//   uMieAbsorb        (10)    Mie absorption coefficient (1/m)
//   uMieHeight        (11)    Mie scale height (m)
//   uOzoneCentre      (12)    ozone layer centre altitude (m)
//   uOzoneThickness   (13)    ozone layer half-thickness (m)
//   uPlanetRadius     (14)    planet radius (m)
//   uAtmosphereRadius (15)    atmosphere outer radius (m)
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uResolution;
uniform vec3 uRayleighScatter;
uniform vec3 uOzoneAbsorb;
uniform float uRayleighHeight;
uniform float uMieScatter;
uniform float uMieAbsorb;
uniform float uMieHeight;
uniform float uOzoneCentre;
uniform float uOzoneThickness;
uniform float uPlanetRadius;
uniform float uAtmosphereRadius;

out vec4 fragColor;

/// Samples along the ray. Constant so the loop unrolls on every backend
/// (Impeller rejects
/// uniform-bounded loops).
const int kStepCount = 20;

/// Distance from [origin] along [dir] to a sphere of radius [r], given
/// precomputed `b = dot(origin, dir)` and `o2 = dot(origin, origin)`.
float raySphere(float b, float o2, float r) {
  float c = o2 - r * r;
  float disc = b * b - c;
  if (disc < 0.0) return -1.0;
  float sq = sqrt(disc);
  float t0 = -b - sq;
  float t1 = -b + sq;
  if (t1 < 0.0) return -1.0;
  return t0 >= 0.0 ? t0 : t1;
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uResolution;

  float thickness = uAtmosphereRadius - uPlanetRadius;
  float r0 = uPlanetRadius + uv.x * thickness;
  // v encodes cos(zenith): 0 → straight down, 1 → straight up.
  float cosZenith = clamp(uv.y * 2.0 - 1.0, -1.0, 1.0);
  float sinZenith = sqrt(max(0.0, 1.0 - cosZenith * cosZenith));

  vec2 origin = vec2(0.0, r0);
  vec2 dir = vec2(sinZenith, cosZenith);

  // origin = (0, r0), so dot(origin, dir) = r0 * cosZenith and dot(o, o) = r0^2.
  float b = r0 * cosZenith;
  float o2 = r0 * r0;

  // A ray that hits the ground is fully blocked; otherwise it exits the top.
  float ground = raySphere(b, o2, uPlanetRadius);
  float distance = ground > 0.0
      ? ground
      : max(raySphere(b, o2, uAtmosphereRadius), 0.0);

  float negInvRH = -1.0 / uRayleighHeight;
  float negInvMH = -1.0 / uMieHeight;
  float mieExt = uMieScatter + uMieAbsorb;
  float invOzone = 0.5 / uOzoneThickness;

  vec3 opticalDepth = vec3(0.0);
  float dt = distance * (1.0 / float(kStepCount));
  vec2 stepV = dir * dt;
  vec2 p = origin + 0.5 * stepV;
  for (int i = 0; i < kStepCount; i++) {
    // Midpoint rule — a full step's worth of extinction at the step centre.
    float h = length(p) - uPlanetRadius;
    float ozoneFalloff = max(0.0, 1.0 - abs(h - uOzoneCentre) * invOzone);
    opticalDepth += uRayleighScatter * exp(h * negInvRH) +
                    vec3(mieExt * exp(h * negInvMH)) +
                    uOzoneAbsorb * ozoneFalloff;
    p += stepV;
  }

  fragColor = vec4(exp(-opticalDepth * dt), 1.0);
}
