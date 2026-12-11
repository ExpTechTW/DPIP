// Moon **display** shader — the real Moon, lit for a given phase.
//
// The surface is not invented here. It is NASA/GSFC's CGI Moon Kit: a colour
// map built from over 100,000 Lunar Reconnaissance Orbiter Wide Angle Camera
// images, and an elevation map from the LOLA laser altimeter. Procedural
// craters can be made to look plausible but never look like *this* Moon —
// Tycho's rays, Mare Tranquillitatis, Copernicus and Grimaldi are recognised,
// not evaluated, and getting them wrong is the whole difference between "a
// moon" and "the Moon".
//
// What makes it read as a sphere rather than a printed disc:
//
//   1. **Orthographic sphere lookup.** Each pixel of the disc is turned into a
//      point on a unit sphere, then into latitude/longitude, then into a
//      texel of the equirectangular map. That is what compresses features
//      toward the limb — a flat texture lookup leaves the maria the same size
//      at the edge as at the centre, which the eye reads immediately as a
//      sticker.
//   2. **Relief from real elevation.** Normals are finite-differenced from the
//      height map in *surface* space and rotated into view space, so the
//      shading of a crater depends on where it sits on the globe. Under
//      grazing light near the terminator this is what throws the long shadows
//      that make the phase look three-dimensional.
//   3. **Lommel-Seeliger scattering, not Lambert.** Lunar regolith is
//      backscattering: a Lambert sphere darkens steadily toward the limb, but
//      the real full Moon is famously *flat* and bright all the way to the
//      edge. The L/(L+V) term is the standard first-order fix and is the
//      single biggest reason a rendered full moon looks wrong or right.
//   4. **Opposition surge.** Near full, shadows hide behind the grains that
//      cast them and the disc brightens sharply — a few degrees wide, and very
//      characteristic.
//   5. **Earthshine.** The night side is not black: it is lit by a nearly full
//      Earth, blue-grey, strongest around new moon.
//   6. **The observer's tilt.** The pole and the terminator are placed by two
//      *independent* bearings supplied from Dart, not by assuming north is up
//      and the terminator vertical. Seen from Taiwan the crescent is rolled,
//      and near the horizon it lies on its back; the two angles also differ
//      from each other by up to ~30°, because the Sun sits on the ecliptic
//      while the Moon's axis follows the equator.
//
// Uniform contract — slots are float indices in declaration order.
//   iResolution (0..1)  draw size in pixels
//   iPhase      (2)     phase angle in radians, 0 = new, π = full
//   iLibration  (3..4)  sub-earth longitude/latitude offset, radians
//   iNorthRoll  (5)     screen bearing of the Moon's north pole, radians,
//                       measured from straight up and increasing clockwise
//   iLimb       (6)     screen bearing of the lit limb, same convention
//   iColor      (s0)    equirectangular colour map, 0° longitude centred
//   iHeight     (s1)    equirectangular elevation map, greyscale
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 iResolution;
uniform float iPhase;
uniform vec2 iLibration;
uniform float iNorthRoll;
uniform float iLimb;
uniform sampler2D iColor;
uniform sampler2D iHeight;

out vec4 fragColor;

const float PI = 3.14159265359;
const float INV_PI = 0.31830988618;
const float INV_TWO_PI = 0.15915494309;
const float kStep = 0.004;
// 1 / sqrt(1 + kStep^2): unit sphere step normalization factor.
const float kInvStepLen = 0.9999920001;

/// Equirectangular texel for a point on the unit sphere, in surface space.
///
/// The maps are centred on 0° longitude — the middle of the near side — so the
/// centre of the disc must land on u = 0.5. `+z` points at the viewer, hence
/// `atan(x, z)`: negating z instead would centre the disc on ±180° and quietly
/// render the *far* side, which is the same brightness and the wrong Moon.
vec2 sphereUv(vec3 p) {
  float lon = atan(p.x, p.z);
  float lat = asin(clamp(p.y, -1.0, 1.0));
  return vec2(lon * INV_TWO_PI + 0.5, 0.5 - lat * INV_PI);
}

float heightAt(vec3 p) { return texture(iHeight, sphereUv(p)).r; }

/// Screen space to the Moon's own frame.
///
/// Two rotations. The first rolls about the line of sight so the Moon's north
/// pole ends up where the observer actually sees it. The second is the
/// libration: the Moon rocks a few degrees each month, showing a little around
/// each limb in turn, and iLibration is the selenographic point facing Earth —
/// so this brings that point to the centre of the disc. The six angles are
/// uniforms; the caller computes each once and every vector shares them.
vec3 toMoonFrame(vec3 v, float cr, float sr, float cl, float sl, float cb,
                 float sb) {
  vec3 r = vec3(cr * v.x - sr * v.y, sr * v.x + cr * v.y, v.z);
  float ex = -sl * r.x + cl * r.z;
  return vec3(cl * r.x + sl * r.z, cb * r.y + sb * ex, cb * ex - sb * r.y);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / iResolution;
  vec2 p = uv * 2.0 - 1.0;
  // Flip y: screen y grows downward, the sphere's north is up.
  p.y = -p.y;

  float r2 = dot(p, p);
  if (r2 >= 1.0) {
    fragColor = vec4(0.0);
    return;
  }
  // Anti-aliased limb, one pixel wide in screen terms.
  float px = 2.0 / iResolution.y;
  float limb = 1.0 - smoothstep(1.0 - px * 1.5, 1.0, sqrt(r2));

  // Screen-space normal of the visible hemisphere: the disc *is* the sphere
  // seen orthographically, so z falls out of x and y.
  vec3 view = vec3(p, sqrt(1.0 - r2));

  // Everything below is done in the Moon's own frame. Rotating the *light* and
  // the *eye* into it, rather than rotating a tangent basis back out of it,
  // keeps one frame in play: dot products are rotation-invariant, so the
  // shading is identical and there is no half-transformed vector to get wrong.
  // The six angles are uniforms — one sin/cos pair each, shared by the
  // surface, the sun and the eye.
  float cr = cos(iNorthRoll), sr = sin(iNorthRoll);
  float cl = cos(iLibration.x), sl = sin(iLibration.x);
  float cb = cos(iLibration.y), sb = sin(iLibration.y);
  vec3 surf = toMoonFrame(view, cr, sr, cl, sl, cb, sb);
  vec3 albedo = texture(iColor, sphereUv(surf)).rgb;

  // Relief: sample the elevation along two tangents of the sphere and tilt the
  // normal by the slope. In surface space, so a crater near the limb is shaded
  // by its own geometry rather than by its screen position.
  vec3 tangentU = normalize(vec3(surf.z, 0.0, -surf.x) + vec3(1e-5));
  vec3 tangentV = cross(surf, tangentU);
  vec3 du = tangentU * kStep;
  vec3 dv = tangentV * kStep;
  float hU = heightAt((surf + du) * kInvStepLen) -
             heightAt((surf - du) * kInvStepLen);
  float hV = heightAt((surf + dv) * kInvStepLen) -
             heightAt((surf - dv) * kInvStepLen);
  // Relief is exaggerated: at true scale the Moon is smoother than a billiard
  // ball and would show nothing at this size.
  const float relief = 9.0;
  vec3 n = normalize(surf - relief * (hU * tangentU + hV * tangentV));

  // Sun direction, built in screen space and then carried into the Moon's
  // frame. θ = 0 puts it behind the Moon (new) and θ = π in front (full);
  // in between, its in-plane direction is the bright limb's screen bearing —
  // measured from straight up, clockwise, so x = sin and y = cos.
  float sp = sin(iPhase), cp = cos(iPhase);
  float sLimb = sin(iLimb), cLimb = cos(iLimb);
  vec3 sun = toMoonFrame(vec3(sp * sLimb, sp * cLimb, -cp),
                         cr, sr, cl, sl, cb, sb);
  vec3 eye = vec3(sl, sb * cl, cb * cl);

  float mu0 = dot(n, sun);   // cos(incidence)
  float mu = dot(n, eye);    // cos(emission)

  // Lommel-Seeliger: bright to the limb, unlike Lambert.
  float scatter = mu0 > 0.0 ? mu0 / max(mu0 + mu, 0.05) : 0.0;

  // Opposition surge — a narrow brightening as the phase angle goes to zero.
  float alpha = PI - iPhase;
  float surge = 1.0 + 0.55 * exp(-abs(alpha) * (1.0 / 0.12));

  // Terminator softening: the Sun is half a degree wide, so the shadow edge is
  // not a razor line.
  float terminator = smoothstep(-0.06, 0.10, mu0);

  // Earthshine: a nearly full Earth lights the night side around new moon.
  float earthshine = 0.0275 * (1.0 + cp) * (1.0 - terminator);
  vec3 col = albedo * (vec3(scatter * surge * terminator * 1.55) +
                       vec3(0.45, 0.55, 0.85) * earthshine);

  fragColor = vec4(col, limb);
}
