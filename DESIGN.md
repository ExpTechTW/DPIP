# DESIGN.md

The DPIP design system — the single reference for the app's visual and
foundational conventions. Keep the UI consistent by building from these tokens
and components; **never hardcode a value that has a token.** See
[AGENTS.md](AGENTS.md) for process rules and [ARCHITECTURE.md](ARCHITECTURE.md)
for the folder layout, [logging and every other
contract](ARCHITECTURE.md#contracts).

Everything here lives under `lib/app/theme/` (tokens + theme) and
`lib/shared/widgets/` (shared components).

## Principles

- **Theme-driven.** Colours, typography, and shape come from `ThemeData` /
  `ColorScheme` so light and dark modes and future re-themes are free.
- **Tokens, not magic numbers.** Spacing, radius, and motion come from
  `AppSpacing` / `AppRadius` / `AppMotion`. A bare `16`, `Radius.circular(20)`,
  or `Duration(milliseconds: 220)` in UI code is a smell.
- **One component, one place.** Reusable UI (e.g. `SectionHeader`) lives in
  `shared/widgets/`; don't copy-paste it into features.
- **Material comes from a package.** Import `package:material_ui/material_ui.dart`
  (and `package:cupertino_ui/cupertino_ui.dart`), not
  `package:flutter/material.dart`: that one is deprecated, and only
  `locale_config.dart` still uses it, for third-party widgets.

## Colour & theme

- Source of truth: `AppTheme` (`lib/app/theme/app_theme.dart`) — Material 3,
  `ColorScheme.fromSeed(seedColor: 0xFF00696D)` for both brightnesses.
  `AppTheme.of` also applies the user's text weight and contrast settings; text
  size is a `TextScaler` on `MediaQuery` (`core/settings/display_settings.dart`).
- **Use `ColorScheme` roles**, never literal colours:
  `Theme.of(context).colorScheme.{primary, surface, surfaceContainer,
  surfaceContainerHigh, surfaceContainerHighest, onSurface, onSurfaceVariant,
  outline, error, …}`.
- Translucency via `color.withValues(alpha: …)` (not the deprecated
  `withOpacity`). Convert a colour to a MapLibre hex with `Color.toHexRgb()`
  (`lib/shared/color_hex.dart`).
- Base-map paint lives only in `MapColors` (`map_style.dart`) as light/dark
  `MapPalette`s — resolve with `MapColors.of(brightness)`, never ad-hoc hexes
  or `ColorScheme` roles for cartography. Dark: bg `#1f2025` / fill `#3F4045` /
  outline `#a9b4bc` / town `#6A6B72`. Light: bg `#E0E0E0` / fill `#ADADAD` /
  outline `#6B6B6B` / town `#9A9A9A`. Satellite imagery in light mode sits on a
  darker base, `MapColors.lightSatellite`, so that white cloud stands out.
- Literal colours are also allowed where no theme role applies: shader
  fallback/mood colours (`weather_sky_background.dart`, `_fallbackColour`),
  shadows, and palettes that carry a meaning of their own — the seismic
  intensity scales (`IntensityColors`, `InstrumentalIntensityColors`), a map
  layer's value ramp, or the station waveform in the USGS Swarm viewer's colours
  (`WaveformColors`), where blue is calm and red is strong.
- **Route every literal colour through `.vision` where it is declared**
  (`core/a11y/color_vision.dart`), so the colour-vision setting recolours it.
  Do it once, at the definition, never in a converter or a legend. The
  exception is a colour that describes a raster image from the server (radar,
  satellite): the image cannot be recoloured, so its legend uses
  `ColorVisionFilter.rasterExempt` / `rasterExemptHex` and stays as it is.
- **Caution** — something is off but nothing is wrong (a report shown in its
  original language): `AppCaution` (`lib/app/theme/app_caution.dart`), a
  container / on-container pair derived from one amber seed per brightness the
  way the scheme derives its roles. Not `error` (red reads as alarming) and not
  `tertiary` (it follows the app seed and reads as decoration).
- **Support** — `AppGold` (`lib/app/theme/app_gold.dart`) is for the card that
  asks the user for money, and nothing else.

## Spacing — `AppSpacing`

4px grid. `xs 4 · sm 8 · md 12 · lg 16 · xl 24 · xxl 32`.

```dart
padding: const EdgeInsets.all(AppSpacing.lg),          // screen / card padding
padding: const EdgeInsets.only(bottom: AppSpacing.md), // gap between rows
```

## Radius — `AppRadius`

`sm 8 · md 16 · lg 20`, plus ready-made `BorderRadius`: `small`, `medium`,
`large`, and `topSheet` (top-rounded for bottom sheets).

```dart
borderRadius: AppRadius.medium,   // cards
borderRadius: AppRadius.topSheet, // draggable sheet
```

## Motion — `AppMotion`

`fast 150ms · medium 220ms · slow 400ms`. Continuous/background animations
(e.g. the weather shader ticker) set their own periods.

```dart
controller.animateTo(target, duration: AppMotion.medium, curve: Curves.easeOut);
```

## Typography

Use `Theme.of(context).textTheme` roles (`titleLarge`, `bodyMedium`,
`labelMedium`, …) with `copyWith` for one-off tweaks — never a bare `TextStyle`
with a hardcoded `fontSize`.

## Icons

Built-in Material `Icons` only — no third-party icon packages. **Outlined** by
default (`Icons.foo_outlined`) for list rows, actions and inactive states;
**filled** (`Icons.foo`) for the selected/active state (e.g. the bottom-nav
`selectedIcon`). Every list row in a menu carries a leading icon.

The one exception is **weather and event hazards**: Flutter's bundled font has
no rain glyph at all (nor mixed precipitation, nor hail), and no earthquake,
heat, siren or valve either. Weather surfaces and the event hazard badges
(`event_hazard_style.dart`, one icon per hazard) draw those from
`core/weather/weather_icons.dart` — a 7.5 KB subset of Material Symbols Outlined
bundled as a *font asset*, not a package. Everything else on those surfaces
stays on `Icons`.

**Never hand-write an `IconData` codepoint.** That file and the font are both
generated by `tool/gen/weather_icons.py` from Google's `.codepoints` manifest,
because a guessed codepoint is a valid `IconData` that silently draws the wrong
picture — `rainy` was once declared as `0xf07c2`, which is `Icons.severe_cold`,
and every rainy hour rendered a snowflake. Add a glyph by adding its Material
Symbols *name* to `GLYPHS` and re-running the tool;
`test/core/weather/weather_icons_test.dart` rasterises every glyph and fails on
one that is missing or duplicated.

## Elevation & shadow

Prefer Material `elevation` / tonal surfaces. The bespoke `BoxShadow`s are on
panels that float over the map or the weather: `SheetSurface`, `FrostedSurface`,
the home sheet's top edge, and a few monitor, typhoon and report panels that
draw their own. Add more only with a clear reason.

## Glass over the weather backdrop

Content layered over the weather sky tints through `lib/app/theme/app_glass.dart`
(`glassSurface` / `glassOnSurface` / `inkOverWeather` …), driven by a `reveal`
dial:

- **Dark-theme cards** are a translucent theme surface at rest and, once
  revealed, a pane of the sky itself: the sky colour behind the card, its HSL
  lightness moved 0.35 away from the ink, at 20–50 % alpha by that sky's
  luminance — see `skyCardTint`. **Light-theme cards** stay the solid
  `surfaceContainerLow` throughout.
- **Ink on the sky** follows the sky, not the theme, and is decided from what is
  on screen (`SkyLutCache.heroAmbient` behind the header, `cardAmbient` behind
  the cards), never from the wall clock.

Ink that sits directly on the sky (the home header, the region bar) has two
more rules, both in the same file. Where the theme's ink and the sky's are of
opposite polarity it does **not** fade from one to the other with `reveal` —
ink and ground would cross mid-grey together. It holds the theme's ink until
the ground is past luminance 0.18 (`inkTakesSky`), then changes sides over
`AppMotion.fast`; inks of the same polarity keep the fade. And a mid-tone sky
behind the header is darkened by the **hero scrim** (`heroScrimAlpha`, drawn
with the scroll dim as one gradient by `heroShade`): up to `kHeroScrimMax`
black over the top 45 % of the sheet's sky, gone by 62 %, none on a night or
rain sky. The header reads its ink against that sky as drawn
(`heroBackdrop`), and scrolling the list does not take its ink back to the
theme. Set `kHeroScrimMax` to 0 to switch the scrim off.

Frost over the **map** is iOS-only. On Android the map is a platform view and a
`BackdropFilter` over it is either blind (HCPP) or the reason every map frame
re-rasterises the whole Flutter scene (virtual display), so every map-chrome
blur is gated on `mapChromeBlursBackdrop` (`frosted_surface.dart`) and Android
draws the same panel as a slightly stronger flat tint. Do not add a blur over
the map without going through that gate.

## Shared components — `lib/shared/widgets/`

Look here before writing a widget; these are the ones used most.

| For | Use |
|---|---|
| The header above a settings/menu group | `SectionHeader(title)` — for every section, instead of re-styling a `Text` |
| Loading, empty and error states | `LoadingView`, `InlineLoading` (in a row or card), `EmptyView`, `ErrorView`; the views that switch between them are in [ARCHITECTURE.md § Async-state UI](ARCHITECTURE.md#async-state-ui) |
| Data that is not current | `FreshnessBanner` |
| A draggable bottom sheet | `ExtentSheetChrome`, which draws the `SheetSurface`; put a `SheetGrip` at the top of its content |
| A panel over the map | `FrostedSurface` |
| A round map button that opens a menu | `MapChipButton`, with `MapMenuToggleRow` for its rows |
| A map legend | `MapLegendCard` with `ColorScaleLegend` or `SymbolLegend` |
| Choosing one of a few items | `SelectablePill` |
| A felt intensity | `IntensityBadge` |
| A day heading in a list | `DayHeader` |

Map foundations live in `lib/shared/map/` (`BaseMap` in `base_map.dart`,
`MapScaffold` and `MapLayer` for a map with switchable layers, `map_style.dart`
with `MapColors`/`MapPalette`, `map_tile_cache.dart`); see
[api.md](api.md) for the tile/radar endpoints.

## Localization

Every user-facing string goes through `AppLocalizations`
(`AppLocalizations.of(context).<key>`) — never hardcode display text.

- **Sources** live in `lib/l10n/`, config in `l10n.yaml`, generated code in
  `lib/l10n/gen/`. `app_en.arb` is the template. `app_zh_TW.arb` is the home
  language, Traditional Chinese for Taiwan. `app_zh.arb` is only the base file
  gen-l10n needs for the `zh_*` variants; it is never offered as a language.
  The rest are `zh_Hant_HK`, `zh_Hans`, `yue`, `ja`, `ko`, `th`, `vi`, `fil` and
  `id` — 11 languages in all.
- **Each ARB describes itself** with a `languageName` key (the locale's own
  name). The language picker is built from the supported locales + that key
  (`core/settings/language_options.dart`), never a hardcoded list.
- **To add a language**, drop in `app_<locale>.arb` with a `languageName`. If
  `flutter_localizations` does not ship that locale (`yue` is one), also add it
  to the fallback delegates in `core/settings/locale_config.dart`, or the app
  crashes at startup. The home/fallback locale is the constant `kHomeLocale` in
  the same file.
- **ARB entries are ordered by English-alphabetical key**: within every
  `app_*.arb`, message entries are listed in alphabetical order of their
  English key (the message identifier), with each entry's `@`-metadata kept
  attached to it. Translations follow the template's order exactly — never
  by translated wording, native script, or feature grouping.
- **The home-screen widgets have their own strings**, which no ARB reaches:
  `android/app/src/main/res/values*/widget_strings.xml` and
  `ios/DPIPWidgets/*.xcstrings`.

`tool/check/l10n.sh` (a CI gate, no packages) enforces:

- every ARB has `@@locale`, `languageName` and exactly the template's keys;
- no key is defined twice in one ARB object (JSON keeps only the last copy);
- no hardcoded CJK/kana/Hangul/Thai string literals in
  `features/*/presentation/**` or `shared/widgets/**`. A genuinely non-display
  or throwaway literal is exempted with `// l10n-ignore: <reason>` (that
  line/the one above) or `l10n-ignore-file` in a file's header doc;
- the iOS widget's Siri intent has a matching string table for every locale it
  declares.
