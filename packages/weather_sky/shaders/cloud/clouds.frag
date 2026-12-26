// Cloud sprite — a port of the reference engine's cloud shader.
//
// The reference's clouds are authored volumetric sprites with baked normal maps drawn
// as 3D quads, not procedural noise. Reproducing them procedurally is what the
// first attempt at this got wrong: an fbm field reads as marble, never as
// cauliflower. So this shader shades one sprite, and the Dart layer places and
// draws the instances — which is exactly the division the original engine has.
//
// The sprite is the reference's two-part layout (`TEXTURE_PART_NUM 2.0`):
//
//     top half     normal map     RGB = normal * 0.5 + 0.5, A = 255
//     bottom half  R = depth from the silhouette edge
//                  G = backness (far side of the cloud)
//                  B = inner-glow mask
//                  A = coverage
//
// The channel order deviates from the reference's on one point, and it matters:
// The reference keeps coverage in B and uploads raw ASTC, but Flutter **premultiplies
// every image at decode**. An alpha channel holding anything but coverage
// therefore silently multiplies RGB toward zero — which is exactly what made
// the first attempt at this render almost invisible. Coverage lives in A, and
// the other channels are divided back out below.
//
// The lighting is the environment-light model, and it is the part worth
// porting: cloud colour is not authored, it is *sampled from the sky LUT* at a
// set of probes. The probes sit in the visible band of sky near the horizon,
// so the cloud body is literally the colour of the sky it is seen against,
// and that is why the clouds agree with the sky at every hour with no palette
// to maintain. What makes them white rather than sky-coloured is `iWarmth`:
// by day the lights are mixed toward warm sunlight, and a blue body plus a
// warm light sums to white on the lit face.
//
// The probes do not depend on the pixel, so the Dart side reads them out of a
// CPU copy of the LUT once per keyframe and passes colours; this shader never
// samples the LUT.
//
// Four directional lights are dotted against the normal, as in the original —
// the fourth being `iLightDir0` with its z mirrored, which is what lights the
// cloud from behind and produces silver linings on thin edges (`backMulti`).
//
// Uniform contract — slots are float indices in declaration order.
//   iSpriteSize   (0..1)   sprite size in pixels (full, both halves)
//   iLightDir0    (2..4)   sun direction, in the sprite's normal space
//   iLightDir1    (5..7)   ground-bounce direction
//   iLightDir2    (8..10)  ambient direction
//   iIntensity    (11..13) authored strength of the sun, ground and ambient
//   iBaseGain     (14)     gain on the body colour
//   iWarmth       (15)     warm-sunlight mix (the reference's `whitePer`)
//   iOpacity      (16)     instance opacity
//   iSunReach     (17)     how much of iIntensity reaches this instance, 0..1
//   iEdge         (18..19) soft-edge start and end, in sprite depth
//   iProgress     (20)     deck reveal 0..2 (the reference's `uProgress`)
//   iSmooth       (21)     reveal softness (the reference's `uSmooth`)
//   iCloudDepth   (22)     depth weighting 0..1
//   iFogDensity   (23)     haze blending the sprite toward the sky
//   iInner        (24)     internal illumination 0..1 (lightning inside)
//   iErosion      (25..26) edge-noise phase and strength
//   iSeam         (27)     one sprite texel in v, the guard between the halves
//   iBaseSky      (28..30) sky at the body's probe
//   iHazeSky      (31..33) sky at the haze probe
//   iSunLit       (34..36) sun light, warm mix and fog already applied
//   iGroundLit    (37..39) ground light, same
//   iAmbientLit   (40..42) ambient light, same
//   iBackSky      (43..45) sun-probe sky for the thin-edge light; its gain
//                          stays here because it changes per pixel
//   sampler 0: iSprite     the cloud sprite, bound with linear filtering
#include <flutter/runtime_effect.glsl>

precision mediump float;

uniform vec2 iSpriteSize;
uniform vec3 iLightDir0;
uniform vec3 iLightDir1;
uniform vec3 iLightDir2;
uniform vec3 iIntensity;
uniform float iBaseGain;
uniform float iWarmth;
uniform float iOpacity;
uniform float iSunReach;
uniform vec2 iEdge;
uniform float iProgress;
uniform float iSmooth;
uniform float iCloudDepth;
uniform float iFogDensity;
uniform float iInner;
uniform vec2 iErosion;
uniform float iSeam;
uniform vec3 iBaseSky;
uniform vec3 iHazeSky;
uniform vec3 iSunLit;
uniform vec3 iGroundLit;
uniform vec3 iAmbientLit;
uniform vec3 iBackSky;
uniform sampler2D iSprite;

out vec4 fragColor;

#define ONE_OVER_PI 0.3183098861837907

/// The reference's `calcDepthAlpha` — the deck reveal sweeps a band through the
/// sprite's depth channel, so a cloud materialises front-to-back.
/// `(depth - ((1 + s - p) - s)) / s` simplifies identically to `(depth + p - 1) / s`.
float calcDepthAlpha(float depth) {
  return clamp((depth + clamp(iProgress, 0.0, 1.0) - 1.0) / max(iSmooth, 1e-4),
               0.0, 1.0);
}

// The hash multiplies into the tens of thousands, which a 16-bit mediump
// float cannot hold: on a GPU that honours mediump it returns bands, not
// noise. Everything on the way to it is therefore highp.
highp float hash(highp vec2 p) {
  highp vec3 q = fract(vec3(p.xyx) * 0.1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

highp float valueNoise(highp vec2 p) {
  highp vec2 i = floor(p);
  highp vec2 f = p - i;
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

/// What eats the rim, 0..1. The reference reads a noise texture here; two
/// octaves of value noise drifting against each other do the same job and let
/// the wisps turn over slowly instead of being frozen onto the sprite.
float erosion(highp vec2 uv) {
  highp float phase = iErosion.x;
  highp vec2 p = uv * vec2(7.0, 4.0);
  float n = valueNoise(p + vec2(phase, phase * 0.6)) * 0.62 +
            valueNoise(p * 2.3 - vec2(phase * 0.7, phase * 1.1)) * 0.38;
  return smoothstep(0.22, 0.78, n);
}

void main() {
  // The sprite's two halves, addressed exactly as the reference's vertex shader does.
  highp vec2 uv = FlutterFragCoord().xy / iSpriteSize;
  // Keep each half's v inside its own band by a texel, so the sampler's
  // bilinear taps never straddle the seam and pull the other half's data
  // across it.
  vec2 albedoUv = vec2(uv.x, clamp(uv.y * 0.5 + 0.5, 0.5 + iSeam, 1.0 - iSeam));
  vec2 normalUv = vec2(uv.x, clamp(uv.y * 0.5, iSeam, 0.5 - iSeam));

  // The sampler filters the premultiplied values, which is the correct
  // order — that is what premultiplied alpha is for. Undo it afterwards to
  // recover the packed channels.
  vec4 raw = texture(iSprite, albedoUv);
  float coverage = raw.a;
  vec4 outColor = vec4(0.0);

  if (coverage >= 0.004) {
    // Guard the divisor: at the feathered rim coverage approaches zero and
    // dividing by it amplifies 8-bit quantisation into visible speckle.
    vec3 unpremul = raw.rgb / max(coverage, 0.10);
    float texDepth = clamp(unpremul.r, 0.0, 1.0);
    float depthAlpha = calcDepthAlpha(texDepth);

    if (depthAlpha >= 0.01) {
      float texBack = clamp(unpremul.g, 0.0, 1.0);
      // --- alpha -------------------------------------------------------------
      float alpha = iOpacity * coverage;
      // Soft edge: the outer wisps (low depth) are eroded away, unevenly, so
      // the rim breaks up into tufts instead of fading as one smooth band.
      float edge = smoothstep(iEdge.y, iEdge.x, texDepth);
      if (edge > 0.002) {
        float bite = mix(0.5, erosion(uv), iErosion.y);
        alpha = max(alpha * 0.5, alpha - edge * edge * bite);
      }
      // The far side of the cloud is transparent.
      alpha *= smoothstep(1.0, 0.5, texBack);

      if (alpha >= 0.004) {
        // --- normal ----------------------------------------------------------
        // The normal half is stored with A = 255, so premultiply is a no-op.
        vec3 mapN = texture(iSprite, normalUv).rgb * 2.0 - 1.0;
        mapN.z = max(mapN.z, 0.08);
        vec3 normal = normalize(mapN);

        // The fourth light is light 0 with z mirrored — the reference's back light.
        float plane0 = dot(iLightDir0.xy, normal.xy);
        float depth0 = iLightDir0.z * normal.z;

        float l0 = max(plane0 + depth0, 0.0);
        float l1 = max(dot(iLightDir1, normal), 0.0);
        float l2 = max(dot(iLightDir2, normal), 0.0);
        float l3 = max(plane0 - depth0, 0.0);

        // How thin the cloud is here. Thin cloud transmits, so it is brighter
        // and takes the silver-lining rim.
        float backMulti =
            smoothstep(0.05, 1.0, mix(1.0 - iCloudDepth, 1.0, texBack));

        // --- the light rig ---------------------------------------------------
        float baseEdgeMulti = mix(1.0, 2.1, backMulti * min(1.0, iIntensity.x));
        baseEdgeMulti = mix(baseEdgeMulti, 1.0, iWarmth * 0.9);
        float baseGain =
            iBaseGain * min(mix(1.0, 1.5, backMulti) * baseEdgeMulti, 1.8);
        baseGain = mix(1.0, baseGain, iCloudDepth);
        vec3 baseColor = iBaseSky * baseGain;

        // A far cloud is reached by less of the sun: its lights fall back
        // toward one flat weight and it sinks into the sky behind the deck.
        vec3 weight = mix(vec3(0.3), iIntensity, iSunReach);

        vec3 backColor =
            mix(iBackSky * (1.3 * backMulti), vec3(1.0, 0.74, 0.53), iWarmth);
        float backI = mix(1.5, 1.0, iSunReach) * iIntensity.x;

        // --- composite -------------------------------------------------------
        // `mix(mix(texDepth, 1.0, 0.8), 0.8, iFogDensity)` collapses to a
        // single scalar FMA.
        float diffuse = 0.8 + 0.2 * texDepth * (1.0 - iFogDensity);

        float fog = max(0.0, iFogDensity);
        float fogMulti = 1.0 - fog * fog;

        vec3 color = baseColor +
                     (l0 * weight.x * iSunLit + l1 * weight.y * iGroundLit +
                      l2 * weight.z * iAmbientLit +
                      backColor * (l3 * backI * fogMulti)) *
                         ONE_OVER_PI;

        // Lightning inside the cloud, masked by the sprite's inner-glow channel.
        if (iInner > 0.0) {
          float texInner = clamp(unpremul.b, 0.0, 1.0);
          vec3 innerColor = mix(baseColor, vec3(1.0), 0.1);
          color +=
              innerColor * ((0.1 + smoothstep(0.05, 1.0, texInner)) * (iInner * 0.4));
          color *= mix(1.0, 1.5, iInner);
        }

        color *= diffuse;
        color = mix(color, iHazeSky, iFogDensity);

        float a = clamp(alpha * depthAlpha, 0.0, 1.0);
        outColor = vec4(clamp(color, 0.0, 1.0) * a, a); // premultiplied
      }
    }
  }
  fragColor = outColor;
}
