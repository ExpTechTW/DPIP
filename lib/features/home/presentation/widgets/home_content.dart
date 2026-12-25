import 'dart:ui' show lerpDouble;

import 'package:dpip/app/theme/app_glass.dart' show heroBackdrop;
import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/home_active_events_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_eew_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_forecast_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_rain_trend_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_sheet_header.dart';
import 'package:dpip/features/home/presentation/widgets/home_weather_detail_grid.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/rain_on_card.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_lut_cache.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// How far the sheet's list has scrolled away from its hero, and the one
/// answer to whether the sheet counts as scrolled.
///
/// Everything that changes when the list scrolls reads the same ramp: the
/// cards solidify out of their sky-glass and their rain fades on [dial], and
/// the backdrop behind them blurs and dims on [step]. They used to keep a
/// threshold each. The sky froze at the first pixel and stayed sharp for
/// another 17, so its rain hung still in plain view; the rain on the cards
/// knew nothing of either, and went on stepping over a held sky for as long
/// as the list sat anywhere in its first 64 or 140 px.
class HomeScrollFocus {
  const HomeScrollFocus._();

  /// Scroll distance the ramp runs over. Short on purpose: the trend card is
  /// most of a screen's scroll away, and a ramp that long would leave the
  /// blur disconnected from the gesture that caused it. This one finishes
  /// within the first small swipe.
  static const double rampExtent = 140;

  /// How many steps the backdrop takes across [rampExtent].
  static const int steps = 4;

  /// The focus dial for scroll [offset], `0` (resting) → `1` (scrolled past
  /// the hero).
  static double dial(double offset) => (offset / rampExtent).clamp(0.0, 1.0);

  /// [dial] on its ladder — `0, 0.25, 0.5, 0.75, 1` — which is what the
  /// backdrop's blur and dim move on, so a full-screen filter changes on a
  /// few crossings instead of every scrolled pixel.
  static double step(double offset) => (dial(offset) * steps).round() / steps;

  /// Whether the sheet counts as scrolled at [offset]: the backdrop has
  /// taken its first step of blur.
  ///
  /// This is the moment the sky freezes, and it has to be this one and no
  /// earlier — a frozen sky is only acceptable under the blur that hides the
  /// hold.
  static bool isScrolled(double offset) => step(offset) > 0;

  /// Peak black the backdrop takes on the same ramp as its blur — enough to
  /// drop the sky out of competition with the cards once the list is
  /// actually moving, without turning the whole backdrop into a black hole
  /// at the top of the gesture.
  static const double maxDim = 0.45;

  /// The black over the backdrop at scroll [offset], as an alpha: [maxDim]
  /// on [step]'s ladder.
  ///
  /// Here, beside the answer to "scrolled", because two things have to agree
  /// on it: the sheet that paints it over the sky, and the header whose ink
  /// stands on that sky and has to be read against what is left of it.
  static double dim(double offset) => maxDim * step(offset);
}

/// The scrollable home dashboard shown inside the draggable sheet — the surface
/// that fills the screen when the sheet is pulled up.
///
/// A single [ListView] (driven by the sheet's [scrollController], so overscroll
/// expands the sheet) hosts the grab handle and the per-area panel. Switching
/// area slides only that panel (`_AreaSlide`); the list and its controller stay
/// put, which is what keeps the sheet height stable across a switch.
///
/// Below the header: **active events** while collapsed. Once flush full-screen
/// on a township, the header and the **rain trend** card share one block sized
/// to exactly fill the visible sheet ([_heroFloor]) — the header stays at the
/// top, the trend card sits flush against the bottom edge, and the open sky
/// animates in the gap between them instead of being crowded out by cards. The
/// **24h forecast** and active events sit below that block, off-screen until
/// the sheet is scrolled past the trend card; `HomeSheet` blurs the sky
/// backdrop in step with that same scroll so the list reads clearly once it
/// arrives. 全國 skips weather entirely (name + events only, no hero block);
/// 所在地 with no township resolved (GPS off, or the device is outside Taiwan)
/// shows the header's notice **alone** — no cards at all.
class HomeContent extends StatelessWidget {
  const HomeContent({
    super.key,
    required this.scrollController,
    this.handleOpacity = 1,
    this.reveal = 0,
    this.topInset = 0,
    this.topInsetFactor,
    this.expanded = false,
    this.weatherMode = WeatherMode.auto,
  });

  /// The draggable sheet's scroll controller.
  final ScrollController scrollController;

  /// Opacity of the grab handle — faded to 0 as the sheet reaches full, where
  /// the pull-up affordance is no longer needed.
  final double handleOpacity;

  /// How much the weather backdrop is revealed (0→1) — glass card opacity +
  /// sky-aware header ink.
  final double reveal;

  /// Extra top padding that clears the region-bar overlay as the sheet reaches
  /// full, so the content isn't hidden behind it.
  final double topInset;

  /// How much of [topInset] applies, `0`→`1`, or null for all of it.
  ///
  /// The inset grows with every pixel of the sheet's last stretch to full.
  /// As a plain number that was a new [HomeContent] — and every card in it —
  /// on each of those pixels. As a listenable it is read where it is used:
  /// the list's padding and the hero block's floor follow it, and nothing
  /// else is rebuilt.
  final ValueListenable<double>? topInsetFactor;

  /// Sheet is flush full-screen — header typography/layout step up (chart-sheet
  /// pattern); rain trend + 24h forecast appear above the active-events block
  /// (township only).
  final bool expanded;

  /// Backdrop sky mode — header ink picks dark vs white from this.
  final WeatherMode weatherMode;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<RegionStore>();
    final areaIndex = store.selectedIndex;
    final area = store.selected;
    // The hero block's bottom card slot swaps between the rain-trend chart and
    // a compact 24h summary. Track the trend alone — not the whole controller —
    // so a forecast/event update (which changes the trend not at all) doesn't
    // rebuild this whole dashboard.
    final hourTrend = context.select<HomeWeatherController, RainHourTrend?>(
      (controller) => controller.hourTrend,
    );
    // What the header prints from the station, or null while it prints none:
    // a reading for another township is held while the new one loads, and the
    // header does not show that one either. Only whether it has changed
    // matters here. A new reading is new glyphs in a box of the same size,
    // which is the one change the header's rain outline cannot notice by
    // itself (see [RainOnCard.silhouetteToken]). The page above rebuilds this
    // dashboard for the same change already, so watching it costs no build.
    final headerReading = context.select<HomeWeatherController, Object?>(
      (controller) => controller.weatherCode == controller.areaCode
          ? controller.weather?.data
          : null,
    );
    // 所在地 with no township (GPS off, or outside Taiwan) has nothing to
    // report on. The header already says so; showing cards below it would only
    // be rows of dashes and empty feeds pretending to be readings for a place
    // we could not identify.
    final located = area is! CurrentArea || area.code != null;
    final showWeather = area is! NationwideArea && located;
    // MediaQuery.paddingOf(context).bottom is *not* the device's real bottom
    // safe area in this subtree — MainShell's Scaffold(extendBody: true)
    // overrides it to the bottom-nav bar's reserved height, so this reads
    // straight off the platform view (see the original `_build` doc). Computed
    // once here, not per scroll tick.
    final bottomSafeArea = MediaQueryData.fromView(View.of(context))
        .padding
        .bottom;
    // The sky re-bakes rarely; the scroll focus dial moves on every tick. The
    // ListView's *shell* rebuilds only when the sky changes — the scroll-driven
    // reveal/focus dial lives one level down, on the panel's own listenable,
    // so a scroll tick rebuilds the cards it changes instead of the whole list.
    return ListenableBuilder(
      listenable: SkyLutCache.ambients,
      builder: (context, _) {
        final sky = SkyLutCache.cardAmbient.value;
        return _build(
          context,
          areaIndex,
          located,
          showWeather,
          sky,
          hourTrend,
          bottomSafeArea,
          headerReading,
        );
      },
    );
  }

  /// Resting-state breathing room between the trend card's own bottom edge
  /// and the safe area below it, on top of the safe area itself, so the card
  /// doesn't read as glued to the very edge of the screen.
  static const double _restBottomGap = AppSpacing.xl;

  /// Scroll distance over which the hero block's *entire* trailing reserve —
  /// [_restBottomGap] and the safe area alike — collapses to 0. Short on
  /// purpose, same reasoning as the scrolled sky's own ramp (`_SheetSky`):
  /// both are a resting-state concern, not something to keep paying for once
  /// the sheet is actually moving.
  ///
  /// The safe area has to ramp away too, not just stay as a fixed floor under
  /// [_restBottomGap] — it exists only because the trend card sits at the
  /// physical bottom of the screen *at rest*. The moment the list scrolls,
  /// the card is no longer there and nothing about the device's home
  /// indicator applies to it anymore; holding that reserve open regardless
  /// just leaves it as dead space between the trend card and the forecast
  /// card once scrolled — taller than [AppSpacing.lg], the gap every other
  /// pair of cards on the second page actually uses, and visibly
  /// inconsistent with them.
  static const double _bottomGapRampExtent = 32;

  /// Current size of the hero block's trailing reserve — [_restBottomGap]
  /// plus [bottomSafeArea] — for the live scroll [offset].
  static double _heroBottomGap(double offset, double bottomSafeArea) {
    final rest = _restBottomGap + bottomSafeArea;
    final t = (offset / _bottomGapRampExtent).clamp(0.0, 1.0);
    return rest * (1 - t);
  }

  /// Scroll distance over which the hero's forecast card grows from its
  /// one-glance summary (title + hour chips) to the full card (sparkline +
  /// detail band). Independent of the shorter resting-state ramps around it —
  /// this one is the *point* of the gesture on a dry hour, so it deserves the
  /// distance.
  static const double _forecastExpandExtent = 200;

  /// Minimum room for the header + the hero's bottom weather card. A short
  /// phone can provide less than this after the region-bar inset; making that
  /// extra height part of the outer list keeps both the loading/rain card and
  /// the fully expanded dry forecast scrollable instead of clipping them.
  static const double _minimumWeatherHeroHeight = 760;

  /// Current growth of the hero forecast card for [offset], over whichever is
  /// shorter: [_forecastExpandExtent] or the scroll [reach] the list actually
  /// has.
  ///
  /// The ramp has to be normalised because the distance it asks for is not a
  /// distance the list is guaranteed to own. The hero block fills the viewport
  /// exactly, so everything the sheet can scroll is what sits *after* it — on
  /// a dry hour that is the grab handle, one gap and the (usually empty)
  /// active-events card, about 140 px. A fixed 200 px ramp then tops out near
  /// 0.7 at the very bottom of the list: the card could never finish opening
  /// on a tall phone, no matter how hard it was pulled. Short phones hid this,
  /// because [_minimumWeatherHeroHeight] hands them a hero taller than their
  /// own viewport and the leftover is scroll distance; so did a larger text
  /// size, which grows the cards below and with them the reach — which is why
  /// this reads as a per-device, per-text-size bug rather than a constant.
  ///
  /// [reach] of 0 means the list cannot scroll at all, so no gesture is left
  /// to reveal anything with: the card opens rather than sitting forever at
  /// its summary.
  static double _forecastExpansion(double offset, double reach) {
    if (reach <= 0) return 1;
    final extent = reach < _forecastExpandExtent
        ? reach
        : _forecastExpandExtent;
    return (offset / extent).clamp(0.0, 1.0);
  }

  /// How wet the rain-trend card gets for a given backdrop.
  ///
  /// These are positions on the reference's own weather-type ladder, not a free dial.
  /// Both effects switch whole parameter sets by the weather-type enum,
  /// and the ladder is counter-intuitive: **lighter rain means smaller, denser
  /// beads and sparser edge water**. Below 0.35 is the drizzle rung, 0.35 to
  /// 0.7 steady rain, and from there up the downpour only thunderstorm
  /// reaches.
  ///
  /// Plain rain sits in the middle. It was at 0.3 for a while, and that is
  /// drizzle: an edge tapped now and then, with separate puddles on it. An
  /// ordinary rainy day read as barely raining.
  static double _cardRain(WeatherMode mode) => switch (mode) {
    WeatherMode.rain => 0.5,
    WeatherMode.thunderstorm => 0.85,
    _ => 0.0,
  };

  Widget _build(
    BuildContext context,
    int areaIndex,
    bool located,
    bool showWeather,
    Color? sky,
    RainHourTrend? hourTrend,
    double bottomSafeArea,
    Object? headerReading,
  ) {
    // A dry hour (empty `[]` response, or an all-zero series) hides the
    // rain-trend card entirely; the hero block's bottom slot is taken over by
    // a compact 24h forecast so the sheet still has a weather card to read at
    // rest. Null (still loading / failed) keeps the trend card's own pane.
    int? rainMinute;
    RainHourTrendSummary? trendSummary;
    // What the panel holds that does not follow the scroll, kept from one tick
    // to the next: handed the widget it already has, the framework leaves the
    // whole subtree alone. The telemetry grid alone is over two hundred
    // widgets. Everything these are built from is either fixed for one run of
    // this method or listened to by the card itself, except the clock, which
    // they read as they build and no finer than the minute: the sun and moon
    // of now, the current hour, day or night, the age of the rain series. So
    // a new minute, on either count, makes new ones.
    //
    // The forecast and the detail grid sit in a [RepaintBoundary] each as well:
    // a tick repaints the whole panel, and nothing in those two has changed.
    //
    // The alert and active-events cards are not among them. When a warning is
    // over is theirs to read on every build, to the instant.
    (int, int)? heldFor;
    ({double dim, Widget child})? heldHeader;
    Widget? heldForecast;
    Widget? heldDetail;
    // The hero block needs the sheet's own live pixel height, which only a
    // LayoutBuilder can give — MediaQuery reports the *screen*, not the
    // sheet's current size mid-expand. That height changes on every frame of
    // a drag, though, and a LayoutBuilder that builds the dashboard runs the
    // whole of this again for each one — every card, to move one number.
    // [_SheetViewport] measures the same height and hands it down as a
    // listenable instead, and the one widget that needs it ([_HeroFloor])
    // is the one widget that follows it.
    //
    // The floor always fills the *entire* viewport (topInset to its bottom
    // edge) rather than stopping short of the safe area — the safe area is
    // reserved *inside* the block instead (see the Padding around the hero
    // Column below). Stopping short here, as an earlier version of this did,
    // left the block's declared bottom edge short of the screen's own bottom
    // edge, and whatever the *next* list item happened to be — the
    // AppSpacing.lg spacer before the forecast section, or the forecast card
    // itself once the spacer was too short to cover the gap — was free to
    // paint into that leftover strip. Filling the whole viewport here
    // guarantees nothing after the hero block is ever visible at rest,
    // regardless of how the safe area compares to that spacer's size.
    final insetFactor =
        topInsetFactor ?? const AlwaysStoppedAnimation<double>(1);
    final statusBarTop = MediaQuery.paddingOf(context).top;
    final heroSky = SkyLutCache.heroAmbient.value ?? sky;
    final topMaskColor = heroSky == null
        ? HomeWeatherPalette.resolve(
            Theme.of(context).colorScheme,
            reveal: reveal,
            sky: sky,
            weatherMode: weatherMode,
          ).topBarMask
        : Color.lerp(
            Theme.of(context).colorScheme.surface,
            heroBackdrop(heroSky, dim: HomeScrollFocus.maxDim),
            reveal,
          )!;
    return _SheetViewport(
      builder: (context, viewport) {
        // Collapsed, or nothing to anchor a hero to: no floor, and an empty
        // tail after the header instead of the trend/forecast card.
        final hero = expanded && showWeather;
        return Stack(
          fit: StackFit.expand,
          children: [
            _DashboardList(
              controller: scrollController,
              topInset: topInset,
              topInsetFactor: insetFactor,
              bottomInset: AppSpacing.lg + bottomSafeArea,
              children: [
                HomeSheetHandle(opacity: handleOpacity),
                // The grab handle above stays put; only the per-area panel slides.
                _AreaSlide(
                  index: areaIndex,
                  // The scroll focus dial drives every card's reveal and the hero
                  // block's trailing reserve — one listenable, one builder — so a
                  // scroll tick rebuilds this panel's cards rather than the whole
                  // ListView shell around it (which rebuilds only when the sky
                  // re-bakes, in [build]).
                  child: _SaturatingOffsetBuilder(
                    controller: scrollController,
                    // Every dial below is a pure clamp of the offset, and the
                    // longest ramp saturates at [_forecastExpandExtent] — past it,
                    // and on any repeated offset, nothing in this panel can
                    // change, so the raw controller's per-pixel notifications
                    // (60–120 Hz through every drag and fling settle) used to
                    // rebuild the whole panel for identical output. While the sheet
                    // is collapsed (`!expanded`), the hero block and its scroll
                    // ramps are absent and the list only drags the sheet itself;
                    // keeping saturation at 0 until `expanded` flips true avoids
                    // sampling the collapsed list's zero `maxScrollExtent` while
                    // the drag crosses `reveal > 0` on the way up. Keep this the
                    // max of the ramp extents if a longer ramp is ever added.
                    saturation: expanded ? _forecastExpandExtent : 0,
                    builder: (context, reading) {
                      // Scrolling can rebuild just this panel after a minute
                      // rolls over. Choose the slot and its contents together,
                      // reducing the series only when that minute changes.
                      final minute = hourTrend?.elapsedMinutes ?? 0;
                      if (minute != rainMinute) {
                        rainMinute = minute;
                        trendSummary = hourTrend?.summaryAt(minute);
                      }
                      final now = (
                        AppTime.utc.millisecondsSinceEpoch ~/
                            Duration.millisecondsPerMinute,
                        minute,
                      );
                      if (now != heldFor) {
                        heldFor = now;
                        heldHeader = null;
                        heldForecast = null;
                        heldDetail = null;
                      }
                      final dryTrend =
                          trendSummary?.grade == RainHourTrendGrade.none;
                      final offset = reading.offset;
                      // Rain on the cards fades out as the list scrolls and
                      // the sky freezes under the blur, while the cards keep
                      // their sky-adaptive palette instead of snapping back
                      // to the app's generic theme surface.
                      final rainOpacity =
                          reveal * (1 - HomeScrollFocus.dial(offset));
                      final cardReveal = reveal;
                      final dim = HomeScrollFocus.dim(offset);
                      if (heldHeader?.dim != dim) {
                        heldHeader = (
                          dim: dim,
                          child: HomeSheetHeader(
                            // The sheet's reveal, not the one the
                            // scroll has wound back for the cards. A
                            // card turns back into a plate of the
                            // theme as the list scrolls, and its ink
                            // goes back to the theme with it; the
                            // header has no plate. What is behind it
                            // is still the sky, only darker, so its
                            // ink stays the sky's and is told how
                            // much darker. Handing it the wound-back
                            // reveal put the light theme's dark ink
                            // on a sky dimmed by half: 1.0 to 1.7 : 1
                            // with the readings still on screen.
                            reveal: reveal,
                            dim: dim,
                            expanded: expanded,
                            weatherMode: weatherMode,
                            sky: SkyLutCache.heroAmbient.value,
                          ),
                        );
                      }
                      final forecastExpansion = _forecastExpansion(
                        offset,
                        reading.reach,
                      );
                      // Whether the water on the cards steps. It follows the
                      // same answer the sky freezes on, with one difference the
                      // sky does not need: the sky is hidden under the blur by
                      // then, and the cards are not. Their water is still at
                      // seven eighths of its strength when the backdrop takes
                      // its first step, and fades over the rest of the ramp. So
                      // while the list is moving it keeps stepping — the frame
                      // is being drawn anyway, and water that stopped dead under
                      // a moving finger is the defect this replaces. What it
                      // must not do is keep the display awake by itself: once
                      // the list comes to rest scrolled, nothing else on the
                      // page is animating, and the water holds.
                      final rainActive = !reading.parked;
                      return Column(
                        key: ValueKey(areaIndex),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Unconditional shape, only conditional values — see
                          // the crash note above _HomeContentState. No hero just
                          // means a floor of 0 (no constraint, shrinks to
                          // content) and an empty tail after the header instead
                          // of the trend/forecast card; HomeSheetHeader's own
                          // ancestor chain (this floor > Padding > Column >
                          // RainOnCard) never changes shape, so it never needs to
                          // be torn down and rebuilt when the sheet opens or
                          // closes.
                          // A floor, not a fixed height: the block is as tall as
                          // the viewport whenever its own content fits in that,
                          // and taller when it does not. At the largest
                          // text step the header and the fully opened forecast
                          // card together want ~60 px more than the viewport, and
                          // a fixed height turned that into a RenderFlex overflow
                          // — the bottom of the card, silently cut. Growing
                          // instead hands the surplus to the list as scroll
                          // distance, which is where a block taller than the
                          // screen belongs.
                          //
                          // The floor is a `minHeight` and the column below sizes
                          // to its children (`MainAxisSize.min`), which is why the
                          // gap between header and card is `spaceBetween` rather
                          // than the [Expanded] it used to be: a flex reads its
                          // *constrained* size, so it still fills the floor and
                          // still parks the card against the bottom edge, but it
                          // is now free to exceed it instead of overflowing. An
                          // [IntrinsicHeight] would express the same thing and
                          // cannot be used — the header holds a [LayoutBuilder],
                          // which refuses to answer intrinsic queries.
                          _HeroFloor(
                            viewport: hero ? viewport : null,
                            topInset: topInset,
                            topInsetFactor: insetFactor,
                            // Only the trailing gap depends on scroll offset, so
                            // that is all this block's Padding re-reads per tick.
                            child: Padding(
                              // Deflates the block height so the gap between
                              // header and trend card shrinks by exactly
                              // this much and the floor itself — and with it the
                              // forecast/events fold below — never moves. Collapses
                              // to 0 as the sheet scrolls — see
                              // [_bottomGapRampExtent] on why that includes the
                              // safe area, not just the nicety gap on top of it.
                              padding: EdgeInsets.only(
                                bottom: hero
                                    ? _heroBottomGap(offset, bottomSafeArea)
                                    : 0,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  RainOnCard(
                                    // Text and icons, not a solid card face — a
                                    // flat top-edge collision would pool water in
                                    // every gap between glyphs. Silhouette
                                    // rasterises the header itself and catches drops
                                    // on its actual outline instead.
                                    //
                                    // Not gated — see [RainOnCard.gated]. The gate
                                    // closes once the card has risen [_gateCloseDistance]
                                    // above where it settled, which is exactly what
                                    // pulling the sheet up does to this header: it
                                    // starts most of a screen down (rest detent) and
                                    // rides up with the drag. Gating it there would
                                    // cut the header's water off the moment the sheet
                                    // is dragged, and the low-water mark ([_restTopY])
                                    // pins it shut afterwards. The surrounding scroll
                                    // view culls its paint once it truly scrolls out.
                                    intensity: _cardRain(weatherMode),
                                    opacity: rainOpacity,
                                    active: rainActive,
                                    glass: false,
                                    silhouette: true,
                                    // The outline is a picture of the header, and
                                    // the header changes without changing size:
                                    // a new reading is new digits in the same
                                    // box, and opening the sheet restyles the
                                    // type over a few frames.
                                    silhouetteToken: (expanded, headerReading),
                                    gated: false,
                                    child: heldHeader!.child,
                                  ),
                                  if (hero) ...[
                                    // The gap between this card and the header —
                                    // the column's `spaceBetween` — is the point:
                                    // open sky between the two fixed edges, not a
                                    // forgotten card. `HomeSheet` blurs it back in
                                    // once the scroll below carries the trend card
                                    // past the top.
                                    if (dryTrend)
                                      // A dry hour has no rain chart, so the forecast
                                      // card itself takes the hero slot — a one-glance
                                      // summary (title + hour chips) at rest that
                                      // grows into the full card as the sheet is
                                      // pulled up, and rains on the card like the
                                      // trend card does.
                                      RainOnCard(
                                        intensity: _cardRain(weatherMode),
                                        opacity: rainOpacity,
                                        active: rainActive,
                                        cornerRadius: AppRadius.lg,
                                        // The fill the section below gives its
                                        // card, for the water standing on it —
                                        // see [RainOnCard.surface].
                                        surface: HomeWeatherPalette.resolve(
                                          Theme.of(context).colorScheme,
                                          reveal: cardReveal,
                                          sky: sky,
                                          weatherMode: weatherMode,
                                        ).cardFill,
                                        child: HomeForecastSection(
                                          key: ValueKey(
                                            'forecast-hero-$areaIndex',
                                          ),
                                          expansion: forecastExpansion,
                                          reveal: cardReveal,
                                          sky: sky,
                                          weatherMode: weatherMode,
                                        ),
                                      )
                                    else
                                      HomeRainTrendSection(
                                        key: ValueKey('rain-$areaIndex'),
                                        summary: trendSummary,
                                        summarySource: hourTrend,
                                        summaryMinute: minute,
                                        reveal: cardReveal,
                                        sky: sky,
                                        weatherMode: weatherMode,
                                        // Only this card gets wet. The reference rains
                                        // on the card, not the page, and the effect
                                        // belongs on the one block that is *about*
                                        // rain. The grade is the weather's; [reveal]
                                        // gates visibility separately inside the
                                        // section, the way the engine's scene alpha
                                        // does — multiplying them together washed the
                                        // water down to a third of its opacity.
                                        rain: _cardRain(weatherMode),
                                        rainOpacity: rainOpacity,
                                        rainActive: rainActive,
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          SizedBox(
                            height: expanded ? AppSpacing.lg : AppSpacing.md,
                          ),
                          // A live EEW alert rides above every card — it is the one
                          // thing on the dashboard that matters in the seconds it
                          // exists. Nothing renders when calm, so the sheet's
                          // ordinary layout is untouched outside an earthquake.
                          //
                          // Full-screen only: while the sheet rests half-open,
                          // `HomeMonitorBanner` is still on screen carrying the same
                          // alert (it only slides away as the sheet rises), and two
                          // copies of one warning in one view is one too many. The
                          // card takes over exactly where the banner leaves off.
                          if (expanded) ...[
                            HomeEewSection(
                              reveal: cardReveal,
                              sky: sky,
                              weatherMode: weatherMode,
                            ),
                            // The section renders nothing when calm — only reserve
                            // the gap below it while an alert (or the notice that
                            // the feed is down) is actually showing,
                            // or a calm dashboard gains an extra empty lg here on
                            // top of the one already before this section.
                            if (HomeEewSection.isActive(context))
                              const SizedBox(height: AppSpacing.lg),
                          ],
                          // Collapsed, or nothing to anchor a hero to: active events
                          // only. Full-screen township: the hero above, then forecast
                          // → events reached by scrolling past it. 全國: events only
                          // (no point weather). A dry hour carries its one forecast
                          // card in the hero itself, so nothing repeats below the fold.
                          if (hero && !dryTrend) ...[
                            heldForecast ??= RepaintBoundary(
                              key: ValueKey('forecast-$areaIndex'),
                              child: HomeForecastSection(
                                reveal: cardReveal,
                                sky: sky,
                                weatherMode: weatherMode,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                          if (located)
                            HomeActiveEventsSection(
                              key: ValueKey('active-$areaIndex'),
                              areaIndex: areaIndex,
                              reveal: cardReveal,
                              expanded: expanded,
                              sky: sky,
                              weatherMode: weatherMode,
                            ),
                          if (hero) ...[
                            const SizedBox(height: AppSpacing.lg),
                            heldDetail ??= RepaintBoundary(
                              key: ValueKey('detail-$areaIndex'),
                              child: HomeWeatherDetailGrid(
                                reveal: cardReveal,
                                sky: sky,
                                weatherMode: weatherMode,
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
            // Smooth top status-bar scrim that fades in as the expanded list
            // scrolls, so scrolled text never clashes behind the clock or
            // Dynamic Island.
            if (expanded && statusBarTop > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: _StatusBarScrollMask(
                    controller: scrollController,
                    statusBarHeight: statusBarTop,
                    maskColor: topMaskColor,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Least height of the hero block (header + open sky + rain trend card):
  /// the entire viewport below [topInset], and never less than
  /// [_minimumWeatherHeroHeight]. [viewportHeight] is the sheet's live pixel
  /// height as [_SheetViewport] measured it, not derived from [MediaQuery] —
  /// the sheet is mid-expand (not yet at the screen's full height) for the
  /// first several frames after [expanded] turns true, and this has to track
  /// that, not the eventual rest state.
  ///
  /// Deliberately fills the whole viewport rather than stopping short of the
  /// safe area — see [_build]'s comment on why the safe area is reserved
  /// *inside* the block instead of by shrinking this.
  ///
  /// A height that is not finite gives no floor at all. Nothing upstream
  /// hands the sheet one today, but an infinite constraint is a hard crash,
  /// not a bad-looking frame — and it is also what [_SheetViewport] reports
  /// until its first layout.
  static double _heroFloor(double viewportHeight, double topInset) {
    if (!viewportHeight.isFinite) return 0;
    final height = viewportHeight - topInset;
    return height < _minimumWeatherHeroHeight
        ? _minimumWeatherHeroHeight
        : height;
  }
}

/// Slides its [child] in from the side when the area [index] changes, so a
/// switch reads as the whole panel moving (a horizontal shared-axis
/// transition): the incoming panel enters from the direction of travel while the
/// outgoing one leaves the opposite way.
///
/// Sits inside the sheet's [ListView] as a single child, so the list's scroll
/// controller is untouched by a switch. [StackFit.passthrough] hands the list's
/// tight-width constraint to both panels so their [Column] stretch resolves.
class _AreaSlide extends StatefulWidget {
  const _AreaSlide({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_AreaSlide> createState() => _AreaSlideState();
}

class _AreaSlideState extends State<_AreaSlide>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  // Captured in initState, not via `late … = widget.…`: a lazy initializer's
  // first read lands inside didUpdateWidget, after `widget` already advanced —
  // which would make `_index` adopt the new value and skip the transition.
  late Widget _current;
  Widget? _previous;
  late int _index;
  bool _forward = true;

  /// Where the outgoing panel starts sliding from (fraction of width). Normally
  /// 0 (centred); on an interrupted switch it's the still-entering panel's
  /// current position, so it continues smoothly instead of jumping to centre.
  double _outgoingStart = 0;

  @override
  void initState() {
    super.initState();
    _current = widget.child;
    _index = widget.index;
    _controller = AnimationController(vsync: this, duration: AppMotion.medium)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _previous = null);
        }
      });
  }

  @override
  void didUpdateWidget(covariant _AreaSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != _index) {
      // If a slide is still running, the current panel is mid-entry — hand the
      // outgoing panel its live position so it doesn't snap back to centre.
      final curved = Curves.easeInOutCubicEmphasized.transform(
        _controller.value,
      );
      _outgoingStart = _previous == null
          ? 0.0
          : (_forward ? 1.0 : -1.0) * (1 - curved);
      _forward = widget.index > _index;
      _index = widget.index;
      _previous = _current;
      _current = widget.child;
      _controller.forward(from: 0);
    } else {
      // A content-only rebuild (e.g. reveal changed) — no switch to animate.
      _current = widget.child;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_previous == null) return _current;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeInOutCubicEmphasized.transform(_controller.value);
        final dir = _forward ? 1.0 : -1.0;
        return Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.hardEdge,
          children: [
            // Incoming panel sizes the stack; it slides in from the travel side.
            FractionalTranslation(
              translation: Offset(dir * (1 - t), 0),
              child: _current,
            ),
            // Outgoing panel slides out the opposite way, continuing from
            // wherever it was if this switch interrupted one. Top-anchored (not
            // fill) so it keeps its own height — a taller outgoing panel just
            // clips as it leaves rather than overflowing.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: FractionalTranslation(
                translation: Offset(lerpDouble(_outgoingStart, -dir, t)!, 0),
                child: _previous,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The grab handle shown at the top of the home sheet.
class HomeSheetHandle extends StatelessWidget {
  const HomeSheetHandle({super.key, this.opacity = 1});

  final double opacity;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant
        .withValues(alpha: 0.4 * opacity.clamp(0.0, 1.0));
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

/// How far the list is scrolled and how far it *can* be scrolled: the offset
/// clamped to `[0, saturation]`, and the position's own max scroll extent.
///
/// `parked` is the list at rest somewhere scrolled ([HomeScrollFocus.isScrolled])
/// — no finger on it and no fling running. It is where the water on the cards
/// holds: see the note on `rainActive` in [HomeContent].
typedef _ScrollReading = ({double offset, double reach, bool parked});

/// Rebuilds [builder] only when the scroll reading — offset clamped to
/// `[0, saturation]`, the reach the ramps are measured against, and whether
/// the list has come to rest scrolled — actually changes.
///
/// A [ScrollController] notifies on every scrolled pixel. The panel this
/// drives derives everything from clamping ramps that saturate early, so most
/// of those notifications produce byte-identical output — the clamp runs
/// here, in the listener, and the record's own equality drops the duplicates
/// before any widget rebuilds.
class _SaturatingOffsetBuilder extends StatefulWidget {
  const _SaturatingOffsetBuilder({
    required this.controller,
    required this.saturation,
    required this.builder,
  });

  final ScrollController controller;
  final double saturation;
  final Widget Function(BuildContext context, _ScrollReading reading) builder;

  @override
  State<_SaturatingOffsetBuilder> createState() =>
      _SaturatingOffsetBuilderState();
}

class _SaturatingOffsetBuilderState extends State<_SaturatingOffsetBuilder> {
  late final ValueNotifier<_ScrollReading> _reading;

  /// True between a newly active [widget.saturation] (`initState` or a
  /// collapsed → expanded transition in `didUpdateWidget`) and the post-frame
  /// callback after that frame's layout pass. While true, the controller's
  /// `maxScrollExtent` still reflects the previous collapsed (or outgoing area)
  /// layout — typically 0 — so [_read] reports [widget.saturation] instead of
  /// popping the forecast card open on the expand frame.
  bool _awaitingExpandLayout = false;

  /// Deduplicates post-frame re-reads when multiple metrics or activity
  /// notifications arrive in the same frame.
  bool _syncScheduled = false;

  /// Metrics signal from [_DashboardList]'s `NotificationListener` so content
  /// height changes (expanding the sheet, loading cards, switching areas) are
  /// reflected even when the scroll offset never leaves 0.
  Listenable? _metrics;

  /// Computes the clamped offset, normalised reach, and parked flag.
  ///
  /// Before first layout — or on the expand frame before the newly mounted
  /// hero/detail children have been laid out — `maxScrollExtent` is unset or
  /// still carries the collapsed list's 0. Reporting [widget.saturation] until
  /// layout settles prevents `_forecastExpansion(0, 0)` from popping the
  /// forecast card open at rest.
  ///
  /// When `offset == 0` and `maxScrollExtent > 0`, `reach` is normalised to
  /// [widget.saturation] (and otherwise clamped to `[0, saturation]`) because
  /// `_forecastExpansion` cannot distinguish any positive reach at `offset == 0`
  /// or any reach above [widget.saturation] while scrolled — keeping small
  /// viewport-height jitter during the sheet's final expand pixels from
  /// rebuilding the dashboard.
  _ScrollReading _read() {
    if (widget.saturation <= 0) {
      return (offset: 0.0, reach: 0.0, parked: false);
    }
    if (!widget.controller.hasClients) {
      return (offset: 0.0, reach: widget.saturation, parked: false);
    }
    final position = widget.controller.position;
    _watch(position);
    final offset = position.hasPixels
        ? position.pixels.clamp(0.0, widget.saturation)
        : 0.0;
    // Both are still unset while this builds inside the list's very first
    // layout, and reading either one there throws.
    final rawReach = !_awaitingExpandLayout && position.hasContentDimensions
        ? position.maxScrollExtent
        : widget.saturation;
    final reach = rawReach <= 0
        ? 0.0
        : (offset <= 0
              ? widget.saturation
              : rawReach.clamp(0.0, widget.saturation));
    return (
      offset: offset,
      reach: reach,
      parked:
          HomeScrollFocus.isScrolled(offset) &&
          !position.isScrollingNotifier.value,
    );
  }

  /// The position whose scroll activity is being followed.
  ///
  /// A controller says when the offset moves, and a list comes to rest
  /// without moving: the last tick of a fling carries the final offset while
  /// the fling is still the running activity, and nothing is announced when
  /// it ends. The position's own notifier is the only one that says so.
  ///
  /// Followed from [_read] rather than once at the start, because the
  /// position is the scroll view's to replace — it makes a new one when its
  /// physics or the display's density change — and every reading needs the
  /// current one anyway.
  ScrollPosition? _watched;

  void _watch(ScrollPosition position) {
    if (identical(position, _watched)) return;
    _watched?.isScrollingNotifier.removeListener(_onActivity);
    _watched = position;
    position.isScrollingNotifier.addListener(_onActivity);
  }

  void _onScroll() => _reading.value = _read();

  void _scheduleSync() {
    if (_syncScheduled) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted) return;
      _awaitingExpandLayout = false;
      _onScroll();
    });
  }

  void _onActivity() {
    // A position re-evaluates a running fling when its content changes size,
    // which happens inside layout — and a reading that changes there would
    // mark the panel for a rebuild in the middle of the frame it is being
    // laid out in, which the framework refuses. Take it after the frame.
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _scheduleSync();
      return;
    }
    _onScroll();
  }

  void _onMetrics() {
    if (widget.saturation <= 0) return;
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _scheduleSync();
      return;
    }
    _awaitingExpandLayout = false;
    _onScroll();
  }

  @override
  void initState() {
    super.initState();
    _awaitingExpandLayout = widget.saturation > 0;
    _reading = ValueNotifier(_read());
    widget.controller.addListener(_onScroll);
    if (_awaitingExpandLayout) {
      _scheduleSync();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final metrics = _ScrollMetricsScope.maybeOf(context);
    if (!identical(metrics, _metrics)) {
      _metrics?.removeListener(_onMetrics);
      _metrics = metrics;
      metrics?.addListener(_onMetrics);
    }
  }

  @override
  void didUpdateWidget(_SaturatingOffsetBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controllerChanged = !identical(
      oldWidget.controller,
      widget.controller,
    );
    if (controllerChanged) {
      oldWidget.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
    if (oldWidget.saturation <= 0 && widget.saturation > 0) {
      _awaitingExpandLayout = true;
      _onScroll();
      _scheduleSync();
    } else if (widget.saturation <= 0) {
      _awaitingExpandLayout = false;
      if (controllerChanged || oldWidget.saturation != widget.saturation) {
        _onScroll();
      }
    } else if (controllerChanged || oldWidget.saturation != widget.saturation) {
      _onScroll();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    _metrics?.removeListener(_onMetrics);
    _reading.dispose();
    // Safe on a position that is already gone: removing a listener from a
    // disposed notifier is allowed, for exactly this ordering.
    _watched?.isScrollingNotifier.removeListener(_onActivity);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<_ScrollReading>(
    valueListenable: _reading,
    builder: (context, reading, _) => widget.builder(context, reading),
  );
}

/// Measures the height the sheet gives the dashboard and hands it to
/// [builder] as a listenable, so the dashboard is not rebuilt to learn it.
///
/// A [LayoutBuilder] is still what reads the height — nothing else knows the
/// sheet's size in the middle of a drag — but its builder runs again whenever
/// that size changes, and the sheet's size changes on every frame of a drag.
/// Building the dashboard in there rebuilt every card for each of them. Here
/// the dashboard is built once per build of *this* widget and held; the
/// layout pass only writes the new height into the notifier and hands the
/// same widget back, which the framework recognises and leaves alone.
///
/// The notifier is written during layout. That is allowed for exactly the
/// listeners it has: widgets below the [LayoutBuilder], which it is in the
/// middle of building anyway.
class _SheetViewport extends StatefulWidget {
  const _SheetViewport({required this.builder});

  /// Builds the dashboard. `height` is the sheet's own height in logical
  /// pixels, and infinite until the first layout has measured it.
  final Widget Function(BuildContext context, ValueListenable<double> height)
  builder;

  @override
  State<_SheetViewport> createState() => _SheetViewportState();
}

class _SheetViewportState extends State<_SheetViewport> {
  final ValueNotifier<double> _height = ValueNotifier(double.infinity);

  @override
  void dispose() {
    _height.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.builder(context, _height);
    return LayoutBuilder(
      builder: (context, constraints) {
        _height.value = constraints.maxHeight;
        return child;
      },
    );
  }
}

/// Relays outer-list `ScrollMetricsNotification`s from [_DashboardList] down to
/// [_SaturatingOffsetBuilder] (which sits inside the `ListView`, below the
/// notification's upward bubble path).
class _ScrollMetricsSignal extends ChangeNotifier {
  void notify() => notifyListeners();
}

class _ScrollMetricsScope extends InheritedWidget {
  const _ScrollMetricsScope({required this.metrics, required super.child});

  final Listenable metrics;

  static Listenable? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_ScrollMetricsScope>()
      ?.metrics;

  @override
  bool updateShouldNotify(_ScrollMetricsScope oldWidget) =>
      !identical(metrics, oldWidget.metrics);
}

/// The dashboard's list, with a top padding that follows [topInsetFactor].
///
/// Only the list's own shell is rebuilt when the factor moves. [children] is
/// handed over as the same list each time, and a list view that is given the
/// very list it already has does not rebuild what is in it.
/// The platform's own scroll physics, except that the list stops dead at its
/// last card.
///
/// Past the last card there is only the sky behind the sheet, and iOS's
/// default bounce let the list be pulled most of a screen into it — its
/// friction fades to nothing as the overscroll nears the viewport height, so
/// it read as endless.
///
/// Only that edge, and nothing else about the parent: the sheet is dragged and
/// snapped through this list, and swapping the whole physics for
/// [ClampingScrollPhysics] also changed what the drags and flings that move
/// the sheet feel like on iOS. The top edge needs nothing — pulling down there
/// drags the sheet itself, which its scroll position handles before physics is
/// consulted.
class _ClampedBottomPhysics extends ScrollPhysics {
  const _ClampedBottomPhysics({super.parent});

  @override
  _ClampedBottomPhysics applyTo(ScrollPhysics? ancestor) =>
      _ClampedBottomPhysics(parent: buildParent(ancestor));

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final max = position.maxScrollExtent;
    // Already at (or past) the end and moving further: refuse all of it.
    if (position.pixels >= max && value > position.pixels) {
      return value - position.pixels;
    }
    // Crossing the end in this step: keep the part up to it.
    if (position.pixels < max && value > max) return value - max;
    return super.applyBoundaryConditions(position, value);
  }
}

class _DashboardList extends StatefulWidget {
  const _DashboardList({
    required this.controller,
    required this.topInset,
    required this.topInsetFactor,
    required this.bottomInset,
    required this.children,
  });

  final ScrollController controller;
  final double topInset;
  final ValueListenable<double> topInsetFactor;
  final double bottomInset;
  final List<Widget> children;

  @override
  State<_DashboardList> createState() => _DashboardListState();
}

class _DashboardListState extends State<_DashboardList> {
  final _ScrollMetricsSignal _metrics = _ScrollMetricsSignal();

  bool _onMetrics(ScrollMetricsNotification notification) {
    // Only the outer dashboard ListView's metrics matter — ignore nested
    // horizontal scrollables such as the 24h forecast chip strip.
    if (notification.depth == 0) {
      _metrics.notify();
    }
    return false;
  }

  @override
  void dispose() {
    _metrics.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: _onMetrics,
        child: _ScrollMetricsScope(
          metrics: _metrics,
          child: ValueListenableBuilder<double>(
            valueListenable: widget.topInsetFactor,
            builder: (context, factor, _) => ListView(
              controller: widget.controller,
              physics: const _ClampedBottomPhysics(),
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                widget.topInset * factor,
                AppSpacing.lg,
                widget.bottomInset,
              ),
              children: widget.children,
            ),
          ),
        ),
      );
}

/// Holds the hero block to at least the height of the sheet's viewport below
/// the top inset — see [HomeContent._heroFloor].
///
/// The two things that height is made of both move while the sheet is
/// dragged, so this is the one place that listens to them, and [child] — the
/// whole hero block — is passed through untouched.
///
/// A null [viewport] is no hero and no floor. The widget keeps its shape
/// either way, which is what lets the header inside keep its state when the
/// sheet opens and closes.
class _HeroFloor extends StatelessWidget {
  const _HeroFloor({
    required this.viewport,
    required this.topInset,
    required this.topInsetFactor,
    required this.child,
  });

  final ValueListenable<double>? viewport;
  final double topInset;
  final ValueListenable<double> topInsetFactor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewport = this.viewport;
    return ListenableBuilder(
      listenable: viewport == null
          ? const AlwaysStoppedAnimation<double>(0)
          : Listenable.merge([viewport, topInsetFactor]),
      builder: (context, child) => ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: viewport == null
              ? 0
              : HomeContent._heroFloor(
                  viewport.value,
                  topInset * topInsetFactor.value,
                ),
        ),
        child: child,
      ),
      child: child,
    );
  }
}

/// Soft vertical fade over the status bar that appears only while the expanded
/// dashboard is scrolled, preventing scrolled lines from colliding visually
/// with the system clock or Dynamic Island.
class _StatusBarScrollMask extends StatefulWidget {
  const _StatusBarScrollMask({
    required this.controller,
    required this.statusBarHeight,
    required this.maskColor,
  });

  final ScrollController controller;
  final double statusBarHeight;
  final Color maskColor;

  @override
  State<_StatusBarScrollMask> createState() => _StatusBarScrollMaskState();
}

class _StatusBarScrollMaskState extends State<_StatusBarScrollMask> {
  static const double _fadeDistance = 40;
  double _alpha = 0;

  double _readAlpha() {
    final c = widget.controller;
    if (!c.hasClients) return 0;
    final offset = c.position.pixels;
    if (offset <= 0) return 0;
    return (offset / _fadeDistance).clamp(0.0, 1.0);
  }

  void _sync() {
    final next = _readAlpha();
    if ((next - _alpha).abs() < 0.02 && (next != 0 && next != 1)) return;
    if (next == _alpha) return;
    setState(() => _alpha = next);
  }

  @override
  void initState() {
    super.initState();
    _alpha = _readAlpha();
    widget.controller.addListener(_sync);
  }

  @override
  void didUpdateWidget(_StatusBarScrollMask oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_sync);
      widget.controller.addListener(_sync);
      _alpha = _readAlpha();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_alpha <= 0) return const SizedBox.shrink();
    final base = widget.maskColor;
    return SizedBox(
      height: widget.statusBarHeight + 28,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              base.withValues(alpha: 0.94 * _alpha),
              base.withValues(alpha: 0.72 * _alpha),
              base.withValues(alpha: 0),
            ],
            stops: const [0, 0.62, 1],
          ),
        ),
      ),
    );
  }
}
