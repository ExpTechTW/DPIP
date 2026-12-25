// Fog — banks of it drifting across the lower sky, over an even veil.
//
// The fog look used to be a keyframe table and a cloud fade: a grey gradient
// that did not move. Fog is the one weather whose whole character is depth —
// near things clear, far things gone, the boundary crawling — so this layer
// stacks five sheets of noise from far to near. A near sheet is coarser,
// faster and sits lower than a far one, and that parallax is what turns flat
// noise into a volume. It is the cheap equivalent of marching a ray through
// the bank: each sheet is one step, and its opacity is that step's density.
//
// Under the sheets lies a veil that thickens toward the ground and never
// moves. It is what takes the contrast out of the clouds and the horizon; the
// sheets alone would read as smoke in front of a clear day.
//
// The colour is the sky's own, near the horizon ([iColor], read back from the
// sky LUT by the painter), so the fog is lit by the hour it sits in — white at
// noon, slate at dusk — and a lightning flash ([iFlash]) lights it from
// inside.
//
// Drawn into the cloud deck, not the per-frame pass: the deck is rasterised
// at 0.4x and twelve times a second, and fog moves slowly enough that neither
// shows.
//
// Uniform contract — slots are float indices in declaration order.
//   iResolution (0..1) render size in pixels
//   iTime       (2)    animation time (seconds)
//   iDensity    (3)    0..1, how thick the fog is
//   iWind       (4)    0..1, how fast the banks drift
//   iFlash      (5)    0..1, lightning lighting the fog
//   iColor      (6..8) the sky near the horizon
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 iResolution;
uniform float iTime;
uniform float iDensity;
uniform float iWind;
uniform float iFlash;
uniform vec3 iColor;

out vec4 fragColor;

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
  vec2 p = vec2(uv.x * iResolution.x / max(iResolution.y, 1.0), uv.y);
  float t = iTime * (0.02 + 0.06 * iWind);

  float banks = 0.0;
  for (int i = 0; i < 5; i++) {
    float k = float(i);
    // 0 at the far sheet, 1 at the near one.
    float depth = k * 0.25;
    float reach = smoothstep(mix(0.05, 0.38, depth), mix(0.7, 1.0, depth),
                             uv.y);
    // Each sheet starts lower than the one behind it. Above its top edge it
    // adds nothing, so its noise is not worked out there.
    if (reach > 0.0) {
      float scale = mix(3.2, 1.3, depth);
      vec2 q = vec2(p.x * scale + t * mix(0.6, 2.2, depth) + k * 13.7,
                    p.y * scale * 1.9 - t * 0.15 + k * 5.3);
      float sheet = smoothstep(0.34, 0.66, fbm(q));
      banks += sheet * reach * mix(0.24, 0.42, depth);
    }
  }

  float veil = 0.1 + 0.22 * smoothstep(0.25, 1.0, uv.y);
  float a = clamp((veil + banks) * density, 0.0, 0.96);
  vec3 color = iColor * (1.0 + 0.6 * clamp(iFlash, 0.0, 1.0));
  fragColor = vec4(clamp(color, 0.0, 1.0) * a, a); // premultiplied
}
