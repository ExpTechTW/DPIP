// Night layer — the reference engine's star field.
//
// The star field itself is pre-baked into a tiling RGBA texture
// ([night_field.frag]: R = bright-core stars, G = bright glow, B = medium
// stars, A = faint stars) and sampled here — the CPU-side bake runs once per
// sky size, not per frame. What stays per-frame:
//
//   * the per-star shimmer (`star *= 1.2 + sin(…)·0.6`) — recomputed per cell
//     from the same hashes the bake used, so every star keeps its own phase;
//   * the glow's twinkle gate (`glow *= 0.5 + sin(…)·0.5`) — ditto, bright
//     cells only;
//   * the slow drift (`coord += iTime·0.004`).
//
// The hash grid repeats every 4 cells (`hash22(mod(cellID, numCells))`), and
// the texture tiles via `fract(coord / 4.0)` on the same cycle — sampling is
// exactly equivalent to the original per-pixel field, not an approximation.
//
// There is no moon: the reference's scene has no moon layer at all, and the one this
// file used to draw was invented. There is no Milky Way either: the band this
// file could draw was always handed a strength of 0.
//
// Uniform contract — slots are float indices in declaration order.
//   iResolution  (0..1)  render size in pixels
//   iTime        (2)     animation time (twinkle)
//   iAlpha       (3)     night visibility 0..1 (fades in after sunset)
//   iCloudCover  (4)     0..1 cloud cover, dims the field
//   sampler 0            iStarField — the baked RGBA star texture
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 iResolution;
uniform float iTime;
uniform float iAlpha;
uniform float iCloudCover;

uniform sampler2D iStarField;

out vec4 fragColor;

#define PI 3.14159265
#define TWO_PI 6.28318531

/// Gap between twinkles, in units of 2π (the reference's `TwinkleInterval`).
const float kTwinkleInterval = 40.0;
const float kTwinklePeriod = (2.0 + kTwinkleInterval) * PI;

vec2 hash22(vec2 p) {
  p = vec2(dot(p, vec2(12.9898, 78.233)), dot(p, vec2(26.65125, 83.054543)));
  return fract(sin(p) * 43758.5453);
}

/// The `star *= 1.2 + sin(…)·0.6` shimmer from a precomputed cell center.
float shimmerAt(vec2 center) {
  return 1.2 + sin(center.y * 10.0 + center.x * 71.9 + iTime * 2.0) * 0.6;
}

/// The `star *= 1.2 + sin(…)·0.6` shimmer for the star in [cell].
float shimmer(vec2 cell, float numCells) {
  vec2 rnd = hash22(mod(cell, numCells));
  vec2 offset = rnd * 0.7 + rnd.x * 0.3;
  return shimmerAt(cell + mix(vec2(0.01), vec2(0.99), offset));
}

/// The bright pass's twinkle gate (`glow *= 0.5 + sin(…)·0.5`) from a cell center.
float twinkleAt(vec2 center) {
  float t = center.y * 721.3 + center.x * 37.1 + iTime * 2.0;
  float m = mod(t, kTwinklePeriod);
  // sin(m - PI/2) == -cos(m); outside [0, 2π), phase clamps to 2π where value is 0.
  return m < TWO_PI ? 0.5 - 0.5 * cos(m) : 0.0;
}

void main() {
  vec2 uv = FlutterFragCoord().xy / iResolution;
  float aspect = iResolution.x / max(iResolution.y, 1.0);

  float alpha = clamp(iAlpha, 0.0, 1.0) * (1.0 - 0.85 * clamp(iCloudCover, 0.0, 1.0));
  if (alpha < 0.004) {
    fragColor = vec4(0.0);
    return;
  }

  vec2 coord = (uv * 2.0 - 1.0) * vec2(aspect, 1.0);
  // Very slow drift so the sky feels alive without reading as movement.
  coord.x += iTime * 0.004;

  // Stars thin out toward the horizon, where haze washes them out.
  float horizonFade = smoothstep(0.05, 0.55, 1.0 - uv.y);

  vec3 col = vec3(0.0);

  // --- star field (sampled, per-cell animation) --------------------------
  // The baked texture holds bright-cell world [0,4]; the field repeats on the
  // same 4-cell cycle, so `fract` wraps exactly.
  //
  // Empty texels are exactly 0 (the bake returns 0 off a star). Multiplying
  // by that 0 is a no-op, so the hash and the sin that build a star's phase
  // run only where that channel actually drew something. The horizon weight
  // is the same gate: below it every term is scaled by zero.
  vec2 coordQ = coord * 0.25;
  vec4 field = texture(iStarField, fract(coordQ));

  if (horizonFade > 0.0) {
    if (field.r > 0.0 || field.g > 0.0) {
      vec2 cell4 = floor(coordQ);
      vec2 rnd = hash22(mod(cell4, 4.0));
      vec2 offset = rnd * 0.7 + rnd.x * 0.3;
      float bright = 0.0;
      if (field.r > 0.0) {
        bright += field.r * shimmerAt(cell4 + mix(vec2(0.01), vec2(0.99), offset));
      }
      if (field.g > 0.0) {
        bright += field.g * twinkleAt(cell4 + mix(vec2(0.1), vec2(0.9), offset));
      }
      col += vec3(0.74, 0.74, 0.74) * bright;
    }
    if (field.b > 0.0) {
      col += vec3(0.97, 0.85, 0.80) * (field.b * shimmer(floor(coord * 0.125), 8.0));
    }
    if (field.a > 0.0) {
      col += vec3(0.85, 0.90, 1.00) * (field.a * shimmer(floor(coord * 0.0625), 16.0));
    }
  }

  col *= alpha * horizonFade;
  float a = clamp(max(col.r, max(col.g, col.b)), 0.0, 1.0);
  if (a < 0.003) {
    fragColor = vec4(0.0);
    return;
  }

  // Additive-over-sky look via premultiplied output.
  fragColor = vec4(col, a);
}
