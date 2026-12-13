// Blowing sand — a wall of dust streaming across the sky.
//
// The sand look used to be the sandy keyframes under a flat dust-coloured
// haze: the right colour, standing still. A dust storm is the opposite of
// still, and what the eye reads as "sand in wind" is two motions at once — a
// slow wall rolling over itself, and fast streamers torn off its face. One
// scrolling noise cannot do both: it only slides.
//
// So the noise is warped by itself, twice. `q` is a slow field; `r` is a
// field looked up at `p + kWarp q` and moving faster; the result is looked up
// at `p + kWarp r` and moving faster again. Each level drags the one above it,
// so the pattern folds and curls instead of translating — the slow level is
// the wall, the fast one the streamers on it. The lookup is stretched along
// the wind, which is what turns the curls into streamers rather than puffs.
//
// On top, one thin fast layer of grain close to the lens.
//
// The colour is the sky's own near the horizon ([iColor]) — the sandy
// keyframes already make that an ochre — darkened in the folds and lightened
// on the crests. Like the fog, this is drawn into the cloud deck.
//
// Uniform contract — slots are float indices in declaration order.
//   iResolution (0..1) render size in pixels
//   iTime       (2)    animation time (seconds)
//   iDensity    (3)    0..1, how thick the dust is
//   iWind       (4)    0..1, how fast it streams
//   iColor      (5..7) the sky near the horizon
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 iResolution;
uniform float iTime;
uniform float iDensity;
uniform float iWind;
uniform vec3 iColor;

out vec4 fragColor;

/// How far each level of noise drags the next. Enough to fold the pattern;
/// much more and the folds sharpen into the veins of marble, which is a
/// liquid, not dust.
const float kWarp = 1.5;

float hash21(vec2 p) {
  p = fract(p * vec2(0.1031, 0.1030));
  p += dot(p, p.yx + 33.33);
  return fract((p.x + p.y) * p.y);
}

float vnoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = p - i;
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
             mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
             f.y);
}

float fbm(vec2 p) {
  float sum = 0.0;
  float amp = 0.5;
  for (int i = 0; i < 4; i++) {
    sum += amp * vnoise(p);
    p = p * 2.03 + vec2(17.1, 9.2);
    amp *= 0.5;
  }
  return sum;
}

void main() {
  vec2 uv = FlutterFragCoord().xy / iResolution;
  float density = clamp(iDensity, 0.0, 1.0);
  float aspect = iResolution.x / max(iResolution.y, 1.0);
  // Stretched along the wind.
  vec2 p = vec2(uv.x * aspect * 0.9, uv.y * 4.4);
  float t = iTime * (0.25 + 0.6 * iWind);

  vec2 q = vec2(fbm(p + vec2(t * 0.35, 0.0)),
                fbm(p + vec2(5.2 + t * 0.3, 1.3)));
  vec2 r = vec2(fbm(p + kWarp * q + vec2(1.7 + t * 1.1, 9.2)),
                fbm(p + kWarp * q + vec2(8.3 + t * 0.9, 2.8)));
  float f = fbm(p + kWarp * r + vec2(t * 1.6, 0.0));

  // Grain close to the lens: thin, long and much faster than the wall.
  float grain = vnoise(vec2(p.x * 5.0 + t * 9.0, uv.y * 46.0));
  grain = smoothstep(0.72, 0.98, grain) * 0.1;

  float crest = smoothstep(0.25, 0.8, f);
  vec3 color = iColor * mix(0.78, 1.14, crest);
  // The folds take a redder, darker cast than the crests.
  color *= mix(vec3(1.0), vec3(1.06, 0.95, 0.82), clamp(dot(q, q), 0.0, 1.0));
  color += iColor * grain;

  float a = (0.5 + 0.4 * smoothstep(0.2, 0.85, f + 0.25 * uv.y) + grain) *
            density;
  a = clamp(a, 0.0, 0.96);
  fragColor = vec4(clamp(color, 0.0, 1.0) * a, a); // premultiplied
}
