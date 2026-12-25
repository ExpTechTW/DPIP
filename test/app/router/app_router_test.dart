/// The route table is built when this library loads. These tests run the
/// redirect and each page builder; they do not start Firebase or a database.
library;

import 'dart:async';

import 'package:dpip/core/settings/locale_config.dart';
import 'package:dio/dio.dart';
import 'package:dpip/app/router/app_router.dart';
import 'package:dpip/app/router/local_radar_link.dart';
import 'package:dpip/app/router/notification_routes.dart';
import 'package:dpip/app/router/route_gates.dart';
import 'package:dpip/app/shell/main_shell.dart';
import 'package:dpip/core/di/core_providers.dart';
import 'package:dpip/core/di/shared_deps.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/location_mode.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/location_status.dart';
import 'package:dpip/core/geo/town_boundaries.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/network/endpoint_health.dart';
import 'package:dpip/core/network/notify_request_lane.dart';
import 'package:dpip/core/network/region_selection.dart';
import 'package:dpip/core/network/status_page_monitor.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/core/notifications/notification_tap.dart';
import 'package:dpip/core/permissions/permission_health.dart';
import 'package:dpip/core/platform/background_location.dart';
import 'package:dpip/core/platform/widget_location_catalog_coordinator.dart';
import 'package:dpip/core/platform/widget_snapshot_writer.dart';
import 'package:dpip/core/realtime/clock.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/realtime_channel.dart';
import 'package:dpip/core/realtime/realtime_config.dart';
import 'package:dpip/core/realtime/realtime_notifier.dart';
import 'package:dpip/core/realtime/realtime_service.dart';
import 'package:dpip/core/realtime/realtime_source.dart';
import 'package:dpip/core/realtime/server_clock.dart';
import 'package:dpip/core/realtime/server_time_source.dart';
import 'package:dpip/core/realtime/ticker.dart';
import 'package:dpip/core/settings/color_vision_controller.dart';
import 'package:dpip/core/settings/default_map_layer.dart';
import 'package:dpip/core/settings/default_map_layer_controller.dart';
import 'package:dpip/core/settings/display_settings.dart';
import 'package:dpip/core/settings/experimental_settings.dart';
import 'package:dpip/core/settings/locale_controller.dart';
import 'package:dpip/core/settings/map_layer_order_controller.dart';
import 'package:dpip/core/settings/map_layer_visibility_controller.dart';
import 'package:dpip/core/settings/map_reference_outline_controller.dart';
import 'package:dpip/core/settings/onboarding_store.dart';
import 'package:dpip/core/settings/release_highlights_store.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/settings/theme_controller.dart';
import 'package:dpip/core/storage/app_database.dart';
import 'package:dpip/core/astro/tle_store.dart';
import 'package:dpip/core/geo/device_location_reporter.dart';
import 'package:dpip/core/geo/location_monitor.dart';
import 'package:dpip/core/meshtastic/data/dpip_mesh_gateway_impl.dart';
import 'package:dpip/core/meshtastic/mesh_alerts.dart';
import 'package:dpip/core/meshtastic/mesh_link.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/core/meshtastic/mesh_unread.dart';
import 'package:dpip/features/changelog/changelog_providers.dart';
import 'package:dpip/features/data/presentation/pages/data_page.dart';
import 'package:dpip/features/disaster_map/disaster_map_providers.dart';
import 'package:dpip/features/changelog/domain/changelog_repository.dart';
import 'package:dpip/features/changelog/domain/release_note.dart';
import 'package:dpip/features/earthquake/domain/eew.dart';
import 'package:dpip/features/earthquake/domain/seismic_travel_time.dart';
import 'package:dpip/features/earthquake/earthquake_providers.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/events/events_providers.dart';
import 'package:dpip/features/home/home_providers.dart';
import 'package:dpip/features/home/presentation/pages/home_page.dart';
import 'package:dpip/features/map/map_providers.dart';
import 'package:dpip/features/map/presentation/layers/satellite_layer.dart';
import 'package:dpip/features/map/presentation/pages/map_page.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/weather/domain/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend_repository.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/weather_forecast.dart';
import 'package:dpip/features/weather/domain/weather_realtime.dart';
import 'package:dpip/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:dpip/features/release_highlights/data/release_highlight_repository.dart';
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip/features/release_highlights/presentation/pages/release_highlights_page.dart';
import 'package:dpip/features/seismometer/presentation/seismometer_page.dart';
import 'package:dpip/features/tsunami/tsunami_providers.dart';
import 'package:dpip/features/typhoon/typhoon_providers.dart';
import 'package:dpip/features/weather/domain/radar_repository.dart';
import 'package:dpip/features/weather/domain/satellite_channel.dart';
import 'package:dpip/features/weather/domain/satellite_repository.dart';
import 'package:dpip/features/weather/weather_providers.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/map/map_layer.dart';
import 'package:dpip/shared/map/map_layer_switcher.dart';
import 'package:dpip/shared/map/raster_frame_source.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:provider/provider.dart';

import '../../core/meshtastic/fake_mesh_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every route builder can construct its page', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    final context = tester.element(find.byType(SizedBox));
    final built = <Widget>[];
    _walk(appRouter.configuration.routes, context, built);
    expect(built, isNotEmpty);
    expect(find.byType(SizedBox), findsOneWidget);
  });

  testWidgets('a malformed link reaches no builder that throws', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    final context = tester.element(find.byType(SizedBox));
    final malformed = [
      _state('/', uri: '/x/abc?t=abc&tab=%20', id: 'abc', city: ' '),
      _state('/', uri: '/x', id: null, city: null),
    ];
    for (final state in malformed) {
      final built = <Widget>[];
      _walk(appRouter.configuration.routes, context, built, state: state);
      expect(built, isNotEmpty);
    }
    expect(tester.takeException(), isNull);
  });

  test('every parameterised route sends a link it cannot honour elsewhere', () {
    final checked = <String>[];
    void visit(List<RouteBase> routes) {
      for (final route in routes) {
        switch (route) {
          case GoRoute():
            final params = RegExp(r':(\w+)').allMatches(route.path);
            final takesT = route.name == AppRoutes.earthquakeReplay;
            if (params.isNotEmpty || takesT) {
              expect(
                route.redirect,
                isNotNull,
                reason: '${route.name} reads parameters a link controls',
              );
              final state = _state(
                route.path,
                uri: '/x/abc?t=abc',
                id: 'abc',
                city: ' ',
              );
              final target = route.redirect!(_NoContext(), state);
              // A report id is free-form text, so `abc` is a fine id; every
              // other route here must refuse the malformed value.
              if (route.name != AppRoutes.earthquakeReport) {
                expect(target, isNotNull, reason: route.name);
              }
              checked.add(route.name!);
            }
            visit(route.routes);
          case StatefulShellRoute():
            for (final branch in route.branches) {
              visit(branch.routes);
            }
          default:
            break;
        }
      }
    }

    visit(appRouter.configuration.routes);
    expect(
      checked,
      containsAll([
        AppRoutes.earthquakeReport,
        AppRoutes.earthquakeReplay,
        AppRoutes.regionSelectCity,
        AppRoutes.bugThread,
        AppRoutes.eventDetail,
      ]),
    );
  });

  test('the AI assistant is a page over the shell, not a sixth tab', () {
    final routes = appRouter.configuration.routes;
    final shell = routes.whereType<StatefulShellRoute>().single;
    // Material's bottom bar is for three to five destinations.
    expect(shell.branches, hasLength(5));
    final branchNames = [
      for (final branch in shell.branches)
        for (final route in branch.routes.whereType<GoRoute>()) route.name,
    ];
    expect(branchNames, isNot(contains(AppRoutes.ai)));
    final ai = routes.whereType<GoRoute>().where((r) => r.name == AppRoutes.ai);
    expect(ai.single.path, AppRoutes.aiPath);
  });

  testWidgets('an unfinished welcome stays put until the refresh fires', (
    tester,
  ) async {
    final settings = SettingsStore.inMemory();
    await settings.setString(SettingKeys.locale, 'en');
    final onboarding = OnboardingStore(settings);
    final locale = LocaleController(settings);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<OnboardingStore>.value(value: onboarding),
          ChangeNotifierProvider<LocaleController>.value(value: locale),
        ],
        child: MaterialApp.router(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: appRouter,
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(OnboardingPage), findsOneWidget);

    await onboarding.complete();
    await tester.pump();
    expect(find.byType(OnboardingPage), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a finished welcome opens the home shell', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final platform = _MapPlatform();
    final previous = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = () => platform;
    addTearDown(() => MapLibrePlatform.createInstance = previous);

    final deps = _deps(complete: true);
    onboardingRefresh.fire();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ...coreProviders(deps),
          ...changelogProviders(deps),
          Provider<ChangelogRepository>.value(value: _Notes()),
          ...eventsProviders(deps),
          Provider<EventRepository>.value(value: _Events()),
          ...weatherProviders(deps),
          Provider<RadarRepository>.value(value: _Radar()),
          ...homeProviders(),
          ...mapProviders(),
          _eew(),
          Provider<Future<SeismicTravelTimeTable>>.value(
            value: Future<SeismicTravelTimeTable>.value(
              const SeismicTravelTimeTable({}),
            ),
          ),
        ],
        child: MaterialApp.router(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: appRouter,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(MainShell), findsOneWidget);
    expect(find.byType(HomePage), findsOneWidget);

    appRouter.go('/nowhere');
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets(
    'returning user sees full-page release highlights once before Home',
    (tester) async {
      tester.view.physicalSize = const Size(400, 820);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final previous = MapLibrePlatform.createInstance;
      MapLibrePlatform.createInstance = () => _MapPlatform();
      addTearDown(() => MapLibrePlatform.createInstance = previous);

      final deps = _deps(complete: true, highlightsSeen: false);
      appRouter.go(AppRoutes.homePath);
      onboardingRefresh.fire();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ...coreProviders(deps),
            Provider<ReleaseHighlightRepository>.value(
              value: const ReleaseHighlightRepositoryImpl(),
            ),
            ...changelogProviders(deps),
            Provider<ChangelogRepository>.value(value: _Notes()),
            ...eventsProviders(deps),
            Provider<EventRepository>.value(value: _Events()),
            ...weatherProviders(deps),
            Provider<RadarRepository>.value(value: _Radar()),
            ...homeProviders(),
            ...mapProviders(),
            _eew(),
            Provider<Future<SeismicTravelTimeTable>>.value(
              value: Future<SeismicTravelTimeTable>.value(
                const SeismicTravelTimeTable({}),
              ),
            ),
          ],
          child: MaterialApp.router(
            locale: const Locale('en'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: appRouter,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Intercepted once before Home.
      expect(find.byType(ReleaseHighlightsPage), findsOneWidget);
      expect(find.byType(HomePage), findsNothing);
      expect(deps.releaseHighlights.isSeen, isFalse);

      // Step through cover + 8 overview pages, then tap Get started.
      for (var i = 0; i < 8; i++) {
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Get started'));
      await tester.pump();
      await tester.pump();

      expect(deps.releaseHighlights.isSeen, isTrue);
      expect(find.byType(MainShell), findsOneWidget);
      expect(find.byType(HomePage), findsOneWidget);

      appRouter.go('/nowhere');
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );

  const satelliteLink = 'dpip:///map?layer=satellite';
  const radarLink = 'dpip:///map?layer=radar';
  const local = 'dpip:///map?layer=radar&widgetLocation=region%3A407';
  const current = 'dpip:///map?layer=radar&widgetLocation=current-location';

  test('local radar accepts only the native route shape', () {
    expect(localRadarLink(Uri.parse(local))?.identifier, 'region:407');
    expect(localRadarLink(Uri.parse(current))?.identifier, 'current-location');
    for (final url in [
      '$local#map',
      '$local&latitude=0',
      '$current&layer=radar',
      '$current&widgetLocation=current-location',
      local.replaceFirst('407', '4070'),
      local.replaceFirst('dpip:', 'https:'),
      local.replaceFirst('///', '//example.org/'),
      local.replaceFirst('radar', 'satellite'),
    ]) {
      expect(localRadarLink(Uri.parse(url)), isNull, reason: url);
    }
  });

  testWidgets('current radar accepts only a qualified native result', (
    tester,
  ) async {
    const channel = MethodChannel('com.exptech.dpip/satellite_widget_launch');
    final messenger = tester.binding.defaultBinaryMessenger;
    final towns = (await tester.runAsync(TownDirectory.load))!;
    final service = LocationService(towns);
    Future<GpsFix?> read(Map<String, Object>? value) async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'currentRadarCenter');
        expect(call.arguments, isNull);
        return value;
      });
      return LocalRadarNavigation.resolveCurrent(service, towns);
    }

    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    expect(await read(null), isNull);
    expect(await read({'town': '999'}), isNull);
    expect(await read({'lat': 35.7, 'lng': 139.7}), isNull);
    expect(await read({'town': '407', 'lat': 24.1, 'lng': 120.6}), isNull);
    final town = towns.byCode('407')!;
    expect(await read({'town': '407'}), (lat: town.lat, lng: town.lng));
    expect(await read({'lat': 24.1, 'lng': 120.6}), (lat: 24.1, lng: 120.6));
  });

  for (final cold in [true, false]) {
    testWidgets('local radar camera wins once, cold=$cold', (tester) async {
      final app = await _launchMapRouter(
        tester,
        AppRoutes.homePath,
        localRadar: true,
        earlyPlatformLink: cold ? local : null,
        onboardingComplete: !cold,
        defaultLayer: DefaultMapLayer.satellite,
      );
      if (cold) {
        expect(find.byType(OnboardingPage), findsOneWidget);
        await app.deps.onboarding.complete();
        appRouter.goNamed(AppRoutes.home);
        await _settle(tester);
      } else {
        await _openLink(tester, local);
      }
      expect(appRouter.state.uri.toString(), AppRoutes.mapPath);
      expect(_activeMapLayer(tester).id, 'radar');
      expect(
        _MapPlatform.cameraTargets,
        contains(equals([closeTo(24.17, 1e-9), closeTo(120.64, 1e-9)])),
      );
      expect(app.deps.defaultMapLayer.recentersOnTaiwan, isTrue);
      expect(app.deps.defaultMapLayer.layer, DefaultMapLayer.satellite);
      expect(app.deps.regionStore.selectedIndex, 0);
      _MapPlatform.cameraTargets.clear();
      await _openLink(tester, local.replaceFirst('407', '209'));
      expect(_MapPlatform.cameraTargets, isEmpty);
      await _closeApp(tester);
    });
  }
  testWidgets('hidden radar rejects location and overlay together', (
    tester,
  ) async {
    await _launchMapRouter(
      tester,
      AppRoutes.homePath,
      localRadar: true,
      hideRadar: true,
      defaultLayer: DefaultMapLayer.satellite,
    );
    await _openLink(tester, local);
    expect(
      _MapPlatform.cameraTargets,
      isNot(contains(equals([closeTo(24.17, 1e-9), closeTo(120.64, 1e-9)]))),
    );
    expect(_activeMapLayer(tester).id, 'satellite');
    await _closeApp(tester);
  });

  testWidgets('satellite widget link selects B13 on the first style load', (
    tester,
  ) async {
    final app = await _launchMapRouter(
      tester,
      AppRoutes.homePath,
      earlyPlatformLink: satelliteLink,
    );
    expect(appRouter.state.uri.toString(), AppRoutes.mapPath);
    expect(find.byType(MapPage), findsOneWidget);
    final layer = _activeMapLayer(tester) as SatelliteMapLayer;
    expect(layer.channel, SatelliteChannel.irClean);
    expect(app.satellite.frameLoads, 1);
    expect(app.radar.frameLoads, 0);
    expect(app.deps.defaultMapLayer.layer, DefaultMapLayer.radar);
    await _closeApp(tester);
  });

  testWidgets('cold satellite link resumes after release highlights', (
    tester,
  ) async {
    final app = await _launchMapRouter(
      tester,
      AppRoutes.homePath,
      earlyPlatformLink: satelliteLink,
      highlightsSeen: false,
    );
    expect(find.byType(ReleaseHighlightsPage), findsOneWidget);
    expect(app.satellite.frameLoads, 0);

    await app.deps.releaseHighlights.markSeen();
    appRouter.goNamed(AppRoutes.home);
    await _settle(tester);

    expect(find.byType(MapPage), findsOneWidget);
    expect(_activeMapLayer(tester).id, DefaultMapLayer.satellite.id);
    expect(app.satellite.frameLoads, 1);
    expect(app.deps.defaultMapLayer.layer, DefaultMapLayer.radar);
    await _closeApp(tester);
  });

  testWidgets('cold satellite link waits for first-launch onboarding', (
    tester,
  ) async {
    final app = await _launchMapRouter(
      tester,
      AppRoutes.homePath,
      earlyPlatformLink: satelliteLink,
      onboardingComplete: false,
    );
    expect(find.byType(OnboardingPage), findsOneWidget);
    expect(app.satellite.frameLoads, 0);

    await app.deps.onboarding.complete();
    appRouter.goNamed(AppRoutes.home);
    await _settle(tester);

    expect(find.byType(MapPage), findsOneWidget);
    expect(
      (_activeMapLayer(tester) as SatelliteMapLayer).channel,
      SatelliteChannel.irClean,
    );
    expect(app.satellite.frameLoads, 1);
    expect(app.deps.defaultMapLayer.layer, DefaultMapLayer.radar);
    appRouter.goNamed(AppRoutes.home);
    await _settle(tester);
    expect(find.byType(HomePage).hitTestable(), findsOneWidget);
    await _closeApp(tester);
  });

  testWidgets('the latest eligible widget tap wins during onboarding', (
    tester,
  ) async {
    final app = await _launchMapRouter(
      tester,
      AppRoutes.homePath,
      onboardingComplete: false,
    );
    const locationLink = 'dpip:///home?widgetLocation=current-location';
    await _openLink(tester, satelliteLink);
    await _openLink(tester, locationLink);
    await _openLink(tester, satelliteLink);
    expect(find.byType(OnboardingPage), findsOneWidget);

    await app.deps.onboarding.complete();
    onboardingRefresh.fire();
    await _settle(tester);
    expect(find.byType(MapPage), findsOneWidget);
    expect(app.satellite.frameLoads, 1);
    expect(app.deps.regionStore.selectedIndex, 0);
    appRouter.goNamed(AppRoutes.home);
    await _settle(tester);
    expect(app.deps.regionStore.selectedIndex, 0);
    await _closeApp(tester);
  });

  testWidgets('a location widget can replace a deferred satellite link', (
    tester,
  ) async {
    final app = await _launchMapRouter(
      tester,
      satelliteLink,
      onboardingComplete: false,
    );
    await _openLink(tester, 'dpip:///home?widgetLocation=current-location');
    await app.deps.onboarding.complete();
    appRouter.goNamed(AppRoutes.home);
    await _settle(tester);

    expect(find.byType(HomePage).hitTestable(), findsOneWidget);
    expect(app.deps.regionStore.selectedIndex, 1);
    expect(app.satellite.frameLoads, 0);
    await _closeApp(tester);
  });

  testWidgets('satellite widget links reuse the warm map and can be repeated', (
    tester,
  ) async {
    final app = await _launchMapRouter(tester, AppRoutes.homePath);
    expect(find.byType(HomePage), findsOneWidget);
    await _openLink(tester, satelliteLink);
    final map = tester.state(find.byType(MapPage));
    final mapView = find.descendant(
      of: find.byType(MapPage),
      matching: find.byType(MapLibreMap),
    );
    final nativeMap = tester.state(mapView);
    final satellite = _activeMapLayer(tester) as SatelliteMapLayer;
    expect(satellite.channel, SatelliteChannel.irClean);
    expect(app.satellite.frameLoads, 1);

    await _openLink(tester, satelliteLink);
    expect(tester.state(find.byType(MapPage)), same(map));
    expect(tester.state(mapView), same(nativeMap));
    expect(_activeMapLayer(tester), same(satellite));
    expect(app.satellite.frameLoads, 1);

    final switcher = tester.widget<MapLayerSwitcher>(
      find.byType(MapLayerSwitcher),
    );
    final otherChannel = switcher.layers
        .whereType<SatelliteMapLayer>()
        .firstWhere((layer) => layer.channel == SatelliteChannel.visibleRed);
    switcher.onSelected(otherChannel);
    await _settle(tester);
    expect(_activeMapLayer(tester), same(otherChannel));

    await _openLink(tester, satelliteLink);
    expect(tester.state(find.byType(MapPage)), same(map));
    expect(tester.state(mapView), same(nativeMap));
    expect(_activeMapLayer(tester), same(satellite));
    expect(app.satellite.frameLoads, 2);

    // Returning via the bottom bar still uses the user's chosen default.
    await tester.tap(_navTab('Home'));
    await _settle(tester);
    await _openLink(tester, satelliteLink);
    expect(tester.state(find.byType(MapPage)), same(map));
    expect(_activeMapLayer(tester), same(satellite));
    await tester.tap(_navTab('Radar'));
    await _settle(tester);
    expect(_activeMapLayer(tester).id, 'radar');
    await _closeApp(tester);
  });

  testWidgets('plain and invalid map links keep the normal map selection', (
    tester,
  ) async {
    final app = await _launchMapRouter(tester, AppRoutes.mapPath);
    final map = tester.state(find.byType(MapPage));
    expect(_activeMapLayer(tester).id, 'radar');
    await _openLink(tester, 'dpip:///map');
    expect(_activeMapLayer(tester).id, 'radar');
    for (final query in [
      'layer',
      'layer=',
      'layer=radar&layer=radar',
      'layer=Radar',
      'layer=Satellite',
      'layer=satellite-3',
      'layer=satellite%',
      'layer=satellite&layer=satellite',
      'layer=satellite&layer=radar',
    ]) {
      await _openLink(tester, 'dpip:///map?$query');
      expect(tester.state(find.byType(MapPage)), same(map));
      expect(_activeMapLayer(tester).id, 'radar', reason: query);
      expect(appRouter.state.uri.toString(), AppRoutes.mapPath, reason: query);
    }
    expect(app.satellite.frameLoads, 0);

    await _openLink(tester, 'dpip:///map?layer=%FF');
    expect(find.byType(HomePage), findsOneWidget);

    await _openLink(tester, satelliteLink);
    final satellite = _activeMapLayer(tester);
    await _openLink(tester, 'dpip:///map');
    expect(_activeMapLayer(tester), same(satellite));
    await _openLink(tester, 'dpip:///map?layer=other&source=widget#view');
    expect(appRouter.state.uri.toString(), '/map?source=widget#view');
    expect(_activeMapLayer(tester), same(satellite));
    await _closeApp(tester);
  });

  for (final onboardingComplete in [true, false]) {
    testWidgets(
      'cold radar link survives routing with onboarding=$onboardingComplete',
      (tester) async {
        final app = await _launchMapRouter(
          tester,
          AppRoutes.homePath,
          earlyPlatformLink: radarLink,
          onboardingComplete: onboardingComplete,
          defaultLayer: DefaultMapLayer.satellite,
        );
        if (!onboardingComplete) {
          expect(find.byType(OnboardingPage), findsOneWidget);
          expect(app.radar.frameLoads, 0);
          await app.deps.onboarding.complete();
          onboardingRefresh.fire();
          await _settle(tester);
        }
        expect(appRouter.state.uri.toString(), AppRoutes.mapPath);
        expect(_activeMapLayer(tester).id, 'radar');
        expect(app.radar.frameLoads, 1);
        expect(app.satellite.frameLoads, 0);
        expect(app.deps.defaultMapLayer.layer, DefaultMapLayer.satellite);
        await _closeApp(tester);
      },
    );
  }

  testWidgets('the latest imagery tap wins during release highlights', (
    tester,
  ) async {
    final app = await _launchMapRouter(
      tester,
      AppRoutes.homePath,
      earlyPlatformLink: satelliteLink,
      defaultLayer: DefaultMapLayer.satellite,
      highlightsSeen: false,
    );
    expect(find.byType(ReleaseHighlightsPage), findsOneWidget);
    await _openLink(tester, radarLink);
    expect(find.byType(ReleaseHighlightsPage), findsOneWidget);
    expect(app.radar.frameLoads, 0);
    expect(app.satellite.frameLoads, 0);

    await app.deps.releaseHighlights.markSeen();
    appRouter.goNamed(AppRoutes.home);
    await _settle(tester);

    expect(_activeMapLayer(tester).id, DefaultMapLayer.radar.id);
    expect(app.radar.frameLoads, 1);
    expect(app.satellite.frameLoads, 0);
    expect(app.deps.defaultMapLayer.layer, DefaultMapLayer.satellite);
    await _closeApp(tester);
  });

  testWidgets('radar taps select a single layer and reuse the warm map', (
    tester,
  ) async {
    final app = await _launchMapRouter(tester, satelliteLink);
    final map = tester.state(find.byType(MapPage));
    await _openLink(tester, radarLink);
    expect(_activeMapLayer(tester).id, 'radar');
    await _openLink(tester, 'dpip:///map?layer=radar&layer=satellite');
    expect(_activeMapLayer(tester).id, 'radar');
    await _openLink(tester, satelliteLink);
    expect(_activeMapLayer(tester).id, 'satellite');
    await _openLink(tester, 'dpip:///map?layer=radar&layer=radar');
    expect(_activeMapLayer(tester).id, 'satellite');
    await _openLink(tester, radarLink);
    expect(tester.state(find.byType(MapPage)), same(map));
    expect(_activeMapLayer(tester).id, 'radar');
    expect(app.radar.frameLoads, 2);
    await _closeApp(tester);
  });

  testWidgets('radar link respects the saved hidden-layer preference', (
    tester,
  ) async {
    final app = await _launchMapRouter(
      tester,
      radarLink,
      hideRadar: true,
      defaultLayer: DefaultMapLayer.satellite,
    );
    expect(_activeMapLayer(tester).id, 'satellite');
    expect(app.radar.frameLoads, 0);
    expect(app.deps.mapLayerVisibility.hiddenIds, {'radar'});
    expect(app.deps.defaultMapLayer.layer, DefaultMapLayer.satellite);
    await _closeApp(tester);
  });

  testWidgets(
    'onboarding keeps the last valid radar, satellite or location tap',
    (tester) async {
      final app = await _launchMapRouter(
        tester,
        satelliteLink,
        onboardingComplete: false,
        defaultLayer: DefaultMapLayer.satellite,
      );
      await _openLink(tester, 'dpip:///home?widgetLocation=current-location');
      await _openLink(tester, radarLink);
      await _openLink(tester, 'dpip:///map?layer=satellite&layer=radar');
      expect(find.byType(OnboardingPage), findsOneWidget);
      await app.deps.onboarding.complete();
      onboardingRefresh.fire();
      await _settle(tester);
      expect(_activeMapLayer(tester).id, 'radar');
      expect(app.deps.regionStore.selectedIndex, 0);
      await _closeApp(tester);
    },
  );

  testWidgets('satellite link respects the saved hidden-layer preference', (
    tester,
  ) async {
    final app = await _launchMapRouter(tester, satelliteLink, hideB13: true);
    expect(find.byType(MapPage), findsOneWidget);
    expect(_activeMapLayer(tester).id, 'radar');
    expect(app.satellite.frameLoads, 0);
    expect(app.deps.mapLayerVisibility.hiddenIds, {'satellite'});
    await _closeApp(tester);
  });

  for (final complete in [true, false]) {
    testWidgets('Widget cold, warm and repeated taps (onboarded=$complete)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final previous = MapLibrePlatform.createInstance;
      MapLibrePlatform.createInstance = () => _MapPlatform();
      addTearDown(() => MapLibrePlatform.createInstance = previous);
      final directory = TownDirectory.fromJson({
        for (final code in ['407', '242'])
          code: {
            'city': 'Test',
            'town': code,
            'lat': 24.0,
            'lng': 121.0,
            'cityLevel': '市',
            'townLevel': '區',
          },
      });
      final deps = _deps(complete: complete, directory: directory);
      final regions = deps.regionStore
        ..addSaved('407')
        ..addSaved('242');
      final weather = _WidgetWeather();
      appRouter.go('dpip:///home?widgetLocation=region%3A407');
      await tester.pumpWidget(_widgetRouterApp(deps, weather));
      await tester.pump();
      await tester.pump();
      if (!complete) {
        expect(find.byType(OnboardingPage), findsOneWidget);
        expect(regions.selectedIndex, 0);
        await deps.onboarding.complete();
        appRouter.goNamed('home');
        await tester.pump();
        await tester.pump();
      }
      expect(find.byType(HomePage).hitTestable(), findsOneWidget);
      expect(regions.selectedCode, '407');
      expect(weather.codes.last, '407');
      expect(appRouter.state.uri.toString(), '/home');

      Future<void> tap(String identifier) async {
        await appRouter.routeInformationProvider.didPushRouteInformation(
          RouteInformation(
            uri: Uri.parse('dpip:///home?widgetLocation=$identifier'),
          ),
        );
        await tester.pump();
        await tester.pump();
        await tester.pump();
      }

      appRouter.go('/events');
      await tester.pump();
      await tester.pump();
      await tap('region%3A242');
      expect(find.byType(HomePage).hitTestable(), findsOneWidget);
      expect(regions.selectedCode, '242');
      expect(weather.codes.last, '242');
      final beforeChangedCode = weather.codes.length;
      await tap('region%3A407');
      expect(regions.selectedCode, '407');
      expect(weather.codes.skip(beforeChangedCode), ['407']);
      final before = weather.codes.length;
      await tap('region%3A407');
      expect(weather.codes.skip(before), ['407']);
      expect(weather.codes.last, '407');

      // All three platform requests arrive before Home's post-frame consumer.
      // Only the last target may update selection and start a weather request.
      await tap('region%3A242');
      final beforeBurst = weather.codes.length;
      for (final identifier in [
        'region%3A407',
        'region%3A242',
        'region%3A407',
      ]) {
        await appRouter.routeInformationProvider.didPushRouteInformation(
          RouteInformation(
            uri: Uri.parse('dpip:///home?widgetLocation=$identifier'),
          ),
        );
      }
      expect(regions.selectedCode, '242');
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(regions.selectedCode, '407');
      expect(weather.codes.skip(beforeBurst), ['407']);

      // An ordinary notification navigation arriving before consumption must
      // neither erase the configured target nor cause a second consumption.
      await appRouter.routeInformationProvider.didPushRouteInformation(
        RouteInformation(
          uri: Uri.parse('dpip:///home?widgetLocation=region%3A242'),
        ),
      );
      routeNotificationTap(const NotificationTap(channelKey: 'unknown'));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(appRouter.state.uri.path, '/home');
      expect(regions.selectedCode, '242');
      final afterNotification = weather.codes.length;
      await tester.pump();
      expect(weather.codes.length, afterNotification);

      regions.setCurrentCode('242');
      final beforeSameCode = weather.codes.length;
      await tap('current-location');
      expect(regions.selectedIndex, 1);
      expect(regions.selectedCode, '242');
      expect(weather.codes.last, '242');
      expect(weather.codes.skip(beforeSameCode), ['242']);
      await tap('region%3A242');
      expect(regions.selectedIndex, 3);
      expect(weather.codes.skip(beforeSameCode), ['242', '242']);
      await tap('current-location');
      expect(regions.selectedIndex, 1);
      expect(weather.codes.skip(beforeSameCode), ['242', '242', '242']);
      regions.removeSaved('407');
      final beforeInvalid = weather.codes.length;
      await tap('region%3A407');
      expect(regions.selectedIndex, 1);
      expect(regions.savedCodes, ['242']);
      await tap('bad');
      expect(regions.selectedIndex, 1);
      expect(weather.codes.length, beforeInvalid);
      expect(tester.takeException(), isNull);
      appRouter.go('/nowhere');
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  }

  // The seismometer is behind an Experimental features switch. These drive
  // the real route table and shell, and count the platform sensor's listen and
  // cancel calls, because what the switch has to stop is the sensor.
  group('the seismometer follows its experimental switch', () {
    testWidgets('a link with the switch off lands on the Data tab', (
      tester,
    ) async {
      final app = await _launchSeismometer(tester, enabled: false);
      await _openLink(tester, 'dpip:///data/seismometer');
      expect(appRouter.state.uri.path, AppRoutes.dataPath);
      expect(find.byType(SeismometerPage, skipOffstage: false), findsNothing);
      expect(find.byType(DataPage).hitTestable(), findsOneWidget);
      expect(app.sensor.listens, 0);
      await _closeApp(tester);
    });

    // A switch restored from a backup onto a phone with no accelerometer is
    // on, and nothing there can turn it off: the option is not offered.
    testWidgets('a link with the switch on but no accelerometer is refused', (
      tester,
    ) async {
      final app = await _launchSeismometer(
        tester,
        enabled: true,
        accelerometer: false,
      );
      await _openLink(tester, 'dpip:///data/seismometer');
      expect(appRouter.state.uri.path, AppRoutes.dataPath);
      expect(find.byType(SeismometerPage, skipOffstage: false), findsNothing);
      expect(app.sensor.listens, 0);
      await _closeApp(tester);
    });

    testWidgets('a link with the switch on opens it', (tester) async {
      final app = await _launchSeismometer(tester, enabled: true);
      await _openLink(tester, 'dpip:///data/seismometer');
      expect(appRouter.state.uri.path, '/data/seismometer');
      expect(find.byType(SeismometerPage).hitTestable(), findsOneWidget);
      expect(app.sensor.running, isTrue);
      await _closeApp(tester);
    });

    testWidgets('turning the switch off closes the page on screen', (
      tester,
    ) async {
      final app = await _launchSeismometer(tester, enabled: true);
      await _openLink(tester, 'dpip:///data/seismometer');
      expect(find.byType(SeismometerPage), findsOneWidget);

      await app.deps.experimental.setSeismometerEnabled(false);
      await _settle(tester);
      expect(appRouter.state.uri.path, AppRoutes.dataPath);
      expect(find.byType(SeismometerPage, skipOffstage: false), findsNothing);
      expect(find.byType(DataPage).hitTestable(), findsOneWidget);
      expect(app.sensor.running, isFalse);
      await _closeApp(tester);
    });

    // The report: open it from the Data tab, leave the tab, turn the switch
    // off on Experimental features, come back. The Data tab keeps its own
    // stack, so the page used to be waiting there, and the sensor started
    // again. (The app reaches Experimental features from More; Events stands
    // in for it here because the page under the pushed route does not matter
    // and More needs every settings provider in the app.)
    testWidgets('a page left open on the Data tab is gone on return', (
      tester,
    ) async {
      final app = await _launchSeismometer(tester, enabled: true);
      await tester.tap(_navTab('Data'));
      await _settle(tester);
      await tester.tap(find.text('Seismometer'));
      await _settle(tester);
      expect(find.byType(SeismometerPage).hitTestable(), findsOneWidget);
      expect(app.sensor.running, isTrue);

      await tester.tap(_navTab('Events'));
      await _settle(tester);
      expect(app.sensor.running, isFalse, reason: 'off screen, so stopped');
      final listens = app.sensor.listens;

      unawaited(appRouter.pushNamed<void>(AppRoutes.experimental));
      await _settle(tester);
      await tester.tap(find.widgetWithText(SwitchListTile, 'Seismometer'));
      await _settle(tester);
      expect(app.deps.experimental.seismometerEnabled, isFalse);
      appRouter.pop();
      await _settle(tester);

      await tester.tap(_navTab('Data'));
      await _settle(tester);
      expect(appRouter.state.uri.path, AppRoutes.dataPath);
      expect(find.byType(SeismometerPage, skipOffstage: false), findsNothing);
      expect(find.byType(DataPage).hitTestable(), findsOneWidget);
      expect(
        app.sensor.listens,
        listens,
        reason: 'the sensor must not start again on the way out',
      );
      expect(app.sensor.running, isFalse);
      await _closeApp(tester);
    });
  });
}

/// The seismometer tests' app: onboarded, the switch set to [enabled], on the
/// Home tab, with the platform accelerometer replaced by a counter that
/// reports itself present when [accelerometer] is true.
Future<({SharedDeps deps, _Accelerometer sensor})> _launchSeismometer(
  WidgetTester tester, {
  required bool enabled,
  bool accelerometer = true,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final previous = MapLibrePlatform.createInstance;
  MapLibrePlatform.createInstance = () => _MapPlatform();
  addTearDown(() => MapLibrePlatform.createInstance = previous);
  final sensor = _Accelerometer(tester, present: accelerometer);
  final deps = _deps(complete: true);
  await deps.experimental.setSeismometerEnabled(enabled);
  // What bootstrap does for the app's own settings.
  routeGateRefresh.watch(deps.experimental);
  appRouter.go(AppRoutes.homePath);
  await tester.pumpWidget(_widgetRouterApp(deps, _WidgetWeather()));
  await _settle(tester);
  return (deps: deps, sensor: sensor);
}

Future<({SharedDeps deps, _Radar radar, _Satellite satellite})>
_launchMapRouter(
  WidgetTester tester,
  String initialLocation, {
  String? earlyPlatformLink,
  bool localRadar = false,
  bool hideB13 = false,
  bool hideRadar = false,
  DefaultMapLayer defaultLayer = DefaultMapLayer.radar,
  bool onboardingComplete = true,
  bool highlightsSeen = true,
}) async {
  tester.view.physicalSize = const Size(800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final previous = MapLibrePlatform.createInstance;
  MapLibrePlatform.createInstance = _MapPlatform.new;
  addTearDown(() => MapLibrePlatform.createInstance = previous);
  final deps = _deps(
    complete: onboardingComplete,
    highlightsSeen: highlightsSeen,
    directory: localRadar
        ? TownDirectory.fromJson({
            '407': {
              'city': 'Taichung',
              'town': 'Xitun',
              'lat': 24.17,
              'lng': 120.64,
              'cityLevel': '市',
              'townLevel': '區',
            },
          })
        : null,
  );
  _MapPlatform.cameraTargets.clear();
  if (localRadar) {
    deps.regionStore.addSaved('407');
    await deps.defaultMapLayer.setRecentersOnTaiwan(true);
  }
  addTearDown(deps.realtimeService.dispose);
  deps.defaultMapLayer.setLayer(defaultLayer);
  if (hideB13) {
    await deps.mapLayerVisibility.setHidden('satellite', hidden: true);
  }
  if (hideRadar) {
    await deps.mapLayerVisibility.setHidden('radar', hidden: true);
  }
  final radar = _Radar();
  final satellite = _Satellite();
  final otherChannels = _Satellite();
  appRouter.go(initialLocation);
  if (earlyPlatformLink != null) {
    const channel = MethodChannel('com.exptech.dpip/satellite_widget_launch');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'take');
      return earlyPlatformLink;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await routeInitialImageryWidgetLink();
  }
  await tester.pumpWidget(
    _widgetRouterApp(
      deps,
      _WidgetWeather(),
      mapRadar: radar,
      satelliteChannels: {
        for (final channel in SatelliteChannel.values)
          channel: channel == SatelliteChannel.irClean
              ? satellite
              : otherChannels,
      },
    ),
  );
  await _settle(tester);
  return (deps: deps, radar: radar, satellite: satellite);
}

MapLayer _activeMapLayer(WidgetTester tester) =>
    tester.widget<MapLayerSwitcher>(find.byType(MapLayerSwitcher)).active;

/// [link] as the platform delivers a deep link.
Future<void> _openLink(WidgetTester tester, String link) async {
  await appRouter.routeInformationProvider.didPushRouteInformation(
    RouteInformation(uri: Uri.parse(link)),
  );
  await _settle(tester);
}

/// Long enough for a page transition and the shell's post-frame tab update.
/// Not `pumpAndSettle`: a calibrating seismometer shows an indeterminate
/// progress bar, which never settles.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _closeApp(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  appRouter.go('/nowhere');
  await tester.pump();
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

/// The bottom navigation destination labelled [label].
Finder _navTab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

/// Counts the accelerometer channel's `listen` and `cancel` calls — what the
/// seismometer actually costs the phone — and answers the presence probe
/// `DeviceSensors` makes at launch with [present].
final class _Accelerometer {
  _Accelerometer(WidgetTester tester, {required bool present}) {
    const channel = MethodChannel('com.exptech.dpip/accelerometer');
    const presence = MethodChannel('com.exptech.dpip/accelerometer_presence');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'listen':
          listens++;
        case 'cancel':
          cancels++;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(
      presence,
      (call) async => call.method == 'isPresent' ? present : null,
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      messenger.setMockMethodCallHandler(presence, null);
    });
  }

  int listens = 0;
  int cancels = 0;

  bool get running => listens > cancels;
}

Widget _widgetRouterApp(
  SharedDeps deps,
  _WidgetWeather weather, {
  _Radar? mapRadar,
  Map<SatelliteChannel, SatelliteRepository>? satelliteChannels,
}) => MultiProvider(
  providers: [
    ...coreProviders(deps),
    Provider<ReleaseHighlightRepository>.value(
      value: const ReleaseHighlightRepositoryImpl(),
    ),
    ...changelogProviders(deps),
    Provider<ChangelogRepository>.value(value: _Notes()),
    ...eventsProviders(deps),
    Provider<EventRepository>.value(value: _Events()),
    ...weatherProviders(deps),
    Provider<RadarRepository>.value(value: mapRadar ?? _Radar()),
    if (satelliteChannels != null) ...[
      ...earthquakeProviders(deps),
      ...disasterMapProviders(deps),
      ...typhoonProviders(deps),
      ...tsunamiProviders(deps),
      Provider<Map<SatelliteChannel, SatelliteRepository>>.value(
        value: satelliteChannels,
      ),
    ],
    ...homeProviders(),
    ...mapProviders(),
    ChangeNotifierProvider<HomeWeatherController>(
      create: (_) => HomeWeatherController(
        weather,
        _WidgetRain(),
        deps.regionStore,
        deps.townDirectory,
      ),
    ),
    _eew(),
    Provider<Future<SeismicTravelTimeTable>>.value(
      value: Future.value(const SeismicTravelTimeTable({})),
    ),
  ],
  child: MaterialApp.router(
    locale: const Locale('en'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    routerConfig: appRouter,
  ),
);

class _WidgetWeather implements MeteorWeatherRepository {
  final codes = <String>[];
  @override
  Future<Result<WeatherRealtime?>> realtime(
    double latitude,
    double longitude,
  ) async => const Ok(null);
  @override
  Future<Result<WeatherForecast>> forecast(String code) async {
    codes.add(code);
    return Ok(WeatherForecast(updateTime: 0, forecast: const []));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _WidgetRain implements RainHourTrendRepository {
  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async =>
      Ok(RainHourTrend(startSecond: 0, mm: List.filled(60, 0)));
}

void _walk(
  List<RouteBase> routes,
  BuildContext context,
  List<Widget> built, {
  GoRouterState? state,
}) {
  for (final route in routes) {
    switch (route) {
      case GoRoute():
        final routeState = state ?? _state(route.path);
        expect(route.builder, isNull, reason: route.name);
        final page = route.pageBuilder!(context, routeState);
        expect(page, isA<MaterialPage<void>>(), reason: route.name);
        expect(page.key, routeState.pageKey, reason: route.name);
        built.add((page as MaterialPage<void>).child);
        _walk(route.routes, context, built, state: state);
      case StatefulShellRoute():
        for (final branch in route.branches) {
          _walk(branch.routes, context, built, state: state);
        }
      default:
        break;
    }
  }
}

GoRouterState _state(
  String path, {
  String uri = '/x/42?t=1700000000&tab=temp&replace=6300100&returnToMore=1',
  String? id = '42',
  String? city = 'Taipei',
}) => GoRouterState(
  appRouter.configuration,
  uri: Uri.parse(uri),
  matchedLocation: '/x/42',
  name: path,
  path: path,
  fullPath: path,
  pathParameters: {'id': ?id, 'city': ?city},
  pageKey: ValueKey<String>(path),
);

/// The parameterised routes' redirects read only the state; none touches its
/// context.
class _NoContext extends Fake implements BuildContext {}

ChangeNotifierProvider<RealtimeNotifier<List<Eew>>> _eew() =>
    ChangeNotifierProvider<RealtimeNotifier<List<Eew>>>(
      create: (_) => RealtimeNotifier<List<Eew>>(
        RealtimeChannel<List<Eew>>(
          source: _NoEew(),
          clock: _Clock(),
          elapsed: _Elapsed(),
          ticker: _Ticker(),
          config: RealtimeConfig.eew,
          label: 'router-eew',
        ),
      ),
    );

SharedDeps _deps({
  required bool complete,
  bool highlightsSeen = true,
  TownDirectory? directory,
}) {
  final settings = SettingsStore.inMemory();
  if (complete) {
    settings.setBool(SettingKeys.onboardingComplete, true);
  }
  if (highlightsSeen) {
    settings.setString(
      SettingKeys.seenReleaseHighlights,
      ReleaseHighlightsStore.currentVersion,
    );
  }
  final regions = RegionSelection(settings);
  final mesh = FakeMeshService();
  final townDirectory = directory ?? const TownDirectory({});
  final regionStore = RegionStore(settings)..select(0);
  final location = LocationService(
    townDirectory,
    isAvailable: () async => false,
    fix: () async => null,
    lastKnown: () async => null,
    status: () async => LocationStatus.denied,
  );
  final clock = ServerClock(_Clock(), _Elapsed(), _Time());
  return SharedDeps(
    settings: settings,
    database: const AppDatabase(durable: null, cache: null),
    tleStore: const TleStore(null),
    apiClient: ApiClient(Dio(), regions),
    regions: regions,
    experimental: ExperimentalSettings(settings),
    serverClock: clock,
    realtimeService: RealtimeService(clock, ticker: _Ticker()),
    notificationService: NotificationService(settings),
    townDirectory: townDirectory,
    townBoundaries: Future<TownBoundaries>.value(_boundaries()),
    regionStore: regionStore,
    widgetLocationCatalogCoordinator: WidgetLocationCatalogCoordinator(
      regionStore,
      townDirectory,
      IosWidgetSnapshotWriter(isSupportedPlatform: false),
    ),
    locationService: location,
    locationMode: LocationMode(settings, townDirectory),
    deviceLocationReporter: DeviceLocationReporter(
      positions: () => const Stream.empty(),
      onMoved: (_) async => false,
      settings: settings,
      now: () => DateTime.utc(2026, 1, 15),
    ),
    notifyLane: NotifyRequestLane(),
    backgroundLocation: BackgroundLocationService(
      platform: 0,
      version: '1',
      channel: const MethodChannel('test/router_bg'),
    ),
    locationMonitor: LocationMonitor(
      location: location,
      reporter: DeviceLocationReporter(
        positions: () => const Stream.empty(),
        onMoved: (_) async => false,
        settings: settings,
        now: () => DateTime.utc(2026, 1, 15),
      ),
      regions: RegionStore(settings),
    ),
    permissionHealth: PermissionHealth(
      location: location,
      notifications: NotificationService(settings),
    ),
    onboarding: OnboardingStore(settings),
    releaseHighlights: ReleaseHighlightsStore(settings),
    locale: LocaleController(settings),
    theme: ThemeController(settings),
    colorVision: ColorVisionController(settings),
    display: DisplaySettings(settings),
    defaultMapLayer: DefaultMapLayerController(settings),
    mapLayerOrder: MapLayerOrderController(settings),
    mapLayerVisibility: MapLayerVisibilityController(settings),
    mapReferenceOutline: MapReferenceOutlineController(settings),
    meshtastic: mesh,
    meshLink: MeshLink(mesh, settings),
    meshAlerts: MeshAlerts(
      mesh,
      settings,
      post: (_) async {},
      now: () => DateTime.utc(2026, 1, 15),
    ),
    meshNodes: MeshNodeStore(
      mesh,
      settings,
      now: () => DateTime.utc(2026, 1, 15),
    ),
    meshUnread: MeshUnread(null),
    meshGateway: DpipMeshGatewayImpl(mesh, () => null),
    endpointHealth: EndpointHealthMonitor(),
    statusPage: StatusPageMonitor(fetch: () async => null),
  );
}

TownBoundaries _boundaries() => TownBoundaries.fromDecoded(<String, dynamic>{
  '6300100': <String, dynamic>{
    'b': <num>[121.50, 25.02, 121.55, 25.06],
    'p': <dynamic>[
      <dynamic>[
        <num>[
          121.50, 25.02, 121.55, 25.02, 121.55, 25.06, 121.50, 25.06, //
          121.50, 25.02,
        ],
      ],
    ],
  },
});

class _Clock implements Clock {
  @override
  DateTime now() => DateTime.utc(2026, 1, 15);
}

class _Elapsed implements Elapsed {
  @override
  Duration get elapsed => Duration.zero;
}

class _Time implements ServerTimeSource {
  @override
  Future<Result<int>> serverTimeMs() async => const Ok(1768435200000);
}

class _Ticker implements Ticker {
  @override
  TickerHandle start(Duration interval, void Function() onTick) => _Handle();
}

class _Handle implements TickerHandle {
  @override
  void cancel() {}
}

class _NoEew extends RealtimeSource<List<Eew>> {
  @override
  Future<Result<List<Eew>>> fetch() async => const Ok([]);

  @override
  DateTime? timestampOf(List<Eew> value) => null;

  @override
  bool sameData(List<Eew>? a, List<Eew>? b) => true;
}

class _Events implements EventRepository {
  @override
  Future<Result<List<EventCard>>> events({String? regionCode}) async =>
      const Ok([]);

  @override
  Future<Result<List<EventCard>>> activeEvents({String? regionCode}) async =>
      const Ok([]);

  @override
  Future<Result<EventCardDetail>> detail({
    required int id,
    String? regionCode,
  }) async => const Err(NetworkFailure('offline'));
}

class _Notes implements ChangelogRepository {
  @override
  Future<Result<List<ReleaseNote>>> releases({int page = 1}) async =>
      const Ok([]);

  @override
  Future<Result<Uint8List>> avatarBytes(String login) async =>
      const Err(UnexpectedFailure('no avatar'));
}

class _Radar implements RadarRepository {
  int frameLoads = 0;

  @override
  Future<Result<List<String>>> frames() async {
    frameLoads++;
    return const Ok([]);
  }

  @override
  int get sourceMaxZoom => 8;

  @override
  int get sourceMinZoom => 3;

  @override
  String tileUrl(String frame) => 'https://example.test/$frame/{z}/{x}/{y}.png';

  @override
  Future<void> warmFrameTiles({
    required List<String> frames,
    required double south,
    required double west,
    required double north,
    required double east,
    required double zoom,
    bool fill = false,
    bool immediate = false,
    bool refreshResident = false,
  }) async {}

  @override
  Future<FrameTileReadiness> frameTileReadiness({
    required String frame,
    required double south,
    required double west,
    required double north,
    required double east,
    required double zoom,
    bool warm = false,
  }) async => (ready: true, resident: 0, required: 0);

  @override
  void cancelTileWarm() {}

  @override
  Future<void> abandonFrames(List<String> frames) async {}

  @override
  Future<void> releaseTiles() async {}
}

class _Satellite extends _Radar implements SatelliteRepository {
  @override
  void setStyle(String? style) {}
}

class _MapPlatform extends MapLibrePlatform {
  final layers = <String>{};
  final sources = <String>{};
  bool _created = false;

  @override
  Future<void> initPlatform(int id) async {
    onMapStyleLoadedPlatform.call(null);
  }

  @override
  Widget buildView(
    Map<String, dynamic> creationParams,
    OnPlatformViewCreatedCallback onPlatformViewCreated,
    Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers,
  ) {
    if (!_created) {
      _created = true;
      onPlatformViewCreated(1);
    }
    return const SizedBox.shrink();
  }

  @override
  Future<void> setRenderPaused(bool paused) async {}

  @override
  Future<CameraPosition?> updateMapOptions(
    Map<String, dynamic> optionsUpdate,
  ) async => null;

  @override
  Future<bool?> moveCamera(CameraUpdate cameraUpdate) async {
    final json = cameraUpdate.toJson() as List;
    if (json.first == 'newCameraPosition') {
      cameraTargets.add((json[1] as Map)['target']);
    }
    return true;
  }

  static final cameraTargets = <Object?>[];

  @override
  Future<List<dynamic>> getLayerIds() async => layers.toList();

  @override
  Future<void> addGeoJsonSource(
    String sourceId,
    Map<String, dynamic> geojson, {
    String? promoteId,
  }) async {
    sources.add(sourceId);
  }

  @override
  Future<void> setGeoJsonSource(
    String sourceId,
    Map<String, dynamic> geojson,
  ) async {}

  @override
  Future<void> addLineLayer(
    String sourceId,
    String layerId,
    Map<String, dynamic> properties, {
    String? belowLayerId,
    String? sourceLayer,
    double? minzoom,
    double? maxzoom,
    dynamic filter,
    required bool enableInteraction,
  }) async {
    layers.add(layerId);
  }

  @override
  Future<void> addFillLayer(
    String sourceId,
    String layerId,
    Map<String, dynamic> properties, {
    String? belowLayerId,
    String? sourceLayer,
    double? minzoom,
    double? maxzoom,
    dynamic filter,
    required bool enableInteraction,
  }) async {
    layers.add(layerId);
  }

  @override
  Future<void> addCircleLayer(
    String sourceId,
    String layerId,
    Map<String, dynamic> properties, {
    String? belowLayerId,
    String? sourceLayer,
    double? minzoom,
    double? maxzoom,
    dynamic filter,
    required bool enableInteraction,
  }) async {
    layers.add(layerId);
  }

  @override
  Future<void> addSymbolLayer(
    String sourceId,
    String layerId,
    Map<String, dynamic> properties, {
    String? belowLayerId,
    String? sourceLayer,
    double? minzoom,
    double? maxzoom,
    dynamic filter,
    required bool enableInteraction,
  }) async {
    layers.add(layerId);
  }

  @override
  Future<void> addRasterLayer(
    String sourceId,
    String layerId,
    Map<String, dynamic> properties, {
    String? belowLayerId,
    String? sourceLayer,
    double? minzoom,
    double? maxzoom,
  }) async {
    layers.add(layerId);
  }

  @override
  Future<void> addSource(String sourceId, SourceProperties properties) async {
    sources.add(sourceId);
  }

  @override
  Future<void> removeLayer(String layerId) async {
    if (!layers.remove(layerId)) throw StateError('missing layer $layerId');
  }

  @override
  Future<void> removeSource(String sourceId) async {
    if (!sources.remove(sourceId)) {
      throw StateError('missing source $sourceId');
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.isAccessor) return null;
    return Future<void>.value();
  }
}
