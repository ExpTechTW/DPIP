import 'dart:async';

import 'package:dpip/app/theme/app_glass.dart';
import 'package:dpip/app/theme/app_gold.dart';
import 'package:dpip/core/diagnostics/bench_sky.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/settings/experimental_settings.dart';
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/sky_time_mode.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/core/weather/weather_condition.dart';
import 'package:dpip/features/home/presentation/home_active_events_controller.dart';
import 'package:dpip/features/home/presentation/home_chrome.dart';
import 'package:dpip/features/home/presentation/home_reset_signal.dart';
import 'package:dpip/features/home/presentation/home_sheet_extent.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/widgets/home_map_backdrop.dart';
import 'package:dpip/features/home/presentation/widgets/home_monitor_banner.dart';
import 'package:dpip/features/home/presentation/widgets/home_sheet.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_lut_cache.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/base_map.dart';
import 'package:dpip/shared/map/camera/map_camera_handoff.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:dpip/shared/navigation/widget_location_link.dart';
import 'package:dpip/shared/widgets/frosted_surface.dart'
    show cachedBlurFilter, mapChromeBlursBackdrop;
import 'package:dpip/shared/widgets/region/region_bar.dart';
import 'package:dpip/shared/widgets/region/region_swipe_area.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Home tab — a single draggable weather sheet over a shared map backdrop, with
/// the region bar pinned on top.
///
/// One sheet serves every area: switching areas slides only the sheet's
/// *content* (see `HomeContent`), never the sheet itself, so the sheet height
/// and the immersive chrome ([HomeSheetExtent]) can't be reset by a switch. A
/// swipe anywhere pages the area (`RegionSwipeArea`); a tap on the exposed map
/// opens the full map tab.
class HomePage extends StatefulWidget {
  const HomePage({super.key, this.widgetLocationRequests});

  final WidgetLocationRequests? widgetLocationRequests;

  /// This page's branch index in the shell.
  static const int tabIndex = 0;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _widgetRequestScheduled = false;
  bool _appearancePending = false;

  @override
  void initState() {
    super.initState();
    widget.widgetLocationRequests?.addListener(_queueWidgetRequest);
    _queueWidgetRequest();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _tabVisible) {
        context.read<HomeWeatherController>().refreshIfInvalidated();
      }
    });
  }

  @override
  void didUpdateWidget(HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.widgetLocationRequests != widget.widgetLocationRequests) {
      oldWidget.widgetLocationRequests?.removeListener(_queueWidgetRequest);
      widget.widgetLocationRequests?.addListener(_queueWidgetRequest);
    }
    _queueWidgetRequest();
  }

  void _queueWidgetRequest() {
    if (_widgetRequestScheduled || widget.widgetLocationRequests == null) {
      return;
    }
    _widgetRequestScheduled = true;
    WidgetsBinding.instance.ensureVisualUpdate();
    // RegionStore and weather notify listeners. Consume after the route's
    // build, and drop an older callback if another Widget tap overtook it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _widgetRequestScheduled = false;
      if (!mounted) return;
      final request = widget.widgetLocationRequests?.takePending();
      final appeared = _appearancePending;
      _appearancePending = false;
      if (request == null && !appeared) return;
      final weather = context.read<HomeWeatherController>();
      final selected = request != null && weather.selectFromWidget(request);
      if (appeared && !selected) weather.refreshOnAppear();
      if (request == null) return;
      final regions = context.read<RegionStore>();
      Log.debug(
        'WidgetLocation target=${request.identifier} applied=$selected '
        'selectedIndex=${regions.selectedIndex} selectedCode=${regions.selectedCode}',
      );
    });
  }

  final DraggableScrollableController _sheet = DraggableScrollableController();
  HomeSheetExtent? _extent;
  HomeResetSignal? _resetSignal;

  /// Whether this page is the shell's visible tab — gates the sheet's
  /// [TickerMode] so its animated backdrop never runs behind another tab.
  bool _tabVisible = true;

  /// The shell's visible-tab notifier; `null` outside the shell (tests,
  /// previews) means always visible.
  VisibleTab? _visibleTab;

  /// Peak blur sigma over the exposed map once the sheet is fully up — matches
  /// the sheet's own frosted blur ([HomeSheet] at full opacity) so the map's
  /// edge crossing under the sheet doesn't read as a hard transition.
  static const double _mapBlurPeak = 24;

  /// Peak dim applied to the same scrim — darkens the exposed map so the
  /// sheet's cards gain contrast against it. The frosted panel itself is normal
  /// content and is never dimmed with it.
  static const double _mapDimPeak = 0.35;

  /// Whether the sheet has *settled* over the whole map — the map backdrop's
  /// cue to leave the frame (`HomeMapBackdrop.occluded`).
  ///
  /// Not the same as [HomeChrome.sheetCovers], and the difference is the point.
  /// Going in waits: the sheet must rest at a covering extent for
  /// [HomeChrome.coverSettle], so a drag that only passes through full never
  /// parks anything. Coming out does not wait at all: the first extent that no
  /// longer covers clears this in the same call that publishes it, so the map
  /// is back in the tree in the very frame the sheet is first laid out lower —
  /// never a frame behind the edge it is being uncovered by.
  ///
  /// A notifier rather than `setState`: the only thing that has to rebuild is
  /// the backdrop, not the dashboard above it.
  final ValueNotifier<bool> _mapCovered = ValueNotifier<bool>(false);
  Timer? _coverSettle;

  /// The map backdrop: parked while the sheet hides all of it, back the moment
  /// the sheet moves.
  ///
  /// One instance for the life of the page, as the `const HomeMapBackdrop()` it
  /// replaces was. This page rebuilds whenever the weather slice or a forced
  /// look changes, and a widget built afresh in [build] would take the map —
  /// its style string, its platform-view widget — through every one of those
  /// rebuilds. Held here, it is identical from build to build, the framework
  /// stops at it, and the only thing that rebuilds the backdrop is the
  /// settled-cover edge: twice per trip to full.
  late final Widget _mapBackdrop = ValueListenableBuilder<bool>(
    valueListenable: _mapCovered,
    builder: (context, covered, _) => HomeMapBackdrop(occluded: covered),
  );

  /// Follows the published extent — every way the sheet can move (a drag, a
  /// fling, [_resetSheet]'s jump) goes through [HomeSheetExtent].
  void _syncMapCovered() {
    if (!HomeChrome.sheetCovers(_extent!.value)) {
      _coverSettle?.cancel();
      _coverSettle = null;
      _mapCovered.value = false;
      return;
    }
    // Already settled, or already counting down from the moment it arrived.
    if (_mapCovered.value || _coverSettle != null) return;
    _coverSettle = Timer(HomeChrome.coverSettle, () {
      _coverSettle = null;
      // Leaving cancels this timer, so reaching here means it never left.
      _mapCovered.value = true;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sheetExtent = context.read<HomeSheetExtent>();
    if (!identical(sheetExtent, _extent)) {
      _extent?.removeListener(_syncMapCovered);
      _extent = sheetExtent..addListener(_syncMapCovered);
      _syncMapCovered();
    }
    final signal = context.read<HomeResetSignal>();
    if (signal != _resetSignal) {
      _resetSignal?.removeListener(_resetSheet);
      _resetSignal = signal..addListener(_resetSheet);
    }
    // Subscribes to the notifier itself: the scope never notifies dependents
    // (same instance handed down — see VisibleTabScope's doc), so this gate
    // would otherwise freeze at its first value and the backdrop tickers would
    // keep running behind every other tab.
    final visibleTab = VisibleTabScope.of(context);
    if (identical(visibleTab, _visibleTab)) return;
    _visibleTab?.removeListener(_syncTabVisibility);
    _visibleTab = visibleTab;
    visibleTab?.addListener(_syncTabVisibility);
    _syncTabVisibility();
  }

  void _syncTabVisibility() {
    // Covered by a pushed full-screen page counts as hidden, not just switched
    // away from: the sky's shaders and particle field would otherwise keep
    // stepping under an opaque route (see [VisibleTab.shellOnTop]).
    final visible = _visibleTab?.isOnScreen(HomePage.tabIndex) ?? true;
    if (visible == _tabVisible) return;
    setState(() => _tabVisible = visible);
  }

  /// Publishes the live extent so the chrome (region bar + bottom nav) can
  /// choreograph its dismissal off it — the single source of truth.
  bool _onExtentChanged(DraggableScrollableNotification notification) {
    _extent?.value = notification.extent;
    return false;
  }

  /// Refreshes what goes stale on this screen whenever Home reappears — weather,
  /// active events, and the backdrop radar (via the reset signal).
  void _refresh() {
    // The radar only. Tab entry already rests the sheet (the shell fires the
    // signal on every Home tap and on leaving Home); an app resume must not —
    // Control and Notification Centre resume the app too.
    _resetSignal?.fire(sheet: false);
    // On resume a Widget link can already be waiting for the first frame.
    // Let it pick the destination before asking for a weather update.
    if (_widgetRequestScheduled) {
      _appearancePending = true;
    } else {
      context.read<HomeWeatherController>().refreshOnAppear();
    }
    context.read<HomeActiveEventsController>().refresh();
  }

  /// Collapses the sheet to rest whenever Home is (re-)entered, so an expanded,
  /// chrome-hidden sheet never strands a fresh visitor with no visible nav.
  void _resetSheet() {
    if (_resetSignal?.resetsSheet == false) return;
    if (_sheet.isAttached) {
      _sheet.jumpTo(HomeSheet.restExtent);
    } else {
      _extent?.value = HomeSheet.restExtent;
    }
  }

  @override
  void dispose() {
    widget.widgetLocationRequests?.removeListener(_queueWidgetRequest);
    _visibleTab?.removeListener(_syncTabVisibility);
    _resetSignal?.removeListener(_resetSheet);
    _extent?.removeListener(_syncMapCovered);
    _coverSettle?.cancel();
    _mapCovered.dispose();
    _sheet.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Select only the two axes Home reads so toggling unrelated experimental
    // flags (e.g. Meshtastic) does not rebuild the entire dashboard.
    final (:forcedWeather, :forcedSkyTime) = context
        .select<
          ExperimentalSettings,
          ({WeatherMode forcedWeather, SkyTimeMode forcedSkyTime})
        >((s) => (forcedWeather: s.weatherMode, forcedSkyTime: s.skyTimeMode));
    // A frame-bench build can pin both axes without the experimental UI.
    // Anywhere else these are the settings values unchanged.
    final skyTimeMode = benchSkyTimeOr(forcedSkyTime);
    // The station's live reading drives both the look and the continuous
    // channels: the code picks the mode (keyframes/clouds), and the rain/snow
    // intensity + humidity ride along as overrides where the code carries them.
    // A slice, not the whole controller: the controller notifies twice per
    // fetch (loading-start, then completion) and RefreshOnAppear refetches on
    // every return to Home — watching it rebuilt the entire dashboard for
    // byte-identical data. The freezed type's value equality makes identical
    // payloads a no-op here.
    final data = context.select<HomeWeatherController, WeatherRealtimeData?>(
      (c) => c.weather?.data,
    );
    final backdrop = resolveBackdrop(benchWeatherOr(forcedWeather), data);
    final weatherMode = backdrop.mode;
    final rainIntensity = backdrop.rain;
    final snowIntensity = backdrop.snow;
    // Record fields don't promote, so bind the humidity before dividing.
    final humidityPct = backdrop.humidity;
    final humidity = humidityPct == null ? null : humidityPct / 100;
    final extent = context.read<HomeSheetExtent>();
    // The shell's IndexedStack keeps every tab mounted, so Home's animated
    // backdrop (weather ticker, particle field, card-rain shaders) would keep
    // running behind any other tab — burning the low-end GPU that page is
    // trying to draw with. [TickerMode] mutes every ticker under the sheet
    // while Home is hidden; they resume on return (the sky's dt clamp absorbs
    // the gap, exactly as a background-resume does).
    final visible = _tabVisible;
    final page = RefreshOnAppear(
      tabIndex: HomePage.tabIndex,
      onAppear: _refresh,
      child: Scaffold(
        body: RegionSwipeArea(
          child: Stack(
            children: [
              // Shared map backdrop; a tap opens the full map tab framed on the
              // same view (via the camera hand-off). Opaque so the detector is
              // itself the hit target — the backdrop map ignores pointers
              // (display-only), so deferToChild would never see a hit.
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    final handoff = context.read<MapCameraHandoff>();
                    // Only a current/saved township hands off Home's framing; every
                    // other selection (全國, or 所在地 with no GPS fix) opens the map
                    // on the whole of Taiwan, matching the nav-bar entry.
                    final framesTownship = switch (context
                        .read<RegionStore>()
                        .selected) {
                      CurrentArea(:final code) => code != null,
                      SavedArea() => true,
                      _ => false,
                    };
                    if (framesTownship && handoff.homeBounds != null) {
                      handoff.requestHomeView(layerId: 'radar');
                    } else {
                      handoff.request(BaseMap.taiwanBounds, layerId: 'radar');
                    }
                    context.goNamed(AppRoutes.map);
                  },
                  child: _mapBackdrop,
                ),
              ),
              // Blurs and dims the map backdrop as the sheet climbs
              // ([HomeChrome.mapDim]), so the exposed map recedes behind the
              // sheet's frosted chrome and its cards gain contrast. Ignored for
              // pointers so the map tap still passes.
              Positioned.fill(
                child: IgnorePointer(
                  child: ValueListenableBuilder<double>(
                    valueListenable: extent,
                    builder: (context, extentValue, _) {
                      // Under a sheet that hides the whole map this layer has
                      // nothing left to recede: its ramp tops out long before
                      // full, so without this it sat at peak blur and peak dim
                      // across the whole screen, beneath an opaque sheet. A
                      // covered map puts it back in its resting state — sigma
                      // 0, dim 0, filter disabled — by the same `enabled`
                      // switch it rests on, so nothing is read back or blended
                      // and the tree keeps its shape. Keyed on the live
                      // predicate, not the settled one that parks the map: this
                      // has no native view to bring back, so it needs no dwell,
                      // and it is at full strength again in the frame the sheet
                      // first lets a row of the map show.
                      final t = HomeChrome.sheetCovers(extentValue)
                          ? 0.0
                          : HomeChrome.mapDim(extentValue);
                      // Quantised like the sheet's own blur: the exposed map's
                      // full-screen blur recomposites on level crossings only.
                      final sigma = _mapBlurPeak * ((t * 6).round() / 6);
                      final dim = t * _mapDimPeak;
                      // [BackdropFilter], not [ImageFiltered]: the filter has
                      // to reach the map painted *beneath* this layer, and the
                      // map backdrop is the Stack child directly below. An
                      // ImageFiltered filters its own child instead, and that
                      // child is a uniform ColoredBox — blurring a flat colour
                      // moves nothing but the feathering of its outer edge, so
                      // the map stayed sharp however high the sheet climbed.
                      //
                      // The tree's shape never changes — no SizedBox/Backdrop-
                      // Filter swap at t=0, which would re-parent the subtree
                      // right over the map platform view at the exact edge the
                      // sheet starts climbing (the same re-parent flash as the
                      // sheet's sky). `enabled` makes the filter a no-op at
                      // rest without touching the tree: disabled, it paints the
                      // child straight through and reads back nothing.
                      //
                      // Android keeps only the dim: over a platform-view map
                      // the blur is blind (HCPP) or makes every map frame
                      // re-rasterise the whole screen through it (virtual
                      // display) — see [mapChromeBlursBackdrop].
                      return BackdropFilter(
                        filter: cachedBlurFilter(sigma),
                        enabled: t > 0 && mapChromeBlursBackdrop,
                        child: ColoredBox(
                          color: Colors.black.withValues(alpha: dim),
                        ),
                      );
                    },
                  ),
                ),
              ),
              // The one weather sheet — full-screen behind the region bar so its
              // weather fills up into (and past) the bar.
              Positioned.fill(
                child: TickerMode(
                  enabled: visible,
                  child: NotificationListener<DraggableScrollableNotification>(
                    onNotification: _onExtentChanged,
                    child: DraggableScrollableSheet(
                      controller: _sheet,
                      // Built-in velocity-aware snapping between the two detents, so
                      // a flick keeps its momentum and settles up. The old manual
                      // pointer-up settle snapped by position only (no velocity), so
                      // any short drag up sprang back to rest with no inertia.
                      snap: true,
                      // Floor = rest: the sheet is never smaller than its default.
                      initialChildSize: HomeSheet.restExtent,
                      minChildSize: HomeSheet.restExtent,
                      maxChildSize: HomeSheet.maxExtent,
                      builder: (context, scrollController) => HomeSheet(
                        scrollController: scrollController,
                        extent: extent,
                        weatherMode: weatherMode,
                        skyTimeMode: skyTimeMode,
                        rainIntensity: rainIntensity,
                        snowIntensity: snowIntensity,
                        humidity: humidity,
                      ),
                    ),
                  ),
                ),
              ),
              // The status-bar strip takes no touches for the sheet. A pull from
              // the top edge opens Notification or Control Centre, but iOS hands
              // the touch to the app first and cancels it only once it has
              // claimed the gesture — by then a full sheet had been dragged down
              // and the cancel let it snap to rest. The Scaffold's own status-bar
              // slot is hit-testable at its origin only, so it does not cover
              // this. Status-bar taps still reach it: it sits above the body.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: MediaQuery.viewPaddingOf(context).top,
                child: const Listener(behavior: HitTestBehavior.opaque),
              ),
              // Region bar overlay — blends into the weather, then dismisses as
              // the rising sheet invades it (Home derives the dials from extent;
              // the bar itself stays feature-agnostic). Both dials sit at 0 for
              // most of the sheet's travel (they only move in its top ~15%), so
              // this selects the pair rather than rebuilding the badge carousel
              // on every tick of the drag. The gold support strip sits in the
              // same overlay tree, flush under the bar — one shared
              // listenable/selector, so the pair rebuilds as one subtree and
              // never fights over the semantics tree mid-frame.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                // Listen to the precomputed light/dark boolean rather than the
                // raw colour: the bar only needs light vs dark ink, so this
                // subtree rebuilds only when day/night brightness actually
                // flips instead of every minute the sky LUT re-bakes.
                child: ValueListenableBuilder<bool?>(
                  valueListenable: SkyLutCache.heroAmbientIsLight,
                  builder: (context, ambientIsLight, _) =>
                      Selector<
                        HomeSheetExtent,
                        ({double blend, double dismiss})
                      >(
                        selector: (_, sheetExtent) => (
                          blend: HomeChrome.regionBlend(sheetExtent.value),
                          dismiss: HomeChrome.regionDismiss(sheetExtent.value),
                        ),
                        builder: (context, dials, _) {
                          // Quick link to 強震監視器. The gold support bar's
                          // top edge always sits flush under the region bar
                          // — its position never moves. When an alert is
                          // live, its card is anchored to that same top
                          // edge and, being the taller of the two, sits
                          // directly over it: real Z-axis overlap, with the
                          // card's own elevation shadow falling across the
                          // bar underneath, not just first-in-a-list order.
                          // `isActive` is the same check
                          // HomeMonitorBanner.build gates its own render on,
                          // shared so this layout math can't drift from it.
                          final hasActiveEew = HomeMonitorBanner.isActive(
                            context,
                          );
                          final stackHeight = hasActiveEew
                              ? HomeMonitorBanner.height
                              : _GoldSupportBar.height;
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              RegionBar(
                                blend: dials.blend,
                                dismiss: dials.dismiss,
                                skyIsLight:
                                    ambientIsLight ??
                                    weatherSkyIsLight(weatherMode),
                                // Read, not listened to: only its luminance
                                // is used, to place the ink's hand-over, and
                                // that only matters while the dials above
                                // are moving and rebuilding this anyway.
                                sky: switch (SkyLutCache.heroAmbient.value) {
                                  final hero? => heroBackdrop(hero),
                                  null => null,
                                },
                                // The AI assistant's one way in: a page
                                // pushed over the shell, so the bottom bar
                                // stays at five destinations.
                                trailing: IconButton(
                                  tooltip: AppLocalizations.of(context)
                                      .aiChatTitle,
                                  onPressed: () =>
                                      context.pushNamed(AppRoutes.ai),
                                  icon: const Icon(Icons.auto_awesome_outlined),
                                ),
                              ),
                              SizedBox(
                                height: stackHeight,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Positioned(
                                      top: 0,
                                      left: 0,
                                      right: 0,
                                      child: _GoldSupportBar(
                                        blend: dials.blend,
                                        dismiss: dials.dismiss,
                                      ),
                                    ),
                                    // Always mounted — HomeMonitorBanner
                                    // renders SizedBox.shrink() internally
                                    // while calm. Wrapping this in `if
                                    // (hasActiveEew)` instead (removing the
                                    // Positioned from the Stack's children
                                    // entirely on every toggle) is what
                                    // triggered a real Flutter engine crash
                                    // here: a semantics assertion
                                    // (`!child.attached`) when the Material
                                    // + InkWell subtree underneath is
                                    // repeatedly unmounted and remounted at
                                    // this position. Letting the banner's
                                    // own build() switch its child instead
                                    // keeps the element permanently in the
                                    // tree, which does not hit that bug.
                                    Positioned(
                                      top: 0,
                                      left: 0,
                                      right: 0,
                                      child: HomeMonitorBanner(
                                        dismiss: dials.dismiss,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    // The status bar's icons follow what the sheet has put behind them.
    // Around the whole page and not inside the sheet: the sheet's box only
    // reaches the status bar at the end of its travel, and below that there
    // would be nothing to say what the icons are over.
    return HomeStatusBarStyle(
      extent: extent,
      weatherMode: weatherMode,
      onScreen: visible,
      child: page,
    );
  }
}

/// Sets the status bar's icons for Home from what is behind them.
///
/// Nothing on Home said what they should be, so they were the platform's
/// default whatever the sky was: dark icons on a night sky in a light system
/// theme, light ones on a pale map in a dark one.
///
/// Two states ([homeStatusBarStyle]): once the sheet has carried the weather
/// up behind the status bar the icons are the sky's ink — light, or dark on
/// a sky that takes dark ink (`SkyLutCache.heroAmbientIsLight`) — and until
/// then they follow the theme.
///
/// Follows [extent] itself and rebuilds only the annotation, and only when
/// the answer changes: twice in a trip to full. [child] — the whole page —
/// is passed through as it is.
class HomeStatusBarStyle extends StatefulWidget {
  const HomeStatusBarStyle({
    super.key,
    required this.extent,
    required this.weatherMode,
    required this.child,
    this.onScreen = true,
  });

  /// The sheet's live extent, `0`–`1` of the screen height.
  final ValueListenable<double> extent;

  /// The backdrop's look — only for the ink before the sky has baked.
  final WeatherMode weatherMode;

  /// Whether Home is what the user is looking at.
  ///
  /// An annotation only speaks while it is painted, and the last one painted
  /// stays in force until another is. The map, events and data tabs carry
  /// none, so leaving Home fully open for one of them — the header's "view
  /// on map" does exactly that — would leave the sky's light icons over a
  /// pale map. Off screen the annotation says the theme's style, for as long
  /// as it is still painted, and the same style is set by hand for when it
  /// no longer is.
  final bool onScreen;

  final Widget child;

  @override
  State<HomeStatusBarStyle> createState() => _HomeStatusBarStyleState();
}

class _HomeStatusBarStyleState extends State<HomeStatusBarStyle> {
  /// Whether the weather is what is behind the status bar.
  late final ValueNotifier<bool> _onSky = ValueNotifier(false);

  /// The status bar's centre as a share of the screen's height: where the
  /// framework reads the annotation, and the line the sheet's top edge has
  /// to cross.
  double _statusBarShare = 0;

  late final Listenable _answer = Listenable.merge([
    _onSky,
    SkyLutCache.heroAmbientIsLight,
  ]);

  void _sync() => _onSky.value = homeStatusBarOnSky(
    widget.extent.value,
    statusBarShare: _statusBarShare,
  );

  @override
  void initState() {
    super.initState();
    widget.extent.addListener(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final height = MediaQuery.sizeOf(context).height;
    _statusBarShare = height > 0
        ? MediaQuery.viewPaddingOf(context).top / 2 / height
        : 0;
    _sync();
  }

  @override
  void didUpdateWidget(HomeStatusBarStyle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.extent, widget.extent)) {
      oldWidget.extent.removeListener(_sync);
      widget.extent.addListener(_sync);
      _sync();
    }
    if (oldWidget.onScreen && !widget.onScreen) {
      SystemChrome.setSystemUIOverlayStyle(
        homeStatusBarStyle(
          onSky: false,
          skyIsLight: false,
          theme: Theme.of(context).brightness,
        ),
      );
    }
  }

  @override
  void dispose() {
    widget.extent.removeListener(_sync);
    _onSky.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).brightness;
    return ListenableBuilder(
      listenable: _answer,
      child: widget.child,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: homeStatusBarStyle(
          onSky: widget.onScreen && _onSky.value,
          skyIsLight:
              SkyLutCache.heroAmbientIsLight.value ??
              weatherSkyIsLight(widget.weatherMode),
          theme: theme,
        ),
        child: child!,
      ),
    );
  }
}

/// How far the weather has to be revealed before it counts as what is behind
/// the status bar.
const double homeStatusBarSkyReveal = 0.5;

/// Whether the weather is what is behind the status bar at sheet [extent].
///
/// Two conditions, and the second is the one that bites. The weather has to
/// be at least [homeStatusBarSkyReveal] revealed; and the sheet's top edge
/// has to have passed the status bar's centre, [statusBarShare] of the
/// screen's height down from the top. Until it has, what is behind the icons
/// is not the sheet at all but the region bar's tint over the dimmed map,
/// which in the light theme is still bright: on the reveal alone, white
/// icons measured 1.7 to 2.6 : 1 there for a quarter of the ramp, where the
/// theme's dark ones make 8 to 12.
bool homeStatusBarOnSky(double extent, {required double statusBarShare}) =>
    HomeChrome.weatherReveal(extent) >= homeStatusBarSkyReveal &&
    1 - extent <= statusBarShare + 1e-6;

/// The status bar's style for Home.
///
/// [onSky] is [homeStatusBarOnSky]; [skyIsLight] is whether the sky behind
/// the header takes dark ink. Off the sky the icons follow [theme], the way
/// `ExtentSheetChrome` sets them for the other sheets.
///
/// The bar itself is left transparent in both states — the region bar and
/// the sky draw up under it.
SystemUiOverlayStyle homeStatusBarStyle({
  required bool onSky,
  required bool skyIsLight,
  required Brightness theme,
}) {
  // What the icons stand on: the sky, or the theme's surface.
  final ground = onSky
      ? (skyIsLight ? Brightness.light : Brightness.dark)
      : theme;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    // Android names the icons' own brightness, iOS the bar's behind them.
    statusBarIconBrightness: ground == Brightness.dark
        ? Brightness.light
        : Brightness.dark,
    statusBarBrightness: ground,
  );
}

/// The gold support ask on Home, floating below the region bar.
///
/// Same tap-to-sponsor intent as the More tab's support card, but in miniature
/// and on the page the user opens the app into. It rides the region bar's own
/// dials so it fades and slides away with the chrome as the sheet climbs — a
/// money ask that behaves like the rest of the bar, not an ad that refuses to
/// leave. Rendered as a floating pill over the map, not another stacked bar.
class _GoldSupportBar extends StatelessWidget {
  const _GoldSupportBar({required this.blend, required this.dismiss});

  final double blend;
  final double dismiss;

  /// This bar's own rendered height — used to size the overlap stack that
  /// lets [HomeMonitorBanner] float over its top edge.
  static const double height = 30;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final gold = AppGold.of(context);
    final hidden = (blend + dismiss).clamp(0.0, 1.0);
    return IgnorePointer(
      ignoring: hidden > 0.9,
      child: Opacity(
        opacity: 1 - hidden,
        child: FractionalTranslation(
          translation: Offset(0, -6 * dismiss),
          child: Material(
            color: gold.badge,
            borderRadius: BorderRadius.zero,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.pushNamed(AppRoutes.sponsor),
              child: SizedBox(
                height: height,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Flexible(
                      child: Text(
                        l10n.sponsorTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: gold.onBadge,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: gold.onBadge.withValues(alpha: 0.85),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Resolves the home backdrop's inputs from the experimental force setting and
/// the station's live reading.
///
/// A forced [forced] mode shows exactly that authored look — the live code's
/// continuous channels (rain/snow intensity, humidity) belong to the
/// real-conditions path only. Otherwise forcing 晴天 while the code says 有雨
/// would render sunny keyframes with rain drops on top. [humidity] stays on the
/// API's 0..100 scale; the sheet divides by 100 when it feeds the sky.
({WeatherMode mode, double? rain, double? snow, int? humidity}) resolveBackdrop(
  WeatherMode forced,
  WeatherRealtimeData? data,
) {
  final live = forced == WeatherMode.auto;
  final code = data?.weatherCode ?? 0;
  return (
    mode: live ? weatherModeFor(code) : forced,
    rain: live ? weatherRainIntensity(code) : null,
    snow: live ? weatherSnowIntensity(code) : null,
    humidity: live ? data?.humidity : null,
  );
}
