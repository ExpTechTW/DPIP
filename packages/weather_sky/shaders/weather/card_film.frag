// Water standing on a card's top edge — the film half of the card rain.
//
// Drawn as one thin band along the edge and nothing else: the splash beads
// above it are sprites (`card_splash_field.dart`), and a fragment outside the
// film returns transparent after one height lookup.
//
// **A height field, not a particle buffer.** An earlier version stepped two
// particle solvers per card on the UI thread, rasterised their drops into an
// 8-bit atlas fifty times a second and cut that atlas at a threshold here.
// The cut had thirty-six levels to work with and the atlas was a fifth of the
// screen's resolution, so drops never fused into a film — they stayed beads
// with polygon edges, and vanished the moment their lifetime ran out. Here
// the film is `T(x, t)`, the water's height above the edge in logical pixels,
// evaluated in float at the fragment:
//
//   • **Puddles.** Slow value noise along the edge, cut at a level the rain
//     grade sets — a drizzle leaves separate puddles, a downpour one film.
//     The square root of what is left above the cut gives each puddle the
//     round shoulders of a meniscus instead of a ramp.
//   • **Impacts.** Each of up to eight recent hits ([iImpact0]..[iImpact3],
//     two per vector as `x, age`) adds a mound that spreads and sinks, and a
//     ring of ripples running outward along whatever water is already there.
//     They are the same hits the splash beads leave from, so a bead is seen
//     to come out of the swell it made.
//
// The film is lit as a rounded strip seen from the front: the crest catches
// the sky, a glint runs along the upper flank, and the contact line with the
// card is dark. The body stays mostly transparent — it is tinted by the sky
// at the card's height ([iAmbient], published by the sky cache), which is
// what makes it read as water over the card rather than paint on it.
//
// `highp` throughout: the noise hashes edge coordinates in the hundreds.
//
// Uniform contract — slots are float indices in declaration order.
//   iSize      (0..1)   the band, logical pixels
//   iEdge      (2)      y of the card's top edge inside the band
//   iCorner    (3)      the card's corner radius; the film follows the arc and
//                       tapers off before the steep side of the corner
//   iPixel     (4)      one device pixel, in logical pixels — the feather
//   iTime      (5)      animation time (seconds)
//   iWet       (6)      0..1, how much water stands on the edge
//   iSeed      (7)      per-card offset, so two cards do not match
//   iAmbient   (8..10)  the sky at the card's height
//   iSpecular  (11)     glint strength (1.0 day / 1.2 night)
//   iAlpha     (12)     scene alpha
//   iHour      (13)     local hour 0..23, steers the light sweep
//   iImpact0-3 (14..29) eight hits as `x, age`; a negative age is an empty slot
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 iSize;
uniform float iEdge;
uniform float iCorner;
uniform float iPixel;
uniform float iTime;
uniform float iWet;
uniform float iSeed;
uniform vec3 iAmbient;
uniform float iSpecular;
uniform float iAlpha;
uniform float iHour;
uniform vec4 iImpact0;
uniform vec4 iImpact1;
uniform vec4 iImpact2;
uniform vec4 iImpact3;

out vec4 fragColor;

/// The glint's colour — a desaturated mauve, not white.
const vec3 kSunColor = vec3(0.59, 0.55, 0.61);

/// The tallest the film can stand, in logical pixels: the deepest puddle plus
/// a fresh mound on top of it. Fragments above this skip the height lookup.
const float kMaxHeight = 16.0;

/// How far the film laps over the card's own edge.
const float kLap = 1.5;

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

/// What one hit adds at `x`. `body` is the standing water there, 0..1 — the
/// ripples need something to run along, the mound does not.
float impact(float x, vec2 hit, float body) {
  float age = hit.y;
  float d = abs(x - hit.x);
  float live = step(0.0, age) * step(age, 1.4);
  float spread = 3.5 + 24.0 * age;
  float mound = 3.6 * exp(-age * 5.5 - d * d / (2.0 * spread * spread));
  float front = 70.0 * age;
  float ring = body * 1.5 * exp(-age * 3.4 - d * 0.04) *
               cos(d * 0.55 - age * 17.0) * smoothstep(0.0, 0.05, age) *
               smoothstep(front + 8.0, front - 4.0, d);
  return live * (mound + ring);
}

/// How far past the corner tangent (`x = iCorner`) the film may wrap onto the
/// rounded shoulder, as a fraction of the corner radius. At 0.35 the corner
/// turns ~20° and drops ~0.063 * r — water still holds by surface tension there
/// and tapers off before the steeper side where it would run off.
const float kCornerWrap = 0.35;

/// Vertical drop of the card's top outline below `iEdge` at `x` due to the
/// rounded top corners of radius `iCorner`, in logical pixels. Zero across the
/// flat middle; follows the exact circular arc onto the corners.
float cornerDrop(float x) {
  float r = min(max(iCorner, 0.0), iSize.x * 0.5);
  if (r <= 0.0) return 0.0;
  float dx = min(max(max(r - x, x - (iSize.x - r)), 0.0), r);
  return r - sqrt(max(r * r - dx * dx, 0.0));
}

/// The water's height above the card's outline at `x`, in logical pixels.
float film(float x) {
  float n = vnoise(vec2(x * 0.021 + iSeed, iTime * 0.06)) * 0.55 +
            vnoise(vec2(x * 0.063 - iSeed, iTime * 0.1 + 7.3)) * 0.45;
  float cut = mix(0.58, 0.16, iWet);
  float body = sqrt(clamp((n - cut) / (1.0 - cut), 0.0, 1.0));
  float height = body * mix(3.4, 8.0, iWet) *
                 (1.0 + 0.05 * sin(x * 0.4 + iTime * 5.3));
  height += impact(x, iImpact0.xy, body) + impact(x, iImpact0.zw, body) +
            impact(x, iImpact1.xy, body) + impact(x, iImpact1.zw, body) +
            impact(x, iImpact2.xy, body) + impact(x, iImpact2.zw, body) +
            impact(x, iImpact3.xy, body) + impact(x, iImpact3.zw, body);
  // End the film on the gentle upper shoulder of the corner with a rounded
  // quarter-ellipse meniscus (`sqrt(u * (2 - u))`) instead of a linear ramp —
  // C1-smooth into the flat edge and plump at the tip, matching the puddles.
  float r = min(max(iCorner, 0.0), iSize.x * 0.5);
  float endStart = r * (1.0 - kCornerWrap);
  float endSpan = max(r * 0.5, 4.0);
  float uL = clamp((x - endStart) / endSpan, 0.0, 1.0);
  float uR = clamp(((iSize.x - x) - endStart) / endSpan, 0.0, 1.0);
  float ends = sqrt(uL * (2.0 - uL) * uR * (2.0 - uR));
  return max(height, 0.0) * ends;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  // Height above the card's actual outline (flat middle + rounded corners);
  // the band's y grows down the screen.
  float drop = cornerDrop(p.x);
  float h = (iEdge + drop) - p.y;
  vec4 outColor = vec4(0.0);
  if (h > -kLap && h < kMaxHeight) {
    float height = film(p.x);
    if (height > 0.2 && h < height + iPixel) {
      float topR = film(p.x + 0.75) - cornerDrop(p.x + 0.75);
      float topL = film(p.x - 0.75) - cornerDrop(p.x - 0.75);
      float slope = (topR - topL) / 1.5;

      // -1 at the contact line, +1 at the crest.
      float v = clamp(h / height, 0.0, 1.0);
      float c = 2.0 * v - 1.0;
      float z = sqrt(max(1.0 - c * c, 0.0));
      // The strip's normal, y up, z toward the viewer.
      vec3 n = normalize(vec3(-slope * (0.3 + 0.7 * v), c * 1.1, z + 0.3));

      // The day/night light sweep: low and to one side at the ends of the
      // day, overhead at noon, mirrored after it.
      float timePer =
          smoothstep(0.0, 12.0, iHour) - smoothstep(12.0, 23.0, iHour);
      vec3 lightDir =
          normalize(mix(vec3(-0.2, 0.4, 0.2), vec3(0.0, 1.0, 0.2), timePer));
      if (iHour >= 12.0) lightDir.x = -lightDir.x;
      vec3 halfDir = normalize(vec3(0.0, 0.0, 1.0) + lightDir);

      float s = max(dot(n, halfDir), 0.0);
      float s2 = s * s;
      float s4 = s2 * s2;
      float s8 = s4 * s4;
      float glint = s8 * s8 * s2;
      // The crest turns away from the viewer and reflects the sky.
      float crest = (1.0 - n.z) * smoothstep(-0.2, 0.6, c);
      crest *= crest;
      // Dark where the water meets the card, lightening toward the crest:
      // the strip shows the ground through its foot and the sky through its
      // shoulder.
      float body = mix(0.5, 1.45, smoothstep(0.0, 0.85, v));

      vec3 color = iAmbient * body + kSunColor * (glint * iSpecular) +
                   vec3(crest * 0.36);
      float a = clamp(0.4 + 0.45 * crest + 0.6 * glint, 0.0, 0.92);

      // One device pixel of feather along the surface, and a soft lap over
      // the card's edge.
      float top = clamp((height - h) / (iPixel * sqrt(1.0 + slope * slope)),
                        0.0, 1.0);
      float lap = smoothstep(-kLap, 0.0, h);
      // A film thinner than a pixel or two is a damp edge, not a puddle; let
      // it fade out rather than leave its contact line behind.
      float thin = smoothstep(0.2, 1.4, height);
      a *= top * lap * thin * clamp(iAlpha, 0.0, 1.0);
      outColor = vec4(clamp(color, 0.0, 1.0) * a, a); // premultiplied
    }
  }
  fragColor = outColor;
}
