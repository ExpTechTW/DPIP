/// The shared map surface has to keep a stale fetch from painting on the
/// wrong layer, and a timeline that failed to load has to stay visibly failed
/// until someone retries — a blank map would look like "nothing happening".
library;

import 'package:dpip/core/settings/locale_config.dart';

import '../../../core/storage/memory_db.dart';

import 'dart:async';
import 'dart:math' show Point;

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/network/etag_cache_store.dart';
import 'package:dpip/core/network/region_selection.dart';
import 'package:dpip/core/settings/map_layer_order_controller.dart';
import 'package:dpip/core/settings/map_layer_visibility_controller.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/map_camera_handoff.dart';
import 'package:dpip/shared/map/map_immersive.dart';
import 'package:dpip/shared/map/map_layer.dart';
import 'package:dpip/shared/map/map_layer_switcher.dart';
import 'package:dpip/shared/map/map_scaffold.dart';
import 'package:dpip/shared/map/map_station_handoff.dart';
import 'package:dpip/shared/map/map_tile_cache.dart';
import 'package:dpip/shared/map/map_town_labels.dart';
import 'package:dpip/shared/map/radar_palette.dart';
import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:dpip/shared/widgets/collapsible_map_legend.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:provider/provider.dart';

/// Completes the platform view and answers every other native call with an
/// already-finished future, so annotation setup during style load can finish.
class _Platform extends MapLibrePlatform {
  int moves = 0;
  int regionQueries = 0;
  final paused = <bool>[];
  Object? resumeError;

  @override
  Future<void> initPlatform(int id) async {}

  @override
  Widget buildView(
    Map<String, dynamic> creationParams,
    OnPlatformViewCreatedCallback onPlatformViewCreated,
    Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers,
  ) => _PlatformView(onCreated: onPlatformViewCreated);

  @override
  Future<void> setRenderPaused(bool paused) async {
    this.paused.add(paused);
    final error = resumeError;
    if (!paused && error != null) throw error;
  }

  @override
  Future<LatLngBounds> getVisibleRegion() async {
    regionQueries++;
    return LatLngBounds(
      southwest: const LatLng(22, 120),
      northeast: const LatLng(25, 122),
    );
  }

  @override
  Future<bool?> moveCamera(CameraUpdate cameraUpdate) async {
    moves++;
    return true;
  }

  @override
  Future<CameraPosition?> updateMapOptions(
    Map<String, dynamic> optionsUpdate,
  ) async => null;

  @override
  Future<CameraPosition?> queryCameraPosition() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.isAccessor) return null;
    return Future<Object?>.value();
  }
}

/// The platform view reports itself once. [MapLibreMap] calls `buildView` on
/// every rebuild; completing the controller again throws and drops the style
/// callback the scaffold is waiting on.
class _PlatformView extends StatefulWidget {
  const _PlatformView({required this.onCreated});

  final OnPlatformViewCreatedCallback onCreated;

  @override
  State<_PlatformView> createState() => _PlatformViewState();
}

class _PlatformViewState extends State<_PlatformView> {
  @override
  void initState() {
    super.initState();
    widget.onCreated(1);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// A layer the scaffold can drive without a real tile source.
class _RecordingTileCache extends MapTileCache {
  _RecordingTileCache() : super(EtagCacheStore(openMemoryDb()));

  int radarEvictions = 0;

  @override
  Future<void> syncNativeConfiguration() async {}

  @override
  Future<void> evictRadarTiles() async {
    radarEvictions++;
  }
}

class _Layer with MapLayerDefaults implements MapLayer {
  _Layer({
    required this.id,
    required this.name,
    this.timeline = true,
    this.withChrome = false,
    this.sheetFills = false,
    this.sheetBottom = false,
    this.drawsRadar = false,
  });

  @override
  final String id;
  final String name;
  final bool timeline;
  final bool withChrome;
  final bool drawsRadar;

  /// Whether [buildSheet] is a full-screen, tap-absorbing panel — the state a
  /// draggable detail sheet reaches when the user drags it to the top.
  final bool sheetFills;

  /// Whether [buildSheet] is a bottom strip inside a [SafeArea] — the shape the
  /// RTS monitor's status bar and every sheet layer's peek use.
  final bool sheetBottom;

  Result<List<MapFrame>> framesResult = const Ok([]);
  Completer<Result<List<MapFrame>>>? framesGate;
  int frameCalls = 0;
  int prepares = 0;
  int renders = 0;
  int clears = 0;
  int taps = 0;
  int memory = 0;
  int cameraIdles = 0;
  int mapIdles = 0;
  int gestureStarts = 0;
  int gestureEnds = 0;
  int scrubs = 0;
  int styleResets = 0;
  int radarReleases = 0;
  final shown = <String>[];
  final visibility = <bool>[];
  String? selected;
  bool throwOnShow = false;
  bool throwOnClear = false;

  @override
  String label(BuildContext context) => name;

  @override
  IconData get icon => Icons.layers_outlined;

  @override
  bool get usesTimeline => timeline;

  @override
  double get bottomChromeFraction => timeline ? 0 : 0.14;

  @override
  bool get overlayFollowsCamera => true;

  @override
  Future<Result<List<MapFrame>>> frames() {
    frameCalls++;
    final gate = framesGate;
    if (gate != null) return gate.future;
    return Future.value(framesResult);
  }

  @override
  Future<void> prepare(
    MapLibreMapController controller,
    List<MapFrame> frames,
  ) async {
    prepares++;
  }

  @override
  Future<void> show(
    MapLibreMapController controller,
    MapFrame frame, {
    bool scrubbing = false,
  }) async {
    if (throwOnShow) throw StateError('show failed');
    shown.add(frame.id);
  }

  @override
  Future<void> render(MapLibreMapController controller) async {
    renders++;
  }

  @override
  Future<void> clear(MapLibreMapController controller) async {
    if (throwOnClear) throw StateError('clear failed');
    clears++;
  }

  @override
  Future<void> onMapTap(LatLng latLng, MapLibreMapController controller) async {
    taps++;
  }

  @override
  void selectFeature(String featureId) => selected = featureId;

  @override
  bool get drawsRadarTiles => drawsRadar;

  @override
  Future<void> releaseRadarTileCache() async {
    radarReleases++;
  }

  @override
  Future<void> onMemoryPressure(MapLibreMapController controller) async {
    memory++;
  }

  @override
  Future<void> onCameraIdle(MapLibreMapController controller) async {
    cameraIdles++;
  }

  @override
  void onMapIdle() => mapIdles++;

  @override
  void onMapGestureStart() => gestureStarts++;

  @override
  void onMapGestureEnd() => gestureEnds++;

  @override
  void onTimelineScrubStart() => scrubs++;

  @override
  void onSurfaceVisibility(bool visible) => visibility.add(visible);

  @override
  void onStyleReset() => styleResets++;

  @override
  Widget buildLegend(BuildContext context) => const Text('Legend mark');

  @override
  Widget? buildLegendAccessory(BuildContext context) => const Text('Rank');

  @override
  Widget buildSheet(BuildContext context) {
    if (sheetBottom) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: SafeArea(top: false, child: const Text('Sheet bottom')),
      );
    }
    if (sheetFills) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: const SizedBox.expand(),
      );
    }
    return const Text('Sheet body');
  }

  @override
  Widget buildMapOverlay(BuildContext context) => const Text('Callout');

  @override
  Widget buildTopTrailingChrome(
    BuildContext context, {
    required ValueListenable<bool> showTownLabels,
    required ValueChanged<bool> onShowTownLabelsChanged,
    required ValueListenable<bool> showTerrain,
    required ValueChanged<bool> onShowTerrainChanged,
    required Future<void> Function() onReloadActive,
  }) {
    if (!withChrome) return const SizedBox.shrink();
    return TextButton(
      onPressed: () async {
        onShowTerrainChanged(true);
        onShowTerrainChanged(true);
        onShowTownLabelsChanged(false);
        onShowTownLabelsChanged(false);
        await onReloadActive();
      },
      child: const Text('Layer options'),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Platform platform;

  setUp(() {
    platform = _Platform();
    final previous = MapLibrePlatform.createInstance;
    addTearDown(() => MapLibrePlatform.createInstance = previous);
    MapLibrePlatform.createInstance = () => platform;
  });

  final past = DateTime.utc(2026, 10, 5, 12);
  List<MapFrame> twoFrames() => [
    MapFrame(id: 'older', time: past),
    MapFrame(id: 'newer', time: past.add(const Duration(hours: 1))),
  ];

  Future<AppLocalizations> english() =>
      AppLocalizations.delegate.load(const Locale('en'));

  /// Reproduces the shell's `extendBody` contract: the nav bar's height is part
  /// of this subtree's bottom padding, above the system inset.
  Widget homeWithInset(Widget home, {required bool navInset}) {
    if (!navInset) return home;
    return Builder(
      builder: (context) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            padding: media.padding.copyWith(bottom: 80),
            viewPadding: media.viewPadding.copyWith(bottom: 24),
          ),
          child: home,
        );
      },
    );
  }

  Future<void> show(
    WidgetTester tester, {
    required SettingsStore settings,
    required MapCameraHandoff camera,
    required MapStationHandoff stations,
    required MapLayerVisibilityController visibility,
    required List<MapLayer> layers,
    String? initialLayerId,
    bool initialOsmEnabled = false,
    VisibleTab? visibleTab,
    int? tabIndex,
    MapImmersiveController? immersive,
    bool navInset = false,
    bool showLayerChrome = true,
    MapTileCache? tileCache,
  }) async {
    final child = MapScaffold(
      layers: layers,
      initialLayerId: initialLayerId,
      initialOsmEnabled: initialOsmEnabled,
      tabIndex: tabIndex,
      showLayerChrome: showLayerChrome,
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SettingsStore>.value(value: settings),
          ChangeNotifierProvider<MapCameraHandoff>.value(value: camera),
          ChangeNotifierProvider<MapStationHandoff>.value(value: stations),
          ChangeNotifierProvider<MapLayerVisibilityController>.value(
            value: visibility,
          ),
          ChangeNotifierProvider<MapImmersiveController>.value(
            value: immersive ?? MapImmersiveController(),
          ),
          ChangeNotifierProvider<MapLayerOrderController>.value(
            value: MapLayerOrderController(settings),
          ),
          Provider<TownDirectory>.value(
            value: TownDirectory.fromJson(const {}),
          ),
          Provider<MapTileCache?>.value(value: tileCache),
          // The basemap host is pinned to the selected LB region.
          ChangeNotifierProvider<RegionSelection>.value(
            value: RegionSelection(settings),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: homeWithInset(
            visibleTab == null
                ? child
                : VisibleTabScope(visibleTab: visibleTab, child: child),
            navInset: navInset,
          ),
        ),
      ),
    );
  }

  /// Style load is not part of the first frame: the controller has to exist
  /// before the platform reports that the style is ready.
  Future<void> loadStyle(WidgetTester tester) async {
    await tester.pump();
    platform.onMapStyleLoadedPlatform(null);
    await tester.pump();
    await tester.pump();
  }

  testWidgets('a timeline shows the present frame, and a scrub re-shows it', (
    tester,
  ) async {
    final l10n = await english();
    final echo = _Layer(id: 'echo', name: 'Echo')
      ..framesResult = Ok(twoFrames());
    await show(
      tester,
      settings: SettingsStore.inMemory(),
      camera: MapCameraHandoff(),
      stations: MapStationHandoff(),
      visibility: MapLayerVisibilityController(SettingsStore.inMemory()),
      layers: [echo],
    );
    await loadStyle(tester);

    expect(find.text('Echo'), findsWidgets);
    expect(find.text(l10n.mapTimelineObserved), findsOneWidget);
    await tester.tap(find.text(l10n.mapLegendExpand));
    await tester.pump();
    expect(find.text('Legend mark'), findsOneWidget);
    expect(find.text('Rank'), findsOneWidget);
    expect(echo.prepares, 1);
    expect(echo.shown, isNotEmpty);
    expect(echo.styleResets, greaterThan(0));

    await tester.drag(find.byType(ListView), const Offset(-120, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(echo.scrubs, greaterThan(0));
    expect(echo.shown.length, greaterThan(1));
  });

  testWidgets('a plain map keeps the base-map menu and no layer controls', (
    tester,
  ) async {
    for (final chrome in [true, false]) {
      await show(
        tester,
        settings: SettingsStore.inMemory(),
        camera: MapCameraHandoff(),
        stations: MapStationHandoff(),
        visibility: MapLayerVisibilityController(SettingsStore.inMemory()),
        layers: [_Layer(id: 'event', name: 'Event', timeline: false)],
        showLayerChrome: chrome,
      );
      await loadStyle(tester);
      final controls = chrome ? findsOneWidget : findsNothing;
      expect(find.byIcon(Icons.fullscreen), controls);
      expect(find.byType(MapLayerSwitcher), controls);
      expect(find.byType(CollapsibleMapLegend), controls);
      expect(find.byType(MapBasemapMenu), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
    'a palette change releases and reloads a sheet layer drawing radar tiles',
    (tester) async {
      addTearDown(() => RadarPaletteTransform.install(RadarPalette.standard));
      final tileCache = _RecordingTileCache();
      final typhoon = _Layer(
        id: 'typhoon',
        name: 'Typhoon',
        timeline: false,
        drawsRadar: true,
      );
      await show(
        tester,
        settings: SettingsStore.inMemory(),
        camera: MapCameraHandoff(),
        stations: MapStationHandoff(),
        visibility: MapLayerVisibilityController(SettingsStore.inMemory()),
        layers: [typhoon],
        initialLayerId: 'typhoon',
        tileCache: tileCache,
      );
      await loadStyle(tester);
      expect(typhoon.renders, 1);

      RadarPaletteTransform.install(RadarPalette.highContrast);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(tileCache.radarEvictions, 1);
      expect(typhoon.radarReleases, 1);
      expect(
        typhoon.clears,
        1,
        reason: 'the sheet layer is cleared before it is rendered again',
      );
      expect(typhoon.renders, 2);
    },
  );

  testWidgets(
    'a palette change still evicts radar L1 when the active layer draws none',
    (tester) async {
      addTearDown(() => RadarPaletteTransform.install(RadarPalette.standard));
      final tileCache = _RecordingTileCache();
      final satellite = _Layer(
        id: 'satellite',
        name: 'Satellite',
        timeline: false,
      );
      await show(
        tester,
        settings: SettingsStore.inMemory(),
        camera: MapCameraHandoff(),
        stations: MapStationHandoff(),
        visibility: MapLayerVisibilityController(SettingsStore.inMemory()),
        layers: [satellite],
        initialLayerId: 'satellite',
        tileCache: tileCache,
      );
      await loadStyle(tester);
      expect(satellite.renders, 1);

      RadarPaletteTransform.install(RadarPalette.highContrast);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(
        tileCache.radarEvictions,
        1,
        reason: 'old radar palette tiles must leave the native mirror',
      );
      expect(satellite.radarReleases, 0);
      expect(satellite.clears, 0);
      expect(satellite.renders, 1);
    },
  );

  testWidgets('immersive hides the chrome, and its chip brings it back', (
    tester,
  ) async {
    final l10n = await english();
    final immersive = MapImmersiveController();
    final echo = _Layer(id: 'echo', name: 'Echo')
      ..framesResult = Ok(twoFrames());
    await show(
      tester,
      settings: SettingsStore.inMemory(),
      camera: MapCameraHandoff(),
      stations: MapStationHandoff(),
      visibility: MapLayerVisibilityController(SettingsStore.inMemory()),
      layers: [echo],
      immersive: immersive,
    );
    await loadStyle(tester);

    expect(find.byTooltip(l10n.mapImmersive), findsOneWidget);
    expect(find.byTooltip(l10n.mapLayers), findsOneWidget);
    expect(find.text(l10n.mapTimelineObserved), findsOneWidget);
    expect(find.byTooltip(l10n.mapLegendExpand), findsOneWidget);
    // It is map chrome on the filter/selector row — not inside the layers
    // sheet — and it sits to the left of the layer selector.
    expect(
      tester.getTopLeft(find.byTooltip(l10n.mapImmersive)).dx,
      lessThan(tester.getTopLeft(find.byTooltip(l10n.mapLayers)).dx),
    );

    final timelineAtRest = tester
        .getTopLeft(find.text(l10n.mapTimelineObserved))
        .dy;
    await tester.tap(find.byTooltip(l10n.mapImmersive));
    await tester.pump();

    // The chrome is still painted on the first frame (it is fading), but it is
    // already non-interactive. That is the transition, not a swap.
    expect(find.byTooltip(l10n.mapLayers).hitTestable(), findsNothing);
    expect(find.text(l10n.mapTimelineObserved).hitTestable(), findsNothing);
    expect(find.byTooltip(l10n.mapLegendExpand).hitTestable(), findsNothing);
    expect(find.byTooltip(l10n.mapImmersiveExit), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(l10n.mapTimelineObserved)).dy,
      closeTo(timelineAtRest, 0.01),
    );

    await tester.pump(const Duration(milliseconds: 110));
    final midway = tester.getTopLeft(find.text(l10n.mapTimelineObserved)).dy;
    expect(midway, greaterThan(timelineAtRest));
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      tester.getTopLeft(find.text(l10n.mapTimelineObserved)).dy,
      greaterThan(midway),
    );

    await tester.tap(find.byTooltip(l10n.mapImmersiveExit));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byTooltip(l10n.mapImmersiveExit), findsNothing);
    expect(find.byTooltip(l10n.mapImmersive), findsOneWidget);
    expect(find.byTooltip(l10n.mapLayers).hitTestable(), findsOneWidget);
    expect(find.text(l10n.mapTimelineObserved).hitTestable(), findsOneWidget);
    expect(find.byTooltip(l10n.mapLegendExpand).hitTestable(), findsOneWidget);
    expect(immersive.value, isFalse);
  });

  testWidgets('the immersive exit stays tappable above a full-height sheet', (
    tester,
  ) async {
    final l10n = await english();
    final immersive = MapImmersiveController();
    final stations = _Layer(
      id: 'stations',
      name: 'Stations',
      timeline: false,
      sheetFills: true,
    );
    await show(
      tester,
      settings: SettingsStore.inMemory(),
      camera: MapCameraHandoff(),
      stations: MapStationHandoff(),
      visibility: MapLayerVisibilityController(SettingsStore.inMemory()),
      layers: [stations],
      immersive: immersive,
    );
    await loadStyle(tester);

    immersive.enter();
    await tester.pump();
    expect(immersive.value, isTrue);

    // The sheet covers the whole map, including the chip's corner. Tapping
    // must still reach the chip: it is the only part of the mode that has to
    // stay above the layer's own content.
    await tester.tap(find.byTooltip(l10n.mapImmersiveExit));
    await tester.pump();

    expect(immersive.value, isFalse);
  });

  testWidgets('system back leaves immersive before it leaves the app', (
    tester,
  ) async {
    final l10n = await english();
    final immersive = MapImmersiveController();
    final echo = _Layer(id: 'echo', name: 'Echo')
      ..framesResult = Ok(twoFrames());
    await show(
      tester,
      settings: SettingsStore.inMemory(),
      camera: MapCameraHandoff(),
      stations: MapStationHandoff(),
      visibility: MapLayerVisibilityController(SettingsStore.inMemory()),
      layers: [echo],
      immersive: immersive,
    );
    await loadStyle(tester);

    immersive.enter();
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // The map route is the app's root: a back press there would otherwise
    // leave DPIP. While immersive it exits the mode instead.
    expect(immersive.value, isFalse);
    expect(find.byTooltip(l10n.mapImmersiveExit), findsNothing);
  });

  testWidgets('the MapLibre corner ornament is pushed out of the map', (
    tester,
  ) async {
    final echo = _Layer(id: 'echo', name: 'Echo')
      ..framesResult = Ok(twoFrames());
    await show(
      tester,
      settings: SettingsStore.inMemory(),
      camera: MapCameraHandoff(),
      stations: MapStationHandoff(),
      visibility: MapLayerVisibilityController(SettingsStore.inMemory()),
      layers: [echo],
    );
    await loadStyle(tester);

    // The plugin has no hide flag for the (i) ornament; the view is moved off
    // the platform view and tinted clear. If this regresses, the button is
    // back in the bottom-right corner with no test failing.
    final map = tester.widget<MapLibreMap>(find.byType(MapLibreMap));
    expect(map.attributionButtonColor, Colors.transparent);
    expect(map.attributionButtonMargins, const Point(-4000, -4000));
  });

  testWidgets('a sheet layer drops into the hidden nav bar space', (
    tester,
  ) async {
    final immersive = MapImmersiveController();
    final stations = _Layer(
      id: 'stations',
      name: 'Stations',
      timeline: false,
      sheetBottom: true,
    );
    await show(
      tester,
      settings: SettingsStore.inMemory(),
      camera: MapCameraHandoff(),
      stations: MapStationHandoff(),
      visibility: MapLayerVisibilityController(SettingsStore.inMemory()),
      layers: [stations],
      immersive: immersive,
      navInset: true,
    );
    await loadStyle(tester);

    final before = tester.getBottomLeft(find.text('Sheet bottom')).dy;
    immersive.enter();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final after = tester.getBottomLeft(find.text('Sheet bottom')).dy;

    // The bar reserved 80 logical px above the 24 px system inset; immersive
    // settles one spacing token above that inset, so the strip drops by 40.
    expect(after - before, closeTo(40, 0.5));
  });

  testWidgets('a failed frame list shows the message and retry reloads', (
    tester,
  ) async {
    final l10n = await english();
    final echo = _Layer(id: 'echo', name: 'Echo')
      ..framesResult = Err(const NetworkFailure('radar offline'));
    await show(
      tester,
      settings: SettingsStore.inMemory(),
      camera: MapCameraHandoff(),
      stations: MapStationHandoff(),
      visibility: MapLayerVisibilityController(SettingsStore.inMemory()),
      layers: [echo],
    );
    await loadStyle(tester);

    expect(find.text('radar offline'), findsOneWidget);
    expect(find.text(l10n.commonRetry), findsOneWidget);

    echo.framesResult = Ok(twoFrames());
    await tester.tap(find.text(l10n.commonRetry));
    await tester.pump();
    await tester.pump();

    expect(find.text('radar offline'), findsNothing);
    expect(find.text(l10n.mapTimelineObserved), findsOneWidget);
    expect(echo.frameCalls, greaterThan(1));
  });

  testWidgets('an empty frame list leaves the timeline blank, not failed', (
    tester,
  ) async {
    final l10n = await english();
    final echo = _Layer(id: 'echo', name: 'Echo');
    await show(
      tester,
      settings: SettingsStore.inMemory(),
      camera: MapCameraHandoff(),
      stations: MapStationHandoff(),
      visibility: MapLayerVisibilityController(SettingsStore.inMemory()),
      layers: [echo],
    );
    await loadStyle(tester);

    expect(find.text(l10n.commonRetry), findsNothing);
    expect(find.text(l10n.mapTimelineObserved), findsNothing);
    expect(echo.prepares, 0);
  });

  testWidgets('sheet taps, handoffs, hiding, and a dpm switch all land', (
    tester,
  ) async {
    final settings = SettingsStore.inMemory();
    final camera = MapCameraHandoff();
    final stations = MapStationHandoff();
    final echo = _Layer(id: 'echo', name: 'Echo')
      ..framesResult = Ok(twoFrames());
    final sheet = _Layer(id: 'stations', name: 'Stations', timeline: false);
    final dpm = _Layer(id: 'dpm', name: 'Prevention', timeline: false);
    // Queued before the surface listens, so the first style load consumes it.
    stations.request(
      layerId: 'stations',
      stationId: 'C0S730',
      latitude: 23.5,
      longitude: 121,
    );
    camera.request(
      LatLngBounds(
        southwest: const LatLng(23, 120),
        northeast: const LatLng(25, 122),
      ),
      layerId: 'stations',
    );

    await show(
      tester,
      settings: settings,
      camera: camera,
      stations: stations,
      visibility: MapLayerVisibilityController(settings),
      layers: [echo, sheet, dpm],
    );
    await loadStyle(tester);

    expect(sheet.renders, greaterThan(0));
    expect(sheet.selected, 'C0S730');
    expect(find.text('Sheet body'), findsOneWidget);

    platform.onMapClickPlatform({
      'point': const Point<double>(10, 10),
      'latLng': const LatLng(23.5, 121),
    });
    await tester.pump();
    expect(sheet.taps, 1);

    camera.request(
      LatLngBounds(
        southwest: const LatLng(22, 120),
        northeast: const LatLng(24, 122),
      ),
      layerId: 'missing',
    );
    await tester.pump();
    await tester.pump();
    expect(sheet.renders, greaterThan(0));

    camera.request(
      LatLngBounds(
        southwest: const LatLng(22, 120),
        northeast: const LatLng(24, 122),
      ),
      layerId: 'dpm',
    );
    await tester.pump();
    await tester.pump();
    expect(dpm.renders, greaterThan(0));
    expect(settings.getBool(SettingKeys.mapGsiEnabled), isTrue);

    final visibility = Provider.of<MapLayerVisibilityController>(
      tester.element(find.byType(MapScaffold)),
      listen: false,
    );
    await visibility.setHidden('dpm', hidden: true);
    await tester.pump();
    await tester.pump();
    expect(echo.frameCalls, greaterThan(0));
  });

  testWidgets(
    'layer chrome, the compass, and memory pressure reach the layer',
    (tester) async {
      final l10n = await english();
      final settings = SettingsStore.inMemory();
      final echo = _Layer(id: 'echo', name: 'Echo', withChrome: true)
        ..framesResult = Ok(twoFrames());
      await show(
        tester,
        settings: settings,
        camera: MapCameraHandoff(),
        stations: MapStationHandoff(),
        visibility: MapLayerVisibilityController(settings),
        layers: [echo],
        initialOsmEnabled: true,
      );
      await loadStyle(tester);

      await tester.tap(find.text('Layer options'));
      await tester.pump();
      await tester.pump();
      expect(settings.getBool(SettingKeys.mapShowTownLabels), isFalse);
      expect(echo.frameCalls, greaterThan(1));

      platform.onCameraMovePlatform(
        const CameraPosition(target: LatLng(23.5, 121), zoom: 7, bearing: 40),
      );
      await tester.pump();
      expect(find.byIcon(Icons.navigation), findsOneWidget);
      final movesBefore = platform.moves;
      await tester.tap(find.byTooltip(l10n.mapResetNorth));
      await tester.pump();
      expect(platform.moves, greaterThan(movesBefore));
      expect(find.byIcon(Icons.navigation), findsNothing);

      final gesture = await tester.startGesture(const Offset(20, 400));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(echo.gestureStarts, greaterThan(0));
      expect(echo.gestureEnds, greaterThan(0));

      platform.onCameraIdlePlatform(null);
      platform.onMapIdlePlatform(null);
      await tester.pump();
      expect(echo.cameraIdles, greaterThan(0));
      expect(echo.mapIdles, greaterThan(0));
      expect(platform.regionQueries, greaterThan(0));

      tester.binding.handleMemoryPressure();
      await tester.pump();
      expect(echo.memory, 1);
    },
  );

  testWidgets(
    'leaving and returning reloads a timeline; a hidden tab does not',
    (tester) async {
      final echo = _Layer(id: 'echo', name: 'Echo')
        ..framesResult = Ok(twoFrames());
      final visibleTab = VisibleTab(0);
      await show(
        tester,
        settings: SettingsStore.inMemory(),
        camera: MapCameraHandoff(),
        stations: MapStationHandoff(),
        visibility: MapLayerVisibilityController(SettingsStore.inMemory()),
        layers: [echo],
        visibleTab: visibleTab,
        tabIndex: 2,
      );
      await tester.pump();
      expect(echo.visibility, contains(false));

      visibleTab.value = 2;
      await tester.pump();
      expect(echo.frameCalls, 0, reason: 'style is not up yet');

      await loadStyle(tester);
      final loaded = echo.frameCalls;
      expect(loaded, greaterThan(0));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(echo.frameCalls, greaterThan(loaded));

      visibleTab.value = 0;
      await tester.pump();
      visibleTab.value = 2;
      await tester.pump();
      await tester.pump();
      expect(echo.frameCalls, greaterThan(loaded + 1));
    },
  );

  testWidgets(
    'a throw from show or clear is swallowed, and a late fetch is dropped',
    (tester) async {
      final gate = Completer<Result<List<MapFrame>>>();
      final echo = _Layer(id: 'echo', name: 'Echo')..framesGate = gate;
      final sheet = _Layer(id: 'stations', name: 'Stations', timeline: false)
        ..throwOnClear = true;
      final camera = MapCameraHandoff();
      await show(
        tester,
        settings: SettingsStore.inMemory(),
        camera: camera,
        stations: MapStationHandoff(),
        visibility: MapLayerVisibilityController(SettingsStore.inMemory()),
        layers: [echo, sheet],
      );
      await loadStyle(tester);

      camera.request(
        LatLngBounds(
          southwest: const LatLng(22, 120),
          northeast: const LatLng(24, 122),
        ),
        layerId: 'stations',
      );
      await tester.pump();
      gate.complete(Ok(twoFrames()));
      await tester.pump();
      await tester.pump();

      expect(echo.prepares, 0);
      expect(sheet.renders, greaterThan(0));

      echo.throwOnShow = true;
      echo.framesGate = null;
      echo.framesResult = Ok(twoFrames());
      camera.request(
        LatLngBounds(
          southwest: const LatLng(22, 120),
          northeast: const LatLng(24, 122),
        ),
        layerId: 'echo',
      );
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
}
