// Rain on the glass — droplets clinging to a card's face, refracting it.
//
// Hung on the card as a `RenderEffect`, so what bends is the card's own
// pixels: text visibly warps behind a bead rather than having a droplet drawn
// flat on top of it.
//
// What it does, in order:
//   • builds a droplet coverage field `c` from two layers — static beads that
//     fade in and out in place, and running beads that slide down the glass
//   • samples the field once more one step to the right, and takes the pair
//     `(c - cx, cx - c)` as a surface gradient
//   • offsets the texture lookup by that gradient — that displacement *is* the
//     refraction; there is no lighting term, the specular block is dead code
//   • `mix`es between the untouched pixel and the refracted one by `uAlpha`
//
// Two details that are easy to lose and both matter:
//   • `if (c > 0.001)` — pixels with no droplet on them are passed through
//     untouched rather than being refracted by a zero gradient.
//   • `mod(uTime * 0.46, 5.0)` — the clock wraps every five seconds, so the
//     field never drifts into the range where the hash loses precision.
//
// The coordinate frame is **not** the filtered view. `uResolution` is a
// hard-coded 1080×1080, set once and never updated for any view. Every bead
// size, the field's centring, and the refraction displacement are computed
// against that fixed frame in device pixels, which is why a bead is the same
// physical size on every card. Deriving the frame from the filtered widget's
// own size — as an earlier version did — shrinks the beads by the card/screen
// ratio. The engine-fed input size ([uSize]) is used only to normalise the
// texture lookups.
//
// Uniform contract — slots are float indices in declaration order.
//   uSize             (0..1) input texture size — SET BY THE ENGINE, not us
//   uResolution       (2..3) the fixed 1080×1080 frame, in device pixels
//   uTime             (4)    animation time (seconds)
//   uStaticDropSize   (5)    static bead scale (larger = fewer, bigger)
//   uStaticDropAmount (6)    static bead coverage
//   uStaticDropSpeed  (7)    how fast static beads appear and fade
//   uRunningDropSize  (8)    running bead scale
//   uRunningDropAmount(9)    running bead coverage
//   uRunningDropSpeed (10)   how fast running beads slide
//   uAlpha            (11)   effect strength, 0 passes the content through
//   sampler 0: uTex          the content being filtered — SET BY THE ENGINE
#include <flutter/runtime_effect.glsl>

precision mediump float;

uniform vec2 uSize;
uniform vec2 uResolution;
uniform float uTime;
uniform float uStaticDropSize;
uniform float uStaticDropAmount;
uniform float uStaticDropSpeed;
uniform float uRunningDropSize;
uniform float uRunningDropAmount;
uniform float uRunningDropSpeed;
uniform float uAlpha;
/// 0 refracts the card using [uField]. 1 writes the droplet coverage (R) and
/// the coverage one gradient step to the right (G) into a 256² bake.
uniform float uMode;
uniform sampler2D uTex;
uniform sampler2D uField;

out vec4 fragColor;

/// The grid the running beads live on. Written out as a literal in the shipped
/// shader; it is the `vec2(6, 1) * 3` of the older revision.
const vec2 kGrid = vec2(18.0, 3.0);

vec3 N13(float p) {
  vec3 p3 = fract(vec3(p) * vec3(0.1031, 0.11369, 0.13787));
  p3 += dot(p3, p3.yzx + 19.19);
  return fract((p3.xxy + p3.yzz) * p3.zyx);
}

float N(float t) {
  return fract(sin(t * 12345.564) * 7658.76);
}

float Saw(float b, float t) {
  return smoothstep(0.0, b, t) * smoothstep(1.0, b, t);
}

/// Per-cell noise for the running layer, hoisted out of the layer itself so the
/// gradient probe below re-uses it instead of re-hashing.
vec4 GenDropLayerN(vec2 uv, float t, float invRunSize) {
  t *= uRunningDropSpeed;
  uv *= invRunSize;
  uv.y += t * 0.55;

  vec2 id = floor(uv * kGrid);
  float colShift = N(id.x);
  uv.y += colShift;
  id = floor(uv * kGrid);
  vec3 n = N13(id.x * 35.2 + id.y * 2376.1);
  return vec4(n, colShift);
}

float DropLayer2(vec2 uv, float x, float dropY, float yShift, float invRunSize) {
  float oldY = uv.y;
  uv *= invRunSize;
  uv.y += yShift;

  vec2 st = fract(uv * kGrid) - vec2(0.5, 0.0);
  vec2 dVec = (st - vec2(x, dropY)) * vec2(1.0, 6.0);
  float d2 = dot(dVec, dVec);
  float mainDrop = d2 < 0.16 ? smoothstep(0.4, 0.0, sqrt(d2)) : 0.0;

  float shed = 0.0;
  float dy = st.y - dropY;
  if (dy > -0.02) {
    float dropRowY = fract(oldY * 10.0) + (st.y - 0.5);
    vec2 ddVec = st - vec2(x, dropRowY);
    float dd2 = dot(ddVec, ddVec);
    if (dd2 < 0.09) {
      float r = sqrt(smoothstep(1.0, dropY, st.y));
      float trailFront = smoothstep(-0.02, 0.02, dy);
      shed = smoothstep(0.3, 0.0, sqrt(dd2)) * r * trailFront;
    }
  }
  return mainDrop + shed;
}

vec3 GenStaticLayerN(vec2 uv, float invStaticSize) {
  vec2 id = floor(uv * invStaticSize);
  return N13(id.x * 107.45 + id.y * 3543.654);
}

float StaticDrops(vec2 uv, vec2 p, float invStaticSize, float staticScale) {
  uv = fract(uv * invStaticSize) - 0.5;
  vec2 dp = uv - p;
  float d2 = dot(dp, dp);
  if (d2 >= 0.09) return 0.0;
  return smoothstep(0.3, 0.0, sqrt(d2)) * staticScale;
}

float Drops(vec2 uv, vec2 staticP, float invStaticSize, float staticScale,
            float runX, float runY, float runYShift, float invRunSize,
            float runScale) {
  float s = StaticDrops(uv, staticP, invStaticSize, staticScale);
  float m1 = DropLayer2(uv, runX, runY, runYShift, invRunSize) * runScale;
  return smoothstep(0.3, 1.0, s + m1);
}

void main() {
  vec2 xy = FlutterFragCoord().xy;

  if (uMode > 0.5) {
    // The coverage bake is a 256² image of the fixed 1080 frame. Map its pixels
    // onto that frame before the field is built; the refract pass keeps the
    // real fragment coordinate and only samples the bake.
    xy = xy / uSize * uResolution;

    // All in the fixed 1080-frame, exactly as shipped.
    vec2 UV = xy / uResolution;
    vec2 uv = (xy - 0.5 * uResolution) / uResolution.y;
    uv.y = 1.0 - uv.y;

    // Wraps every five seconds — see the note at the top.
    float t = mod(uTime * 0.46, 5.0);
    float rainAmount = sin(UV.x * UV.y) * 0.3 + 0.7;
    float staticDrops = smoothstep(-0.5, 1.0, rainAmount) * 2.0;

    float invStaticSize = 40.0 / uStaticDropSize;
    float invRunSize = 1.0 / uRunningDropSize;
    vec4 dropN = GenDropLayerN(uv, t, invRunSize);
    vec3 staticN = GenStaticLayerN(uv, invStaticSize);

    // Cell-invariant terms shared between the centre probe `c` and the right
    // gradient probe `cx`.
    vec2 staticP = (staticN.xy - 0.5) * 0.7;
    float staticScale =
        Saw(0.025, fract(t * 1.2 * uStaticDropSpeed + staticN.z)) *
        fract(staticN.z * 10.0) * staticDrops * uStaticDropAmount;
    float runT = t * 1.85 * uRunningDropSpeed;
    float runX = (dropN.x - 0.5) * 0.7;
    float runY = (Saw(0.9, fract(runT + dropN.z)) - 0.5) * 0.9 + 0.5;
    float runYShift = runT * 0.55 + dropN.w;
    float runScale = rainAmount * uRunningDropAmount;

    float c = Drops(uv, staticP, invStaticSize, staticScale, runX, runY,
                    runYShift, invRunSize, runScale);
    // The refract pass only reads `cx` when `c > 0.001` (below that, R
    // quantises to 0 in the 8-bit bake), so skip the second probe on dry space.
    float cx = c > 0.001
                   ? Drops(uv + vec2(0.0005, 0.0), staticP, invStaticSize,
                           staticScale, runX, runY, runYShift, invRunSize,
                           runScale)
                   : 0.0;
    fragColor = vec4(c, cx, 0.0, 1.0);
  } else {
    // The OpenGL ES backend hands image filters a y-flipped texture, so the
    // sampler needs the mirrored row. The **field** must not be mirrored with
    // it: keep the two coordinates separate.
    vec2 texXY = xy;
#if defined(IMPELLER_TARGET_OPENGLES) && !defined(IMPELLER_OPENGLES_UNFLIPPED_DEPRECATED)
    texXY.y = uSize.y - xy.y;
#endif
    vec2 fieldUv = clamp(xy / uResolution, vec2(0.0), vec2(1.0));
    vec2 baked = texture(uField, fieldUv).rg;
    float c = baked.x;
    float cx = baked.y;

    vec2 invSize = 1.0 / uSize;
    vec4 uiColor = texture(uTex, texXY * invSize);
    if (c > 0.001) {
      vec2 n = vec2(c - cx, cx - c);
      // `uTex.eval(texUV * uResolution)`: the displacement is `n` in the
      // 1080-frame, i.e. `n * uResolution` device pixels.
      vec2 refracted = texXY + n * uResolution;
      vec4 rainDropColor = texture(uTex, refracted * invSize);
      float alpha = smoothstep(0.0, 2.0, uTime);
      fragColor = mix(uiColor, rainDropColor, uAlpha * alpha);
    } else {
      fragColor = uiColor;
    }
  }
}
