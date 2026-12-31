import 'dart:async';

import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/town_boundaries.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/platform/touch_passthrough.dart';
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/features/home/presentation/home_reset_signal.dart';
import 'package:dpip/features/home/presentation/home_sheet_extent.dart';
import 'package:dpip/features/home/presentation/pages/home_page.dart';
import 'package:dpip/features/home/presentation/widgets/home_monitor_banner.dart';
import 'package:dpip/shared/map/admin_outline.dart';
import 'package:dpip/features/weather/domain/radar_repository.dart';
import 'package:dpip/shared/map/base_map.dart';
import 'package:dpip/shared/map/camera_fit.dart';
import 'package:dpip/shared/map/map_cache.dart';
import 'package:dpip/shared/map/map_camera_handoff.dart';
import 'package:dpip/shared/map/map_style.dart';
import 'package:dpip/shared/map/radar_palette.dart';
import 'package:dpip/shared/map/raster_frame_source.dart';
import 'package:dpip/shared/widgets/region_bar.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:provider/provider.dart';

/// Live map backdrop for the home page — a display-only [BaseMap] framed on the
/// selected township (outlined in purple) with the latest radar echo.
///
/// This replaces the earlier off-screen snapshot (which rendered the map to a
/// PNG via a native snapshotter): that path failed to decode radar tiles at
/// township zoom on device, so the map is now a real MapLibre map instead. It is
/// **non-interactive** — every gesture is disabled and the whole widget is
/// wrapped in [IgnorePointer] — so the page's own gestures pass straight
/// through: a tap opens the full map tab and a horizontal swipe switches area.
///
/// Everything on the map is driven from code via the controller: the selected
/// township is highlighted by filtering the vector `town` layer on its `CODE`,
/// the camera fits that township's bounds (nationwide fits the whole island),
/// always inset above the resting sheet, and a single raster layer shows the
/// newest radar frame (refreshed on home re-entry / app resume).
///
/// A base-style reload (theme change) wipes every runtime layer, so all controller
/// mutations run through one serial queue and are guarded by a style **epoch** and
/// per-concern **generations**; every add is idempotent (tolerant remove-then-add)
/// so a reload race or a partial failure re-syncs on the next apply instead of
/// Which administrative borders the home backdrop draws for [code].
///
/// The county frame is always there — it is how a reader places what they are
/// looking at. The township mesh only joins it once a township is the subject:
/// the nationwide view is framed far enough out that 368 outlines collapse into
/// a grey wash over the echo, where the coarse frame is the only boundary still
/// carrying information.
List<AdminBoundary> backdropBoundaries(String? code) => [
  if (code != null) AdminBoundary.town,
  AdminBoundary.county,
];

/// wedging.
class HomeMapBackdrop extends StatefulWidget {
  const HomeMapBackdrop({super.key, this.occluded = false});

  /// Whether the sheet has settled over the whole map, so that no pixel of it
  /// can reach the screen (`HomeChrome.sheetCovers`, held for
  /// `HomeChrome.coverSettle`). The page decides this; what it costs to act on
  /// it is decided here — see [parkWhenOccluded].
  final bool occluded;

  /// Whether an [occluded] backdrop is **parked**: taken out of the painted
  /// tree and its native render loop stopped. `false` is the kill switch — the
  /// map is then painted in every frame and paused only with its tab, exactly
  /// as before this existed.
  ///
  /// Why it is worth doing. A map that is merely covered is still a platform
  /// view in every Flutter frame, and on Android that is not free. Under HCPP
  /// (`AndroidExternalViewEmbedder2`) a frame with a platform view in it
  /// renders and submits a second, full-screen overlay surface for everything
  /// drawn above the view — here the entire sheet — and re-positions the
  /// native view on the platform thread, which is a `setLayoutParams` and two
  /// `bringToFront`s: a measure-and-layout pass of the Android hierarchy per
  /// Flutter frame, at whatever rate the sky animates. Measured on a Pixel 9
  /// with the sheet fully open, that was about a quarter of the app's CPU time
  /// spent on a map nobody could see. On the virtual-display path the map is a
  /// texture, and every frame it produces schedules a Flutter frame.
  ///
  /// What parking does not remove: under HCPP every Flutter frame is presented
  /// through a draw of the Android view hierarchy whether or not it holds a
  /// platform view (`PlatformViewsController2.onEndFrame` invalidates the
  /// `FlutterView` unconditionally), so one `draw-VRI` per frame remains. The
  /// overlay surface and the measure-and-layout pass are what go.
  ///
  /// Why it is safe to undo. [Offstage] only stops painting: the element, the
  /// platform view and the native map keep their state, and layout still runs.
  /// It is also not a new thing to do to this view — go_router wraps every
  /// inactive shell branch in an `Offstage`, so this same map already leaves
  /// the layer tree, and is paused through the same `BaseMap` switch, on every
  /// tab change. With the layer gone the engine hides the native view
  /// (`PlatformViewsController2.hidePlatformView` sets its wrapper `GONE`)
  /// rather than destroying it, and a hidden `SurfaceView` keeps the buffer it
  /// was last given — so the frame that brings the layer back should show that
  /// buffer at once, with the renderer's first new frame a moment behind it.
  /// [_catchUp] is what makes that last buffer a current one. The return is
  /// the part read from source rather than seen on a device; if the top edge
  /// ever flashes the page colour as the sheet starts down, this is the
  /// constant to turn off.
  ///
  /// Android only. On iOS a platform view that leaves the layer tree is removed
  /// from its superview, an `MLNMapView` without a window stops its display
  /// link, and the plugin's resume is a watchdog that can time out — its own
  /// notes record a retained view Flutter kept compositing from its last
  /// framebuffer, and `BaseMap`'s only recovery (`recreateOnReturn`) reloads
  /// the style and is off for this backdrop. A tab change hides all of that
  /// behind a whole-screen switch; a sheet sliding down a pixel at a time would
  /// not. iOS still stops blurring and dimming under the covered sheet, which
  /// is a pure saving (`HomePage`).
  static const bool parkWhenOccluded = true;

  /// [parkWhenOccluded], on a platform where parking is known to come back
  /// clean. `defaultTargetPlatform`, not `dart:io`, so a test can override it.
  static bool get _parks =>
      parkWhenOccluded && defaultTargetPlatform == TargetPlatform.android;

  @override
  State<HomeMapBackdrop> createState() => _HomeMapBackdropState();
}

class _HomeMapBackdropState extends State<HomeMapBackdrop>
    with WidgetsBindingObserver {
  static const String _selectedLineLayer = 'home-selected-line';
  static const String _radarSource = 'home-radar-src';
  static const String _radarLayer = 'home-radar-lyr';
  static const double _radarOpacity = 0.85;

  /// Finds the lowest layer belonging to MapLibre Android's native location
  /// puck in the *live* style, or null if it isn't there.
  ///
  /// Android and iOS need opposite handling here, and this one query gives
  /// both the right answer without a platform branch:
  ///
  /// - **Android**: the puck is not an overlay drawn above the map — it is
  ///   itself a handful of runtime style layers (ids like
  ///   `mapbox-location-shadow-layer`, `…-foreground-layer`, …), so it does
  ///   not automatically stay above whatever this backdrop adds afterward.
  ///   Hardcoding one of those names is fragile: the SDK picks between a
  ///   legacy multi-layer renderer and a newer single "location-indicator"
  ///   layer internally, not through anything this plugin's Dart API
  ///   exposes, so a name that matches today's build can silently stop
  ///   matching after an SDK bump. Querying the live stack for whichever id
  ///   actually contains "location" survives that. [style.getLayers()][1] —
  ///   what `getLayerIds()` wraps — orders bottom to top, so the first match
  ///   is the bottom of the puck's own layer group; anchoring
  ///   [_addSelectedLayers] below *that* keeps it under every sub-layer the
  ///   puck is made of, however many there are.
  /// - **iOS**: this fork's `MapLibreMapController.swift` just flips
  ///   `MLNMapView.showsUserLocation` — the puck is a native
  ///   `MLNUserLocationAnnotationView`, composited over the rendered map by
  ///   the SDK itself, never a style layer. No id here will ever contain
  ///   "location", so this correctly returns null and [_addSelectedLayers]
  ///   falls back to the plain top-of-stack add — which is already right on
  ///   iOS, since nothing in the style's layer order can cover an annotation
  ///   that isn't part of that stack in the first place.
  ///
  /// [1]: MapLibre Android's `Style.getLayers()`.
  Future<String?> _locationPuckLayerId(MapLibreMapController controller) async {
    try {
      final ids = await controller.getLayerIds();
      for (final id in ids) {
        if (id is String && id.toLowerCase().contains('location')) return id;
      }
      Log.debug('Home map: no location layer found in $ids');
    } catch (e, st) {
      Log.handle(e, st, 'Home map: getLayerIds failed');
    }
    return null;
  }

  /// How far the selected township's bounds are pushed outward before fitting —
  /// a fraction of the box's span added to every side — so it frames with
  /// surrounding context instead of edge-to-edge. Fitting the (expanded) bounds
  /// keeps the zoom device-independent (MapLibre derives it from the box and the
  /// viewport). Raise for a looser frame.
  static const double _frameExpansion = 0.5;

  /// Margin (logical px) kept around the framed box inside the visible map band
  /// between the top chrome and the resting sheet. Tighter than
  /// [boundsFitCamera]'s 24 px default because the taller resting sheet already
  /// narrows the band.
  static const double _fitPadding = 12;

  /// Half-width (degrees) of the GPS-centred frame for 所在地 — the current
  /// fix sits at the centre of a small span that [_frameExpansion] then pushes
  /// out. ~0.05° ≈ 5.5 km, township scale: the point is to show *where the
  /// user is*, not to frame the whole township like a saved area does.
  static const double _gpsSpan = 0.05;

  MapLibreMapController? _controller;
  bool _styleReady = false;
  RegionStore? _regions;
  HomeResetSignal? _resetSignal;
  MapCameraHandoff? _handoff;

  /// Serialises controller mutations so an add never races a remove/setFilter.
  Future<void> _ops = Future<void>.value();

  /// Bumped on every base-style (re)load — a reload wipes all runtime layers, so
  /// an op captured under an older epoch is dropped and the new style re-adds.
  int _styleEpoch = 0;

  /// Bumped per selection/radar apply so a superseded apply (its async work
  /// resolved late) is dropped instead of landing stale.
  int _selectionGen = 0;
  int _radarGen = 0;

  /// The (code, epoch) last applied — used to skip re-applying an unchanged
  /// selection (e.g. an unrelated GPS-driven RegionStore notification).
  String? _appliedCode;
  int _appliedCodeEpoch = -1;

  /// The (frame, epoch) of the radar echo on the map — used to skip a redundant
  /// re-render of the same frame.
  String? _radarFrameOnMap;
  int _radarFrameEpoch = -1;

  /// The map view's own size, captured at layout. The camera fit must be
  /// computed against **this**, not `MediaQuery` — MediaQuery describes the whole
  /// screen, so on any device whose map area differs from it (system chrome, a
  /// different aspect ratio) the derived zoom drifts and the framing is wrong by
  /// a device-dependent amount. Null until the first layout; callers fall back to
  /// MediaQuery for that one frame.
  Size? _mapViewSize;

  /// How long the renderer keeps running after the map last changed, parked or
  /// not.
  ///
  /// A parked map is brought back showing the last frame it drew, so that
  /// frame has to be a current one. Anything that changes the map while the
  /// sheet covers it — a swipe to another area, a radar refresh, a theme flip
  /// reloading the style — is applied to a native map that is not drawing, and
  /// would otherwise first be drawn *after* the sheet has started to uncover
  /// it: the previous township for a frame, then tiles arriving in view. So a
  /// change keeps the render loop alive for this long, still out of the painted
  /// tree, and only then lets it stop.
  ///
  /// A fixed window, not the map's idle callback: an idle from the frame before
  /// the last queued call can arrive after that call returns, and would stop
  /// the renderer with the call undrawn. A slow network can outlast the window;
  /// the map then finishes loading in view, as it would have at rest.
  static const Duration _catchUp = Duration(seconds: 4);

  /// Whether the map changed within the last [_catchUp].
  bool _catchingUp = false;
  Timer? _catchUpTimer;

  /// Whether the map is out of the painted tree right now.
  bool get _parked => widget.occluded && HomeMapBackdrop._parks;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    RadarPaletteTransform.changes.addListener(_onPaletteChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final regions = context.read<RegionStore>();
    if (regions != _regions) {
      _regions?.removeListener(_onSelectionChanged);
      _regions = regions..addListener(_onSelectionChanged);
    }
    final reset = context.read<HomeResetSignal>();
    if (reset != _resetSignal) {
      _resetSignal?.removeListener(_refreshRadar);
      _resetSignal = reset..addListener(_refreshRadar);
    }
    _handoff = context.read<MapCameraHandoff>();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // A trip to the background can cost the native view its surface, and a map
    // that is parked across it is not restarted by the activity coming back
    // (the plugin keeps a Dart-paused map paused). Left alone, the surface it
    // returns with has never been drawn into, and that is what the sheet would
    // uncover. Draw into it now, while it is still covered.
    _mapChanged();
    _refreshRadar();
  }

  /// Records that the map has something new to draw — see [_catchUp].
  void _mapChanged() {
    if (!mounted) return;
    _catchUpTimer?.cancel();
    _catchUpTimer = Timer(_catchUp, () {
      _catchUpTimer = null;
      _catchingUp = false;
      // Only a parked map's renderer hangs on this flag.
      if (_parked) setState(() {});
    });
    if (_catchingUp) return;
    _catchingUp = true;
    if (_parked) setState(() {});
  }

  void _onSelectionChanged() => _applySelection();

  /// The palette switch on the radar layer has dropped the echo from L1; the
  /// frame this backdrop holds is still the other palette's render, so forget
  /// it and re-add the source — the cache serves it recoloured.
  void _onPaletteChanged() {
    _radarFrameOnMap = null;
    _radarFrameEpoch = -1;
    final radar = context.read<RadarRepository>();
    unawaited(() async {
      // Same URL, other palette: drop the native mirror's old-colour echo
      // before re-adding the source so the first frame is the new ramp.
      await radar.releaseTiles();
      if (mounted) _refreshRadar();
    }());
  }

  void _onMapCreated(MapLibreMapController controller) {
    _controller = controller;
    unawaited(const MapCache().setMaximumSize());
  }

  void _onStyleLoaded() {
    _styleReady = true;
    // A base-style (re)load dropped every runtime layer. Bump the epoch so any
    // in-flight op is discarded and the (epoch-mismatched) guards below force a
    // fresh re-add of the selection + radar.
    _styleEpoch++;
    _mapChanged();
    _applySelection();
    _refreshRadar();
    // The sheet's touches must not route through this map's native view —
    // see [TouchPassthrough]. Again on every load: a recreated native view
    // comes back interactive.
    unawaited(TouchPassthrough.releaseStaticMaps());
  }

  /// Frames the map on the selected township and highlights it — or fits the
  /// whole island for the nationwide view. Skips unchanged selections.
  Future<void> _applySelection() async {
    if (!mounted) return;
    final controller = _controller;
    if (controller == null || !_styleReady) return;
    // Read context-bound values before any await.
    final size = _mapViewSize ?? MediaQuery.sizeOf(context);
    // The map fills the page, but the region bar and the monitor banner below
    // it are layered over its top and the sheet over its bottom, so the band
    // actually visible is shorter at both ends. Frame into that band, not the
    // whole map.
    final topInset =
        MediaQuery.paddingOf(context).top +
        RegionBar.height +
        HomeMonitorBanner.height;
    final boundariesFuture = context.read<Future<TownBoundaries>>();
    final selected = _regions?.selected;
    final code = selected?.code;
    final styleEpoch = _styleEpoch;
    // 所在地 is a *place*, not a region: the current GPS fix is the point, so
    // the camera centres on it (a fixed span around the fix) instead of framing
    // the whole township the way a saved area does.
    final gpsCentred = selected is CurrentArea;
    final location = context.read<LocationService>();
    // Nothing changed since the last apply (an unrelated RegionStore notify) —
    // don't re-add layers or re-run the camera.
    if (code == _appliedCode && styleEpoch == _appliedCodeEpoch) return;
    final gen = ++_selectionGen;

    // The GPS fix decides 所在地's subject. No fix — services off, permission
    // denied, or a fix timeout — degrades 所在地 to the nationwide view: the
    // last-known township is not where the user is, so it must not frame or
    // outline it. Falls back to the township box — or the whole island when no
    // code is had — when a fix exists but the township isn't resolved.
    //
    // A *cached* fix, never a live read: `currentFix` can wait out a 10s GPS
    // timeout, and while it did the backdrop sat on the base map's pre-layout
    // camera (a tiny Taiwan) instead of framing. The cached fix answers
    // instantly, and the position stream's own updates re-apply this when they
    // land. A `CurrentArea` whose code is null means 所在地 has no township at
    // all (GPS lost) — skip the lookup entirely and go nationwide.
    GpsFix? fix;
    if (gpsCentred && code != null) {
      fix = await location.lastKnownFix();
      if (!mounted || gen != _selectionGen || styleEpoch != _styleEpoch) return;
    }
    final effective = gpsCentred && fix == null ? null : code;

    List<double>? bounds;
    if (effective != null) {
      final boundaries = await boundariesFuture;
      if (!mounted || gen != _selectionGen || styleEpoch != _styleEpoch) return;
      bounds = boundaries.boundsFor(effective);
    }

    LatLngBounds frame;
    if (gpsCentred && fix != null) {
      frame = _latLngBounds([
        fix.lng - _gpsSpan,
        fix.lat - _gpsSpan,
        fix.lng + _gpsSpan,
        fix.lat + _gpsSpan,
      ]);
    } else {
      frame = _latLngBounds(bounds);
    }

    // Normalise the fit box: a degenerate/non-finite township box would make
    // MapLibre's native camera fit abort the app (see camera_fit.dart).
    final box = safeFitBounds(frame);
    if (box == null) return;
    // Hand the framed geography to the map tab; it fits the same box into its
    // own visible band (different chrome, so a different camera).
    // (An earlier version projected the on-screen band via controller.toLatLng,
    // but the plugin's screen coordinates didn't line up with MediaQuery's
    // logical size and mis-framed the map onto the strait, so the simple box is
    // used instead.)
    _handoff?.homeBounds = box;
    final bottomInset = size.height * HomeSheetExtent.rest;
    _queue(() async {
      if (!mounted || gen != _selectionGen || styleEpoch != _styleEpoch) return;
      await _restackOverlays(controller, code: effective);
      // Frame the box in the band above the resting sheet — computed in Dart
      // (boundsFitCamera) and applied as a plain centre+zoom, so a degenerate or
      // not-yet-laid-out viewport can't abort the app the way MapLibre's native
      // bounds-fit (newLatLngBounds) does.
      final fit = boundsFitCamera(
        box,
        viewport: size,
        topInset: topInset,
        bottomInset: bottomInset,
        padding: _fitPadding,
      );
      if (fit != null) {
        await controller.moveCamera(
          CameraUpdate.newLatLngZoom(fit.target, fit.zoom),
        );
      }
      _appliedCode = effective;
      _appliedCodeEpoch = styleEpoch;
    });
  }

  /// Re-adds everything that belongs **above** the echo, bottom-up.
  ///
  /// The radar layer is swapped on every refresh (remove-then-add), which lands
  /// it back on top of the style — so these cannot simply be added once. Each
  /// step removes its own copy first, making the whole thing idempotent and
  /// safe to run from either trigger.
  ///
  /// The township mesh is drawn only when a township is the subject. The
  /// whole-island framing is far enough out that 368 outlines collapse into a
  /// grey wash over the echo, and there the county frame is the only boundary
  /// carrying information.
  Future<void> _restackOverlays(
    MapLibreMapController controller, {
    required String? code,
  }) async {
    // The subject the frame is drawn for. Callers pass the *effective* code
    // (GPS-aware): a deliberate `null` (GPS lost, or the nationwide view) must
    // reach the outline layers unchanged — falling back to a stale code here
    // would re-draw the previous township's mesh and purple frame. A radar
    // refresh has no selection context, so it passes the last applied one.
    final wanted = backdropBoundaries(code);
    // Bottom-up, so a later add lands above an earlier one: the coarse county
    // frame should win where the two run together along a coastline.
    for (final boundary in [AdminBoundary.town, AdminBoundary.county]) {
      await AdminOutline.remove(controller, boundary);
      if (wanted.contains(boundary)) {
        await AdminOutline.add(controller, boundary);
      }
    }
    // The selection is the point of the backdrop — always last, always on top.
    await _addSelectedLayers(controller, _filterFor(_townCode(code)));
  }

  /// (Re)adds the purple selection outline on the vector `town` layer (filtered
  /// by `CODE`), left on top so it sits above the radar/borders. Outline only —
  /// no fill, so the township's radar/base stays visible inside it. Idempotent:
  /// any prior copy is removed first, so a reload race or partial failure can't
  /// wedge the highlight.
  Future<void> _addSelectedLayers(
    MapLibreMapController controller,
    List<Object> filter,
  ) async {
    await _removeLayerQuietly(controller, _selectedLineLayer);
    final belowLayerId = await _locationPuckLayerId(controller);
    await controller.addLineLayer(
      'exptech',
      _selectedLineLayer,
      // Not `const`: [selectedColor] follows the colour-vision setting.
      LineLayerProperties(lineColor: selectedColor, lineWidth: 2.5),
      sourceLayer: 'town',
      filter: filter,
      enableInteraction: false,
      belowLayerId: belowLayerId,
    );
  }

  /// Fetches the newest radar frame and swaps it in, then restacks the
  /// borders over it. A
  /// failed fetch, an unchanged frame, or a superseded refresh is a no-op, so
  /// the current echo stays. The swap is idempotent (tolerant remove-then-add)
  /// so a partial failure can't strand or duplicate the source.
  Future<void> _refreshRadar() async {
    if (!mounted) return;
    final controller = _controller;
    if (controller == null || !_styleReady) return;
    final radar = context.read<RadarRepository>();
    final gen = ++_radarGen;
    final styleEpoch = _styleEpoch;
    final frames = (await radar.frames()).valueOrNull;
    if (!mounted || gen != _radarGen || styleEpoch != _styleEpoch) return;
    if (frames == null || frames.isEmpty) return;
    final latest = frames.first; // newest first
    if (latest == _radarFrameOnMap && styleEpoch == _radarFrameEpoch) return;

    _queue(() async {
      if (!mounted || gen != _radarGen || styleEpoch != _styleEpoch) return;
      await _removeLayerQuietly(controller, _radarLayer);
      await _removeSourceQuietly(controller, _radarSource);
      await controller.addSource(
        _radarSource,
        rasterFrameSourceProperties(radar, latest),
      );
      await controller.addRasterLayer(
        _radarSource,
        _radarLayer,
        const RasterLayerProperties(rasterOpacity: _radarOpacity),
        // On top of the base style's own borders, as on the radar map: those
        // are hairlines tuned for a bare basemap and they wash out under the
        // echo. [_restackOverlays] puts a legible set back over it. Anchored
        // under the township names so a place name is never buried under the
        // echo — the labels stay the top-most text (see [AdminOutline]).
        belowLayerId: townLabelLayerId,
      );
      // Re-stack the admin frame + selection over the fresh echo, keeping the
      // subject that was last applied (a radar refresh has no selection context).
      await _restackOverlays(controller, code: _appliedCode);
      _radarFrameOnMap = latest;
      _radarFrameEpoch = styleEpoch;
    });
  }

  /// Removes [layerId] if present, tolerating a "not found" — so re-adding after
  /// a style reload or a partial failure is idempotent.
  Future<void> _removeLayerQuietly(
    MapLibreMapController controller,
    String layerId,
  ) async {
    try {
      await controller.removeLayer(layerId);
    } catch (_) {
      // Expected when the layer isn't on the map (fresh style / first add).
    }
  }

  Future<void> _removeSourceQuietly(
    MapLibreMapController controller,
    String sourceId,
  ) async {
    try {
      await controller.removeSource(sourceId);
    } catch (_) {
      // Expected when the source isn't on the map (fresh style / first add).
    }
  }

  /// The selected township as an int, or null for the nationwide view.
  static int? _townCode(String? code) =>
      code == null ? null : int.tryParse(code);

  /// A `CODE` equality filter — the impossible `-1` matches nothing, hiding the
  /// selection layers for the nationwide view.
  List<Object> _filterFor(int? code) => <Object>[
    '==',
    <Object>['get', 'CODE'],
    code ?? -1,
  ];

  /// The bounds to frame — the selected township (pushed outward by
  /// [_frameExpansion] for breathing room), or the whole island (already
  /// framed with margin) for the nationwide view.
  LatLngBounds _latLngBounds(List<double>? bounds) {
    if (bounds == null) return BaseMap.taiwanBounds;
    final minLng = bounds[0], minLat = bounds[1], maxLng = bounds[2];
    final maxLat = bounds[3];
    final dLng = (maxLng - minLng) * _frameExpansion;
    final dLat = (maxLat - minLat) * _frameExpansion;
    return LatLngBounds(
      southwest: LatLng(minLat - dLat, minLng - dLng),
      northeast: LatLng(maxLat + dLat, maxLng + dLng),
    );
  }

  /// Appends [op] to the serial controller-op chain, logging any failure — a
  /// failed map op degrades the backdrop, it never throws into the tree.
  void _queue(Future<void> Function() op) {
    // Before and after: the renderer has to be running while the calls land,
    // and for [_catchUp] past the last of them.
    _mapChanged();
    _ops = _ops
        .then((_) => op())
        .catchError((Object e, StackTrace st) {
          Log.handle(e, st, 'Home map op failed');
        })
        .whenComplete(_mapChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    RadarPaletteTransform.changes.removeListener(_onPaletteChanged);
    _regions?.removeListener(_onSelectionChanged);
    _resetSignal?.removeListener(_refreshRadar);
    _catchUpTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final parked = _parked;
    // Display-only: gestures are disabled on the map and the whole subtree is
    // ignored for hit-testing, so the page's tap (open map) and horizontal swipe
    // (switch area) pass straight through.
    return IgnorePointer(
      // LayoutBuilder measures the map itself, so the camera fit is derived from
      // the surface the map actually occupies rather than the whole screen. A
      // size change (rotation, split view, a different device) re-frames.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final measured = constraints.biggest;
          if (measured != _mapViewSize && measured.isFinite) {
            _mapViewSize = measured;
            // Re-frame once the new size is laid out. Bypasses the
            // unchanged-selection guard, which only tracks the code, not the size.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _appliedCode = null;
              _applySelection();
            });
          }
          // Always an Offstage, parked or not: the map's element never moves in
          // the tree, so parking cannot remount the platform view. Offstage
          // skips paint (no platform-view layer, so the engine hides the native
          // view) and still lays the child out, which is what keeps the view's
          // size, and the camera fit derived from it, valid for its return.
          return Offstage(
            offstage: parked,
            child: BaseMap(
              interactive: false,
              // The backdrop sits in the home tab — pause its native render
              // loop when the user is elsewhere (indexedStack keeps it
              // mounted).
              tabIndex: HomePage.tabIndex,
              // And when the sheet covers it, once it has drawn whatever last
              // changed — see [_catchUp].
              occluded: parked && !_catchingUp,
              onMapCreated: _onMapCreated,
              onStyleLoaded: _onStyleLoaded,
            ),
          );
        },
      ),
    );
  }
}
