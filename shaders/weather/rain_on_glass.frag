// Rain on the glass — droplets clinging to a card's face, refracting it.
//
// Hung on the card as a `RenderEffect`, so what bends is the card's own
// pixels: text visibly warps behind a bead rather than having a droplet drawn
// flat on top of it.
//
// **One pass, at the card's own resolution.** An earlier version baked the
// droplet field into a 256² 8-bit image every 20 ms and refracted the card
// through that. Two things went wrong at once: a bead thirteen pixels across
// was three texels of the bake, so text tore along texel edges, and the
// surface slope was the difference of two 8-bit numbers, so a thin bead had
// no slope at all and a steep one jumped four pixels per step. The bake also
// cost a render target allocated and thrown away fifty times a second. Here
// the field is evaluated per fragment in float, and nothing is allocated.
//
// What a fragment does:
//   • finds the one bead that can cover it in each of three lattices — static
//     beads that swell and dry in place, running beads that stick and slip
//     down the glass, and the residue a running bead leaves behind it
//   • treats the bead as a paraboloid cap, whose slope is linear in the
//     offset from its centre — so the refraction needs no gradient probes:
//     the lookup is the fragment's own position pushed back through the
//     centre, which is what a lens does
//   • lights the cap: a glint toward the upper left, a dark upper rim and a
//     bright lower crescent, the way a bead inverts the brighter sky above it
//
// Three details that are easy to lose and all matter:
//   • A fragment under no bead returns the card's pixel untouched and skips
//     everything after the lattice lookup. That is most of the card.
//   • The hash cell and the bead's own cell are the **same** cell. The
//     reference hashed a lattice scrolling at one speed and drew beads on a
//     lattice scrolling 1.85x faster, so a bead's size and position changed
//     under it every time the two drifted across a row — the twitch.
//   • The hash row is wrapped (`mod 64`) rather than the clock. Wrapping the
//     clock, as the reference does every five seconds, snaps every running
//     bead back; wrapping the row keeps the hash input small enough to stay
//     exact while time runs on.
//
// The coordinate frame is **not** the filtered view. [uResolution] is a fixed
// square frame in device pixels, the same for every card, which is why a bead
// is the same physical size on every card. The engine-fed input size
// ([uSize]) is used only to normalise the texture lookups.
//
// `highp` throughout: lattice coordinates reach the hundreds, and at 16-bit
// `mediump` a cell would resolve into thirty-two steps.
//
// Uniform contract — slots are float indices in declaration order.
//   uSize             (0..1) input texture size — SET BY THE ENGINE, not us
//   uResolution       (2..3) the fixed square frame, in device pixels
//   uTime             (4)    animation time (seconds)
//   uStaticDropSize   (5)    static bead scale (larger = fewer, bigger)
//   uStaticDropAmount (6)    static bead coverage
//   uStaticDropSpeed  (7)    how fast static beads appear and dry
//   uRunningDropSize  (8)    running bead scale
//   uRunningDropAmount(9)    running bead coverage
//   uRunningDropSpeed (10)   how fast running beads slide
//   uAlpha            (11)   effect strength, 0 passes the content through
//   sampler 0: uTex          the content being filtered — SET BY THE ENGINE
#include <flutter/runtime_effect.glsl>

precision highp float;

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
uniform sampler2D uTex;

out vec4 fragColor;

/// The grid the running beads live on: eighteen columns, three rows per frame
/// height, so a cell is six times taller than it is wide.
const vec2 kGrid = vec2(18.0, 3.0);

/// Residue rows per frame height along a running bead's track.
const float kResidueRows = 22.0;

/// How far past its own centre a fragment looks, in bead radii: `centre` at
/// the middle of the cap, `centre + rim` at its edge. Above 2 the image in
/// the bead is the card upside down and slightly wide, which is what a bead
/// on a window shows.
const float kLensCentre = 2.1;
const float kLensRim = 1.5;

vec3 N13(float p) {
  vec3 p3 = fract(vec3(p) * vec3(0.1031, 0.11369, 0.13787));
  p3 += dot(p3, p3.yzx + 19.19);
  return fract((p3.xxy + p3.yzz) * p3.zyx);
}

float N(float t) {
  return fract(sin(t * 127.1) * 43758.5453);
}

float Saw(float b, float t) {
  return smoothstep(0.0, b, t) * smoothstep(1.0, b, t);
}

void main() {
  vec2 xy = FlutterFragCoord().xy;

  // The OpenGL ES backend can hand image filters a y-flipped texture, so the
  // sampler needs the mirrored row. The **field** must not be mirrored with
  // it — the running beads would slide up the glass — so the two coordinates
  // stay separate, and a displacement down the glass is negated on its way
  // into the texture.
  vec2 texXY = xy;
  float texDown = 1.0;
#if defined(IMPELLER_TARGET_OPENGLES) && !defined(IMPELLER_OPENGLES_UNFLIPPED_DEPRECATED)
  texXY.y = uSize.y - xy.y;
  texDown = -1.0;
#endif
  vec2 invSize = 1.0 / uSize;
  vec4 uiColor = texture(uTex, texXY * invSize);
  vec4 outColor = uiColor;

  // The fixed frame. `uv.y` grows up the glass.
  vec2 UV = xy / uResolution;
  vec2 uv = (xy - 0.5 * uResolution) / uResolution.y;
  uv.y = 1.0 - uv.y;

  float t = uTime * 0.46;
  float rainAmount = sin(UV.x * UV.y) * 0.3 + 0.7;

  // The winning bead: `o` is the fragment's offset from its centre in bead
  // radii (y down the glass), `px` its radius in device pixels.
  float best = 0.0;
  vec2 o = vec2(0.0);
  float px = 1.0;
  float strength = 0.0;

  // ── Static beads ────────────────────────────────────────────────────────
  // One per cell at most. A bead appears at once and dries slowly, shrinking
  // as it goes; `fract(n.z * 10)` leaves most cells small or empty.
  float staticCells = 40.0 / uStaticDropSize;
  vec2 sUv = uv * staticCells;
  vec2 sId = floor(sUv);
  vec3 sn = N13(sId.x * 107.45 + sId.y * 3543.654);
  vec2 sd = (sUv - sId - 0.5) - (sn.xy - 0.5) * 0.46;
  // The largest bead is 0.24 of a cell across the radius, so most of a cell
  // is out of reach of its bead whatever the bead is doing. Settled here,
  // before the bead's life and size are worked out. (0.058 > 0.24 squared.)
  if (dot(sd, sd) < 0.058) {
    float sLife = Saw(0.025, fract(t * 1.2 * uStaticDropSpeed + sn.z));
    float sAmount = fract(sn.z * 10.0) * smoothstep(-0.5, 1.0, rainAmount) *
                    2.0 * uStaticDropAmount * sLife;
    // Radius in cells: nothing below 0.3, full size from 1.5 up — the
    // reference's own cut and saturation. The centre is kept far enough inside
    // the cell that the largest bead still fits; a bead cut by its own cell
    // wall reads as a glitch, not as water.
    float sR = 0.24 * sqrt(clamp((sAmount - 0.3) / 1.2, 0.0, 1.0));
    if (sR > 0.03) {
      vec2 q = vec2(sd.x, -sd.y) / sR;
      float h = 1.0 - dot(q, q);
      if (h > best) {
        best = h;
        o = q;
        px = sR * uResolution.y / staticCells;
        strength = smoothstep(0.03, 0.08, sR);
      }
    }
  }

  // ── Running beads ───────────────────────────────────────────────────────
  // The lattice scrolls down the glass while the bead climbs inside its cell
  // for nine tenths of the cycle and drops through it in the last tenth —
  // stick, then slip.
  float invRunSize = 1.0 / uRunningDropSize;
  float runT = t * 1.85 * uRunningDropSpeed;
  vec2 rUv = uv * invRunSize;
  rUv.y += runT * 0.55;
  rUv.y += N(floor(rUv.x * kGrid.x));
  vec2 rg = rUv * kGrid;
  vec2 rId = floor(rg);
  vec2 st = rg - rId - vec2(0.5, 0.0);
  vec3 rn = N13(rId.x * 35.2 + mod(rId.y, 64.0) * 2376.1);
  float runAmount = rainAmount * uRunningDropAmount;
  float dx = st.x - (rn.x - 0.5) * 0.44;
  float rR = (0.1 + 0.16 * runAmount) * (0.8 + 0.4 * fract(rn.y * 7.0));
  // Cells the grade leaves dry carry no bead at all. In the others the bead is
  // no wider than `rR` either side of its track and the residue no wider than
  // 0.18 (0.12 across, up to 0.06 off the track), so the rest of the cell is
  // dry glass too, and is settled before the cycle is worked out.
  if (rn.y < 0.45 + 0.4 * runAmount && abs(dx) < max(rR, 0.181)) {
    float cellPx = uResolution.y * uRunningDropSize / kGrid.x;
    float phase = fract(runT + rn.z);
    float dropY = (Saw(0.9, phase) - 0.5) * 0.9 + 0.5;
    // Stretched a little down the glass while it slips.
    float slip = smoothstep(0.88, 0.94, phase) * smoothstep(1.0, 0.94, phase);

    // In cell widths, y down the glass.
    vec2 d = vec2(dx, (dropY - st.y) * (kGrid.x / kGrid.y));
    vec2 q = d / (rR * vec2(1.0, 1.15 + 0.5 * slip));
    float h = 1.0 - dot(q, q);
    if (h > best) {
      best = h;
      o = q;
      px = rR * cellPx;
      strength = 1.0;
    }

    // Residue: small beads left on the track above the running one, fixed to
    // the glass and drying as the cell scrolls past them.
    float above = st.y - dropY;
    if (above > 0.03) {
      float rowY = uv.y * kResidueRows;
      float row = floor(rowY);
      vec3 wn = N13(rId.x * 61.7 + mod(row, 64.0) * 913.3);
      float fresh = sqrt(smoothstep(1.0, dropY, st.y));
      float wR = (0.05 + 0.07 * wn.x) * fresh * smoothstep(0.03, 0.1, above);
      if (wR > 0.02) {
        float rowCell = uResolution.y / (kResidueRows * cellPx);
        vec2 dw = vec2(dx - (wn.y - 0.5) * 0.12,
                       (0.5 + (wn.z - 0.5) * 0.5 - (rowY - row)) * rowCell);
        vec2 qw = dw / wR;
        float hw = 1.0 - dot(qw, qw);
        if (hw > best) {
          best = hw;
          o = qw;
          px = wR * cellPx;
          strength = smoothstep(0.02, 0.05, wR);
        }
      }
    }
  }

  if (best > 0.0) {
    float r2 = 1.0 - best;

    // The lens. A paraboloid's slope is linear in `o`, so the lookup is the
    // fragment's own position pushed back through the bead's centre.
    vec2 disp = -o * px * (kLensCentre + kLensRim * r2);
    disp.y *= texDown;
    vec2 at = clamp(texXY + disp, vec2(0.5), uSize - 0.5);
    vec4 drop = texture(uTex, at * invSize);

    // The cap's normal, y down the glass, z toward the viewer.
    vec3 n = normalize(vec3(o * 0.9, sqrt(best) + 0.35));
    // Light from the upper left; the glint is where the cap faces halfway
    // between it and the viewer.
    float glint = max(dot(n, vec3(-0.2598, -0.3464, 0.9014)), 0.0);
    glint *= glint;
    glint *= glint;
    glint *= glint;
    glint *= glint;
    glint *= glint;
    // A bead shows what is above it at its foot and what is below it at its
    // head: the bright sky lands on the lower crescent, the dark ground on
    // the upper rim. The contact line is a thin dark edge all the way round.
    float crescent = r2 * max(o.y, 0.0);
    float shade = r2 * max(-o.y, 0.0) * 0.3 + smoothstep(0.7, 1.0, r2) * 0.14;

    // Premultiplied throughout. Shading is added as coverage so it darkens
    // what lies behind a translucent card too; the highlights are added as
    // light.
    vec3 rgb = drop.rgb * (1.0 - shade) + vec3(glint * 0.55 + crescent * 0.2);
    float a = drop.a + (1.0 - drop.a) * shade;

    // One device pixel of feather at the contact line.
    float edge = clamp(best * px * 0.5, 0.0, 1.0);
    float fade = smoothstep(0.0, 2.0, uTime);
    outColor = mix(uiColor, vec4(rgb, a), edge * strength * uAlpha * fade);
  }
  fragColor = outColor;
}
