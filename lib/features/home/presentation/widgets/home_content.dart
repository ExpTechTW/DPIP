import 'dart:ui' show lerpDouble;

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/widgets/home_active_events_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_eew_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_forecast_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_rain_trend_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_sheet_header.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/rain_on_card.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_lut_cache.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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
/// to exactly fill the visible sheet ([_heroHeight]) — the header stays at the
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
      listenable: SkyLutCache.panelAmbient,
      builder: (context, _) {
        final sky = SkyLutCache.panelAmbient.value;
        return _build(
          context,
          areaIndex,
          located,
          showWeather,
          sky,
          hourTrend,
          bottomSafeArea,
        );
      },
    );
  }

  /// Scroll distance over which the sheet's cards solidify out of their
  /// sky-glass panes back into solid plates — matched to
  /// `HomeSheet._ScrollBlurredWeather`'s own ramp so the backdrop dims and the
  /// cards turn opaque in the same swipe.
  static const double _focusRampExtent = 140;

  /// Focus dial for the content, `0` (resting) → `1` (scrolled past the hero).
  /// See [_focusRampExtent].
  static double _focus(double offset) =>
      (offset / _focusRampExtent).clamp(0.0, 1.0);

  /// Resting-state breathing room between the trend card's own bottom edge
  /// and the safe area below it, on top of the safe area itself, so the card
  /// doesn't read as glued to the very edge of the screen.
  static const double _restBottomGap = AppSpacing.xl;

  /// Scroll distance over which the hero block's *entire* trailing reserve —
  /// [_restBottomGap] and the safe area alike — collapses to 0. Short on
  /// purpose, same reasoning as `HomeSheet._ScrollBlurredWeather`'s own ramp:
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
  /// beads and sparser edge water**. DPIP's plain rain backdrop is the
  /// light-rain end of that ladder — which is what the shipped light-rain
  /// capture shows — and only thunderstorm reaches the downpour band. Sitting
  /// rain in the middle, as an earlier version did, gave it beads the reference keeps
  /// for a storm and an edge-water band the reference never shows at that grade.
  static double _cardRain(WeatherMode mode) => switch (mode) {
    WeatherMode.rain => 0.3,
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
  ) {
    // A dry hour (empty `[]` response, or an all-zero series) hides the
    // rain-trend card entirely; the hero block's bottom slot is taken over by
    // a compact 24h forecast so the sheet still has a weather card to read at
    // rest. Null (still loading / failed) keeps the trend card's own pane.
    final trendSummary = hourTrend?.summary;
    final dryTrend = trendSummary?.grade == RainHourTrendGrade.none;
    // The hero block needs the sheet's own live pixel height, which only a
    // LayoutBuilder can give — MediaQuery reports the *screen*, not the
    // sheet's current size mid-expand. Null outside the hero layout
    // (collapsed, or nothing to anchor a hero to) doubles as the switch
    // between the header's two homes below, and as a fallback if the incoming
    // height is ever unbounded (nothing upstream does that today, but an
    // infinite SizedBox is a hard crash, not a bad-looking frame).
    //
    // heroHeight itself always fills the *entire* viewport (topInset to its
    // bottom edge) rather than stopping short of the safe area — the safe
    // area is reserved *inside* the block instead (see the Padding around
    // the hero Column below). Stopping short here, as an earlier version of
    // this did, left the block's declared bottom edge short of the screen's
    // own bottom edge, and whatever the *next* list item happened to be —
    // the AppSpacing.lg spacer before the forecast section, or the forecast
    // card itself once the spacer was too short to cover the gap — was free
    // to paint into that leftover strip. Filling the whole viewport here
    // guarantees nothing after the hero block is ever visible at rest,
    // regardless of how the safe area compares to that spacer's size.
    return LayoutBuilder(
      builder: (context, constraints) {
        final rawHeight = constraints.maxHeight;
        final heroHeight = expanded && showWeather && rawHeight.isFinite
            ? _heroHeight(rawHeight)
            : null;
        return ListView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            topInset,
            AppSpacing.lg,
            AppSpacing.lg + bottomSafeArea,
          ),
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
                // is collapsed and unrevealed (`!expanded && reveal == 0`), no
                // ramp depends on scroll offset at all, so saturation is 0 and
                // scroll ticks never rebuild the panel. Keep this the max of
                // the ramp extents if a longer ramp is ever added.
                saturation: expanded || reveal > 0 ? _forecastExpandExtent : 0,
                builder: (context, reading) {
                  final offset = reading.offset;
                  // The cards read as a pane of the sky only while the sky is
                  // the point (hero showing). Once the list scrolls, they
                  // solidify back into solid plates and their ink back onto
                  // the theme surface — a transparent 20 % sky-pane with
                  // sky-tuned ink is exactly what makes scrolled content hard
                  // to read, no matter how dimmed the backdrop behind it is.
                  final reveal = this.reveal * (1 - _focus(offset));
                  final forecastExpansion = _forecastExpansion(
                    offset,
                    reading.reach,
                  );
                  final heroLayoutHeight = heroHeight == null
                      ? null
                      : heroHeight < _minimumWeatherHeroHeight
                      ? _minimumWeatherHeroHeight
                      : heroHeight;
                  return Column(
                    key: ValueKey(areaIndex),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Unconditional shape, only conditional values — see
                      // the crash note above _HomeContentState. `heroHeight`
                      // being null just means a null SizedBox height (no
                      // constraint, shrinks to content) and an empty tail
                      // after the header instead of the trend/forecast card;
                      // HomeSheetHeader's own ancestor chain (this
                      // SizedBox > Padding > Column > RainOnCard) never
                      // changes shape, so it never needs to be torn down and
                      // rebuilt when the sheet opens or closes.
                      // A floor, not a fixed height: the block is
                      // [heroLayoutHeight] tall whenever its own content fits
                      // in that, and taller when it does not. At the largest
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
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: heroLayoutHeight ?? 0,
                        ),
                        // Only the trailing gap depends on scroll offset, so
                        // that is all this block's Padding re-reads per tick.
                        child: Padding(
                          // Deflates the block height so the gap between
                          // header and trend card shrinks by exactly
                          // this much and heroHeight itself — and with it the
                          // forecast/events fold below — never moves. Collapses
                          // to 0 as the sheet scrolls — see
                          // [_bottomGapRampExtent] on why that includes the
                          // safe area, not just the nicety gap on top of it.
                          padding: EdgeInsets.only(
                            bottom: heroHeight == null
                                ? 0
                                : _heroBottomGap(offset, bottomSafeArea),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                opacity: reveal,
                                glass: false,
                                silhouette: true,
                                gated: false,
                                child: HomeSheetHeader(
                                  reveal: reveal,
                                  expanded: expanded,
                                  weatherMode: weatherMode,
                                  sky: sky,
                                ),
                              ),
                              if (heroHeight != null) ...[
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
                                    opacity: reveal,
                                    child: HomeForecastSection(
                                      key: ValueKey('forecast-hero-$areaIndex'),
                                      expansion: forecastExpansion,
                                      reveal: reveal,
                                      sky: sky,
                                      weatherMode: weatherMode,
                                    ),
                                  )
                                else
                                  HomeRainTrendSection(
                                    key: ValueKey('rain-$areaIndex'),
                                    summary: trendSummary,
                                    reveal: reveal,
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
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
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
                        const HomeEewSection(),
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
                      if (heroHeight != null && !dryTrend) ...[
                        HomeForecastSection(
                          key: ValueKey('forecast-$areaIndex'),
                          reveal: reveal,
                          sky: sky,
                          weatherMode: weatherMode,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                      if (located)
                        HomeActiveEventsSection(
                          key: ValueKey('active-$areaIndex'),
                          reveal: reveal,
                          expanded: expanded,
                          sky: sky,
                          weatherMode: weatherMode,
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  /// Height of the hero block (header + open sky + rain trend card): the
  /// entire viewport below [topInset]. [viewportHeight] is the sheet's live
  /// pixel height from the [LayoutBuilder] in [_build], not derived from
  /// [MediaQuery] — the sheet is mid-expand (not yet at the screen's full
  /// height) for the first several frames after [expanded] turns true, and
  /// this has to track that, not the eventual rest state.
  ///
  /// Deliberately fills the whole viewport rather than stopping short of the
  /// safe area — see [_build]'s comment on why the safe area is reserved
  /// *inside* the block instead of by shrinking this.
  ///
  /// Floored at 0 only as a degenerate-constraint guard. On every device this
  /// app ships to, the header and trend card together are a fraction of a
  /// screen's height, so the clamp never actually decides the block's size —
  /// it exists so a pathological constraint shrinks the gap to nothing rather
  /// than handing [SizedBox] a negative height.
  double _heroHeight(double viewportHeight) {
    final height = viewportHeight - topInset;
    return height < 0 ? 0 : height;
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
typedef _ScrollReading = ({double offset, double reach});

/// Rebuilds [builder] only when the scroll reading — offset clamped to
/// `[0, saturation]`, plus the reach the ramps are measured against —
/// actually changes.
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
  late final ValueNotifier<_ScrollReading> _reading = ValueNotifier(_read());

  /// [ScrollPosition] announces a changed *offset* to its listeners, but a
  /// changed content extent only as a `ScrollMetricsNotification`, which
  /// bubbles up past this builder (it is a child of the list). Re-reading the
  /// reach on every scroll tick is what keeps it current instead: any content
  /// change the user has not yet scrolled through leaves the offset at 0,
  /// where the reach does not affect a single ramp.
  ///
  /// Before first layout there is no position to read. The reach is reported
  /// as the full [HomeContent._forecastExpandExtent] rather than 0 for that
  /// frame — 0 means "cannot scroll", and answering that before the list has
  /// ever been measured would pop the forecast card open on the first frame.
  _ScrollReading _read() {
    if (widget.saturation <= 0) {
      return (offset: 0.0, reach: 0.0);
    }
    if (!widget.controller.hasClients) {
      return (offset: 0.0, reach: widget.saturation);
    }
    final position = widget.controller.position;
    return (
      offset: position.hasPixels
          ? position.pixels.clamp(0.0, widget.saturation)
          : 0.0,
      // Both are still unset while this builds inside the list's very first
      // layout, and reading either one there throws.
      reach: position.hasContentDimensions
          ? position.maxScrollExtent
          : widget.saturation,
    );
  }

  void _onScroll() => _reading.value = _read();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(_SaturatingOffsetBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
      _onScroll();
    } else if (oldWidget.saturation != widget.saturation) {
      _onScroll();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    _reading.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<_ScrollReading>(
    valueListenable: _reading,
    builder: (context, reading, _) => widget.builder(context, reading),
  );
}
