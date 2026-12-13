import 'dart:math' as math;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:material_ui/material_ui.dart';

/// Reveal-driven "glass" tinting for content layered over the weather backdrop.
///
/// As a `reveal` dial rises 0→1 (the home sheet exposing the weather behind
/// it), ink stops following the theme and follows the sky — white on a dark
/// sky, dark on a light one — and dark-theme cards dissolve from a theme plate
/// into a film of the sky. Text that sits *directly* on the sky (header,
/// region bar) takes [inkOverWeather]; text inside a card takes
/// [glassOnSurface] over [glassSurface].
///
/// Each is decided from the sky that is actually behind it: the header from
/// `SkyLutCache.heroAmbient`, the cards from `SkyLutCache.cardAmbient`. The
/// two bands of one sky can differ enough to take opposite inks — a fog bank
/// is bright along the ground and dim overhead.
///
/// Two more things here belong to the header's band of the sky alone. The
/// **hero scrim** ([heroScrimAlpha], drawn by [heroShade]) darkens a mid-tone
/// sky behind the header, because white ink on one cannot reach small type's
/// contrast by any choice of ink. And the **hand-over** ([inkTakesSky]): where
/// the theme's ink and the sky's are of opposite polarity, the ink does not
/// fade from one to the other as the sheet opens — it holds the theme's and
/// then changes sides.

// --- Tuning ---------------------------------------------------------------
//
// Every number the sky-following ink and the sky film are decided by. They
// were set against WCAG contrast measured on renders of the real home page
// (`home_weather_preview_test.dart`); retune them the same way, across every
// sky, not by eye on one.

/// Relative luminance of the sky above which ink on it turns dark.
///
/// White ink still makes the 3 : 1 large type needs at exactly this luminance
/// — (1 + 0.05) / (0.30 + 0.05) — and dark ink above it is past 6 : 1. The
/// two inks tie near 0.19, and a flip there would be the worst place for
/// one: neither ink is good at the tie, and the dry daytime skies the
/// backdrop draws measure 0.09 to 0.21 behind the header, so a minute's
/// drift in the sky would change the answer.
const double skyDarkInkLuminance = 0.30;

/// Alpha of the secondary ink on a dark sky, over white.
///
/// Labels and sublines are small type and need 4.5 : 1. At 0.75 they measured
/// 2.8 to 4.4 on a clear, snowing or foggy daytime sky. The hierarchy is
/// carried by type size and weight; the alpha only softens it.
const double skySecondaryWhiteAlpha = 0.88;

/// Alpha of the secondary ink on a light sky, over the dark ink.
const double skySecondaryDarkAlpha = 0.80;

/// How far the card film's HSL lightness sits from the sky's, on the side
/// away from the ink: below it under white ink, above it under dark.
const double skyCardLightnessShift = 0.35;

/// The card film's alpha over a sky no brighter than [skyCardAlphaRampStart]
/// — night, and rain.
///
/// It is this low on purpose: the falling rain has to be visible *through* the
/// card. A card opaque enough to hide it stops the rain dead at its edge, which
/// is the single thing that most gives a port away. A dark sky can afford it,
/// because white ink is already past 9 : 1 on the sky alone.
const double skyCardMinAlpha = 0.20;

/// The card film's alpha over a sky at or above [skyCardAlphaRampEnd].
///
/// A bright sky shows through a 20 % film almost unchanged, and white text
/// inside the card then measured 2.1 to 3.8 against it.
const double skyCardMaxAlpha = 0.50;

/// Sky luminance where the film starts to thicken from [skyCardMinAlpha].
const double skyCardAlphaRampStart = 0.06;

/// Sky luminance where the film reaches [skyCardMaxAlpha]. It is the
/// luminance the ink flips at ([skyDarkInkLuminance]), so the film is at its
/// densest on both sides of the flip; keep the two together when retuning.
const double skyCardAlphaRampEnd = 0.30;

/// Relative luminance of the ground at which ink leaves the theme's side for
/// the sky's, when the two are of opposite polarity ([inkTakesSky]).
///
/// The theme's dark ink still makes 3.7 : 1 on a ground this bright and
/// white 4.6 : 1 on one this dark, so neither side of the hand-over is ever
/// worse than that. Fading the ink instead walks it through the same
/// mid-grey the ground is passing through: measured, 1.0 : 1 near the middle
/// of the sheet's reveal and under 3 : 1 for half of it.
const double inkSwitchLuminance = 0.18;

/// The reveal at which that hand-over is taken while nothing is known of the
/// sky (before its first bake) and there is no ground to work it out from.
/// About where it falls for the daytime skies the backdrop draws.
const double inkSwitchRevealUnbaked = 0.8;

/// The reveal by which the theme's secondary ink has firmed up all the way to
/// its primary, where the two inks are of opposite polarity
/// ([inkOverWeatherVariant]).
///
/// Before any sky's hand-over, with room: the ground under the ink cannot
/// reach [inkSwitchLuminance] earlier than a reveal of about 0.53, which is
/// where a black sky would take the light theme's surface.
const double inkFirmReveal = 0.5;

/// The most black the hero scrim lays over the sky behind the header
/// ([heroScrimAlpha]). **0 switches the scrim off**: nothing is drawn, and
/// the header's ink is read against the bare sky again.
///
/// White ink on a mid-tone sky tops out below what small type needs: at 0.88
/// the header's labels measured 3.3 to 3.5 : 1 in fog, 3.6 to 4.1 in blowing
/// sand and 3.5 to 4.4 in snow, with no alpha left to give. Darkening the
/// ink's ground is the only move left.
const double kHeroScrimMax = 0.24;

/// Sky luminance behind the header at which the scrim starts. Below it —
/// night, and rain from mid-afternoon on — white ink is past 7 : 1 on the
/// sky alone and the sky is left as it is.
const double heroScrimRampStart = 0.10;

/// Sky luminance at which the scrim reaches [kHeroScrimMax].
const double heroScrimRampEnd = 0.22;

/// How far down the sky's box the scrim stays at full strength, as a share
/// of its height: past the foot of the header's last line
/// (`SkyLutCache.heroBand` ends at 0.46).
const double heroScrimSolidTo = 0.45;

/// Where the scrim has faded to nothing, as a share of the sky's height —
/// well above the hero's bottom card, which starts at 0.74.
const double heroScrimFadeTo = 0.62;

/// The dark ink: what text takes on a sky brighter than [skyDarkInkLuminance].
const Color _darkInk = Color(0xFF121212);

/// Whether ink over [sky] goes dark — the one decision the header ink, the
/// card ink and the card film's direction all follow.
bool skyTakesDarkInk(Color sky) => _luminanceOf(sky) > skyDarkInkLuminance;

/// [Color.computeLuminance] behind a two-entry memo.
///
/// It is three `pow` calls, and every widget on the sheet asks about one of
/// the same two colours — the sky behind the header and the sky behind the
/// cards — on every rebuild of a drag. Both change once a minute, when the
/// sky re-bakes.
double _luminanceOf(Color sky) {
  final first = _luminanceMemo;
  if (first != null && first.sky == sky) return first.luminance;
  final second = _luminanceMemoOlder;
  if (second != null && second.sky == sky) return second.luminance;
  final luminance = sky.computeLuminance();
  _luminanceMemoOlder = first;
  _luminanceMemo = (sky: sky, luminance: luminance);
  return luminance;
}

({Color sky, double luminance})? _luminanceMemo;
({Color sky, double luminance})? _luminanceMemoOlder;

/// The card fill once the weather is showing: a film of the sky's own colour.
///
/// [sky] is the sky behind the cards (`SkyLutCache.cardAmbient`). Only its HSL
/// lightness is moved; hue and saturation stay the sky's, which is why the
/// card reads as a pane of the sky rather than a grey plate laid over it.
///
/// The lightness moves *away from the ink* by [skyCardLightnessShift] — darker
/// under white ink, lighter under dark — and the alpha follows the sky's
/// luminance ([skyCardAlpha]). Both used to be fixed by the wall clock: a
/// 20 % film, lightened from mid-afternoon to 3 a.m. whatever sky was
/// showing, which on a bright afternoon put a paler pane under white text.
Color skyCardTint(Color sky) {
  final luminance = _luminanceOf(sky);
  final shift = luminance > skyDarkInkLuminance
      ? skyCardLightnessShift
      : -skyCardLightnessShift;
  final hsl = HSLColor.fromColor(sky);
  return hsl
      .withLightness((hsl.lightness + shift).clamp(0.0, 1.0))
      .toColor()
      .withValues(alpha: skyCardAlpha(luminance));
}

/// The card film's alpha over a sky of relative [luminance]:
/// [skyCardMinAlpha] up to [skyCardAlphaRampStart], easing (a smoothstep) to
/// [skyCardMaxAlpha] at [skyCardAlphaRampEnd].
double skyCardAlpha(double luminance) {
  final t =
      ((luminance - skyCardAlphaRampStart) /
              (skyCardAlphaRampEnd - skyCardAlphaRampStart))
          .clamp(0.0, 1.0);
  return skyCardMinAlpha +
      (skyCardMaxAlpha - skyCardMinAlpha) * t * t * (3.0 - 2.0 * t);
}

/// The translucent card/surface tint: resting
/// [ColorScheme.surfaceContainerHighest] → the sky film ([skyCardTint]) as
/// [reveal] rises — **dark theme only**. Light theme skips the fade entirely
/// and stays [ColorScheme.surfaceContainerLow] at every [reveal] — the same
/// solid fill [Card] itself defaults to (see the Material 3 `_CardDefaultsM3`
/// this mirrors), so a light-theme card here reads exactly as crisp as the
/// plain [Card] the EEW alert uses, not merely "less translucent." Any partial
/// alpha over a busy backdrop, even 90-odd percent, still reads as hazy next
/// to that fully opaque comparison.
///
/// Without a [sky] colour (no backdrop running, or before the first LUT bake)
/// dark theme falls back to a near-opaque theme surface, because a film of
/// nothing is an unreadable card.
Color glassSurface(ColorScheme colors, double reveal, {Color? sky}) {
  if (colors.brightness == Brightness.light) return colors.surfaceContainerLow;
  final revealed = sky == null
      ? colors.surface.withValues(alpha: 0.92)
      : _skyCardTintMemo(sky);
  return Color.lerp(
    colors.surfaceContainerHighest.withValues(alpha: 0.55),
    revealed,
    reveal,
  )!;
}

/// [skyCardTint] behind a one-entry memo. Every glass card on Home asks for
/// the same `cardAmbient` on every sheet-drag rebuild, and the two HSL round
/// trips behind it are pure — the answer only moves when the sky re-bakes
/// (once a minute).
Color _skyCardTintMemo(Color sky) {
  final cached = _cardTintMemo;
  if (cached != null && cached.sky == sky) return cached.tint;
  final tint = skyCardTint(sky);
  _cardTintMemo = (sky: sky, tint: tint);
  return tint;
}

({Color sky, Color tint})? _cardTintMemo;

/// Ink for content **inside** a [glassSurface] card.
///
/// Dark theme: at rest the card is its own plate and the theme's on-surface
/// roles are right. Once [reveal] dissolves it to the film above, the card is
/// no longer a plate — it is a pane of the sky — so its ink has to follow the
/// sky exactly the way [inkOverWeather] does. Leaving it on
/// [ColorScheme.onSurface] puts near-black text on a rain sky.
///
/// Light theme: [glassSurface] stays an opaque plate at every [reveal], so
/// this stays [ColorScheme.onSurface] unconditionally — shifting it toward
/// white for a dark [skyIsLight] would put pale text on that still-opaque,
/// still-light plate.
Color glassOnSurface(
  ColorScheme colors, {
  double reveal = 0,
  bool skyIsLight = false,
}) {
  if (colors.brightness == Brightness.light) return colors.onSurface;
  return inkOverWeather(colors, reveal, skyIsLight: skyIsLight);
}

/// Secondary ink for content inside a [glassSurface] card. See [glassOnSurface]
/// for why light theme skips the sky-following shift.
Color glassOnSurfaceVariant(
  ColorScheme colors, {
  double reveal = 0,
  bool skyIsLight = false,
}) {
  if (colors.brightness == Brightness.light) return colors.onSurfaceVariant;
  return inkOverWeatherVariant(colors, reveal, skyIsLight: skyIsLight);
}

/// Whether ink over [mode]'s sky goes dark while nothing is known of that sky
/// but its mode.
///
/// A **fallback only**, for the brief window before the sky has baked (the
/// `SkyLutCache` ambients are still null). Every mode answers white ink, which
/// is what [skyDarkInkLuminance] gives for what is on screen in that window:
/// the backdrop's flat placeholder is under 0.30 for every mode, and a
/// dark-theme card is a near-opaque theme surface until it has a sky to be a
/// film of. It is also what the header settles on once the sky arrives — no
/// mode at any hour bakes brighter than 0.21 behind it — so the ink does not
/// change under the reader on the first frame.
///
/// The table used to answer by weather type alone, with clear, cloudy, snow
/// and fog light and blowing sand dark. Measured, that was close to
/// backwards. It stays a table, mode by mode, so that a new [WeatherMode] has
/// to state its answer here instead of inheriting one.
bool weatherSkyIsLight(WeatherMode mode) => switch (mode) {
  WeatherMode.auto ||
  WeatherMode.clear ||
  WeatherMode.cloudy ||
  WeatherMode.overcast ||
  WeatherMode.rain ||
  WeatherMode.thunderstorm ||
  WeatherMode.snow ||
  WeatherMode.fog ||
  WeatherMode.sand => false,
};

/// Whether [sky] — the sky actually behind the content, as the backdrop last
/// drew it (`SkyLutCache.heroAmbient` for the header, `cardAmbient` for the
/// cards) — takes dark ink ([skyTakesDarkInk]).
///
/// This is what every ink-on-sky decision should call: [weatherSkyIsLight]
/// alone can only guess from the weather *type*, and the same "clear" sky is
/// bright blue at noon and near-black past sunset. Falls back to
/// [weatherSkyIsLight] only while [sky] is still null (nothing has baked yet),
/// so ink is never left unset before the first frame.
///
/// The cutoff is [skyDarkInkLuminance], not
/// [ThemeData.estimateBrightnessForColor], which this used to ask. That one
/// calls a background light only above luminance 0.337 and is tuned for
/// Material's own surfaces; fed one LUT texel that held no cloud, fog or dust,
/// it found blowing sand the only light sky there is, and put grey text on
/// it at 1.4 : 1.
bool skyIsLightFrom(Color? sky, WeatherMode fallbackMode) =>
    sky == null ? weatherSkyIsLight(fallbackMode) : skyTakesDarkInk(sky);

/// The black the hero scrim lays over [sky] — the sky behind the header,
/// `SkyLutCache.heroAmbient` — as an alpha: none up to luminance
/// [heroScrimRampStart], rising linearly to [max] at [heroScrimRampEnd].
///
/// None either over a sky that takes dark ink ([skyTakesDarkInk]). The scrim
/// exists to give white ink a darker ground, and under dark ink the same
/// black would take contrast away. No sky the backdrop draws is that bright
/// behind the header today; the case is closed here so that one which is
/// does not get both a dark ink and a dark ground.
///
/// `null` — nothing baked yet — is no scrim: the placeholder the backdrop
/// shows until then is not a sky to be measured.
double heroScrimAlpha(Color? sky, {double max = kHeroScrimMax}) {
  if (sky == null || max <= 0) return 0;
  final luminance = _luminanceOf(sky);
  if (luminance > skyDarkInkLuminance) return 0;
  return max *
      ((luminance - heroScrimRampStart) /
              (heroScrimRampEnd - heroScrimRampStart))
          .clamp(0.0, 1.0);
}

/// What the sheet lays over its sky, as one plain box: black at [scrim] from
/// the top to [heroScrimSolidTo] of the height, fading out by
/// [heroScrimFadeTo] — and nowhere less than [dim], the black the whole
/// backdrop takes while the list is scrolled.
///
/// The larger of the two at every height, not their sum: both are there to
/// quiet the sky behind text, and a header already under the scroll dim has
/// what the scrim was for. Where the scrim's own fade has fallen to [dim] it
/// stops falling, so the result is still one linear gradient — a painted
/// rectangle, with no layer and no mask behind it.
///
/// Both at zero is an empty decoration, which paints nothing at all.
BoxDecoration heroShade({required double scrim, double dim = 0}) {
  if (scrim <= dim) {
    return dim <= 0
        ? const BoxDecoration()
        : BoxDecoration(color: Colors.black.withValues(alpha: dim));
  }
  final top = Colors.black.withValues(alpha: scrim);
  final floor = Colors.black.withValues(alpha: dim);
  final meetsDim =
      heroScrimSolidTo +
      (heroScrimFadeTo - heroScrimSolidTo) * (1 - dim / scrim);
  return BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [top, top, floor, floor],
      stops: [0, heroScrimSolidTo, meetsDim, 1],
    ),
  );
}

/// The sky behind the header as it is drawn: [sky] under the hero scrim, or
/// under the scroll [dim] where that is more ([heroShade], at the header's
/// height).
///
/// This is what the header's ink is read against. The scrim only ever
/// darkens a sky that already takes white ink, so at rest the verdict is the
/// bare sky's; the dim can turn a sky that took dark ink into one that takes
/// white, which is the point of passing it.
Color heroBackdrop(Color sky, {double dim = 0}) => _heroBackdropOf(sky, dim).$1;

/// Whether ink over [heroBackdrop] goes dark — [skyIsLightFrom] for the
/// header, with the scroll [dim] the sheet has put over its sky. Falls back
/// to [weatherSkyIsLight] while [sky] is still null.
bool heroSkyIsLightFrom(
  Color? sky,
  WeatherMode fallbackMode, {
  double dim = 0,
}) => sky == null
    ? weatherSkyIsLight(fallbackMode)
    : _heroBackdropOf(sky, dim).$2;

/// [heroBackdrop] and its verdict behind a one-entry memo of their own. The
/// header asks on every rebuild of a drag or a scroll, the answer moves when
/// the sky re-bakes or the dim takes a step, and it is kept out of
/// [_luminanceOf]'s two entries so that it does not evict the colours every
/// card is asking about.
(Color, bool) _heroBackdropOf(Color sky, double dim) {
  final cached = _heroBackdropMemo;
  if (cached != null && cached.sky == sky && cached.dim == dim) {
    return cached.result;
  }
  final shade = math.max(heroScrimAlpha(sky), dim);
  final backdrop = shade <= 0
      ? sky
      : Color.alphaBlend(Colors.black.withValues(alpha: shade), sky);
  final result = (backdrop, backdrop.computeLuminance() > skyDarkInkLuminance);
  _heroBackdropMemo = (sky: sky, dim: dim, result: result);
  return result;
}

({Color sky, double dim, (Color, bool) result})? _heroBackdropMemo;

/// Whether the theme's ink and the ink a sky takes are of opposite polarity:
/// a light theme (dark ink) under a sky that takes white, or a dark theme
/// under a sky that takes dark.
bool inkOpposesTheme(ColorScheme colors, {required bool skyIsLight}) =>
    (colors.brightness == Brightness.light) != skyIsLight;

/// Whether ink that [inkOpposesTheme] has gone over to the sky's side at
/// [reveal]: the hand-over [inkOverWeather] takes through its `onSky` dial.
///
/// The ground under the ink is the theme's surface cross-fading to [sky] —
/// the sky as drawn behind it ([heroBackdrop] for the header) — with [veil],
/// if the caller lays a tint of its own over that, on top. The ink changes
/// sides where that ground crosses [inkSwitchLuminance], and not before the
/// sheet has moved nor after the sky is fully revealed: a sky that never
/// crosses it still has its own ink at `reveal` 1.
///
/// This is a step, on purpose. The caller eases it over time
/// (`AppMotion.fast`), so the ink is a mix of the two for a moment rather
/// than for a stretch of the drag.
bool inkTakesSky(
  ColorScheme colors,
  double reveal, {
  required Color? sky,
  Color? veil,
}) {
  if (reveal <= 0) return false;
  if (reveal >= 1) return true;
  if (sky == null) return reveal >= inkSwitchRevealUnbaked;
  var ground = Color.lerp(colors.surface, sky, reveal)!;
  if (veil != null) ground = Color.alphaBlend(veil, ground);
  final luminance = ground.computeLuminance();
  return colors.brightness == Brightness.light
      ? luminance < inkSwitchLuminance
      : luminance > inkSwitchLuminance;
}

/// Ink for content drawn **on** the weather sky (header, region badges).
///
/// As [reveal] rises, shifts toward dark ink on a light sky (critical in dark
/// theme, where [ColorScheme.onSurface] is white) or toward white on a dark
/// sky. At [reveal] `0` returns [ColorScheme.onSurface] unchanged.
///
/// [onSky] is for ink that sits directly on the cross-fade from the theme's
/// surface to the sky. Where the two inks are of opposite polarity
/// ([inkOpposesTheme]) a fade by [reveal] crosses mid-grey together with its
/// own ground, so the mix is taken from [onSky] instead: 0 for the theme's
/// ink, 1 for the sky's, as [inkTakesSky] decides and the caller eases. Inks
/// of the same polarity have nothing to cross and keep the fade by [reveal]
/// whatever [onSky] is; so does a caller that passes none.
Color inkOverWeather(
  ColorScheme colors,
  double reveal, {
  required bool skyIsLight,
  double? onSky,
}) {
  // Routed through `.vision` at the definition like every other app-owned
  // literal. Both ink targets here are achromatic, so the correction is the
  // identity for them today — the call is what keeps that true if the ink is
  // ever given a tint.
  final target = skyIsLight ? _darkInk.vision : Colors.white;
  final mix = onSky != null && inkOpposesTheme(colors, skyIsLight: skyIsLight)
      ? onSky
      : reveal;
  return Color.lerp(colors.onSurface, target, mix)!;
}

/// Secondary ink for content on the weather sky (labels, muted icons): the
/// primary ink of [inkOverWeather], let through at
/// [skySecondaryDarkAlpha] or [skySecondaryWhiteAlpha].
///
/// With [onSky], and inks of opposite polarity, the theme's side is not left
/// at [ColorScheme.onSurfaceVariant] while it waits for the hand-over. That
/// role is chosen against the bare surface; held until the ground is at
/// [inkSwitchLuminance] it measured 2.1 : 1 there. It firms up to
/// [ColorScheme.onSurface] as the surface gives way — all the way by
/// [inkFirmReveal] — so a label reaches the hand-over with the contrast the
/// primary ink has there.
Color inkOverWeatherVariant(
  ColorScheme colors,
  double reveal, {
  required bool skyIsLight,
  double? onSky,
}) {
  final target = skyIsLight
      ? _darkInk.vision.withValues(alpha: skySecondaryDarkAlpha)
      : Colors.white.withValues(alpha: skySecondaryWhiteAlpha);
  if (onSky == null || !inkOpposesTheme(colors, skyIsLight: skyIsLight)) {
    return Color.lerp(colors.onSurfaceVariant, target, reveal)!;
  }
  final held = Color.lerp(
    colors.onSurfaceVariant,
    colors.onSurface,
    (reveal / inkFirmReveal).clamp(0.0, 1.0),
  )!;
  return Color.lerp(held, target, onSky)!;
}

/// The accent a chart inside a [glassSurface] card draws its series in.
///
/// [ColorScheme.primary] is chosen against the theme's own surface. In dark
/// theme that is a pale tone, and once [reveal] has dissolved the card into a
/// film under dark ink — a film lighter than the sky — a pale line on it all
/// but disappears. There it takes [ColorScheme.inversePrimary], the role the
/// scheme keeps for exactly a surface of the other brightness. Light theme's
/// card stays an opaque plate, so its accent stays put.
Color glassPrimary(
  ColorScheme colors, {
  double reveal = 0,
  bool skyIsLight = false,
}) {
  if (colors.brightness == Brightness.light || !skyIsLight) {
    return colors.primary;
  }
  return Color.lerp(colors.primary, colors.inversePrimary, reveal)!;
}

/// Shifts a foreground [base] colour toward white as [reveal] rises, so text and
/// icons stay legible on a **dark** weather sky. Pass [skyIsLight] from
/// [weatherSkyIsLight] — on a light sky the colour stays [base] (callers that
/// need dark ink on a light sky in dark theme should use [inkOverWeather]
/// instead).
Color lightenOnReveal(
  Color base,
  double reveal, {
  double toAlpha = 1,
  bool skyIsLight = false,
}) {
  if (skyIsLight) return base;
  return Color.lerp(base, Colors.white.withValues(alpha: toAlpha), reveal)!;
}
