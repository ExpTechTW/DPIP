// Rainbow layer.
//
// The spectral maths is the reference's, and it is the reason this looks like
// a rainbow instead of a hue sweep. Real bows are defined by *deviation
// angles*: light leaves a droplet at ~137.7° for red and ~139.6° for violet
// (the primary bow), and at ~129.5°/126.1° for the secondary — which is why
// the secondary is both wider and colour-reversed. `getSpectrum` places one
// smooth peak per channel at those angles, so the band structure falls out of
// the geometry rather than being painted in.
//
// A bow is a circle of 42° around the point opposite the sun, so everything
// here hangs off one vector, [iAxis]: the angle between it and a pixel's view
// ray is the whole lookup. The camera is the bow's own, not the sky's. The
// sky is drawn through a frustum twenty degrees tall, and a 42° circle seen
// through that is a straight band across the screen; this layer opens to
// [iFov] so the arc reads as an arc.
//
// Two things a bow does besides its colours are kept, because without them it
// looks pasted on. The sky inside the primary is a shade brighter than
// outside it — drops return a little light at every angle under 42° and none
// beyond. And the bow dies into the haze toward the ground instead of
// standing on it ([iFade]).
//
// The output is light, so it is meant to be drawn with a screen blend.
//
// Uniform contract — slots are float indices in declaration order.
//   iResolution  (0..1)  render size in pixels
//   iAxis        (2..4)  the antisolar direction, the bow's centre: x right,
//                        y up, z into the screen
//   iOpacity     (5)     overall strength 0..1
//   iBrightness0 (6)     primary bow brightness
//   iBrightness1 (7)     secondary bow brightness
//   iFov         (8)     vertical field of view (radians)
//   iFade        (9..10) uv.y where the bow starts to fade, and where it is gone
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 iResolution;
uniform vec3 iAxis;
uniform float iOpacity;
uniform float iBrightness0;
uniform float iBrightness1;
uniform float iFov;
uniform vec2 iFade;

out vec4 fragColor;

/// Smooth unit-height bump per channel, peaked at [peak] with width 1/[range].
vec3 getSpectrum(float x, float brightness, vec3 peak, float range) {
  vec3 t = clamp(1.0 - abs((peak - x) * range), 0.0, 1.0);
  // Smoothstep-shaped falloff (3t² - 2t³) = t²(3 - 2t).
  return (t * t * (3.0 - 2.0 * t)) * brightness;
}

/// Colour of the bow at [theta], in degrees from the antisolar point.
vec3 rainbowRGB(float theta) {
  // Primary bow: red at 137.7° from the sun, violet at 139.6°.
  vec3 rgb = getSpectrum(theta, iBrightness0, vec3(42.3, 41.35, 40.4), 1.0 / 1.9);
  // Secondary bow: wider, dimmer, and colour-reversed.
  rgb += getSpectrum(theta, iBrightness1, vec3(50.5, 52.2, 53.9), 1.0 / 3.4);
  return rgb;
}

void main() {
  float opacity = clamp(iOpacity, 0.0, 1.0);
  vec4 outColor = vec4(0.0);

  if (opacity >= 0.004) {
    vec2 uv = FlutterFragCoord().xy / iResolution;
    float lift = smoothstep(iFade.y, iFade.x, uv.y);

    if (lift > 0.0) {
      float aspect = iResolution.x / max(iResolution.y, 1.0);
      vec2 ndc = vec2(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0) * vec2(aspect, 1.0);
      vec3 ray = normalize(vec3(ndc * tan(iFov * 0.5), 1.0));
      float theta =
          degrees(acos(clamp(dot(normalize(iAxis), ray), -1.0, 1.0)));

      // The brightening inside the primary, strongest against the bow and
      // gone a hand's width in from it.
      float inner = smoothstep(42.5, 40.0, theta) * smoothstep(24.0, 40.0, theta);
      vec3 color =
          (rainbowRGB(theta) + inner * 0.3 * iBrightness0) * (opacity * lift);

      float a = clamp(max(color.r, max(color.g, color.b)), 0.0, 1.0);
      if (a >= 0.003) {
        outColor = vec4(min(color, vec3(a)), a); // premultiplied
      }
    }
  }
  fragColor = outColor;
}
