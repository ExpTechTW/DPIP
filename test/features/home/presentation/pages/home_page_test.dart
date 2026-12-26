/// Home is a sheet over a map. The tests drive the sheet, the forced sky, and
/// the two taps (map and the gold support bar) without waiting on a ticker
/// that never settles.
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/location_status.dart';
import 'package:dpip/core/geo/town/town_boundaries.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/network/region/region_selection.dart';
import 'package:dpip/core/realtime/clock.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/realtime_channel.dart';
import 'package:dpip/core/realtime/realtime_config.dart';
import 'package:dpip/core/realtime/realtime_notifier.dart';
import 'package:dpip/core/realtime/realtime_source.dart';
import 'package:dpip/core/realtime/ticker.dart';
import 'package:dpip/core/settings/experimental_settings.dart';
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/settings/sky_time_mode.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/home/presentation/home_active_events_controller.dart';
import 'package:dpip/features/home/presentation/home_chrome.dart';
import 'package:dpip/features/home/presentation/home_reset_signal.dart';
import 'package:dpip/features/home/presentation/home_sheet_extent.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/pages/home_page.dart';
import 'package:dpip/features/home/presentation/widgets/home_active_events_section.dart';
import 'package:dpip/features/home/presentation/widgets/home_map_backdrop.dart';
import 'package:dpip/features/home/presentation/widgets/home_sheet.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_lut_cache.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/imagery/radar_repository.dart';
import 'package:dpip/features/weather/domain/observation/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/camera/map_camera_handoff.dart';
import 'package:dpip/shared/map/camera/map_station_handoff.dart';
import 'package:dpip/shared/map/layers/raster_frame_source.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:dpip/shared/navigation/widget_location_link.dart';
import 'package:dpip/shared/widgets/region/region_swipe_area.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../../events/presentation/event_card_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'returning to Home and resuming fetch without blanking a warning',
    (tester) async {
      final home = _WidgetHomeHarness(tester);
      home.store.select(1);
      final tab = VisibleTab(HomePage.tabIndex);
      addTearDown(tab.dispose);
      final warning = eventCard(send: DateTime.utc(2026), expiresOpen: true);
      final requests = <Completer<Result<List<EventCard>>>>[];
      final events = _Events()
        ..onActive = () {
          final request = Completer<Result<List<EventCard>>>();
          requests.add(request);
          return request.future;
        };
      home.providers.addAll([
        ChangeNotifierProvider(
          create: (_) => HomeActiveEventsController(events, home.store),
        ),
        Provider<HomeEventRowBuilder>.value(
          value: (
            _,
            card, {
            required regionCode,
            required foreground,
            required secondary,
          }) => Text(card.title),
        ),
      ]);
      await tester.pumpWidget(
        VisibleTabScope(visibleTab: tab, child: home.app(null)),
      );
      requests.single.complete(Ok([warning]));
      await _flush(tester);
      expect(find.text(warning.title), findsOneWidget);
      tab.value = 1;
      await tester.pump();
      expect(requests, hasLength(1));
      tab.value = HomePage.tabIndex;
      expect(requests, hasLength(2));
      await tester.pump();
      expect(find.text(warning.title), findsOneWidget);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      expect(requests, hasLength(3));
      requests[1].complete(const Ok([]));
      await _flush(tester);
      expect(find.text(warning.title), findsOneWidget);
      requests.last.complete(const Err(NetworkFailure('offline')));
      await _flush(tester);
      expect(find.text(warning.title), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  group('Widget location requests', () {
    for (final valid in [true, false]) {
      testWidgets(
        'resume consumes the queued Widget destination before refreshing (valid=$valid)',
        (tester) async {
          final home = _WidgetHomeHarness(
            tester,
            onRealtimeLoaded: (_, _) async {},
          );
          home.store.select(1);
          final requests = WidgetLocationRequests();
          addTearDown(requests.dispose);
          await tester.pumpWidget(home.app(requests));
          await _flush(tester);
          home.expectRequests(['407']);
          for (final state in [
            AppLifecycleState.inactive,
            AppLifecycleState.hidden,
            AppLifecycleState.paused,
          ]) {
            tester.binding.handleAppLifecycleStateChanged(state);
          }
          requests.request(_link(valid ? 'region:242' : 'region:888'));
          for (final state in [
            AppLifecycleState.hidden,
            AppLifecycleState.inactive,
            AppLifecycleState.resumed,
          ]) {
            tester.binding.handleAppLifecycleStateChanged(state);
          }
          await _flush(tester);
          home.expectRequests(['407', valid ? '242' : '407']);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
    testWidgets(
      'a cold current-location link shares the initial complete load',
      (tester) async {
        final home = _WidgetHomeHarness(
          tester,
          onRealtimeLoaded: (_, _) async {},
        );
        home.store.select(1);
        final requests = WidgetLocationRequests()
          ..request(_link('current-location'));
        addTearDown(requests.dispose);
        await tester.pumpWidget(home.app(requests));
        await _flush(tester);
        home.expectRequests(['407']);
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets('a Widget tap and Home appearance in one frame fetch once', (
      tester,
    ) async {
      final home = _WidgetHomeHarness(
        tester,
        onRealtimeLoaded: (_, _) async {},
      );
      final requests = WidgetLocationRequests();
      final visible = VisibleTab(1);
      addTearDown(requests.dispose);
      addTearDown(visible.dispose);
      await tester.pumpWidget(
        VisibleTabScope(visibleTab: visible, child: home.app(requests)),
      );
      await _flush(tester);
      requests.request(_link('region:407'));
      tester.binding.addPostFrameCallback((_) => visible.value = 0);
      tester.binding.scheduleFrame();
      await _flush(tester);
      home.expectRequests(['407']);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('changed codes and repeated taps each fetch exactly once', (
      tester,
    ) async {
      final home = _WidgetHomeHarness(tester);
      final requests = WidgetLocationRequests();
      addTearDown(requests.dispose);
      // A cold request is consumed after Home builds, never during build.
      requests.request(_link('region:407'));
      expect(home.store.selectedIndex, 0);
      await tester.pumpWidget(home.app(requests));
      await _flush(tester);
      home.expectRequests(['407']);

      requests.request(_link('region:242'));
      expect(home.store.selectedCode, '407');
      home.expectRequests(['407']);
      await _flush(tester);
      expect(home.store.selectedCode, '242');
      home.expectRequests(['407', '242']);

      for (var tap = 0; tap < 2; tap++) {
        requests.request(_link('region:242'));
        await _flush(tester);
        home.expectRequests(['407', '242', ...List.filled(tap + 1, '242')]);
      }
      expect(requests.takePending(), isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    for (final publishesWidget in [false, true]) {
      testWidgets(
        'same-code widget taps refresh once (publisher=$publishesWidget)',
        (tester) async {
          final home = _WidgetHomeHarness(
            tester,
            onRealtimeLoaded: publishesWidget ? (_, _) async {} : null,
          );
          final requests = WidgetLocationRequests();
          addTearDown(requests.dispose);
          await tester.pumpWidget(home.app(requests));
          for (final identifier in [
            'region:407',
            'current-location',
            'current-location',
            'region:407',
            'current-location',
          ]) {
            final before = home.weather.codes.length;
            requests.request(_link(identifier));
            await _flush(tester);
            expect(home.store.selectedCode, '407');
            expect(
              home.store.selected,
              identifier == 'current-location'
                  ? isA<CurrentArea>()
                  : isA<SavedArea>(),
            );
            home.expectRequests(List.filled(before + 1, '407'));
          }
          await tester.pumpWidget(const SizedBox());
        },
      );
    }

    testWidgets(
      'invalid and deleted targets leave selection and weather alone',
      (tester) async {
        final home = _WidgetHomeHarness(tester);
        final requests = WidgetLocationRequests();
        addTearDown(requests.dispose);
        await tester.pumpWidget(home.app(requests));
        requests.request(_link('region:242'));
        await _flush(tester);
        final deleted = _link('region:407');
        home.store.removeSaved('407');
        for (final link in [
          deleted,
          _link('region:999'), // Saved, but missing from the directory.
          _link('region:302'), // Not saved.
          WidgetLocationLink.parse(Uri.parse('/home?widgetLocation=bad')),
        ]) {
          requests.request(link);
          await _flush(tester);
          expect(home.store.selectedCode, '242');
          home.expectRequests(['242']);
          expect(requests.takePending(), isNull);
        }
        expect(home.store.savedCodes, ['242', '999']);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'updates detach old listeners and consume only the latest source',
      (tester) async {
        final home = _WidgetHomeHarness(tester);
        final first = WidgetLocationRequests();
        final second = WidgetLocationRequests();
        addTearDown(first.dispose);
        addTearDown(second.dispose);
        await tester.pumpWidget(home.app(first));
        final state = tester.state(find.byType(HomePage));
        // A callback from the old source is already queued when it is replaced.
        final oldLink = _link('region:407');
        first.request(oldLink);
        second.request(_link('region:242'));
        await tester.pumpWidget(home.app(second));
        await _flush(tester);
        expect(tester.state(find.byType(HomePage)), same(state));
        expect(first.takePending(), same(oldLink));
        home.expectRequests(['242']);

        // Updating with the same source must not subscribe a second time.
        await tester.pumpWidget(home.app(second));
        second.request(_link('region:242'));
        await _flush(tester);
        home.expectRequests(['242', '242']);

        await tester.pumpWidget(home.app(null));
        final detached = _link('region:407');
        second.request(detached);
        await _flush(tester);
        expect(second.takePending(), same(detached));
        home.expectRequests(['242', '242']);

        first.request(_link('region:407'));
        await tester.pumpWidget(home.app(first));
        await _flush(tester);
        home.expectRequests(['242', '242', '407']);
        await tester.pumpWidget(const SizedBox());
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('disposal drops a queued callback and removes the listener', (
      tester,
    ) async {
      final home = _WidgetHomeHarness(tester);
      final requests = WidgetLocationRequests();
      addTearDown(requests.dispose);
      await tester.pumpWidget(home.app(requests));
      final queued = _link('region:407');
      requests.request(queued);
      await tester.pumpWidget(home.app(null, showHome: false));
      expect(requests.takePending(), same(queued));
      home.expectRequests([]);

      final afterDispose = _link('region:242');
      requests.request(afterDispose);
      await tester.pump();
      expect(requests.takePending(), same(afterDispose));
      home.expectRequests([]);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });

  test('resolveBackdrop keeps a forced look off the live channels', () {
    const wind = WeatherWind();
    final rain = WeatherRealtimeData(
      weather: 'rain',
      weatherCode: 6,
      humidity: 80,
      wind: wind,
      gust: wind,
    );
    final snow = WeatherRealtimeData(
      weather: 'snow',
      weatherCode: 8,
      humidity: 40,
      wind: wind,
      gust: wind,
    );

    final absent = resolveBackdrop(WeatherMode.auto, null);
    expect(absent.mode, WeatherMode.auto);
    expect(absent.rain, isNull);
    expect(absent.snow, isNull);
    expect(absent.humidity, isNull);

    final liveRain = resolveBackdrop(WeatherMode.auto, rain);
    expect(liveRain.rain, 0.35);
    expect(liveRain.humidity, 80);
    expect(liveRain.snow, isNull);

    final liveSnow = resolveBackdrop(WeatherMode.auto, snow);
    expect(liveSnow.snow, 1);
    expect(liveSnow.rain, isNull);

    final forced = resolveBackdrop(WeatherMode.clear, rain);
    expect(forced.mode, WeatherMode.clear);
    expect(forced.rain, isNull);
    expect(forced.snow, isNull);
    expect(forced.humidity, isNull);
  });

  testWidgets('sheet, sky, and the map and support taps', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = FakeViewPadding.zero;
    tester.view.viewPadding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);

    final platform = _MapPlatform();
    final previous = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = () => platform;
    addTearDown(() => MapLibrePlatform.createInstance = previous);

    final settings = SettingsStore.inMemory();
    final store = RegionStore(settings);
    store.select(0);
    final experimental = ExperimentalSettings(settings);
    final extent = HomeSheetExtent();
    final reset = HomeResetSignal();
    final handoff = MapCameraHandoff();
    final tab = VisibleTab(0);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    final router = GoRouter(
      initialLocation: AppRoutes.homePath,
      routes: [
        GoRoute(
          path: AppRoutes.homePath,
          name: AppRoutes.home,
          builder: (_, _) => const HomePage(),
        ),
        GoRoute(
          path: AppRoutes.mapPath,
          name: AppRoutes.map,
          builder: (_, _) => const Text('map-route'),
        ),
        GoRoute(
          path: AppRoutes.sponsorPath,
          name: AppRoutes.sponsor,
          builder: (_, _) => const Text('sponsor-route'),
        ),
        GoRoute(
          path: AppRoutes.aiPath,
          name: AppRoutes.ai,
          builder: (_, _) => const Text('ai-route'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      VisibleTabScope(
        visibleTab: tab,
        child: MultiProvider(
          providers: _providers(
            store: store,
            experimental: experimental,
            extent: extent,
            reset: reset,
            handoff: handoff,
          ),
          child: MaterialApp.router(
            locale: const Locale('en'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      ),
    );
    await _flush(tester);
    expect(find.text(l10n.sponsorTitle), findsOneWidget);

    await tester.tap(find.text(l10n.sponsorTitle).hitTestable());
    await tester.pump();
    await tester.pump();
    expect(
      find.text('sponsor-route'),
      findsOneWidget,
      reason: 'location ${router.state.uri}',
    );
    router.go(AppRoutes.homePath);
    await _flush(tester);

    // The AI assistant's way in is the region bar's action, not a tab.
    await tester.tap(find.byTooltip(l10n.aiChatTitle).hitTestable());
    await tester.pump();
    await tester.pump();
    expect(
      find.text('ai-route'),
      findsOneWidget,
      reason: 'location ${router.state.uri}',
    );
    router.go(AppRoutes.homePath);
    await _flush(tester);

    extent.value = 0.96;
    experimental.weatherMode = WeatherMode.rain;
    experimental.skyTimeMode = SkyTimeMode.noon;
    await tester.pump();
    extent.value = HomeSheetExtent.rest;
    tab.value = 2;
    await tester.pump();
    tab.shellOnTop = false;
    await tester.pump();
    tab.value = 0;
    tab.shellOnTop = true;
    await tester.pump();
    reset.fire();
    await tester.pump();

    await tester.tapAt(const Offset(400, 220));
    await tester.pump();
    await tester.pump();
    expect(find.text('map-route'), findsOneWidget);
    final nationwide = handoff.takePending();
    expect(nationwide?.layerId, 'radar');
    router.go(AppRoutes.homePath);
    await _flush(tester);

    store.addSaved('6300100');
    store.select(2);
    handoff.homeBounds = LatLngBounds(
      southwest: const LatLng(25, 121.5),
      northeast: const LatLng(25.1, 121.6),
    );
    await tester.pump();
    await tester.tapAt(const Offset(400, 220));
    await tester.pump();
    expect(handoff.takePending()?.layerId, 'radar');
    router.go(AppRoutes.homePath);
    await _flush(tester);

    store.setCurrentCode('6300100');
    store.select(1);
    handoff.homeBounds = null;
    await tester.pump();
    await tester.tapAt(const Offset(400, 220));
    await tester.pump();
    expect(handoff.takePending(), isNotNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  // Fully open, the sheet is an opaque box over the whole map. The map is
  // then parked — out of the frame, renderer stopped — and the hard part is
  // the way back: it has to be in the frame again no later than the first row
  // of it the sheet uncovers.
  group('map under a fully open sheet', () {
    testWidgets(
      'the sheet at full extent is an opaque box over all of the map',
      (tester) async {
        // The premise everything below stands on, checked against the real sheet
        // rather than assumed: flung to the top it rests at an extent that
        // covers, it is exactly as large as the map, and the first thing it
        // paints is an opaque box of its own size.
        final home = _CoverHarness(tester);
        await home.mount();
        await home.flingToFull();
        expect(home.mapInFrame, isTrue, reason: 'landed, not yet settled');

        final sheet = tester.getRect(find.byType(HomeSheet));
        final map = tester.getRect(
          find.byType(HomeMapBackdrop, skipOffstage: false),
        );
        expect(sheet, map);

        final surface = find
            .descendant(
              of: find.byType(HomeSheet),
              matching: find.byType(ColoredBox),
            )
            .first;
        expect(tester.widget<ColoredBox>(surface).color.a, 1);
        expect(tester.getRect(surface), sheet);

        // And the real sheet, left alone there, parks the map; dragged back
        // down, it has it in the frame again.
        await tester.pump(HomeChrome.coverSettle);
        expect(home.mapInFrame, isFalse);
        expect(home.paused, [true]);

        await tester.drag(find.byType(HomeSheet), const Offset(0, 120));
        await tester.pump();
        expect(HomeChrome.sheetCovers(home.extent.value), isFalse);
        expect(home.mapInFrame, isTrue);
        expect(home.paused, [true, false]);

        await home.unmount();
      },
    );

    testWidgets('at rest and through the climb the map is in every frame', (
      tester,
    ) async {
      final home = _CoverHarness(tester);
      await home.mount();

      for (final extent in [HomeSheetExtent.rest, 0.5, 0.86, 0.95, 0.999]) {
        home.extent.value = extent;
        await tester.pump();
        expect(home.mapInFrame, isTrue, reason: 'extent $extent');
        // However long it stays there.
        await tester.pump(HomeChrome.coverSettle * 2);
        expect(home.mapInFrame, isTrue, reason: 'resting at $extent');
      }
      expect(home.paused, isEmpty);

      await home.unmount();
    });

    testWidgets('settled at full, the map leaves the frame and stops drawing', (
      tester,
    ) async {
      final home = _CoverHarness(tester);
      await home.mount();

      home.extent.value = HomeSheetExtent.max;
      await tester.pump();
      expect(home.mapInFrame, isTrue, reason: 'arriving is not settling');
      expect(home.paused, isEmpty);

      await tester.pump(
        HomeChrome.coverSettle - const Duration(milliseconds: 1),
      );
      expect(home.mapInFrame, isTrue, reason: 'a millisecond short');
      expect(home.paused, isEmpty);

      await tester.pump(const Duration(milliseconds: 1));
      expect(home.mapInFrame, isFalse);
      expect(home.paused, [true]);
      // Parked, not destroyed: off stage, with the view and its state intact.
      expect(find.byKey(_nativeMap), findsNothing);
      expect(find.byKey(_nativeMap, skipOffstage: false), findsOneWidget);
      expect(home.views, 1);

      await home.unmount();
    });

    testWidgets('the first movement away brings both back in the same frame', (
      tester,
    ) async {
      final home = _CoverHarness(tester);
      await home.mount();
      await home.park();
      final backdrop = tester.state(
        find.byType(HomeMapBackdrop, skipOffstage: false),
      );

      // Less than a logical pixel of an 800 px page: the smallest move a drag
      // can make is already the whole cue.
      const firstTick = 0.999;
      expect(HomeChrome.sheetCovers(firstTick), isFalse);
      home.extent.value = firstTick;
      // One frame — the frame the sheet is first laid out lower in.
      await tester.pump();

      expect(home.mapInFrame, isTrue);
      expect(home.paused, [true, false]);
      expect(home.views, 1, reason: 'restored, never remounted');
      expect(tester.state(find.byType(HomeMapBackdrop)), same(backdrop));

      await home.unmount();
    });

    testWidgets('a jump straight to rest restores it too', (tester) async {
      // Re-entering Home collapses the sheet with no gesture at all.
      final home = _CoverHarness(tester);
      await home.mount();
      // The real sheet has to be up there for the reset to have a jump to make.
      await home.flingToFull();
      await tester.pump(HomeChrome.coverSettle);
      expect(home.mapInFrame, isFalse);
      expect(home.paused, [true]);

      home.reset.fire();
      await tester.pump();

      expect(home.extent.value, HomeSheetExtent.rest);
      expect(home.mapInFrame, isTrue);
      expect(home.paused, [true, false]);

      await home.unmount();
    });

    testWidgets('a pass through full never parks the map', (tester) async {
      final home = _CoverHarness(tester);
      await home.mount();

      // Up to the top and off it again inside the dwell — a drag that
      // overshoots, a finger that lands on full and wobbles.
      home.extent.value = HomeSheetExtent.max;
      await tester.pump(
        HomeChrome.coverSettle - const Duration(milliseconds: 100),
      );
      home.extent.value = 0.97;
      await tester.pump();
      await tester.pump(HomeChrome.coverSettle * 3);
      expect(home.mapInFrame, isTrue);
      expect(home.paused, isEmpty, reason: 'the renderer was never touched');

      // Every arrival starts the dwell over: time spent at the top before the
      // dip does not count towards the next one.
      home.extent.value = HomeSheetExtent.max;
      await tester.pump(const Duration(milliseconds: 300));
      home.extent.value = 0.99;
      await tester.pump(const Duration(milliseconds: 50));
      home.extent.value = HomeSheetExtent.max;
      await tester.pump(const Duration(milliseconds: 300));
      expect(home.mapInFrame, isTrue, reason: '300 ms since it came back');
      expect(home.paused, isEmpty);

      await tester.pump(const Duration(milliseconds: 200));
      expect(home.mapInFrame, isFalse);
      expect(home.paused, [true]);

      await home.unmount();
    });

    testWidgets('a rebuild of the page does not take the map with it', (
      tester,
    ) async {
      // The backdrop used to be a `const` child, so the page's rebuilds — one
      // per weather slice, one per forced look — stopped at it. Taking a
      // parameter must not put the map's style string and platform-view widget
      // back into every one of them.
      final home = _CoverHarness(tester);
      await home.mount();
      final before = tester.widget(find.byType(HomeMapBackdrop));
      final page = tester.widget(find.byType(RegionSwipeArea));

      home.experimental.weatherMode = WeatherMode.rain;
      await tester.pump();

      expect(
        tester.widget(find.byType(RegionSwipeArea)),
        isNot(same(page)),
        reason: 'the page did rebuild',
      );
      expect(tester.widget(find.byType(HomeMapBackdrop)), same(before));

      await home.unmount();
    });

    testWidgets('arithmetic noise at the top does not wake a parked map', (
      tester,
    ) async {
      final home = _CoverHarness(tester);
      await home.mount();
      await home.park();

      // An ulp under full is still full: nothing a screen can show moved.
      for (final extent in [0.9999999999999998, 1.0, 1 - 1e-9]) {
        home.extent.value = extent;
        await tester.pump();
        expect(home.mapInFrame, isFalse, reason: 'extent $extent');
      }
      expect(home.paused, [true]);

      await home.unmount();
    });

    testWidgets('the scrim over a covered map is off, and back with the map', (
      tester,
    ) async {
      final home = _CoverHarness(tester);
      await home.mount();

      home.extent.value = 0.999;
      await tester.pump();
      expect(home.scrim.color.a, closeTo(0.35, 1e-6));

      // Off in the frame it is covered — no dwell: it has nothing to bring
      // back, so there is no reason to keep blending under an opaque sheet.
      home.extent.value = HomeSheetExtent.max;
      await tester.pump();
      expect(home.scrim.color.a, 0);
      expect(home.scrimFilter.enabled, isFalse);

      home.extent.value = 0.999;
      await tester.pump();
      expect(home.scrim.color.a, closeTo(0.35, 1e-6));
      // Android never blurs over the map, covered or not.
      expect(home.scrimFilter.enabled, isFalse);

      await home.unmount();
    });

    testWidgets('iOS stops blurring under the sheet but keeps the map', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final home = _CoverHarness(tester);
        await home.mount();

        home.extent.value = 0.6;
        await tester.pump();
        expect(home.scrimFilter.enabled, isTrue);
        expect(home.scrim.color.a, greaterThan(0));

        home.extent.value = 0.999;
        await tester.pump();
        expect(home.scrimFilter.enabled, isTrue);
        expect(home.scrim.color.a, closeTo(0.35, 1e-6));

        // The full-screen backdrop blur over the native map, under an opaque
        // sheet: gone the frame the sheet covers.
        home.extent.value = HomeSheetExtent.max;
        await tester.pump();
        expect(home.scrimFilter.enabled, isFalse);
        expect(home.scrim.color.a, 0);

        // However long it rests there, the map itself is left where it is.
        await tester.pump(HomeChrome.coverSettle * 4);
        expect(home.mapInFrame, isTrue);
        expect(home.paused, isEmpty);

        home.extent.value = 0.999;
        await tester.pump();
        expect(home.scrimFilter.enabled, isTrue);
        expect(home.scrim.color.a, closeTo(0.35, 1e-6));

        await home.unmount();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  // Nothing on Home said what the status bar's icons should be, so they were
  // the platform's default whatever was behind them: dark icons on a night
  // sky in a light system theme.
  group('status bar icons', () {
    setUp(() => SkyLutCache.heroAmbientIsLight.value = null);
    tearDown(() => SkyLutCache.heroAmbientIsLight.value = null);

    test('over the sky they are its ink; off it, the theme decides', () {
      for (final theme in Brightness.values) {
        // A dark sky behind the status bar: light icons in either theme.
        final dark = homeStatusBarStyle(
          onSky: true,
          skyIsLight: false,
          theme: theme,
        );
        expect(
          dark.statusBarIconBrightness,
          Brightness.light,
          reason: '$theme',
        );
        expect(dark.statusBarBrightness, Brightness.dark, reason: '$theme');

        // A sky that takes dark ink takes dark icons.
        final light = homeStatusBarStyle(
          onSky: true,
          skyIsLight: true,
          theme: theme,
        );
        expect(
          light.statusBarIconBrightness,
          Brightness.dark,
          reason: '$theme',
        );
        expect(light.statusBarBrightness, Brightness.light, reason: '$theme');

        // The sheet down: the theme's own, whatever the sky would have said.
        for (final skyIsLight in [true, false]) {
          final hidden = homeStatusBarStyle(
            onSky: false,
            skyIsLight: skyIsLight,
            theme: theme,
          );
          expect(
            hidden.statusBarIconBrightness,
            theme == Brightness.dark ? Brightness.light : Brightness.dark,
            reason: '$theme',
          );
          expect(hidden.statusBarBrightness, theme, reason: '$theme');
        }
        expect(dark.statusBarColor, Colors.transparent);
      }
    });

    test('the sky is behind the icons once it is half revealed and the '
        'sheet has reached them', () {
      expect(homeStatusBarSkyReveal, 0.5);
      // The status bar's centre 3 % of the way down the screen.
      const share = 0.03;
      expect(
        homeStatusBarOnSky(HomeSheetExtent.rest, statusBarShare: share),
        isFalse,
      );
      expect(homeStatusBarOnSky(0.6, statusBarShare: share), isFalse);
      // Revealed enough, but the sheet's top edge is still below the icons:
      // what is behind them is the region bar over the map.
      expect(HomeChrome.weatherReveal(0.94), greaterThanOrEqualTo(0.5));
      expect(homeStatusBarOnSky(0.94, statusBarShare: share), isFalse);
      expect(homeStatusBarOnSky(0.969, statusBarShare: share), isFalse);
      expect(homeStatusBarOnSky(0.97, statusBarShare: share), isTrue);
      expect(
        homeStatusBarOnSky(HomeSheetExtent.max, statusBarShare: share),
        isTrue,
      );
      // With no status bar to reach, only the sheet at full is behind it.
      expect(homeStatusBarOnSky(0.999, statusBarShare: 0), isFalse);
      expect(
        homeStatusBarOnSky(HomeSheetExtent.max, statusBarShare: 0),
        isTrue,
      );
      // A bar so tall the sheet reaches it early still waits for the reveal.
      expect(HomeChrome.weatherReveal(0.92), lessThan(0.5));
      expect(homeStatusBarOnSky(0.92, statusBarShare: 0.2), isFalse);
      expect(homeStatusBarOnSky(0.925, statusBarShare: 0.2), isTrue);
    });

    /// [HomeStatusBarStyle] over a page that counts its own builds, on a
    /// 400 x 800 screen with a 48 px status bar: the sheet's top edge passes
    /// the bar's centre at extent 0.97.
    Future<({HomeSheetExtent extent, int Function() pageBuilds})> mount(
      WidgetTester tester, {
      required ThemeData theme,
      ValueListenable<bool>? onScreen,
    }) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 48);
      tester.view.viewPadding = const FakeViewPadding(top: 48);
      addTearDown(tester.view.reset);
      final extent = HomeSheetExtent();
      addTearDown(extent.dispose);
      var builds = 0;
      final page = Builder(
        builder: (context) {
          builds++;
          return const SizedBox.expand();
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: ValueListenableBuilder<bool>(
            valueListenable: onScreen ?? const AlwaysStoppedAnimation(true),
            builder: (context, visible, _) => HomeStatusBarStyle(
              extent: extent,
              weatherMode: WeatherMode.clear,
              onScreen: visible,
              child: page,
            ),
          ),
        ),
      );
      return (extent: extent, pageBuilds: () => builds);
    }

    SystemUiOverlayStyle annotated(WidgetTester tester) => tester
        .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.descendant(
            of: find.byType(HomeStatusBarStyle),
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          ),
        )
        .value;

    /// What the platform was last told, by the frame just drawn.
    Brightness? icons() => SystemChrome.latestStyle?.statusBarIconBrightness;

    for (final theme in Brightness.values) {
      final themed = theme == Brightness.dark
          ? Brightness.light
          : Brightness.dark;

      testWidgets('$theme theme: hidden sheet, dark sky, light sky', (
        tester,
      ) async {
        final home = await mount(tester, theme: ThemeData(brightness: theme));

        // At rest, and anywhere short of the status bar: the theme's icons.
        for (final extent in [HomeSheetExtent.rest, 0.6, 0.9, 0.94, 0.969]) {
          home.extent.value = extent;
          await tester.pump();
          expect(
            annotated(tester).statusBarIconBrightness,
            themed,
            reason: 'at $extent',
          );
          expect(icons(), themed, reason: 'at $extent');
        }

        // The sky behind the bar, before it has baked and once it has: dark
        // either way for every sky the backdrop draws, so light icons.
        home.extent.value = HomeSheetExtent.max;
        await tester.pump();
        expect(annotated(tester).statusBarIconBrightness, Brightness.light);
        expect(icons(), Brightness.light);
        SkyLutCache.heroAmbientIsLight.value = false;
        await tester.pump();
        expect(icons(), Brightness.light);

        // A sky that takes dark ink takes dark icons.
        SkyLutCache.heroAmbientIsLight.value = true;
        await tester.pump();
        expect(annotated(tester).statusBarIconBrightness, Brightness.dark);
        expect(annotated(tester).statusBarBrightness, Brightness.light);
        expect(icons(), Brightness.dark);

        // And the sheet coming down hands them back to the theme.
        home.extent.value = 0.9;
        await tester.pump();
        expect(icons(), themed);
        expect(annotated(tester).statusBarBrightness, theme);
      });
    }

    testWidgets('an extent tick rebuilds nothing; a change of answer, the '
        'annotation alone', (tester) async {
      final home = await mount(tester, theme: ThemeData());
      // The app's own first frames: focus finding its scope.
      await tester.pump();
      await tester.pump();
      expect(home.pageBuilds(), 1);

      Future<Map<Type, int>> tick(double to) async {
        final rebuilt = <Type, int>{};
        debugOnRebuildDirtyWidget = (element, _) {
          rebuilt.update(
            element.widget.runtimeType,
            (count) => count + 1,
            ifAbsent: () => 1,
          );
        };
        try {
          home.extent.value = to;
          await tester.pump();
        } finally {
          debugOnRebuildDirtyWidget = null;
        }
        return rebuilt;
      }

      // The whole climb, a tick at a time, on either side of the answer.
      for (final extent in [0.4, 0.5, 0.86, 0.9, 0.93, 0.95, 0.96, 0.969]) {
        expect(await tick(extent), isEmpty, reason: 'at $extent');
      }
      // The one tick that changes it.
      final crossing = await tick(0.97);
      expect(crossing.keys, [ListenableBuilder], reason: '$crossing');
      expect(crossing[ListenableBuilder], 1);
      expect(annotated(tester).statusBarIconBrightness, Brightness.light);
      for (final extent in [0.975, 0.98, 0.99, 0.999, HomeSheetExtent.max]) {
        expect(await tick(extent), isEmpty, reason: 'at $extent');
      }
      // And back.
      expect((await tick(0.96)).keys, [ListenableBuilder]);
      expect(annotated(tester).statusBarIconBrightness, Brightness.dark);

      // The page under it was built once and never again.
      expect(home.pageBuilds(), 1);
    });

    // The last annotation painted stays in force until another is, and the
    // tabs Home is left for carry none.
    testWidgets('off screen it says the theme, and sets it by hand', (
      tester,
    ) async {
      final onScreen = ValueNotifier(true);
      addTearDown(onScreen.dispose);
      final home = await mount(tester, theme: ThemeData(), onScreen: onScreen);
      home.extent.value = HomeSheetExtent.max;
      await tester.pump();
      expect(icons(), Brightness.light);

      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          calls.add(call);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      onScreen.value = false;
      await tester.pump();
      expect(annotated(tester).statusBarIconBrightness, Brightness.dark);
      expect(icons(), Brightness.dark);
      // Flushed to the platform after the frame.
      await tester.pump();
      final styles = calls
          .where(
            (call) => call.method == 'SystemChrome.setSystemUIOverlayStyle',
          )
          .toList();
      expect(styles, isNotEmpty);
      expect(
        (styles.last.arguments as Map)['statusBarIconBrightness'],
        'Brightness.dark',
      );

      // Back on Home, still fully open: the sky's again.
      onScreen.value = true;
      await tester.pump();
      expect(icons(), Brightness.light);
    });

    testWidgets('on the page: the theme at rest, the sky when fully open', (
      tester,
    ) async {
      final home = _CoverHarness(tester);
      await home.mount();
      expect(find.byType(HomeStatusBarStyle), findsOneWidget);
      expect(icons(), Brightness.dark);

      // This harness has no status bar, so only the sheet at full is behind
      // where one would be.
      home.extent.value = 0.999;
      await tester.pump();
      expect(icons(), Brightness.dark);
      home.extent.value = HomeSheetExtent.max;
      await tester.pump();
      expect(icons(), Brightness.light);

      // Parked under the sheet, the map does not take the answer with it.
      await tester.pump(HomeChrome.coverSettle);
      expect(home.mapInFrame, isFalse);
      expect(icons(), Brightness.light);

      home.extent.value = HomeSheetExtent.rest;
      await tester.pump();
      expect(icons(), Brightness.dark);

      await home.unmount();
    });
  });
}

/// The stand-in for the native map view, so a test can ask whether its layer
/// made it into the frame.
const _nativeMap = ValueKey<String>('native-map-view');

/// Home on its own page, with a map that records what the page does to it.
class _CoverHarness {
  _CoverHarness(this.tester) {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = FakeViewPadding.zero;
    tester.view.viewPadding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);
    final previous = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = () {
      views++;
      return _ParkingMapPlatform(paused);
    };
    addTearDown(() => MapLibrePlatform.createInstance = previous);
    final settings = SettingsStore.inMemory();
    final store = RegionStore(settings)..select(0);
    experimental = ExperimentalSettings(settings);
    final handoff = MapCameraHandoff();
    for (final notifier in [store, experimental, extent, reset, handoff]) {
      addTearDown(notifier.dispose);
    }
    _providerList = _providers(
      store: store,
      experimental: experimental,
      extent: extent,
      reset: reset,
      handoff: handoff,
    );
  }

  final WidgetTester tester;
  final extent = HomeSheetExtent();
  final reset = HomeResetSignal();
  late final ExperimentalSettings experimental;

  /// Every `setRenderPaused` the map was sent, in order.
  final paused = <bool>[];

  /// How many native map views were created.
  int views = 0;

  late final List<SingleChildWidget> _providerList;

  Future<void> mount() async {
    await tester.pumpWidget(
      MultiProvider(
        providers: _providerList,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HomePage(),
        ),
      ),
    );
    await _flush(tester);
    // The backdrop keeps its renderer running for a few seconds after it last
    // changed, and mounting framed it. Let that run out, so what these tests
    // see is the sheet's doing alone.
    await tester.pump(const Duration(seconds: 5));
    expect(mapInFrame, isTrue);
    expect(paused, isEmpty);
  }

  /// Flings the real sheet to the top, and checks that where it comes to rest
  /// is an extent that covers — not merely one close to it.
  Future<void> flingToFull() async {
    await tester.fling(find.byType(HomeSheet), const Offset(0, -300), 2000);
    // The snap's own animation; the sky's ticker never settles, so no
    // pumpAndSettle. Short of the dwell, so the map is not parked yet.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      HomeChrome.sheetCovers(extent.value),
      isTrue,
      reason: 'the fling settled at ${extent.value}',
    );
  }

  /// Sheet to full and left there until the map is parked.
  Future<void> park() async {
    extent.value = HomeSheetExtent.max;
    await tester.pump();
    await tester.pump(HomeChrome.coverSettle);
    expect(mapInFrame, isFalse);
    expect(paused, [true]);
  }

  Future<void> unmount() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  /// Whether the native view's layer is in the frame just composited — what a
  /// platform-view layer being in or out of the layer tree comes down to.
  bool get mapInFrame {
    final view = tester.renderObject(
      find.byKey(_nativeMap, skipOffstage: false),
    );
    return view.debugLayer?.attached ?? false;
  }

  Finder get _scrimFilter => find.byWidgetPredicate((widget) {
    if (widget is! BackdropFilter) return false;
    final child = widget.child;
    // The map's scrim is the black one; the sheet's own frost is tinted with
    // the surface colour.
    return child is ColoredBox &&
        child.color.r == 0 &&
        child.color.g == 0 &&
        child.color.b == 0;
  });

  BackdropFilter get scrimFilter => tester.widget<BackdropFilter>(_scrimFilter);

  ColoredBox get scrim => scrimFilter.child! as ColoredBox;
}

/// One native view per map, however often its widget rebuilds — as on a
/// device, and unlike [_MapPlatform], whose every build reports a new one.
class _ParkingMapPlatform extends _MapPlatform {
  _ParkingMapPlatform(this.paused);

  final List<bool> paused;
  bool _created = false;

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
    return const RepaintBoundary(key: _nativeMap, child: SizedBox.shrink());
  }

  @override
  Future<void> setRenderPaused(bool paused) async => this.paused.add(paused);
}

Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump();
  }
}

List<SingleChildWidget> _providers({
  required RegionStore store,
  required ExperimentalSettings experimental,
  required HomeSheetExtent extent,
  required HomeResetSignal reset,
  required MapCameraHandoff handoff,
  TownDirectory directory = const TownDirectory({}),
  SettingsStore? settings,
  MeteorWeatherRepository weather = const _Weather(),
  RainHourTrendRepository? hours,
  RealtimeWeatherLoadedCallback? onRealtimeLoaded,
}) {
  final events = _Events();
  final clock = _Clock();
  return [
    ChangeNotifierProvider<RegionStore>.value(value: store),
    ChangeNotifierProvider<ExperimentalSettings>.value(value: experimental),
    ChangeNotifierProvider<HomeSheetExtent>.value(value: extent),
    ChangeNotifierProvider<HomeResetSignal>.value(value: reset),
    ChangeNotifierProvider<MapCameraHandoff>.value(value: handoff),
    ChangeNotifierProvider(create: (_) => MapStationHandoff()),
    Provider<TownDirectory>.value(value: directory),
    // The basemap host is pinned to the selected LB region.
    ChangeNotifierProvider<RegionSelection>.value(
      value: RegionSelection(settings ?? SettingsStore.inMemory()),
    ),
    Provider<LocationService>.value(
      value: LocationService(
        directory,
        isAvailable: () async => false,
        fix: () async => null,
        lastKnown: () async => null,
        status: () async => LocationStatus.denied,
      ),
    ),
    Provider<Future<TownBoundaries>>.value(
      value: Future<TownBoundaries>.value(_boundaries()),
    ),
    Provider<RadarRepository>.value(value: _Radar()),
    Provider<EventRepository>.value(value: events),
    ChangeNotifierProvider(
      create: (_) => HomeWeatherController(
        weather,
        hours ?? _Hours(),
        store,
        directory,
        gpsFix: () async => null,
        binding: WidgetsBinding.instance,
        onRealtimeLoaded: onRealtimeLoaded,
      ),
    ),
    ChangeNotifierProvider(
      create: (_) => HomeActiveEventsController(events, store),
    ),
    ChangeNotifierProvider<RealtimeNotifier<List<Eew>>>(
      create: (_) => RealtimeNotifier<List<Eew>>(
        RealtimeChannel<List<Eew>>(
          source: _NoEew(),
          clock: clock,
          elapsed: _Elapsed(),
          ticker: _Ticker(),
          config: RealtimeConfig.eew,
          label: 'home-eew',
        ),
      ),
    ),
    Provider<Future<SeismicTravelTimeTable>>.value(
      value: Future<SeismicTravelTimeTable>.value(
        const SeismicTravelTimeTable({}),
      ),
    ),
  ];
}

WidgetLocationLink _link(String identifier) => WidgetLocationLink.parse(
  Uri(path: '/home', queryParameters: {'widgetLocation': identifier}),
)!;

class _WidgetHomeHarness {
  _WidgetHomeHarness(
    WidgetTester tester, {
    RealtimeWeatherLoadedCallback? onRealtimeLoaded,
  }) {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final previous = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = () => _MapPlatform();
    addTearDown(() => MapLibrePlatform.createInstance = previous);
    final settings = SettingsStore.inMemory();
    store = RegionStore(settings)
      ..addSaved('407')
      ..addSaved('242')
      ..addSaved('999')
      ..setCurrentCode('407')
      ..select(0);
    final experimental = ExperimentalSettings(settings);
    final extent = HomeSheetExtent();
    final reset = HomeResetSignal();
    final handoff = MapCameraHandoff();
    for (final notifier in [store, experimental, extent, reset, handoff]) {
      addTearDown(notifier.dispose);
    }
    providers = _providers(
      store: store,
      experimental: experimental,
      extent: extent,
      reset: reset,
      handoff: handoff,
      directory: TownDirectory.fromJson({
        for (final (code, lat, lng) in [
          ('407', 24.0, 121.0),
          ('242', 25.0, 122.0),
        ])
          code: {
            'city': 'Test',
            'town': code,
            'lat': lat,
            'lng': lng,
            'cityLevel': '市',
            'townLevel': '區',
          },
      }),
      weather: weather,
      hours: hours,
      onRealtimeLoaded: onRealtimeLoaded,
    );
  }

  late final RegionStore store;
  late final List<SingleChildWidget> providers;
  final weather = _RecordingWeather();
  final hours = _RecordingHours();

  Widget app(WidgetLocationRequests? requests, {bool showHome = true}) =>
      MultiProvider(
        providers: providers,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: showHome
              ? HomePage(widgetLocationRequests: requests)
              : const SizedBox(),
        ),
      );

  void expectRequests(List<String> codes) {
    expect(weather.codes, codes, reason: 'forecast requests');
    expect(hours.codes, codes, reason: 'rain trend requests');
    expect(weather.coordinates, [
      for (final code in codes) code == '407' ? (24.0, 121.0) : (25.0, 122.0),
    ], reason: 'realtime requests use the selected township coordinates');
  }
}

class _RecordingWeather extends _Weather {
  final codes = <String>[];
  final coordinates = <(double, double)>[];

  @override
  Future<Result<WeatherRealtime?>> realtime(double lat, double lng) {
    coordinates.add((lat, lng));
    return super.realtime(lat, lng);
  }

  @override
  Future<Result<WeatherForecast>> forecast(String code) {
    codes.add(code);
    return super.forecast(code);
  }
}

class _RecordingHours extends _Hours {
  final codes = <String>[];

  @override
  Future<Result<RainHourTrend>> hourTrend(String code) {
    codes.add(code);
    return super.hourTrend(code);
  }
}

class _Clock implements Clock {
  @override
  DateTime now() => DateTime.utc(2026, 1, 15, 4);
}

class _Elapsed implements Elapsed {
  @override
  Duration get elapsed => Duration.zero;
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
  Future<Result<List<EventCard>>> Function()? onActive;

  @override
  Future<Result<List<EventCard>>> events({String? regionCode}) async =>
      const Ok([]);

  @override
  Future<Result<List<EventCard>>> activeEvents({String? regionCode}) =>
      onActive?.call() ?? Future.value(const Ok([]));

  @override
  Future<Result<EventCardDetail>> detail({
    required int id,
    String? regionCode,
  }) async => const Err(NetworkFailure('offline'));
}

class _Weather implements MeteorWeatherRepository {
  const _Weather();

  @override
  Future<Result<WeatherRealtime?>> realtime(double lat, double lng) async =>
      const Ok(null);

  @override
  Future<Result<WeatherForecast>> forecast(String code) async =>
      Ok(const WeatherForecast(updateTime: 0, forecast: []));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _Hours implements RainHourTrendRepository {
  @override
  Future<Result<RainHourTrend>> hourTrend(String code) async =>
      Ok(RainHourTrend.dry(startUtc: DateTime.utc(2026, 1, 15)));
}

class _Radar implements RadarRepository {
  @override
  Future<Result<List<String>>> frames() async => const Ok([]);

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

class _MapPlatform extends MapLibrePlatform {
  final layers = <String>{};
  final sources = <String>{};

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
    onPlatformViewCreated(1);
    return const SizedBox.shrink();
  }

  @override
  Future<void> setRenderPaused(bool paused) async {}

  @override
  Future<CameraPosition?> updateMapOptions(
    Map<String, dynamic> optionsUpdate,
  ) async => null;

  @override
  Future<bool?> moveCamera(CameraUpdate cameraUpdate) async => true;

  @override
  Future<List<dynamic>> getLayerIds() async => const [];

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
